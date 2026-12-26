-- Gear scoring, shared by every component (Satchel's bag arrows, Signet's
-- auction searches): how much better an item is than what a character
-- wears, for its class, talents and level. A character is a profile:
-- I.Me() for the one you play, or { key, class, tree, level, gear } for
-- another (an alt, a friend's).
--   I.Fits(link, profile [, bag, slot]) -> true, equip slot | false, why
--   I.Gain(link, profile [, bag, slot]) -> gain, slot, empty, new value,
--     what it replaces' value
--   I.IsBetter(bag, slot, link) -> by at least the margin, for you
-- Its settings are the core's "Gear scoring" page (section "items").
-- The weights, the talent-tree variants and the armour rules (a hunter in
-- leather until 40, then mail; a ranged weapon in its own slot) are adapted
-- from Improved Forever's Upgrades.lua (markgravity, MIT), itself adapted
-- from Easy Controller - Forever (moust4ki, MIT). See LICENSE.
local IMF = ImmersedForever
local I = {}
IMF.Items = I

IMF.RegisterDefaults({ items = { scoring = "auto", margin = 0, armorOnly = true, tooltipSpecs = true } })

-- Item info that may still be loading: nil until the game has it
function IMF.ItemInfo(link)
    local get = C_Item and C_Item.GetItemInfo or _G.GetItemInfo
    if not (get and link) then return nil end
    local ok, name, _, quality, _, minLevel, _, _, stack, equipLoc, _, sell, classID, subclassID = pcall(get, link)
    if not ok or not name then return nil end
    return { name = name, quality = quality, minLevel = minLevel, equipLoc = equipLoc, sell = sell,
        classID = classID, subclassID = subclassID, stack = stack }
end

-- The bags you carry, by id: the backpack, its four bags, and the reagent
-- bag where this client has one (bag 5: items there were missed before)
function IMF.BagIDs()
    local last = NUM_BAG_SLOTS or 4
    local reagent = tonumber(NUM_REAGENTBAG_SLOTS) or 0
    local total = tonumber(NUM_TOTAL_EQUIPPED_BAG_SLOTS)
    local enum = Enum and type(Enum.BagIndex) == "table" and tonumber(Enum.BagIndex.ReagentBag)
    if total and total > last then last = total
    elseif reagent > 0 then last = last + reagent
    elseif enum and enum > last then last = enum end
    local ids = {}
    for bag = 0, last do ids[#ids + 1] = bag end
    return ids
end

local infos = {}   -- profile key -> link -> { stats, ilvl }

-- (these were Satchel's settings before 1.4.0: carried over once)
IMF.OnLogin(function()
    local db = _G.ImmersedForeverDB
    if not db or (db.items and db.items.fromSatchel) then return end
    db.items = db.items or {}
    local old = db.satchel or {}
    for _, k in ipairs({ "scoring", "margin", "armorOnly" }) do
        if old[k] ~= nil then db.items[k] = old[k] end
    end
    db.items.fromSatchel = true
end)

local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 },
    INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 },
    INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
    INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 },
    INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 },
    INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 },
    INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}
I.SLOTS = SLOTS
local OFFHAND_WEAPON = { INVTYPE_WEAPON = true, INVTYPE_WEAPONOFFHAND = true }
local RANGED = { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true }
-- (the slots where the armour type counts: a cloak is cloth for everyone)
local ARMOR_SLOTS = {
    INVTYPE_HEAD = true, INVTYPE_SHOULDER = true, INVTYPE_CHEST = true, INVTYPE_ROBE = true,
    INVTYPE_WAIST = true, INVTYPE_LEGS = true, INVTYPE_FEET = true, INVTYPE_WRIST = true, INVTYPE_HAND = true,
}
I.ARMOR_SLOTS = ARMOR_SLOTS
-- Each class's armour (cloth 1, leather 2, mail 3, plate 4): its first,
-- then from level 40 the heavier one it learns
local CLASS_ARMOR = {
    WARRIOR = { 3, 4 }, PALADIN = { 3, 4 }, HUNTER = { 2, 3 }, SHAMAN = { 2, 3 },
    ROGUE = { 2 }, DRUID = { 2 }, MONK = { 2 }, DEMONHUNTER = { 2 },
    MAGE = { 1 }, PRIEST = { 1 }, WARLOCK = { 1 }, DEATHKNIGHT = { 4 }, EVOKER = { 3 },
}
local STAT = {
    str = { "ITEM_MOD_STRENGTH_SHORT" }, agi = { "ITEM_MOD_AGILITY_SHORT" },
    sta = { "ITEM_MOD_STAMINA_SHORT" }, int = { "ITEM_MOD_INTELLECT_SHORT" }, spi = { "ITEM_MOD_SPIRIT_SHORT" },
    ap = { "ITEM_MOD_ATTACK_POWER_SHORT", "ITEM_MOD_MELEE_ATTACK_POWER_SHORT" },
    rap = { "ITEM_MOD_RANGED_ATTACK_POWER_SHORT" },
    sp = { "ITEM_MOD_SPELL_POWER_SHORT", "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT" },
    heal = { "ITEM_MOD_SPELL_HEALING_DONE_SHORT" },
    armor = { "RESISTANCE0_NAME" },
    sec = { "ITEM_MOD_CRIT_RATING_SHORT", "ITEM_MOD_HASTE_RATING_SHORT", "ITEM_MOD_MASTERY_RATING_SHORT",
        "ITEM_MOD_VERSATILITY", "ITEM_MOD_HIT_RATING_SHORT" },
}
local DPS = "ITEM_MOD_DAMAGE_PER_SECOND_SHORT"
-- dps: a melee weapon's damage per second, rdps: a ranged one's
local SCALES = {
    WARRIOR = { dps = 3, rdps = 0.5, str = 1, agi = 0.6, sta = 0.5, ap = 0.5, armor = 0.01, sec = 0.4 },
    WARRIOR_TANK = { dps = 1, sta = 1, str = 0.6, agi = 0.5, armor = 0.04, sec = 0.3 },
    ROGUE = { dps = 3, rdps = 0.5, agi = 1, str = 0.5, sta = 0.4, ap = 0.5, sec = 0.4, armor = 0.02 },
    HUNTER = { dps = 0.5, rdps = 3, agi = 1, int = 0.3, sta = 0.5, ap = 0.3, rap = 0.5, sec = 0.4, armor = 0.02 },
    MAGE = { rdps = 1, int = 1, sp = 1, sta = 0.6, spi = 0.4, sec = 0.4, armor = 0.02 },
    WARLOCK = { rdps = 1, int = 0.8, sp = 1, sta = 0.8, spi = 0.4, sec = 0.4, armor = 0.02 },
    PRIEST = { rdps = 1, int = 1, sp = 0.9, heal = 0.6, spi = 0.8, sta = 0.5, sec = 0.4, armor = 0.02 },
    PALADIN = { dps = 2.5, str = 1, int = 0.5, sta = 0.5, agi = 0.4, ap = 0.4, sec = 0.4, armor = 0.02 },
    PALADIN_HEAL = { int = 1, heal = 0.8, sp = 0.4, spi = 0.4, sta = 0.4, sec = 0.4, armor = 0.02 },
    PALADIN_TANK = { dps = 1, sta = 1, str = 0.6, int = 0.3, armor = 0.03, sec = 0.3 },
    SHAMAN = { dps = 2.5, str = 0.8, agi = 0.7, int = 0.5, sta = 0.5, ap = 0.4, sec = 0.4, armor = 0.02 },
    SHAMAN_CASTER = { int = 1, sp = 0.9, heal = 0.5, spi = 0.4, sta = 0.5, sec = 0.4, armor = 0.02 },
    DRUID = { agi = 0.9, str = 0.9, sta = 0.6, ap = 0.4, int = 0.3, sec = 0.4, armor = 0.02 },
    DRUID_CASTER = { int = 1, sp = 0.9, heal = 0.5, spi = 0.6, sta = 0.4, sec = 0.4, armor = 0.02 },
}
-- The talent tree with the most points, for the classes it changes
local TREE_SCALE = {
    WARRIOR = { [3] = "WARRIOR_TANK" },
    PALADIN = { [1] = "PALADIN_HEAL", [2] = "PALADIN_TANK" },
    SHAMAN = { [1] = "SHAMAN_CASTER", [3] = "SHAMAN_CASTER" },
    DRUID = { [1] = "DRUID_CASTER", [3] = "DRUID_CASTER" },
}
-- (a class not in the list: by the main stat of its spec)
local STAT_PRIMARY = { [1] = "str", [2] = "agi", [4] = "int" }

-- Weapons each class can learn (weapon subclasses: 0 one-hand axe, 1 two-hand
-- axe, 2 bow, 3 gun, 4 one-hand mace, 5 two-hand mace, 6 polearm, 7 one-hand
-- sword, 8 two-hand sword, 10 staff, 13 fist, 15 dagger, 16 thrown, 18
-- crossbow, 19 wand); a class not listed: any
local function Set(...) local t = {} for _, v in ipairs({ ... }) do t[v] = true end return t end
local WEAPONS = {
    WARRIOR = Set(0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18),
    PALADIN = Set(0, 1, 4, 5, 6, 7, 8),
    HUNTER = Set(0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18),
    ROGUE = Set(2, 3, 4, 7, 13, 15, 16, 18),
    PRIEST = Set(4, 10, 15, 19),
    SHAMAN = Set(0, 1, 4, 5, 10, 13, 15),
    MAGE = Set(7, 10, 15, 19),
    WARLOCK = Set(7, 10, 15, 19),
    DRUID = Set(4, 5, 6, 10, 13, 15),
}
local SHIELDS = Set("WARRIOR", "PALADIN", "SHAMAN")
-- (relics: a libram, an idol, a totem, a sigil)
local RELICS = { [7] = "PALADIN", [8] = "DRUID", [9] = "SHAMAN", [10] = "DEATHKNIGHT" }
local DUAL_WIELD = Set("WARRIOR", "ROGUE", "HUNTER")
-- (for Signet's searches: what a class can use)
function I.Weapons(class) return WEAPONS[class] end
function I.Shields(class) return SHIELDS[class] or false end
function I.Relic(class)
    for sub, c in pairs(RELICS) do if c == class then return sub end end
end

local function Class()
    local ok, _, class = pcall(UnitClass, "player")
    return ok and type(class) == "string" and class or nil
end

local function Level()
    local l = UnitLevel("player")
    return IMF.Number(l) and l or 1
end

local function SpecID()
    if not (GetSpecialization and GetSpecializationInfo) then return nil end
    local ok, index = pcall(GetSpecialization)
    if not ok or type(index) ~= "number" or index < 1 then return nil end
    local ok2, id, _, _, _, _, stat = pcall(GetSpecializationInfo, index)
    if not ok2 then return nil end
    return id, stat
end

local function MainTree()
    -- (a spec, where the game has one)
    for _, f in ipairs({ _G.GetSpecialization, C_SpecializationInfo and C_SpecializationInfo.GetSpecialization,
        _G.GetPrimaryTalentTree }) do
        if type(f) == "function" then
            local ok, v = pcall(f)
            if ok and type(v) == "number" and v >= 1 and v <= 4 then return v end
        end
    end
    -- (else the talent tab with the most points: in the active group)
    if not (GetNumTalentTabs and GetTalentTabInfo) then return nil end
    local group = GetActiveTalentGroup and select(2, pcall(GetActiveTalentGroup)) or nil
    local best, bestPoints = nil, 0
    local ok, n = pcall(GetNumTalentTabs)
    for i = 1, (ok and type(n) == "number") and n or 0 do
        -- Classic: name, icon, points...; later clients: id, name, text, icon, points...
        local info = { pcall(GetTalentTabInfo, i, false, false, type(group) == "number" and group or nil) }
        if info[1] then
            local points = type(info[2]) == "number" and info[6] or info[4]
            if type(points) == "number" and points > bestPoints then best, bestPoints = i, points end
        end
    end
    return best
end

---------------------------------------------------------------------------
-- Profiles: whom an item is scored for. I.Me() is the character you play;
-- another (an alt, a friend's character: Signet's profiles) is
-- { key, name, class = "HUNTER", tree = 1..3 or nil, level, gear = { [slot] = link } }
---------------------------------------------------------------------------
local me = { key = "me", me = true }
function I.Me()
    me.class, me.level, me.tree = Class(), Level(), MainTree()
    return me
end
local function Gear(p, slot)
    if p.me then return GetInventoryItemLink("player", slot) end
    return p.gear and p.gear[slot] or nil
end
I.Gear = Gear

-- The talent trees a class's scale changes with (Signet's picker): { [tree] = name of its scale }
function I.Trees(class) return TREE_SCALE[class] end
function I.HasScale(class) return SCALES[class] ~= nil end

local function Scale(p)
    p = p or I.Me()
    local class = p.class or ""
    if SCALES[class] then
        local tree = p.tree
        local variant = tree and TREE_SCALE[class] and TREE_SCALE[class][tree]
        return SCALES[variant or class]
    end
    local stat
    if p.me then stat = select(2, SpecID()) end
    local primary = STAT_PRIMARY[stat] or "str"
    return { [primary] = 1, sta = 0.5, sec = 0.4, dps = primary ~= "int" and 2.5 or 0, rdps = primary == "agi" and 1 or 0, armor = 0.02 }
end

-- The armour a profile wears at its level (now by default)
function I.MainArmor(level, p)
    p = p or I.Me()
    local list = CLASS_ARMOR[p.class or ""]
    if not list then return nil end
    return (#list > 1 and (level or p.level or 1) >= 40) and list[2] or list[1]
end

-- stats: the weighted sum (nil if the client gives no stats we count); ilvl
local function Info(link, p)
    p = p or I.Me()
    -- (by character, Pawn scale and talent tree: a tree changes the weights)
    local cacheKey = p.key .. "|" .. (p.pawn or "") .. "|" .. tostring(p.tree or 0)
    local byProfile = infos[cacheKey]
    if not byProfile then byProfile = {}; infos[cacheKey] = byProfile end
    local i = byProfile[link]
    if i then return i end
    i = { ilvl = 0 }
    local ok, l = pcall(C_Item.GetDetailedItemLevelInfo, link)
    if ok and IMF.Number(l) then i.ilvl = l end
    -- (a Pawn scale chosen for the profile: Pawn's value of the item)
    if p.pawn then
        local v = I.PawnValue(link, p.pawn)
        if v then
            i.stats = v
            byProfile[link] = i
            return i
        end
    end
    local get = C_Item.GetItemStats or _G.GetItemStats
    local ok2, stats = false, nil
    if get then ok2, stats = pcall(get, link) end
    if ok2 and type(stats) == "table" then
        local scale = Scale(p)
        local total, any = 0, false
        for key, weight in pairs(scale) do
            for _, name in ipairs(STAT[key] or {}) do
                local v = stats[name]
                if IMF.Number(v) then total, any = total + v * weight, true end
            end
        end
        local dps = stats[DPS]
        if IMF.Number(dps) then
            local it = IMF.ItemInfo(link)
            local w = (it and RANGED[it.equipLoc or ""]) and scale.rdps or scale.dps
            total, any = total + dps * (w or 0), true
        end
        if any then i.stats = total end
    end
    byProfile[link] = i
    return i
end
I.Info = Info

-- The new item's value and the value of what it replaces, in one unit both
-- sides share: weighted stats if both have them, else level
-- (by stats when either side has any that count, the other counting 0:
-- mixing stat scores with item levels made a plain armour piece look like
-- a huge upgrade next to one with stats; by item level only when neither
-- side has any)
local function Values(new, olds)
    local mode = IMF.DB("items").scoring
    local useStats = mode == "stats"
    if mode == "auto" then
        useStats = new.stats ~= nil
        for _, o in ipairs(olds) do if o.stats ~= nil then useStats = true end end
    end
    local a, b = 0, 0
    if useStats then
        a = new.stats or 0
        for _, o in ipairs(olds) do b = b + (o.stats or 0) end
    else
        -- (two items against one: their average level)
        a = new.ilvl
        for _, o in ipairs(olds) do b = b + o.ilvl end
        b = b / math.max(1, #olds)
    end
    return a, b
end

-- "Requires Level %d": the one red line that only means "later"
local MIN_LEVEL = ITEM_MIN_LEVEL and ("^" .. ITEM_MIN_LEVEL:gsub("%%d", "%%d+") .. "$")
local function IsRed(c)
    if type(c) ~= "table" then return false end
    local r, g, b = c.r, c.g, c.b
    if c.GetRGB then r, g, b = c:GetRGB() end
    return IMF.Number(r) and IMF.Number(g) and IMF.Number(b) and r > 0.9 and g < 0.2 and b < 0.2 or false
end
local function RedIn(data)
    if type(data) ~= "table" or type(data.lines) ~= "table" then return false end
    for i = 2, #data.lines do
        local line = data.lines[i]
        local text = line.leftText
        local levelLine = MIN_LEVEL and type(text) == "string" and text:match(MIN_LEVEL)
        if not levelLine and (IsRed(line.leftColor) or IsRed(line.rightColor)) then return true end
    end
    return false
end

-- A red line in the item's tooltip (a class, an armour or weapon type the
-- character can't use; its level apart), cached by link: a bag item, or
-- any link (the auction house's)
local reds = {}
function I.RedLine(bag, slot, link)
    if link and reds[link] ~= nil then return reds[link] end
    local get = C_TooltipInfo and C_TooltipInfo.GetBagItem
    if not get then return false end
    local ok, data = pcall(get, bag, slot)
    if not ok then return false end
    local red = RedIn(data)
    if link then reds[link] = red end
    return red
end
local RedLine = I.RedLine
function I.RedLink(link)
    if reds[link] ~= nil then return reds[link] end
    local get = C_TooltipInfo and C_TooltipInfo.GetHyperlink
    if not get then return false end
    local ok, data = pcall(get, link)
    if not ok then return false end
    reds[link] = RedIn(data)
    return reds[link]
end

local function SubclassOf(link)
    local it = link and IMF.ItemInfo(link)
    return it and it.subclassID
end

-- Whether a profile can wear the item: true, its equip slot; false, why;
-- nil while the item is still loading. (The class's rules: level, armour,
-- weapons, shields, relics; for you, also the game's red lines.)
function I.Fits(link, p, bag, slot)
    p = p or I.Me()
    local it = IMF.ItemInfo(link)
    if not it then return nil end
    local slots = SLOTS[it.equipLoc]
    if not slots then return false, "not gear" end
    if IMF.Number(it.minLevel) and it.minLevel > (p.level or 1) then return false, "too high a level" end
    local class = p.class or ""
    if it.classID == 4 and type(it.subclassID) == "number" then
        if ARMOR_SLOTS[it.equipLoc] and it.subclassID >= 1 and it.subclassID <= 4 then
            local main = I.MainArmor(p.level, p)
            local best = CLASS_ARMOR[class] and CLASS_ARMOR[class][#CLASS_ARMOR[class]]
            if best and it.subclassID > best then return false, "armour too heavy" end
            if main and (p.level or 1) < 40 and it.subclassID > main then return false, "armour too heavy yet" end
            if main and IMF.DB("items").armorOnly and it.subclassID ~= main
                and it.subclassID ~= SubclassOf(Gear(p, slots[1])) then
                return false, "not your armour type"
            end
        elseif it.subclassID == 6 and not SHIELDS[class] then
            return false, "can't use shields"
        elseif RELICS[it.subclassID] and RELICS[it.subclassID] ~= class then
            return false, "another class's relic"
        end
    elseif it.classID == 2 and WEAPONS[class] and type(it.subclassID) == "number"
        and not WEAPONS[class][it.subclassID] and it.subclassID ~= 20 then
        return false, "a weapon the class can't use"
    end
    if p.me then
        -- (made for other specs only)
        if C_Item.GetItemSpecInfo then
            local ok, specs = pcall(C_Item.GetItemSpecInfo, link)
            local mine = SpecID()
            if ok and type(specs) == "table" and #specs > 0 and mine then
                local fits = false
                for _, id in ipairs(specs) do if id == mine then fits = true end end
                if not fits then return false, "for another spec" end
            end
        end
        local red
        if bag then red = RedLine(bag, slot, link) else red = I.RedLink(link) end
        if red then return false, "you can't use it" end
    end
    return true, it.equipLoc
end

local function WornLoc(p, slot)
    local link = Gear(p, slot)
    local it = link and IMF.ItemInfo(link)
    return it and it.equipLoc
end

-- How much better an item is for a profile than what it would replace:
-- gain (0.31 = 31% better; can be below 0), the slot it goes in, whether
-- that slot is empty (gain then 1), and the two values compared (the new
-- item's, what it replaces'; one unit). nil: it doesn't fit (why) or is
-- still loading.
function I.Gain(link, p, bag, slot)
    p = p or I.Me()
    local fits, loc = I.Fits(link, p, bag, slot)
    if not fits then return nil, loc end
    local new = Info(link, p)
    local mainLoc = WornLoc(p, 16)
    local function result(olds, at)
        local a, b = Values(new, olds)
        if b <= 0 then return (a > 0) and 1 or 0, at, true, a, 0 end
        return (a - b) / b, at, false, a, b
    end

    if loc == "INVTYPE_2HWEAPON" then
        local mh, oh = Gear(p, 16), Gear(p, 17)
        if not mh then local a = Values(new, {}) return 1, 16, true, a, 0 end
        local olds = { Info(mh, p) }
        if oh then olds[2] = Info(oh, p) end
        return result(olds, 16)
    end

    local worst, worstScore, worstSlot
    for _, id in ipairs(SLOTS[loc]) do
        local skip = false
        -- (an off hand while wielding a two-hander: not a swap for one item)
        if id == 17 and mainLoc == "INVTYPE_2HWEAPON" then skip = true end
        -- (a one-hander against the off hand only when the profile dual wields)
        if id == 17 and loc == "INVTYPE_WEAPON" and not (OFFHAND_WEAPON[WornLoc(p, 17) or ""]
            or (not p.me and DUAL_WIELD[p.class or ""] and not Gear(p, 17))) then
            skip = true
        end
        if not skip then
            local eq = Gear(p, id)
            if not eq then local a = Values(new, {}) return 1, id, true, a, 0 end
            local i = Info(eq, p)
            local score = i.stats or i.ilvl
            if not worst or score < worstScore then worst, worstScore, worstSlot = i, score, id end
        end
    end
    if not worst then return nil, "no slot for it" end
    return result({ worst }, worstSlot)
end

-- Better than what you wear by at least the margin: true / false; nil while
-- the item is still loading
function I.IsBetter(bag, slot, link)
    local g = I.Gain(link, I.Me(), bag, slot)
    if g == nil then
        -- (nil while loading; false when it doesn't fit)
        if IMF.ItemInfo(link) == nil then return nil end
        return false
    end
    return g > (IMF.DB("items").margin or 0) / 100
end


-- Pawn (when installed), through its public API: the scales it shows,
-- { name, label }, and an item's value on one of them
function I.PawnScales()
    local out = {}
    if type(PawnGetAllScalesEx) ~= "function" then return out end
    local ok, scales = pcall(PawnGetAllScalesEx)
    if not ok or type(scales) ~= "table" then return out end
    for _, sc in ipairs(scales) do
        if type(sc) == "table" and sc.Name and sc.IsVisible ~= false then
            out[#out + 1] = { name = sc.Name, label = sc.LocalizedName or sc.Name }
        end
    end
    return out
end
-- What a profile values, stat by stat (our keys: str, agi, sta, int, spi,
-- ap, rap, sp, heal, armor, sec, mp5), the highest 1: Pawn's scale when one
-- is chosen and Pawn shows its values, else the built-in weights for the
-- class and talent tree. (Signet's consumables: an elixir of Agility is
-- nothing to a mage.)
local PAWN_STAT = {
    str = { "Strength" }, agi = { "Agility" }, sta = { "Stamina" }, int = { "Intellect" }, spi = { "Spirit" },
    ap = { "Ap" }, rap = { "Rap" }, sp = { "SpellPower", "SpellDamage" }, heal = { "Healing" }, armor = { "Armor" },
    mp5 = { "Mp5" }, sec = { "CritRating", "HitRating", "HasteRating", "SpellCritRating", "SpellHitRating" },
}
function I.PawnWeights(scale)
    local common = rawget(_G, "PawnCommon")
    local sc = type(common) == "table" and type(common.Scales) == "table" and common.Scales[scale]
    local values = type(sc) == "table" and sc.Values
    if type(values) ~= "table" then return nil end
    local out, any = {}, false
    for key, names in pairs(PAWN_STAT) do
        local best = 0
        for _, n in ipairs(names) do
            local v = values[n]
            if IMF.Number(v) and v > best then best = v end
        end
        if best > 0 then out[key], any = best, true end
    end
    return any and out or nil
end
function I.Weights(p)
    p = p or I.Me()
    local w = p.pawn and I.PawnWeights(p.pawn)
    if not w then
        w = {}
        for k, v in pairs(Scale(p)) do
            if k ~= "dps" and k ~= "rdps" then w[k] = v end
        end
        -- (mana back while casting: worth about what spirit is)
        if w.spi and not w.mp5 then w.mp5 = w.spi * 1.5 end
    end
    local top = 0
    for _, v in pairs(w) do if v > top then top = v end end
    if top > 0 then for k, v in pairs(w) do w[k] = v / top end end
    -- (no mana, no use for it)
    if not I.UsesMana(p) then w.int, w.spi, w.mp5 = nil, nil, nil end
    return w
end

-- Whether a profile's class has mana to spend (druids yes: their forms
-- come and go)
local NO_MANA = { WARRIOR = true, ROGUE = true, DEATHKNIGHT = true, DEMONHUNTER = true }
function I.UsesMana(p)
    p = p or I.Me()
    return not NO_MANA[(p.class or ""):upper()]
end

-- An item's tooltip lines (the left texts), from the game's tooltip data
-- when it has it, else read off a hidden tooltip; nil while it loads.
-- Cached by item once it has more than its name, and what it does: the
-- game loads the "Use:" text apart from the item, a moment later (kept too
-- early, an elixir never said what it was for).
local tipCache = {}
local scanTip
-- Whether the lines say what using it does ("Use: ...")
function I.HasUse(lines)
    local use = type(_G.ITEM_SPELL_TRIGGER_ONUSE) == "string" and _G.ITEM_SPELL_TRIGGER_ONUSE or "Use:"
    for i = 2, #lines do
        local text = lines[i]:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        local from, to = text:find(use, 1, true)
        if from and text:find("%S", to + 1) then return true end
    end
    return false
end
-- (an item with a spell to use, and no word of it yet: its text is asked for)
local function UseLoading(item, lines)
    if not (C_Item and C_Item.GetItemSpell) or I.HasUse(lines) then return false end
    local ok, _, spellID = pcall(C_Item.GetItemSpell, item)
    if not ok or not IMF.Number(spellID) then return false end
    if C_Spell and C_Spell.RequestLoadSpellData then pcall(C_Spell.RequestLoadSpellData, spellID) end
    return true
end
function I.TipLines(item)
    if item == nil then return nil end
    if tipCache[item] then return tipCache[item] end
    local lines = {}
    local info = C_TooltipInfo
    local get = info and (type(item) == "number" and info.GetItemByID or info.GetHyperlink)
    if get then
        local ok, data = pcall(get, item)
        if ok and type(data) == "table" and type(data.lines) == "table" then
            for _, l in ipairs(data.lines) do
                if type(l.leftText) == "string" then lines[#lines + 1] = l.leftText end
            end
        end
    end
    if #lines == 0 and CreateFrame then
        if not scanTip then
            local ok, tip = pcall(CreateFrame, "GameTooltip", "ImmersedForeverScanTip", nil, "GameTooltipTemplate")
            scanTip = ok and tip or false
        end
        if scanTip then
            pcall(scanTip.SetOwner, scanTip, WorldFrame, "ANCHOR_NONE")
            if type(item) == "number" then pcall(scanTip.SetItemByID, scanTip, item)
            else pcall(scanTip.SetHyperlink, scanTip, item) end
            local okN, n = pcall(scanTip.NumLines, scanTip)
            for i = 1, (okN and IMF.Number(n)) and n or 0 do
                local fs = _G["ImmersedForeverScanTipTextLeft" .. i]
                local text = fs and fs.GetText and fs:GetText()
                if type(text) == "string" then lines[#lines + 1] = text end
            end
            pcall(scanTip.Hide, scanTip)
        end
    end
    if #lines == 0 then return nil end
    if #lines > 1 and not UseLoading(item, lines) then tipCache[item] = lines end
    return lines
end

function I.PawnValue(link, scale)
    if not (link and scale) or type(PawnGetItemData) ~= "function" or type(PawnGetSingleValueFromItem) ~= "function" then
        return nil
    end
    local ok, item = pcall(PawnGetItemData, link)
    if not ok or not item then return nil end
    local ok2, v = pcall(PawnGetSingleValueFromItem, item, scale)
    if ok2 and IMF.Number(v) then return v end
end

-- Whether an item has anything worth wearing it for: any stat, armour or
-- damage (a plain necklace with nothing on it: no)
function I.HasStats(link)
    local get = C_Item.GetItemStats or _G.GetItemStats
    if not (get and link) then return true end
    local ok, t = pcall(get, link)
    if not ok or type(t) ~= "table" then return true end
    for _, v in pairs(t) do if IMF.Number(v) and v > 0 then return true end end
    return false
end

---------------------------------------------------------------------------
-- Item tooltips: how much better than what you wear, for each of your
-- specs (Pawn's scales for your class when it's installed, else the
-- built-in weights for each talent tree): "Combat  +48%"
---------------------------------------------------------------------------
I.TREE_NAMES = {
    WARRIOR = { "Arms", "Fury", "Protection" }, PALADIN = { "Holy", "Protection", "Retribution" },
    HUNTER = { "Beast Mastery", "Marksmanship", "Survival" }, ROGUE = { "Assassination", "Combat", "Subtlety" },
    PRIEST = { "Discipline", "Holy", "Shadow" }, SHAMAN = { "Elemental", "Enhancement", "Restoration" },
    MAGE = { "Arcane", "Fire", "Frost" }, WARLOCK = { "Affliction", "Demonology", "Destruction" },
    DRUID = { "Balance", "Feral Combat", "Restoration" },
}

-- Each spec of a profile and its gain from an item: { { label, gain, empty } }
-- (nil: the profile can't use it)
function I.SpecGains(link, p)
    p = p or I.Me()
    local function with(k, v)
        local c = {}
        for key, val in pairs(p) do c[key] = val end
        c[k] = v
        return c
    end
    local specs = {}
    local class = (p.class or ""):upper()
    for _, sc in ipairs(I.PawnScales()) do
        if class ~= "" and tostring(sc.name):upper():find(class, 1, true) then
            specs[#specs + 1] = { label = sc.label, p = with("pawn", sc.name) }
        end
    end
    if #specs == 0 then
        for t, name in ipairs(I.TREE_NAMES[class] or {}) do
            local c = with("tree", t)
            c.pawn = nil
            specs[#specs + 1] = { label = name, p = c }
        end
    end
    local out = {}
    for _, sp in ipairs(specs) do
        local gain, _, empty = I.Gain(link, sp.p)
        if gain == nil then return nil end
        out[#out + 1] = { label = sp.label, gain = gain, empty = empty }
    end
    return out
end

local function SpecLines(tooltip)
    if IMF.DB("items").tooltipSpecs == false or IMF.InCombat() then return end
    if tooltip ~= GameTooltip and tooltip ~= _G.ItemRefTooltip then return end
    local ok, _, link = pcall(tooltip.GetItem, tooltip)
    if not ok or type(link) ~= "string" or IMF.Secret(link) then return end
    local it = IMF.ItemInfo(link)
    if not it or not it.equipLoc or it.equipLoc == "" or it.equipLoc == "INVTYPE_BAG" or it.equipLoc == "INVTYPE_NON_EQUIP_IGNORE" then return end
    local gains = I.SpecGains(link)
    if not gains or #gains == 0 then return end
    tooltip:AddLine(" ")
    tooltip:AddLine("Immersed Forever", 1, 0.82, 0)
    for _, g in ipairs(gains) do
        local text, r, gr, b
        if g.empty then text, r, gr, b = "new slot", 0.35, 1, 0.45
        elseif g.gain > 0.0005 then text, r, gr, b = ("+%d%%"):format(math.floor(g.gain * 100 + 0.5)), 0.35, 1, 0.45
        elseif g.gain < -0.0005 then text, r, gr, b = ("%d%%"):format(math.floor(g.gain * 100 - 0.5)), 1, 0.4, 0.35
        else text, r, gr, b = "same", 0.7, 0.7, 0.7 end
        tooltip:AddDoubleLine(g.label, text, 0.9, 0.9, 0.9, r, gr, b)
    end
    tooltip:Show()
end

IMF.OnLogin(function()
    local proc = _G.TooltipDataProcessor
    local kind = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
    if proc and proc.AddTooltipPostCall and kind then
        proc.AddTooltipPostCall(kind, function(tooltip) pcall(SpecLines, tooltip) end)
    elseif GameTooltip and GameTooltip.HookScript then
        GameTooltip:HookScript("OnTooltipSetItem", function(tooltip) pcall(SpecLines, tooltip) end)
    end
end)

-- What changes, stat by stat, swapping an item in for what a profile wears
-- in a slot (16 with a two-hander: the off hand goes too): a list of
-- { name, delta, weight }, the stats that count for the profile first;
-- also the links of what it replaces. nil while the item is loading.
function I.Diff(link, p, at)
    p = p or I.Me()
    local get = C_Item.GetItemStats or _G.GetItemStats
    if not (get and link) then return nil end
    local function stats(l)
        if not l then return {} end
        local ok, t = pcall(get, l)
        return ok and type(t) == "table" and t or {}
    end
    local new = stats(link)
    if not next(new) and IMF.ItemInfo(link) == nil then return nil end
    local olds = {}
    if at then olds[1] = Gear(p, at) end
    local it = IMF.ItemInfo(link)
    if at == 16 and it and it.equipLoc == "INVTYPE_2HWEAPON" then olds[#olds + 1] = Gear(p, 17) end
    local old = {}
    for _, l in ipairs(olds) do
        for k, v in pairs(stats(l)) do if IMF.Number(v) then old[k] = (old[k] or 0) + v end end
    end
    local scale = Scale(p)
    local weightOf = {}
    for key, w in pairs(scale) do
        for _, name in ipairs(STAT[key] or {}) do weightOf[name] = w end
    end
    weightOf[DPS] = (it and RANGED[it.equipLoc or ""]) and scale.rdps or scale.dps
    local out, seen, seenLabel = {}, {}, {}
    local function add(k)
        if seen[k] then return end
        seen[k] = true
        local d = (IMF.Number(new[k]) and new[k] or 0) - (IMF.Number(old[k]) and old[k] or 0)
        if math.abs(d) >= 0.05 then
            local label = _G[k]
            if type(label) ~= "string" then
                label = k:gsub("^ITEM_MOD_", ""):gsub("_SHORT$", ""):gsub("_NAME$", ""):gsub("_", " "):lower()
                label = label:gsub("^%l", string.upper)
            end
            -- (the same stat under two names, as resistances come: once)
            local norm = label:lower():gsub("%s", "")
            if not seenLabel[norm] then
                seenLabel[norm] = true
                out[#out + 1] = { name = label, delta = d, weight = weightOf[k] or 0, key = k }
            end
        end
    end
    for k in pairs(new) do add(k) end
    for k in pairs(old) do add(k) end
    table.sort(out, function(x, y)
        if (x.weight > 0) ~= (y.weight > 0) then return x.weight > 0 end
        if x.weight ~= y.weight then return x.weight > y.weight end
        return x.name < y.name
    end)
    return out, olds
end

-- Scores worked out again (gear, talents, level, the settings changed)
local listeners = {}
function I.OnChange(fn) listeners[#listeners + 1] = fn end
function I.Clear()
    wipe(infos)
    wipe(reds)
    for _, fn in ipairs(listeners) do pcall(fn) end
end
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_SPECIALIZATION_CHANGED",
    "ACTIVE_TALENT_GROUP_CHANGED", "CHARACTER_POINTS_CHANGED", "SKILL_LINES_CHANGED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function() I.Clear() end)
local m = IMF.Module("ItemsScoring")
function m.Apply() wipe(infos) end
