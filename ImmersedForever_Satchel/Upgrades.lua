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

local function Clear()
    wipe(cache)
    wipe(infos)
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
-- Built-in scoring (our own): what the item is worth to your spec
---------------------------------------------------------------------------
local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 },
    INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 },
    INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
    INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 },
    INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 },
    INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 16 }, INVTYPE_RANGEDRIGHT = { 16 },
}
U.SLOTS = SLOTS
local OFFHAND_WEAPON = { INVTYPE_WEAPON = true, INVTYPE_WEAPONOFFHAND = true }
local ARMOR = { WARRIOR = 4, PALADIN = 4, DEATHKNIGHT = 4, HUNTER = 3, SHAMAN = 3, EVOKER = 3,
    ROGUE = 2, DRUID = 2, MONK = 2, DEMONHUNTER = 2, MAGE = 1, PRIEST = 1, WARLOCK = 1 }
local CLASS_PRIMARY = { WARRIOR = "STR", PALADIN = "STR", DEATHKNIGHT = "STR", HUNTER = "AGI", ROGUE = "AGI",
    DEMONHUNTER = "AGI", MONK = "AGI", DRUID = "AGI", SHAMAN = "INT", EVOKER = "INT", MAGE = "INT",
    PRIEST = "INT", WARLOCK = "INT" }
local STAT_PRIMARY = { [1] = "STR", [2] = "AGI", [4] = "INT" }
local PRIMARY_WORD = { STR = "STRENGTH", AGI = "AGILITY", INT = "INTELLECT" }

local function Class()
    local ok, _, class = pcall(UnitClass, "player")
    return ok and type(class) == "string" and class or nil
end

local function Spec()
    if not (GetSpecialization and GetSpecializationInfo) then return nil end
    local ok, index = pcall(GetSpecialization)
    if not ok or type(index) ~= "number" then return nil end
    local ok2, id, _, _, _, _, stat = pcall(GetSpecializationInfo, index)
    if not ok2 then return nil end
    return id, stat
end

local function Primary()
    local _, stat = Spec()
    return STAT_PRIMARY[stat] or CLASS_PRIMARY[Class() or ""] or "STR"
end

local function Weights(primary)
    return {
        ITEM_MOD_STAMINA_SHORT = 0.5,
        ITEM_MOD_CRIT_RATING_SHORT = 0.4, ITEM_MOD_HASTE_RATING_SHORT = 0.4,
        ITEM_MOD_MASTERY_RATING_SHORT = 0.4, ITEM_MOD_VERSATILITY = 0.4,
        -- (a weapon's damage matters to fighters, not to casters)
        ITEM_MOD_DAMAGE_PER_SECOND_SHORT = primary ~= "INT" and 2.5 or 0,
    }
end

-- stats: the weighted sum (nil if the item has none we count); ilvl
local function Info(link)
    local i = infos[link]
    if i then return i end
    i = { ilvl = 0 }
    local ok, l = pcall(C_Item.GetDetailedItemLevelInfo, link)
    if ok and IMF.Number(l) then i.ilvl = l end
    local ok2, stats = pcall(C_Item.GetItemStats, link)
    if ok2 and type(stats) == "table" then
        local primary = Primary()
        local w, word = Weights(primary), PRIMARY_WORD[primary]
        local total, any = 0, false
        for k, v in pairs(stats) do
            if type(k) == "string" and IMF.Number(v) then
                local weight = w[k]
                if weight == nil and (k:find("STRENGTH") or k:find("AGILITY") or k:find("INTELLECT")) then
                    weight = k:find(word) and 1 or 0
                end
                if weight and weight ~= 0 then
                    total, any = total + v * weight, true
                end
            end
        end
        if any then i.stats = total end
    end
    infos[link] = i
    return i
end
U.Info = Info

-- One value for a set of items (the new one, or what it would replace),
-- in a unit both sides share: weighted stats if both have them, else level
local function Compare(new, olds, margin)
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
    if b <= 0 then return a > 0 end
    return a > b * margin
end

local function RedLine(bag, slot)
    local get = C_TooltipInfo and C_TooltipInfo.GetBagItem
    if not get then return false end
    local ok, data = pcall(get, bag, slot)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return false end
    for i = 2, #data.lines do
        local line = data.lines[i]
        for _, c in ipairs({ line.leftColor, line.rightColor }) do
            if type(c) == "table" and IMF.Number(c.r) and IMF.Number(c.g) and IMF.Number(c.b)
                and c.r > 0.99 and c.g < 0.15 and c.b < 0.15 then
                return true
            end
        end
    end
    return false
end

-- true / false, or nil while the item is still loading
local function Usable(bag, slot, link)
    local it = S.ItemInfo(link)
    if not it then return nil end
    local slots = SLOTS[it.equipLoc]
    if not slots then return false end
    local level = UnitLevel("player")
    if IMF.Number(it.minLevel) and IMF.Number(level) and it.minLevel > level then return false end
    if it.classID == 4 and it.equipLoc ~= "INVTYPE_CLOAK" and type(it.subclassID) == "number"
        and it.subclassID >= 1 and it.subclassID <= 4 then
        local best = ARMOR[Class() or ""]
        if best and (it.subclassID > best or (IMF.DB("satchel").armorOnly and it.subclassID ~= best)) then
            return false
        end
    end
    -- (made for other specs only)
    if C_Item.GetItemSpecInfo then
        local ok, specs = pcall(C_Item.GetItemSpecInfo, link)
        local mine = Spec()
        if ok and type(specs) == "table" and #specs > 0 and mine then
            local fits = false
            for _, id in ipairs(specs) do if id == mine then fits = true end end
            if not fits then return false end
        end
    end
    if RedLine(bag, slot) then return false end
    return true, it.equipLoc
end

local function Worn(slot) return GetInventoryItemLink("player", slot) end
local function WornLoc(slot)
    local link = Worn(slot)
    local it = link and S.ItemInfo(link)
    return it and it.equipLoc
end

function U.BuiltIn(bag, slot, link)
    local usable, loc = Usable(bag, slot, link)
    if not usable then return usable end
    local margin = 1 + (IMF.DB("satchel").margin or 0) / 100
    local new = Info(link)
    local mainLoc = WornLoc(16)

    if loc == "INVTYPE_2HWEAPON" then
        local mh, oh = Worn(16), Worn(17)
        if not mh then return true end
        local olds = { Info(mh) }
        if oh then olds[2] = Info(oh) end
        return Compare(new, olds, margin)
    end

    local worst, worstScore
    for _, id in ipairs(SLOTS[loc]) do
        local skip = false
        -- (an off hand while wielding a two-hander: not a swap for one item)
        if id == 17 and mainLoc == "INVTYPE_2HWEAPON" then skip = true end
        -- (a one-hander against the off hand only when you already dual wield)
        if id == 17 and loc == "INVTYPE_WEAPON" and not OFFHAND_WEAPON[WornLoc(17) or ""] then skip = true end
        if not skip then
            local eq = Worn(id)
            if not eq then return true end
            local i = Info(eq)
            local score = i.stats or i.ilvl
            if not worst or score < worstScore then worst, worstScore = i, score end
        end
    end
    if not worst then return false end
    return Compare(new, { worst }, margin)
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
    "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_REGEN_ENABLED" }) do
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
