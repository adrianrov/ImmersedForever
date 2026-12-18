-- Creel: fishing mode, pole swap, buttons, catches, the calmer screen
local T = ...
local IMF = T.IMF
local C = IMF.Creel

local NAMES = { "GetInventoryItemID", "GetInventoryItemLink", "C_Item", "C_Container", "EquipItemByName",
    "C_CVar", "GetWeaponEnchantInfo", "ERR_FISH_ESCAPED", "ERR_FISH_NOT_HOOKED", "ImmersedForeverCreelChar",
    "C_Spell", "GetSpellInfo" }
local saved = {}
local hands, equipped, cvars, attrs, macros

local POLE, SWORD, SHIELD = 6365, 2000, 3000
local LINKS = {
    [POLE] = "|cffffffff|Hitem:6365::|h[Strong Fishing Pole]|h|r",
    [SWORD] = "|cffffffff|Hitem:2000::|h[Short Sword]|h|r",
    [SHIELD] = "|cffffffff|Hitem:3000::|h[Small Shield]|h|r",
}

local function IdOf(item)
    if type(item) == "number" then return item end
    return tonumber(tostring(item):match("item:(%d+)"))
end

local function Setup(opts)
    opts = opts or {}
    for _, k in ipairs(NAMES) do saved[k] = rawget(_G, k) end
    saved.InCombat = IMF.InCombat
    IMF.InCombat = function() return opts.combat or false end
    hands = { [16] = opts.main, [17] = opts.off }
    equipped, cvars, attrs, macros = {}, { autoLootDefault = "0", Sound_SFXVolume = "0.4",
        Sound_MusicVolume = "0.5", Sound_AmbienceVolume = "0.6" }, {}, {}
    _G.GetInventoryItemID = function(_, slot) return hands[slot] end
    _G.GetInventoryItemLink = function(_, slot) return hands[slot] and LINKS[hands[slot]] end
    _G.C_Item = {
        GetItemInfoInstant = function(item)
            local id = IdOf(item)
            if id == POLE then return id, "Weapon", "Fishing Pole", "", 1, 2, 20 end
            return id, "Weapon", "Sword", "", 1, 2, 7
        end,
        GetItemCount = function(id) return (opts.lures or {})[id] or 0 end,
        EquipItemByName = function(item, slot)
            local id = IdOf(item)
            equipped[#equipped + 1] = { id = id, slot = slot }
            if id == POLE then hands[16], hands[17] = POLE, nil else hands[slot or 16] = id end
        end,
    }
    _G.C_Container = {
        GetContainerNumSlots = function(bag) return bag == 0 and 2 or 0 end,
        GetContainerItemInfo = function(bag, slot)
            if bag == 0 and slot == 1 and opts.poleInBags ~= false then
                return { itemID = POLE, hyperlink = LINKS[POLE] }
            end
        end,
    }
    _G.C_CVar = { GetCVar = function(n) return cvars[n] end, SetCVar = function(n, v) cvars[n] = tostring(v) end }
    _G.GetWeaponEnchantInfo = function() return opts.lureLeft ~= nil, opts.lureLeft end
    _G.ERR_FISH_ESCAPED, _G.ERR_FISH_NOT_HOOKED = "Your fish got away!", "No fish are hooked."
    _G.ImmersedForeverCreelChar = nil
    _G.C_Spell = { GetSpellName = function(id) if id == 7620 then return "Fishing" end end }
    rawset(C.Buttons.driver, "SetAttribute", function(_, k, v) attrs[k] = v end)
    for _, b in ipairs({ "cast", "lure", "stop", "weapons" }) do
        rawset(C.Buttons[b], "SetAttribute", function(_, k, v) if k == "macrotext" then macros[b] = v end end)
    end
    local s = IMF.DB("creel")
    s.enabled, s.poleSwap, s.weaponsBack, s.calm, s.calmAlpha = true, true, true, true, 0.3
    s.sound, s.autoLoot, s.castKey = opts.sound or false, true, "PADRTRIGGER"
    C.rival, C.on, C.line, C.stopAfterFight = nil, false, false, nil
end

local function Teardown()
    C.on, C.line, C.stopAfterFight = false, false, nil
    IMF.Hush("creel", nil)
    for _, k in ipairs(NAMES) do rawset(_G, k, saved[k]) end
    IMF.InCombat = saved.InCombat
end

local function Run(name, opts, fn)
    T.test(name, function()
        Setup(opts)
        local ok, err = pcall(fn)
        Teardown()
        if not ok then error(err, 0) end
    end)
end

Run("starting puts the pole in your hands and keeps what you held", { main = SWORD, off = SHIELD }, function()
    T.ok(C.Start(true), "started")
    T.eq(hands[16], POLE, "pole in the main hand")
    local held = C.Char().hands
    T.ok(held and held.main and held.main:find("Short Sword"), "sword kept")
    T.ok(held.off and held.off:find("Small Shield"), "shield kept")
    T.eq(attrs["ic-on"], true, "buttons on")
    T.eq(attrs["ic-castkey"], "PADRTRIGGER", "R2 casts")
    T.eq(macros.cast, "/cast Fishing", "cast macro")
    T.eq(attrs["ic-weapons"], true, "weapons button ready for a fight")
    T.eq(macros.weapons, "/equipslot 16 Short Sword\n/equipslot 17 Small Shield", "weapons macro")
end)

Run("stopping gives your weapons back and the buttons to the game", { main = SWORD, off = SHIELD }, function()
    C.Start(true)
    equipped = {}
    C.Stop("stop")
    T.eq(equipped[1] and equipped[1].id, SWORD, "sword first")
    T.eq(equipped[1].slot, 16, "into the main hand")
    -- (the off hand a moment later)
    local last = T.W.timers[#T.W.timers]
    if last then last() end
    T.eq(hands[17], SHIELD, "shield back")
    T.eq(C.Char().hands, nil, "nothing left to give back")
    T.eq(attrs["ic-on"], nil, "buttons off")
end)

Run("no pole in your bags: no fishing mode", { main = SWORD, poleInBags = false }, function()
    T.eq(C.Start(true), false, "not started")
    T.eq(C.on, false, "off")
    T.eq(hands[16], SWORD, "sword still in hand")
end)

Run("the line out: the cast button hooks", { main = POLE }, function()
    C.Start(false)
    C.OnEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "guid", 7620)
    T.eq(C.line, true, "line out")
    T.eq(attrs["ic-line"], true, "driver knows: interact")
    T.eq(C.Session().casts, 1, "a cast counted")
    C.OnEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")
    T.eq(attrs["ic-line"], nil, "cast again")
end)

Run("casting Fishing from a bar starts the mode", { main = POLE }, function()
    C.OnEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "guid", 18248)
    T.eq(C.on, true, "on")
end)

Run("another spell's channel doesn't", { main = POLE }, function()
    C.OnEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "guid", 12051)
    T.eq(C.on, false, "off")
end)

Run("catches go on the stringer, newest first", { main = POLE }, function()
    C.Start(false)
    C.Caught({ { id = 6291, name = "Raw Brilliant Smallfish", quality = 1, count = 1 } })
    C.Caught({ { id = 6303, name = "Raw Slitherskin Mackerel", quality = 1, count = 2 } })
    C.Caught({ { id = 6291, name = "Raw Brilliant Smallfish", quality = 1, count = 1 } })
    local s = C.Session()
    T.eq(s.catches, 3, "three catches")
    T.eq(s.order[1], 6291, "smallfish back on top")
    T.eq(s.items[6291].count, 2, "two smallfish")
    T.eq(s.items[6303].count, 2, "two mackerel")
    T.ok(C.Rope.more, "rope laid out")
end)

Run("a miss is told apart", {}, function()
    T.eq(C.IsMiss("Your fish got away!"), "escaped", "got away")
    T.eq(C.IsMiss("No fish are hooked."), "early", "too early")
    T.eq(C.IsMiss("You are moving."), nil, "other errors")
end)

Run("auto loot and the louder splash while fishing, yours back after", { main = POLE, sound = true }, function()
    C.Start(false)
    T.eq(cvars.autoLootDefault, "1", "auto loot on")
    T.eq(cvars.Sound_MusicVolume, "0.00", "music down")
    T.eq(cvars.Sound_SFXVolume, "1.00", "effects up")
    C.Stop("stop")
    T.eq(cvars.autoLootDefault, "0", "auto loot back")
    T.eq(cvars.Sound_MusicVolume, "0.5", "music back")
    T.eq(cvars.Sound_SFXVolume, "0.4", "effects back")
end)

Run("sound left alone unless asked", { main = POLE }, function()
    C.Start(false)
    T.eq(cvars.Sound_MusicVolume, "0.5", "music as it was")
end)

Run("the calmer screen while fishing, never in a fight", { main = POLE }, function()
    C.Start(false)
    T.eq(IMF.HushAlpha(), 0.3, "stepped back")
    IMF.InCombat = function() return true end
    T.eq(IMF.HushAlpha(), nil, "full in a fight")
    IMF.InCombat = function() return false end
    C.Stop("stop")
    T.eq(IMF.HushAlpha(), nil, "full after")
end)

Run("a hushed frame eases down and back", { main = POLE }, function()
    local f = { alpha = 1 }
    function f:SetAlpha(a) self.alpha = a end
    IMF.Hushable(f)
    C.Start(false)
    for _ = 1, 20 do IMF.HushStep(0.1) end
    T.near(f.alpha, 0.3, 1e-6, "down")
    C.Stop("stop")
    for _ = 1, 5 do IMF.HushStep(0.1) end
    T.near(f.alpha, 1, 1e-6, "back")
end)

Run("stopping in a fight waits for it to end", { main = SWORD, off = SHIELD }, function()
    C.Start(true)
    IMF.InCombat = function() return true end
    C.Stop("enemy")
    T.eq(C.on, true, "still on in the fight")
    T.eq(C.stopAfterFight, "enemy", "ends after")
    IMF.InCombat = function() return false end
    C.OnEvent("PLAYER_REGEN_ENABLED")
    T.eq(C.on, false, "ended")
    T.eq(hands[16], SWORD, "sword back")
end)

Run("targeting an enemy ends fishing", { main = SWORD }, function()
    local can, dead = rawget(_G, "UnitCanAttack"), rawget(_G, "UnitIsDead")
    _G.UnitCanAttack = function() return true end
    _G.UnitIsDead = function() return false end
    C.Start(true)
    C.OnEvent("PLAYER_TARGET_CHANGED")
    _G.UnitCanAttack, _G.UnitIsDead = can, dead
    T.eq(C.on, false, "ended")
    T.eq(hands[16], SWORD, "sword back")
end)

Run("taking the pole off yourself ends it and keeps your hands", { main = SWORD }, function()
    C.Start(true)
    hands[16] = 4000
    local was = T.W.now
    T.W.now = was + 5
    C.lastCast = GetTime()
    C.Tick(GetTime())
    T.W.now = was
    T.eq(C.on, false, "ended")
    T.eq(C.Char().hands, nil, "nothing to give back")
end)

Run("the lure's macro uses the best lure", { main = POLE, lures = { [6530] = 3, [6529] = 5 } }, function()
    T.eq(C.Gear.BestLure(), 6530, "nightcrawlers over the bauble")
    T.eq(C.Gear.LureMacro(), "/stopcasting\n/use item:6530\n/use 16", "lure macro")
end)

Run("steps aside for another fishing addon", { main = POLE }, function()
    C.rival = "ImprovedForever_Fishing"
    T.eq(C.Start(true), false, "not started")
    C.rival = nil
end)
