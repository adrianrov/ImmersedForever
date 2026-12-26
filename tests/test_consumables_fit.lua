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

-- (the wording Forever's own elixirs use, from warcraft.wiki.gg)
local TEXT = {
    lesserMageblood = "Use: Drink to regenerate 6 mana every 5 sec. Lasts for 30 min. (3 Sec Cooldown)",
    lesserSpirit = "Use: Drink to increase your Spirit by 6. Lasts for 30 min. (3 Sec Cooldown)",
    lesserArcane = "Use: Drink to increase spell damage by up to 15. Lasts for 30 min. (3 Sec Cooldown)",
    lesserCleric = "Use: Drink to increase healing done by spells and effects by up to 20. Lasts 30 min. (3 Sec Cooldown)",
    nature = "Use: Drink to increase nature spell damage by up to 40. Lasts for 30 min. (3 Sec Cooldown)",
    ferocity = "Use: Drink to increase your Strength and Agility by 18. Lasts for 30 min. (3 Sec Cooldown)",
    mongoose = "Use: Increases Agility by 25 and chance to get a critical hit by 2% for 30 min.",
    troll = "Use: Regenerate 2 health every 5 sec for 1 hour.",
    titans = "Use: Increases the player's maximum health by 1200 for 2 hrs.",
    healing = "Use: Restores 455 to 585 health.",
    rage = "Use: Increases Rage by 20 to 40.",
    stone = "Use: Increase sharp weapon damage by 8 for 30 min.",
    undead = "Use: Increases attack power by 40 against undead. Lasts for 5 min.",
}
local function Read(key) return SG.Needs.Read({ "An item", "Requires Level 25", TEXT[key] }) end
local function How(key, class, tree)
    return SG.Needs.Fit(Read(key), { key = "t", class = class, tree = tree, level = 60, gear = {} })
end

T.test("Consumables: Forever's elixir wording is read", function()
    T.eq(Read("lesserMageblood").stats.mp5, 6, "mana every 5 sec")
    T.ok(not Read("lesserMageblood").mana, "which isn't a mana potion")
    T.eq(Read("lesserSpirit").stats.spi, 6, "spirit")
    T.eq(Read("lesserArcane").stats.sp, 15, "spell damage by up to")
    T.eq(Read("lesserCleric").stats.heal, 20, "healing done")
    T.ok(not Read("lesserCleric").stats.sp, "no spell damage in it")
    T.eq(Read("nature").stats.nature, 40, "one school")
    T.ok(not Read("nature").stats.sp, "that school alone")
    T.eq(Read("ferocity").stats.agi, 18, "both stats: agility")
    T.eq(Read("ferocity").stats.str, 18, "both stats: strength")
    local m = Read("mongoose").stats
    T.eq(m.agi, 25, "agility") T.eq(m.crit, 2, "and crit") T.ok(not m.spellcrit, "not a spell's")
    T.eq(Read("titans").stats.hp, 1200, "maximum health")
    T.ok(not next(Read("undead").stats), "nothing to count on")
end)

T.test("Consumables: each class and tree gets what it needs", function()
    for _, k in ipairs({ "lesserMageblood", "lesserSpirit", "lesserArcane", "lesserCleric", "nature", "rage" }) do
        for tree = 1, 3 do T.eq(How(k, "ROGUE", tree), "none", k .. " for a rogue") end
    end
    T.eq(How("troll", "ROGUE", 2), "other", "a little health back: listed, not recommended")
    T.eq(How("mongoose", "ROGUE", 2), "suits", "mongoose, a rogue")
    T.eq(How("mongoose", "MAGE", 3), "none", "mongoose, a mage")
    T.eq(How("lesserMageblood", "MAGE", 1), "suits", "mageblood, a mage")
    T.eq(How("lesserMageblood", "DRUID", 2), "none", "mageblood, a feral druid")
    T.eq(How("lesserMageblood", "DRUID", 3), "suits", "mageblood, a restoration druid")
    T.eq(How("lesserCleric", "PRIEST", 2), "suits", "healing, a holy priest")
    T.eq(How("lesserCleric", "PRIEST", 3), "none", "healing, a shadow priest")
    T.eq(How("nature", "SHAMAN", 1), "suits", "nature damage, elemental")
    T.eq(How("nature", "MAGE", 2), "none", "nature damage, a mage")
    T.eq(How("rage", "WARRIOR", 1), "basic", "rage, a warrior")
    T.eq(How("healing", "MAGE", 1), "basic", "health, anyone")
    T.eq(How("undead", "ROGUE", 2), "other", "against undead only")
    T.eq(How("stone", "MAGE", 1), "none", "a sharpening stone, a mage")
    T.eq(How("stone", "ROGUE", 2), "suits", "a sharpening stone, a rogue")
end)

T.test("Consumables: every class and tree has something it wants", function()
    for class, trees in pairs(SG.TREES) do
        for tree = 0, #trees do
            local w = SG.Needs.For({ key = "t", class = class, tree = tree > 0 and tree or nil, level = 60 })
            T.ok((w.sta or 0) > 0 and next(w), class .. " " .. tree)
        end
    end
end)

T.test("Consumables: Pawn weighs what the spec wants, and adds nothing it doesn't", function()
    local was = rawget(_G, "PawnCommon")
    _G.PawnCommon = { Scales = { S = { Values = { Agility = 2, Strength = 1.6, Mp5 = 3, SpellDamage = 4 } } } }
    local w = SG.Needs.For({ key = "t", class = "ROGUE", tree = 2, level = 26, pawn = "S" })
    _G.PawnCommon = was
    T.near(w.agi, 1, 1e-6, "agility the unit")
    T.near(w.str, 0.8, 1e-6, "Pawn's strength")
    T.ok(not w.mp5 and not w.sp, "no mana, no spell damage")
end)

T.test("Consumables: the wrong stone for the weapon is left out", function()
    local was = IMF.ItemInfo
    IMF.ItemInfo = function() return { classID = 2, subclassID = 4 } end
    local how = SG.Needs.Fit(Read("stone"), { key = "t", class = "ROGUE", tree = 2, level = 60, gear = { [16] = "mace" } })
    IMF.ItemInfo = was
    T.eq(how, "none", "a sharpening stone, a mace")
end)

T.test("Consumables: a tooltip whose Use: text is late is read again, and never recommended", function()
    Setup()
    local spell = rawget(C_Item, "GetItemSpell")
    rawset(C_Item, "GetItemSpell", function() return "Elixir", 777 end)
    data[7] = { "Lesser Mageblood Elixir", 25 }
    tips[7] = { "Lesser Mageblood Elixir", "Requires Level 25" }
    local kind = { results = { { key = { itemID = 7 }, price = 10, quantity = 5 } } }
    local items = C.Items(kind)
    T.eq(#items, 1, "listed while it loads")
    T.ok(not items[1].top and not items[1].deal, "not recommended yet")
    tips[7][3] = TEXT.lesserMageblood
    local _, _, skipped = C.Items(kind)
    T.eq(skipped, 1, "read now: not for a rogue")
    data[7], tips[7] = nil, nil
    rawset(C_Item, "GetItemSpell", spell)
    Teardown()
end)
