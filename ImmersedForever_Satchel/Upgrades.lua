-- Satchel: upgrade arrows on the game's bag buttons. Where the answer comes
-- from is yours to pick:
--   auto     Pawn if installed; else nothing if another upgrade addon marks
--            the bags itself (Upgrade Scout, Cheap Upgrades...); else built-in
--   pawn     Pawn's own answer (its public API), drawn in our arrow
--   builtin  Satchel's own scoring: stats weighted for your spec, or item level
--   none     no arrows from Satchel: leave it to another addon
local IMF = ImmersedForever
local S = IMF.Satchel
local U = IMF.Module("SatchelUpgrades")
S.Upgrades = U

local PAWN_NAME = "Immersed Forever Satchel"
-- (addons that mark upgrades in the bags themselves: with these, "auto" draws nothing)
local MARKERS = { "UpgradeScout", "CheapUpgrades", "Cheap_Upgrades", "TnnysUpgradeFinder" }

local cache = {}   -- link -> true / false
local infos = {}   -- link -> { stats = number or nil, ilvl = number }
U.cache = cache

local reds
local function Clear()
    wipe(cache)
    wipe(infos)
    if reds then wipe(reds) end
    S.Dirty()
end
U.Clear = Clear

local function HasPawn() return type(PawnShouldItemLinkHaveUpgradeArrow) == "function" end

-- The source in use, and why
function U.Source()
    local s = IMF.DB("satchel").source
    if s == "pawn" then
        if HasPawn() then return "pawn" end
        return "builtin", "Pawn isn't installed"
    end
    if s == "auto" then
        if HasPawn() then return "pawn", "Pawn is installed" end
        for _, name in ipairs(MARKERS) do
            if S.Loaded(name) then return "none", name .. " marks the bags itself" end
        end
        return "builtin", "no upgrade addon found"
    end
    return s
end

function U.Report()
    local src, why = U.Source()
    local names = { pawn = "Pawn", builtin = "Satchel's own scoring", none = "none (another addon marks them)" }
    IMF.Print("Upgrade arrows: " .. (names[src] or src) .. (why and (" (" .. why .. ")") or ""))
end

---------------------------------------------------------------------------
-- Pawn: its public API. While Satchel draws Pawn's answer, Pawn is told a
-- bag addon is doing it (its documented way), so there's one arrow, not two.
---------------------------------------------------------------------------
local registered = false
local function PawnTakeover(on)
    if on and not registered and type(PawnRegisterThirdPartyBag) == "function" then
        if pcall(PawnRegisterThirdPartyBag, PAWN_NAME, { RefreshAll = Clear }) then registered = true end
    elseif not on and registered and type(PawnUnregisterThirdPartyBag) == "function" then
        pcall(PawnUnregisterThirdPartyBag, PAWN_NAME)
        registered = false
    end
end

local function PawnSays(link)
    if not PawnIsInitialized then return nil end
    local ok, v = pcall(PawnShouldItemLinkHaveUpgradeArrow, link, true)
    if not ok then return false end
    return v  -- true, false, or nil (ask again soon)
end

---------------------------------------------------------------------------
-- Built-in scoring: what the item is worth to your class and talents.
-- The weights, the talent-tree variants and the armour rules (a hunter in
-- leather until 40, then mail; a ranged weapon in its own slot) are adapted
-- from Improved Forever's Upgrades.lua (markgravity, MIT), itself adapted
-- from Easy Controller - Forever (moust4ki, MIT). See LICENSE.
---------------------------------------------------------------------------
local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 },
    INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 },
    INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
    INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 },
    INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 },
    INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 },
    INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}
U.SLOTS = SLOTS
local OFFHAND_WEAPON = { INVTYPE_WEAPON = true, INVTYPE_WEAPONOFFHAND = true }
local RANGED = { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true }
-- (the slots where the armour type counts: a cloak is cloth for everyone)
local ARMOR_SLOTS = {
    INVTYPE_HEAD = true, INVTYPE_SHOULDER = true, INVTYPE_CHEST = true, INVTYPE_ROBE = true,
    INVTYPE_WAIST = true, INVTYPE_LEGS = true, INVTYPE_FEET = true, INVTYPE_WRIST = true, INVTYPE_HAND = true,
}
U.ARMOR_SLOTS = ARMOR_SLOTS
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
    ROGUE = { dps = 3, rdps = 0.5, agi = 1, str = 0.5, sta = 0.4, ap = 0.5, sec = 0.4 },
    HUNTER = { dps = 0.5, rdps = 3, agi = 1, int = 0.3, sta = 0.5, ap = 0.3, rap = 0.5, sec = 0.4 },
    MAGE = { rdps = 1, int = 1, sp = 1, sta = 0.6, spi = 0.4, sec = 0.4 },
    WARLOCK = { rdps = 1, int = 0.8, sp = 1, sta = 0.8, spi = 0.4, sec = 0.4 },
    PRIEST = { rdps = 1, int = 1, sp = 0.9, heal = 0.6, spi = 0.8, sta = 0.5, sec = 0.4 },
    PALADIN = { dps = 2.5, str = 1, int = 0.5, sta = 0.5, agi = 0.4, ap = 0.4, sec = 0.4 },
    PALADIN_HEAL = { int = 1, heal = 0.8, sp = 0.4, spi = 0.4, sta = 0.4, sec = 0.4 },
    PALADIN_TANK = { dps = 1, sta = 1, str = 0.6, int = 0.3, armor = 0.03, sec = 0.3 },
    SHAMAN = { dps = 2.5, str = 0.8, agi = 0.7, int = 0.5, sta = 0.5, ap = 0.4, sec = 0.4 },
    SHAMAN_CASTER = { int = 1, sp = 0.9, heal = 0.5, spi = 0.4, sta = 0.5, sec = 0.4 },
    DRUID = { agi = 0.9, str = 0.9, sta = 0.6, ap = 0.4, int = 0.3, sec = 0.4 },
    DRUID_CASTER = { int = 1, sp = 0.9, heal = 0.5, spi = 0.6, sta = 0.4, sec = 0.4 },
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
function U.Weapons(class) return WEAPONS[class] end
function U.Shields(class) return SHIELDS[class] or false end
function U.Relic(class)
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
    if not (GetNumTalentTabs and GetTalentTabInfo) then return nil end
    local best, bestPoints = nil, 0
    local ok, n = pcall(GetNumTalentTabs)
    for i = 1, (ok and type(n) == "number") and n or 0 do
        -- Classic: name, icon, points...; later clients: id, name, text, icon, points...
        local info = { pcall(GetTalentTabInfo, i) }
        if info[1] then
            local points = type(info[2]) == "number" and info[6] or info[4]
            if type(points) == "number" and points > bestPoints then best, bestPoints = i, points end
        end
    end
    return best
end

---------------------------------------------------------------------------
-- Profiles: whom an item is scored for. U.Me() is the character you play;
-- another (an alt, a friend's character: Signet's profiles) is
-- { key, name, class = "HUNTER", tree = 1..3 or nil, level, gear = { [slot] = link } }
---------------------------------------------------------------------------
local me = { key = "me", me = true }
function U.Me()
    me.class, me.level, me.tree = Class(), Level(), MainTree()
    return me
end
local function Gear(p, slot)
    if p.me then return GetInventoryItemLink("player", slot) end
    return p.gear and p.gear[slot] or nil
end
U.Gear = Gear

-- The talent trees a class's scale changes with (Signet's picker): { [tree] = name of its scale }
function U.Trees(class) return TREE_SCALE[class] end
function U.HasScale(class) return SCALES[class] ~= nil end

local function Scale(p)
    p = p or U.Me()
    local class = p.class or ""
    if SCALES[class] then
        local tree = p.tree
        local variant = tree and TREE_SCALE[class] and TREE_SCALE[class][tree]
        return SCALES[variant or class]
    end
    local stat
    if p.me then _, stat = SpecID() end
    local primary = STAT_PRIMARY[stat] or "str"
    return { [primary] = 1, sta = 0.5, sec = 0.4, dps = primary ~= "int" and 2.5 or 0, rdps = primary == "agi" and 1 or 0 }
end

-- The armour a profile wears at its level (now by default)
function U.MainArmor(level, p)
    p = p or U.Me()
    local list = CLASS_ARMOR[p.class or ""]
    if not list then return nil end
    return (#list > 1 and (level or p.level or 1) >= 40) and list[2] or list[1]
end

-- stats: the weighted sum (nil if the client gives no stats we count); ilvl
local function Info(link, p)
    p = p or U.Me()
    local byProfile = infos[p.key]
    if not byProfile then byProfile = {}; infos[p.key] = byProfile end
    local i = byProfile[link]
    if i then return i end
    i = { ilvl = 0 }
    local ok, l = pcall(C_Item.GetDetailedItemLevelInfo, link)
    if ok and IMF.Number(l) then i.ilvl = l end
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
            local it = S.ItemInfo(link)
            local w = (it and RANGED[it.equipLoc or ""]) and scale.rdps or scale.dps
            total, any = total + dps * (w or 0), true
        end
        if any then i.stats = total end
    end
    byProfile[link] = i
    return i
end
U.Info = Info

-- The new item's value and the value of what it replaces, in one unit both
-- sides share: weighted stats if both have them, else level
local function Values(new, olds)
    local mode = IMF.DB("satchel").scoring
    local useStats = mode == "stats"
    if mode == "auto" then
        useStats = new.stats ~= nil
        for _, o in ipairs(olds) do if o.stats == nil then useStats = false end end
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
reds = {}
function U.RedLine(bag, slot, link)
    if link and reds[link] ~= nil then return reds[link] end
    local get = C_TooltipInfo and C_TooltipInfo.GetBagItem
    if not get then return false end
    local ok, data = pcall(get, bag, slot)
    if not ok then return false end
    local red = RedIn(data)
    if link then reds[link] = red end
    return red
end
local RedLine = U.RedLine
function U.RedLink(link)
    if reds[link] ~= nil then return reds[link] end
    local get = C_TooltipInfo and C_TooltipInfo.GetHyperlink
    if not get then return false end
    local ok, data = pcall(get, link)
    if not ok then return false end
    reds[link] = RedIn(data)
    return reds[link]
end

local function SubclassOf(link)
    local it = link and S.ItemInfo(link)
    return it and it.subclassID
end

-- Whether a profile can wear the item: true, its equip slot; false, why;
-- nil while the item is still loading. (The class's rules: level, armour,
-- weapons, shields, relics; for you, also the game's red lines.)
function U.Fits(link, p, bag, slot)
    p = p or U.Me()
    local it = S.ItemInfo(link)
    if not it then return nil end
    local slots = SLOTS[it.equipLoc]
    if not slots then return false, "not gear" end
    if IMF.Number(it.minLevel) and it.minLevel > (p.level or 1) then return false, "too high a level" end
    local class = p.class or ""
    if it.classID == 4 and type(it.subclassID) == "number" then
        if ARMOR_SLOTS[it.equipLoc] and it.subclassID >= 1 and it.subclassID <= 4 then
            local main = U.MainArmor(p.level, p)
            local best = CLASS_ARMOR[class] and CLASS_ARMOR[class][#CLASS_ARMOR[class]]
            if best and it.subclassID > best then return false, "armour too heavy" end
            if main and (p.level or 1) < 40 and it.subclassID > main then return false, "armour too heavy yet" end
            if main and IMF.DB("satchel").armorOnly and it.subclassID ~= main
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
        if bag then red = RedLine(bag, slot, link) else red = U.RedLink(link) end
        if red then return false, "you can't use it" end
    end
    return true, it.equipLoc
end

local function WornLoc(p, slot)
    local link = Gear(p, slot)
    local it = link and S.ItemInfo(link)
    return it and it.equipLoc
end

-- How much better an item is for a profile than what it would replace:
-- gain (0.31 = 31% better; can be below 0), the slot it goes in, whether
-- that slot is empty (gain then 1), and the two values compared (the new
-- item's, what it replaces'; one unit). nil: it doesn't fit (why) or is
-- still loading.
function U.Gain(link, p, bag, slot)
    p = p or U.Me()
    local fits, loc = U.Fits(link, p, bag, slot)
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

function U.BuiltIn(bag, slot, link)
    local g = U.Gain(link, U.Me(), bag, slot)
    if g == nil then
        -- (nil while loading; false when it doesn't fit)
        if S.ItemInfo(link) == nil then return nil end
        return false
    end
    return g > (IMF.DB("satchel").margin or 0) / 100
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local retry = false
local function Retry()
    if retry then return end
    retry = true
    C_Timer.After(0.5, function() retry = false; S.Dirty() end)
end

local function Judge(bag, slot, link, source)
    local v = cache[link]
    if v ~= nil then return v end
    -- (tooltips and stats wait for the fight to end)
    if IMF.InCombat() then return nil end
    if source == "pawn" then v = PawnSays(link) else v = U.BuiltIn(bag, slot, link) end
    if v == nil then Retry() else cache[link] = v end
    return v
end
U.Judge = Judge

-- An upgrade by the source in use (with "none": Satchel's own scoring, so
-- an upgrade is still never junk)
function U.IsUpgrade(bag, slot, link)
    local source = U.Source()
    if source == "none" then source = "builtin" end
    return Judge(bag, slot, link, source) == true
end

local CORNERS = {
    TOPLEFT = { "TOPLEFT", -2, 2 }, TOPRIGHT = { "TOPRIGHT", 2, 2 },
    BOTTOMLEFT = { "BOTTOMLEFT", -2, -2 }, BOTTOMRIGHT = { "BOTTOMRIGHT", 2, -2 },
}

S.Painter("upgrades", function(b, bag, slot, info, o, on)
    local s = IMF.DB("satchel")
    local source = U.Source()
    local show = false
    if on and s.upgrades and source ~= "none" and info and info.hyperlink then
        show = Judge(bag, slot, info.hyperlink, source) == true
    end
    -- (Pawn's own arrow, left from before Satchel took over drawing it)
    if registered and b.UpgradeIcon and b.UpgradeIcon:IsShown() then b.UpgradeIcon:Hide() end
    local a = o.arrow
    if show then
        local c = CORNERS[s.arrowCorner] or CORNERS.TOPLEFT
        a:ClearAllPoints()
        a:SetPoint(c[1], c[2], c[3])
        a:SetSize(s.arrowSize or 18, s.arrowSize or 18)
        a:SetVertexColor(IMF.Color(s.arrowColor, "green"))
    end
    a:SetShown(show)
end)

---------------------------------------------------------------------------
-- Keeping answers fresh
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_SPECIALIZATION_CHANGED",
    "ACTIVE_TALENT_GROUP_CHANGED", "CHARACTER_POINTS_CHANGED", "SKILL_LINES_CHANGED", "PLAYER_REGEN_ENABLED" }) do
    ev:RegisterEvent(e)
end
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then S.Dirty() else Clear() end
end)

function U.Apply()
    local s = IMF.DB("satchel")
    PawnTakeover(s.enabled and s.upgrades and U.Source() == "pawn")
    Clear()
end
