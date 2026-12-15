-- Lens's loot and roll card: the loot window and group rolls on the pad
local T = ...
local IMF = T.IMF
local LC = IMF.LootCard
local W = T.W

local G = {}
local NAMES = { "GetNumLootItems", "GetLootSlotInfo", "GetLootSlotLink", "LootSlotHasItem", "GetLootSlotType",
    "LootSlot", "CloseLoot", "ConfirmLootSlot", "GetLootRollItemInfo", "GetLootRollTimeLeft", "GetLootRollItemLink",
    "RollOnLoot", "ConfirmLootRoll", "StaticPopup_Hide", "SetOverrideBindingClick", "ClearOverrideBindings" }
local log, loot, rolls, bound
local function Setup()
    for _, k in ipairs(NAMES) do G[k] = rawget(_G, k) end
    G.InCombat = IMF.InCombat
    IMF.InCombat = function() return false end
    log, bound = {}, {}
    loot = {
        { name = "Linen Cloth", icon = 1, count = 3, quality = 1, link = "|cffffffff|Hitem:2589|h[Linen Cloth]|h|r" },
        { name = "Bracers of the Bear", icon = 2, count = 1, quality = 2, link = "|cff1eff00|Hitem:9|h[Bracers]|h|r" },
        { name = "12 Silver", icon = 3, count = 0, quality = 0, money = true },
    }
    rolls = {}
    _G.GetNumLootItems = function() return #loot end
    _G.GetLootSlotInfo = function(i)
        local l = loot[i]
        if l then return l.icon, l.name, l.count, nil, l.quality, false end
    end
    _G.GetLootSlotLink = function(i) return loot[i] and loot[i].link end
    _G.LootSlotHasItem = function(i) return loot[i] ~= nil and not loot[i].gone end
    _G.GetLootSlotType = function(i) return loot[i] and loot[i].money and 2 or 1 end
    _G.LootSlot = function(i) log[#log + 1] = "take " .. i end
    _G.CloseLoot = function() log[#log + 1] = "close" end
    _G.ConfirmLootSlot = function(i) log[#log + 1] = "confirm " .. i end
    _G.GetLootRollItemInfo = function(id)
        local r = rolls[id]
        if r then return 5, r.name, 1, 3, r.bop, r.canNeed ~= false, true end
    end
    _G.GetLootRollTimeLeft = function() return 30000 end
    _G.GetLootRollItemLink = function(id) return rolls[id] and rolls[id].link end
    _G.RollOnLoot = function(id, how) log[#log + 1] = "roll " .. id .. " " .. how end
    _G.ConfirmLootRoll = function(id, how) log[#log + 1] = "confirmroll " .. id .. " " .. how end
    _G.StaticPopup_Hide = function() end
    _G.SetOverrideBindingClick = function(_, _, key) bound[key] = true end
    _G.ClearOverrideBindings = function() for k in pairs(bound) do bound[k] = nil end end
    LC.bound = false
    wipe(LC.rolls)
    LC.dismissed = false
end
local function Teardown()
    W.Fire("LOOT_CLOSED")
    W.Fire("CANCEL_ALL_LOOT_ROLLS")
    for _, k in ipairs(NAMES) do _G[k] = G[k] end
    IMF.InCombat = G.InCombat
    LC.bound = false
end

T.test("loot card: on by default, docked beside the sidebar", function()
    local s = IMF.DB("loot")
    T.eq(s.enabled, true, "enabled")
    T.eq(s.dock, true, "dock")
    T.eq(s.hideGame, true, "hideGame")
end)

T.test("loot card: the loot window on the pad (A take, X take all, Y leave)", function()
    Setup()
    W.Fire("LOOT_OPENED", false)
    T.eq(LC.Mode(), "loot", "shows the loot")
    T.eq(#LC.LootItems(), 3, "every slot, money too")
    T.eq(LC.LootItems()[3].money, true, "money known")
    T.eq(bound.PAD1, true, "A lent to the card")
    T.eq(bound.PADDDOWN, true, "the d-pad too")
    LC.Press("DOWN")
    LC.Press("A")
    T.eq(log[1], "take 2", "A takes the pick")
    LC.Press("X")
    T.eq(#log, 4, "X takes all three")
    LC.Press("Y")
    T.eq(log[#log], "close", "Y leaves the rest")
    W.Fire("LOOT_CLOSED")
    T.eq(LC.Mode(), nil, "gone with the window")
    T.eq(bound.PAD1, nil, "the pad given back")
    Teardown()
end)

T.test("loot card: a take that binds asks for A again", function()
    Setup()
    W.Fire("LOOT_OPENED", false)
    LC.Press("DOWN")
    LC.Press("A")
    W.Fire("LOOT_BIND_CONFIRM", 2)
    T.eq(LC.armed and LC.armed.id, 2, "armed on the slot")
    LC.Press("A")
    T.eq(log[#log], "confirm 2", "second A confirms")
    Teardown()
end)

T.test("loot card: a bind prompt we didn't ask for is left to the game", function()
    Setup()
    W.Fire("LOOT_OPENED", false)
    W.Fire("LOOT_BIND_CONFIRM", 1)
    T.eq(LC.armed, nil, "not armed")
    Teardown()
end)

T.test("loot card: rolls (A Need, X Greed, Y Pass) and the time left", function()
    Setup()
    rolls[7] = { name = "Staff of Jordan", link = "staff" }
    rolls[8] = { name = "Cloak", link = "cloak", canNeed = false }
    W.Fire("START_LOOT_ROLL", 7, 60000)
    W.Fire("START_LOOT_ROLL", 8, 60000)
    T.eq(LC.Mode(), "roll", "shows the rolls")
    local items = LC.RollItems()
    T.eq(#items, 2, "both rolls")
    T.eq(items[1].left, 30, "time left from the game")
    T.eq(bound.PAD3, true, "X lent")
    LC.Press("DOWN")
    LC.Press("A")
    T.eq(#log, 0, "can't Need the cloak")
    LC.Press("X")
    T.eq(log[1], "roll 8 2", "Greed on the cloak")
    T.eq(#LC.RollItems(), 1, "the cloak's roll is done")
    LC.Press("Y")
    T.eq(log[2], "roll 7 0", "Pass on the staff")
    T.eq(LC.Mode(), nil, "nothing left to roll on")
    Teardown()
end)

T.test("loot card: Need on something that binds asks twice, then confirms it", function()
    Setup()
    rolls[3] = { name = "Bound Blade", link = "blade", bop = true }
    W.Fire("START_LOOT_ROLL", 3, 60000)
    LC.Press("A")
    T.eq(#log, 0, "first A only asks")
    LC.Press("A")
    T.eq(log[1], "roll 3 1", "second A Needs")
    W.Fire("CONFIRM_LOOT_ROLL", 3, 1)
    T.eq(log[2], "confirmroll 3 1", "the game's confirm answered")
    Teardown()
end)

T.test("loot card: B leaves rolls to the game until a new one; the quick menu brings them back", function()
    Setup()
    rolls[4] = { name = "Ring", link = "ring" }
    W.Fire("START_LOOT_ROLL", 4, 60000)
    LC.Press("B")
    T.eq(LC.Mode(), nil, "card gone")
    T.eq(bound.PAD1, nil, "pad given back")
    local row
    for _, a in ipairs(IMF.Quick.Items()) do if a.key == "lootrolls" then row = a end end
    T.ok(row, "quick menu offers the rolls")
    row.run()
    T.eq(LC.Mode(), "roll", "back")
    LC.Press("B")
    rolls[5] = { name = "Gloves", link = "gloves" }
    W.Fire("START_LOOT_ROLL", 5, 60000)
    T.eq(LC.Mode(), "roll", "a new roll brings it back")
    Teardown()
end)

T.test("loot card: a fight gives the pad back, the card stays", function()
    Setup()
    rolls[6] = { name = "Belt", link = "belt" }
    W.Fire("START_LOOT_ROLL", 6, 60000)
    T.eq(bound.PAD1, true, "lent")
    LC.OnEvent("PLAYER_REGEN_DISABLED")
    T.eq(bound.PAD1, nil, "given back before the lockdown")
    T.eq(LC.shown, true, "card still up")
    IMF.InCombat = function() return true end
    LC.Binding("X")
    T.eq(log[1], "roll 6 2", "the key binding still rolls")
    Teardown()
end)

T.test("loot card: Satchel's arrow and worth", function()
    Setup()
    local S = IMF.Satchel
    local savedUp, savedEach = S.Upgrades.IsUpgrade, S.Junk.AuctionEach
    S.Upgrades.IsUpgrade = function(_, _, link) return link == "up" end
    S.Junk.AuctionEach = function(link) if link == "up" then return 2500 end end
    LC.Forget()
    local a = LC.Satchel("up", 2)
    T.eq(a.upgrade, true, "upgrade")
    T.eq(a.value, 5000, "auction price for both")
    T.eq(a.ah, true, "from the auction house")
    local b = LC.Satchel("plain", 1)
    T.eq(b.upgrade, false, "not an upgrade")
    T.eq(b.ah, false, "vendor")
    IMF.DB("loot").satchel = false
    T.eq(LC.Satchel("up", 1), nil, "setting off")
    IMF.DB("loot").satchel = true
    S.Upgrades.IsUpgrade, S.Junk.AuctionEach = savedUp, savedEach
    LC.Forget()
    Teardown()
end)
