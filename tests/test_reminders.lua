-- Lens's buff reminders: what's missing, when it's said, and what's handed to
-- the game to draw in a fight
local T = ...
local IMF, W = T.IMF, T.W
local R = IMF.Reminders

local GLOBALS = { "UnitClass", "IsPlayerSpell", "C_Spell", "C_SpellBook", "C_UnitAuras", "UnitIsDeadOrGhost", "UnitOnTaxi",
    "IsMounted", "UnitInVehicle", "IsResting", "UnitExists", "UnitCanAttack", "UnitClassification", "UnitCreatureType",
    "GetWeaponEnchantInfo", "GetInventoryItemID", "C_Item", "issecretvalue" }
local NAMES = { [13165] = "Aspect of the Hawk", [14318] = "Aspect of the Hawk", [13163] = "Aspect of the Monkey",
    [1130] = "Hunter's Mark", [19506] = "Trueshot Aura" }

-- A hunter with Hawk (two ranks), Monkey and Hunter's Mark, out of a fight,
-- the world's state in w
local function With(fn)
    local saved, savedCombat, now, bags = {}, IMF.InCombat, W.now, W.bags
    for _, k in ipairs(GLOBALS) do saved[k] = rawget(_G, k) end
    local w = { class = "HUNTER", known = { [13165] = true, [14318] = true, [13163] = true, [1130] = true },
        player = {}, target = {}, kind = "normal" }
    _G.UnitClass = function() return w.class, w.class end
    _G.IsPlayerSpell = function(id) return w.known[id] == true end
    _G.C_SpellBook = { IsSpellKnown = function() return false end }
    _G.C_Spell = { GetSpellName = function(id) return NAMES[id] end, GetSpellTexture = function(id) return id end }
    _G.C_UnitAuras = { GetAuraDataByIndex = function(unit, i) return w[unit][i] end }
    _G.UnitIsDeadOrGhost = function(u) return u == "player" and w.dead or u == "target" and w.targetDead or false end
    _G.UnitOnTaxi = function() return w.taxi or false end
    _G.IsMounted = function() return w.mounted or false end
    _G.UnitInVehicle = function() return false end
    _G.IsResting = function() return w.resting or false end
    _G.UnitExists = function(u) return u ~= "target" or w.foe or false end
    _G.UnitCanAttack = function() return w.foe or false end
    _G.UnitClassification = function() return w.kind end
    _G.UnitCreatureType = function() return "Beast", w.creature or 1 end
    _G.GetInventoryItemID = function() return 1 end
    _G.C_Item = { GetWeaponEnchantInfo = function() return w.enchants or {} end, GetItemInfoInstant = function(id) return id, "", "", "", 0, 2, w.weapon or 7 end }
    _G.issecretvalue = function(v) return v == w.secret and v ~= nil end
    IMF.InCombat = function() return w.fight or false end
    IMF.DB("reminders").resting, IMF.DB("reminders").markElite = false, false
    _G.ImmersedForeverDB.reminderSpells = nil
    W.bags = {}
    for k in pairs(R.on) do R.on[k] = nil end
    -- (the keys now up; settle: past the moment's grace)
    function w.up(settle, draw)
        local can = function() return draw or false end
        R.List(w.fight, can)
        if settle ~= false then W.now = W.now + 2 end
        local keys = {}
        for _, e in ipairs(R.List(w.fight, can)) do keys[#keys + 1] = e.g.key .. (e.drawn and "*" or "") end
        return table.concat(keys, " ")
    end
    function w.study() for k in pairs(R.info) do R.info[k] = nil end R.Study() end
    w.study()
    local ok, err = pcall(fn, w)
    IMF.InCombat, W.now, W.bags = savedCombat, now, bags
    for _, k in ipairs(GLOBALS) do rawset(_G, k, saved[k]) end
    _G.ImmersedForeverDB.reminderSpells = nil
    for k in pairs(R.info) do R.info[k] = nil end
    if not ok then error(err, 0) end
end

T.test("reminders: a missing aspect is said after a moment, any aspect settles it", function()
    With(function(w)
        T.eq(w.up(false), "", "not at once")
        T.eq(w.up(), "aspect", "missing; Trueshot Aura isn't known")
        w.player = { { name = "Aspect of the Monkey", spellId = 13163 } }
        T.eq(w.up(), "", "the Monkey counts")
        IMF.DB("reminders").aspect = false
        w.player = {}
        local ok, up = pcall(w.up)
        IMF.DB("reminders").aspect = true
        T.ok(ok and up == "", "switched off")
    end)
end)

T.test("reminders: quiet while mounted, flying, dead or resting", function()
    With(function(w)
        for _, k in ipairs({ "mounted", "taxi", "dead", "resting" }) do
            w[k] = true
            T.eq(w.up(), "", k)
            w[k] = nil
        end
        w.resting = true
        IMF.DB("reminders").resting = true
        T.eq(w.up(), "aspect", "in an inn, asked for")
    end)
end)

T.test("reminders: Hunter's Mark on a target worth it, whoever cast it", function()
    With(function(w)
        w.player = { { name = "Aspect of the Hawk", spellId = 14318 } }
        T.eq(w.up(), "", "no target")
        w.foe = true
        T.eq(w.up(), "mark", "a foe without it")
        w.target = { { name = "Rend", spellId = 772 }, { name = "Hunter's Mark", spellId = 1130 } }
        T.eq(w.up(), "", "marked")
        w.target, w.creature = {}, 8
        T.eq(w.up(), "", "a critter")
        w.creature, w.targetDead = 1, true
        T.eq(w.up(), "", "a corpse")
        w.targetDead = nil
        IMF.DB("reminders").markElite = true
        T.eq(w.up(), "", "elites only")
        w.kind = "elite"
        T.eq(w.up(), "mark", "an elite")
    end)
end)

T.test("reminders: buffs kept secret say nothing", function()
    With(function(w)
        w.secret = "hidden"
        w.player = { { name = "hidden", spellId = 1 } }
        T.eq(w.up(), "", "unknown, not missing")
        w.player[2] = { name = "Aspect of the Hawk", spellId = 14318 }
        T.eq(w.up(), "", "read past a hidden one")
        T.eq(R.on.aspect, true, "seen on")
    end)
end)

T.test("reminders: in a fight the game draws them; without it, what was missing until cast", function()
    With(function(w)
        w.foe = true
        w.up()
        w.fight = true
        T.eq(w.up(true, true), "aspect* mark*", "the game's")
        T.eq(w.up(true, false), "aspect", "last read; a target can't be told")
        R.Cast(13163)
        T.eq(w.up(true, false), "", "cast")
        T.eq(R.info.aspect.offer, 13163, "the Monkey is offered from now on")
    end)
end)

T.test("reminders: offers the best rank known; a rank not listed is learned by its name", function()
    With(function(w)
        T.eq(R.info.aspect.offer, 14318, "Hawk, rank 2")
        w.player = { { name = "Aspect of the Hawk", spellId = 999999 } }
        T.eq(w.up(), "", "known by name")
        w.study()
        T.ok(R.info.aspect.ids[999999], "kept for the fight's containers")
    end)
end)

T.test("reminders: poison needs one in the bags, and no fishing pole", function()
    With(function(w)
        w.class = "ROGUE"
        w.study()
        T.eq(w.up(), "", "none carried")
        W.bags = { [0] = { [1] = { itemID = 6947, stackCount = 3, iconFileID = 5 } } }
        T.eq(w.up(), "poison", "carried, not on")
        w.weapon = 20
        T.eq(w.up(), "", "fishing")
        w.weapon, w.enchants = 7, { { hasEnchant = true, enchantType = 2 } }
        T.eq(w.up(), "poison", "a stone isn't a poison")
        w.enchants[2] = { hasEnchant = true, enchantType = 1 }
        T.eq(w.up(), "", "on")
        w.enchants, w.fight = nil, true
        T.eq(w.up(true, true), "", "not said in a fight")
    end)
end)

T.test("reminders: the button a spell is under, triggers first", function()
    local savedMain, savedInfo = rawget(_G, "GamepadMainActionBarFrame"), rawget(_G, "GetActionInfo")
    _G.GamepadMainActionBarFrame = { PageUnit = { actionBars = {
        topBar = { Left = {}, Right = { ActionButton1 = { action = 5 } } },
        bottomBar = { Left = {}, Right = { ActionButton4 = { action = 40 } } } } } }
    _G.GetActionInfo = function(a) if a == 40 then return "spell", 13165 elseif a == 5 then return "macro", 13165 end end
    local keys = IMF.GamepadBar.ButtonOf(function(id) return id == 13165 end)
    local none = IMF.GamepadBar.ButtonOf(function(id) return id == 1 end)
    rawset(_G, "GamepadMainActionBarFrame", savedMain) rawset(_G, "GetActionInfo", savedInfo)
    T.eq(keys and table.concat(keys, "+"), "LT+RT+PAD1", "L2 + R2 + A")
    T.eq(none, nil, "on none")
end)

T.test("reminders: a full pass draws each tile, plain out of a fight, the game's in one", function()
    With(function(w)
        w.foe = true
        W.now = W.now + 1
        R.Refresh() W.now = W.now + 2 R.Refresh()
        local t = R.tiles.aspect
        T.ok(t and t.container and t.drawn, "a container ready before a fight")
        local calls = {}
        rawset(t.container, "SetUnit", function(_, u) calls[#calls + 1] = tostring(u) end)
        local shown
        rawset(t.clip, "SetShown", function(_, v) shown = v end)
        w.fight = true
        R.Refresh()
        T.eq(shown, true, "the game's diamond up")
        T.eq(calls[#calls], "player", "asked about you")
        w.fight = nil
        w.player = { { name = "Aspect of the Hawk", spellId = 14318 } }
        R.Refresh()
        T.ok(rawget(t.container, "unit") == nil, "let go after")
    end)
end)

T.test("reminders: a client that refuses the game's drawing still gets the plain diamond", function()
    With(function(w)
        local t, make = R.tiles.aspect, _G.CreateFrame
        R.tiles.aspect = nil
        _G.CreateFrame = function(kind, ...)
            if kind == "AuraContainer" then error("no") end
            return make(kind, ...)
        end
        local ok, err = pcall(function() R.Refresh() W.now = W.now + 2 R.Refresh() end)
        _G.CreateFrame = make
        T.ok(ok, tostring(err))
        T.eq(R.shown, 1, "up")
        R.tiles.aspect = t
    end)
end)

T.test("reminders: the test shows every one, even in an inn, then stops; the check says why it's quiet", function()
    With(function(w)
        w.resting = true
        R.Refresh()
        T.eq(R.shown, 0, "quiet")
        R.Test() R.Refresh()
        T.eq(R.shown, 3, "all three of a hunter's")
        W.now = W.now + 11
        R.Refresh()
        T.eq(R.shown, 0, "over")
        local lines = {}
        R.Probe(function(l) lines[#lines + 1] = l end)
        T.ok(lines[1]:find("in an inn or city"), lines[1])
    end)
end)
