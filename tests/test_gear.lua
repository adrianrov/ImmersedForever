-- The core's gear scoring: whether a character can wear an item, and how much
-- better it is than what it would replace. Uses made-up items and profiles
-- for other characters (not "me"), so no tooltip or spec lookups are needed.
local T = ...
local IMF = T.IMF
local I = IMF.Items

-- A tiny item catalogue: link -> { equipLoc, classID, subclassID, minLevel, ilvl, stats }
local items = {}
local function Item(link, def) items[link] = def; return link end

local C = _G.C_Item
rawset(C, "GetItemInfo", function(link)
    local d = items[link]
    if not d then return nil end
    return link, link, 2, d.ilvl or 10, d.minLevel or 1, "", "", 1, d.equipLoc, 0, 0, d.classID or 4, d.subclassID or 0
end)
rawset(C, "GetDetailedItemLevelInfo", function(link) return items[link] and items[link].ilvl or 0 end)
rawset(C, "GetItemStats", function(link) return items[link] and items[link].stats end)

-- (Info caches by profile key: a fresh key for every profile)
local n = 0
local function Profile(class, level, gear, tree)
    n = n + 1
    return { key = "test" .. n, name = "Alt", class = class, level = level, gear = gear or {}, tree = tree }
end
local function Settings(t)
    local db = IMF.DB("items")
    for k, v in pairs(t) do db[k] = v end
end
Settings({ scoring = "auto", margin = 0, armorOnly = true })

-- Armour (classID 4): cloth 1, leather 2, mail 3, plate 4
local cloth = Item("cloth chest", { equipLoc = "INVTYPE_CHEST", subclassID = 1 })
local leather = Item("leather chest", { equipLoc = "INVTYPE_CHEST", subclassID = 2 })
local mail = Item("mail chest", { equipLoc = "INVTYPE_CHEST", subclassID = 3 })
local plate = Item("plate chest", { equipLoc = "INVTYPE_CHEST", subclassID = 4 })
local shield = Item("shield", { equipLoc = "INVTYPE_SHIELD", subclassID = 6 })
local idol = Item("idol", { equipLoc = "INVTYPE_RELIC", subclassID = 8 })
local highLevel = Item("level 50 ring", { equipLoc = "INVTYPE_FINGER", minLevel = 50 })
local bread = Item("bread", { equipLoc = "", classID = 0 })
-- Weapons (classID 2): 7 one-hand sword, 8 two-hand sword, 10 staff, 15 dagger
local dagger = Item("dagger", { equipLoc = "INVTYPE_WEAPON", classID = 2, subclassID = 15, ilvl = 12 })
local greatsword = Item("greatsword", { equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 8 })

T.test("MainArmor: the class's first armour, the heavier one from 40", function()
    T.eq(I.MainArmor(nil, Profile("HUNTER", 39)), 2, "hunter at 39")
    T.eq(I.MainArmor(nil, Profile("HUNTER", 40)), 3, "hunter at 40")
    T.eq(I.MainArmor(nil, Profile("WARRIOR", 60)), 4, "warrior at 60")
    T.eq(I.MainArmor(nil, Profile("MAGE", 60)), 1, "mage at 60")
    T.eq(I.MainArmor(nil, Profile("NOBODY", 60)), nil, "unknown class")
end)

T.test("Fits: armour by class and level", function()
    local ok, why = I.Fits(plate, Profile("MAGE", 60))
    T.eq(ok, false, "mage in plate"); T.eq(why, "armour too heavy", "why")
    ok, why = I.Fits(mail, Profile("HUNTER", 30))
    T.eq(ok, false, "hunter in mail at 30"); T.eq(why, "armour too heavy yet", "why")
    ok, why = I.Fits(mail, Profile("HUNTER", 40))
    T.eq(ok, true, "hunter in mail at 40"); T.eq(why, "INVTYPE_CHEST", "slot")
end)

T.test("Fits: 'only your armour type' turns away lighter armour", function()
    local ok, why = I.Fits(cloth, Profile("WARRIOR", 60))
    T.eq(ok, false, "warrior in cloth"); T.eq(why, "not your armour type", "why")
    -- (unless it's what that slot already wears)
    ok = I.Fits(cloth, Profile("WARRIOR", 60, { [5] = Item("worn cloth", { equipLoc = "INVTYPE_CHEST", subclassID = 1 }) }))
    T.eq(ok, true, "warrior already in cloth")
    Settings({ armorOnly = false })
    ok = I.Fits(leather, Profile("WARRIOR", 60))
    Settings({ armorOnly = true })
    T.eq(ok, true, "setting off: leather on a warrior")
end)

T.test("Fits: shields, relics, weapons, level, not gear", function()
    T.eq(select(2, I.Fits(shield, Profile("ROGUE", 30))), "can't use shields", "rogue shield")
    T.eq(I.Fits(shield, Profile("PALADIN", 30)), true, "paladin shield")
    T.eq(select(2, I.Fits(idol, Profile("SHAMAN", 30))), "another class's relic", "shaman idol")
    T.eq(I.Fits(idol, Profile("DRUID", 30)), true, "druid idol")
    T.eq(select(2, I.Fits(greatsword, Profile("MAGE", 30))), "a weapon the class can't use", "mage greatsword")
    T.eq(select(2, I.Fits(highLevel, Profile("ROGUE", 30))), "too high a level", "level 50 ring at 30")
    T.eq(select(2, I.Fits(bread, Profile("ROGUE", 30))), "not gear", "bread")
    T.eq(I.Fits("not loaded yet", Profile("ROGUE", 30)), nil, "still loading")
end)

T.test("Gain: an empty slot is a full upgrade", function()
    local g, slot, empty = I.Gain(leather, Profile("ROGUE", 30))
    T.eq(g, 1, "gain"); T.eq(slot, 5, "slot"); T.eq(empty, true, "empty")
end)

T.test("Gain: by weighted stats, for the class's scale", function()
    -- (rogue: agi 1, sta 0.4)
    local old = Item("old vest", { equipLoc = "INVTYPE_CHEST", subclassID = 2, stats = { ITEM_MOD_AGILITY_SHORT = 10 } })
    local new = Item("new vest", { equipLoc = "INVTYPE_CHEST", subclassID = 2,
        stats = { ITEM_MOD_AGILITY_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 10 } })
    local g, slot, empty, a, b = I.Gain(new, Profile("ROGUE", 30, { [5] = old }))
    T.near(a, 14, 1e-9, "new value"); T.near(b, 10, 1e-9, "old value")
    T.near(g, 0.4, 1e-9, "gain"); T.eq(slot, 5, "slot"); T.eq(empty, false, "empty")
    -- (worse: below 0)
    g = I.Gain(old, Profile("ROGUE", 30, { [5] = new }))
    T.ok(g < 0, "a downgrade is below 0")
end)

T.test("Gain: by item level when neither side has stats", function()
    local old = Item("plain old", { equipLoc = "INVTYPE_CHEST", subclassID = 2, ilvl = 20 })
    local new = Item("plain new", { equipLoc = "INVTYPE_CHEST", subclassID = 2, ilvl = 25 })
    local g = I.Gain(new, Profile("ROGUE", 30, { [5] = old }))
    T.near(g, 0.25, 1e-9, "gain")
end)

T.test("Gain: stats on one side only still compares by stats", function()
    -- (a plain piece next to one with stats must not look like a huge upgrade)
    local statted = Item("statted", { equipLoc = "INVTYPE_CHEST", subclassID = 2, ilvl = 10,
        stats = { ITEM_MOD_AGILITY_SHORT = 5 } })
    local plain = Item("plain high", { equipLoc = "INVTYPE_CHEST", subclassID = 2, ilvl = 60 })
    local g = I.Gain(plain, Profile("ROGUE", 30, { [5] = statted }))
    T.near(g, -1, 1e-9, "plain against statted")
end)

T.test("Gain: a ring replaces the weaker of the two", function()
    local strong = Item("strong ring", { equipLoc = "INVTYPE_FINGER", stats = { ITEM_MOD_AGILITY_SHORT = 20 } })
    local weak = Item("weak ring", { equipLoc = "INVTYPE_FINGER", stats = { ITEM_MOD_AGILITY_SHORT = 5 } })
    local new = Item("new ring", { equipLoc = "INVTYPE_FINGER", stats = { ITEM_MOD_AGILITY_SHORT = 10 } })
    local g, slot = I.Gain(new, Profile("ROGUE", 30, { [11] = strong, [12] = weak }))
    T.eq(slot, 12, "slot"); T.near(g, 1, 1e-9, "gain against the weak one")
end)

T.test("Gain: a two-hander against main and off hand together", function()
    local mh = Item("mh sword", { equipLoc = "INVTYPE_WEAPONMAINHAND", classID = 2, subclassID = 7,
        stats = { ITEM_MOD_STRENGTH_SHORT = 10 } })
    local oh = Item("oh shield", { equipLoc = "INVTYPE_SHIELD", subclassID = 6, stats = { ITEM_MOD_STRENGTH_SHORT = 10 } })
    local big = Item("big sword", { equipLoc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 8,
        stats = { ITEM_MOD_STRENGTH_SHORT = 30 } })
    local g, slot, _, a, b = I.Gain(big, Profile("WARRIOR", 30, { [16] = mh, [17] = oh }))
    T.eq(slot, 16, "slot"); T.near(a, 30, 1e-9, "new"); T.near(b, 20, 1e-9, "both hands"); T.near(g, 0.5, 1e-9, "gain")
end)

T.test("Gain: a one-hander goes to the off hand only for dual wielders", function()
    local mh = Item("worn dagger", { equipLoc = "INVTYPE_WEAPON", classID = 2, subclassID = 15, ilvl = 10,
        stats = { ITEM_MOD_AGILITY_SHORT = 10 } })
    local _, slot, empty = I.Gain(dagger, Profile("ROGUE", 30, { [16] = mh }))
    T.eq(slot, 17, "rogue: the empty off hand"); T.eq(empty, true, "empty")
    local _, slot2, empty2 = I.Gain(dagger, Profile("MAGE", 30, { [16] = mh }))
    T.eq(slot2, 16, "mage: the main hand only"); T.eq(empty2, false, "not empty")
end)

T.test("Gain: what doesn't fit says why", function()
    local g, why = I.Gain(plate, Profile("MAGE", 60))
    T.eq(g, nil, "gain"); T.eq(why, "armour too heavy", "why")
end)
