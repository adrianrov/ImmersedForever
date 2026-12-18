-- Signet's Consumables: what an item does, read off its tooltip, weighed
-- with what the character values; what does nothing for it left out; the
-- kinds fold with a plain open / folded mark and a "Show all" row
local T = ...
local W, IMF = T.W, T.IMF
local SG = IMF.Signet
local C, P = SG.Consumables, SG.Panel

local tips = {
    [1] = { "Elixir of Agility", "Requires Level 20", "Use: Increases Agility by 15 for 1 hour." },
    [2] = { "Elixir of Wisdom", "Use: Increases Intellect by 6 for 1 hour." },
    [3] = { "Mana Potion", "Use: Restores 280 to 360 mana." },
    [4] = { "Healing Potion", "Use: Restores 455 to 585 health." },
    [5] = { "Strong Elixir", "Use: Increases Strength and Stamina by 10 for 1 hour." },
    [6] = { "Spiced Jerky", "Use: Restores 552 health over 21 sec. If you spend at least 10 seconds eating you will become well fed and gain 8 Stamina and Spirit for 15 min." },
}
local data = {
    [1] = { "Elixir of Agility", 20 }, [2] = { "Elixir of Wisdom", 15 }, [3] = { "Mana Potion", 22 },
    [4] = { "Healing Potion", 25 }, [5] = { "Strong Elixir", 18 }, [6] = { "Spiced Jerky", 15 },
}

local saved = {}
local function Setup()
    saved.tip = rawget(_G, "C_TooltipInfo")
    saved.get = C_Item.GetItemInfo
    _G.C_TooltipInfo = { GetItemByID = function(id)
        local t = tips[id]
        if not t then return nil end
        local lines = {}
        for _, l in ipairs(t) do lines[#lines + 1] = { leftText = l } end
        return { lines = lines }
    end }
    rawset(C_Item, "GetItemInfo", function(id)
        local d = data[id]
        if not d then return saved.get(id) end
        return d[1], "|cffffffff|Hitem:" .. id .. "|h[" .. d[1] .. "]|h|r", 1, d[2], d[2], "", "", 20, "", 134000
    end)
end
local function Teardown()
    _G.C_TooltipInfo = saved.tip
    rawset(C_Item, "GetItemInfo", saved.get)
end

T.test("Consumables: what an item does, read off its tooltip", function()
    Setup()
    local e = C.Effect(1)
    T.eq(e.stats.agi, 15, "agility")
    e = C.Effect(5)
    T.eq(e.stats.str, 10, "strength")
    T.eq(e.stats.sta, 10, "and stamina")
    e = C.Effect(3)
    T.ok(e.mana and not e.health, "mana alone")
    e = C.Effect(6)
    T.eq(e.stats.sta, 8, "food's stamina")
    T.eq(e.stats.spi, 8, "and spirit")
    T.ok(e.health, "and health")
    Teardown()
end)

T.test("Consumables: weighed for the class; nothing-for-you is left out", function()
    Setup()
    -- (the test character is a rogue: agility counts, intellect and mana don't)
    local rogue = IMF.Items.Me()
    local w = IMF.Items.Weights(rogue)
    T.ok((w.agi or 0) > 0, "a rogue values agility")
    T.ok(w.int == nil, "not intellect")
    T.ok(not IMF.Items.UsesMana(rogue), "no mana")
    local kind = { results = {} }
    for id = 1, 6 do
        kind.results[#kind.results + 1] = { key = { itemID = id, itemLevel = 0, itemSuffix = 0 }, price = 100 * id, quantity = 5 }
    end
    local items, _, skipped = C.Items(kind)
    local names = {}
    for _, c in ipairs(items) do names[#names + 1] = c.name end
    local list = table.concat(names, ",")
    T.ok(not list:find("Wisdom"), "no intellect elixir: " .. list)
    T.ok(not list:find("Mana Potion"), "no mana potion: " .. list)
    T.eq(skipped, 2, "two left out")
    T.eq(items[1].name, "Elixir of Agility", "agility first: " .. list)
    T.ok(items[1].top, "the Top pick")
    T.ok(list:find("Healing Potion"), "what gives no stats stays: " .. list)
    -- (a mage: the other way round)
    local mage = { key = "t", class = "MAGE", level = 30 }
    w = IMF.Items.Weights(mage)
    T.ok((w.int or 0) > 0 and (w.agi or 0) == 0, "a mage values intellect, not agility")
    -- (shown anyway when asked)
    _G.ImmersedForeverDB.signet.consumablesAll = true
    items = C.Items(kind)
    T.eq(#items, 6, "all six")
    _G.ImmersedForeverDB.signet.consumablesAll = false
    Teardown()
end)

T.test("Consumables: a kind's mark says what A does, and Show all opens the rest", function()
    Setup()
    local per = _G.ImmersedForeverDB.signet.perSlot
    _G.ImmersedForeverDB.signet.perSlot = 1
    -- (a pretend search: one kind with three items)
    local scan = { kinds = { { name = "Potions", done = true, results = {
        { key = { itemID = 4 }, price = 100, quantity = 5 },
        { key = { itemID = 1 }, price = 200, quantity = 5 },
        { key = { itemID = 6 }, price = 50, quantity = 5 },
    } } }, at = GetTime(), level = 60 }
    local Rows = C.Rows
    local up = 1
    while true do
        local n, v = debug.getupvalue(Rows, up)
        if not n then break end
        if n == "scan" then debug.setupvalue(Rows, up, scan) break end
        up = up + 1
    end
    local rows = C.Rows()
    T.eq(rows[1].kind, "header", "the kind")
    T.ok(not rows[1].more, "open: a minus")
    local more
    for _, r in ipairs(rows) do if r.more then more = r end end
    T.ok(more and more.text:find("Show all 3"), "a Show all row")
    C.Act(more, "A")
    rows = C.Rows()
    local items = 0
    for _, r in ipairs(rows) do if r.cand then items = items + 1 end end
    T.eq(items, 3, "all three now")
    C.Act(rows[1], "A")
    rows = C.Rows()
    T.ok(rows[1].more, "folded: a plus")
    T.eq(#rows, 1, "nothing under it")
    C.Act(rows[1], "A")
    debug.setupvalue(Rows, up, nil)
    _G.ImmersedForeverDB.signet.perSlot = per
    Teardown()
end)
