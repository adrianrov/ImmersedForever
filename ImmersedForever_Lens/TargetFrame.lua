-- The target, in Improved Forever's target header look (TargetHeader.lua,
-- MIT, markgravity), with everything else you need to read added to it.
-- "wide" (the default) keeps it low, everything beside the diamond:
--
--   [ debuffs ...........]  [ buffs ............]
--                Name <portrait> Elite Beast   [sword] 3/8
--   ============== <portrait> ==============          health, out from the middle
--   ------------------ <portrait> ----------------          power, under it
--   MP 540       12.3K · 62% (12) Aggro 100%   Target: YOU
--        [icon] ----- Fireball ----- 1.4               cast
--
-- "stacked", the first look, hangs the words under it:
--
--   [ debuffs ...........]  [ buffs ............]
--   ============== <portrait> ==============          health, out from the middle
--   ------------------    (12)  ----------------          power, under it
--   12.3K                                  62%
--   Aggro 100%                           MP 540
--   [sword] 3/8    Name              Target: YOU   (rank's dragon by the diamond)
--               Elite Beast
--        [icon] ----- Fireball ----- 1.4               cast
--
-- The icons (Signs.lua; at the right end, or stacked at the left): far above
-- your level; a quest wants it killed, or what it drops; loot on it for you;
-- taken by someone else; flagged for PvP.
-- Behind the lines and the words, the player frame's backing (Plate.lua): a
-- dark band fading out past both ends with a gold rule over and under it, or
-- a box, or nothing (plate), so they read over any ground. In a fight its kind line steps aside (only the fight's). The diamond's rim takes
-- the threat's colour when you have it, else its rank's (elite gold, rare silver).
-- Health, power and casts can be secret in a fight: they go to the bars and
-- the text as they are (SetFormattedText), never compared or counted.
local IMF = ImmersedForever
local Try, Flag, Secret, Number = IMF.Try, IMF.Flag, IMF.Secret, IMF.Number

local T = IMF.Module("TargetFrame")

local TILE = 30
local ACROSS = TILE * 1.2 * math.sqrt(2)
local RADIUS = ACROSS / 2 * 0.9
local GOLD = { 1, 0.82, 0.45 }
local TRACK = { 0, 0, 0, 0.55 }
local POWER_COLORS = { MANA = { 0.25, 0.55, 1 }, RAGE = { 1, 0.2, 0.2 }, ENERGY = { 1, 0.9, 0.25 },
    FOCUS = { 1, 0.5, 0.25 }, RUNIC_POWER = { 0, 0.82, 1 } }
local POWER_LABEL = { MANA = "MP", RAGE = "RP", ENERGY = "EP", FOCUS = "FP", RUNIC_POWER = "RP" }
local CAST_COLORS = { cast = { 1, 0.75, 0.2 }, channel = { 0.3, 0.9, 0.4 }, interrupted = { 1, 0.2, 0.2 } }
local RANK = {
    worldboss = { word = "Boss", icon = "nameplates-icon-elite-gold", tint = { 1, 0.6, 0.25 } },
    elite = { word = "Elite", icon = "nameplates-icon-elite-gold", tint = { 1, 0.82, 0.35 } },
    rareelite = { word = "Rare Elite", icon = "nameplates-icon-elite-silver", tint = { 0.8, 0.88, 1 } },
    rare = { word = "Rare", icon = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Star", tint = { 0.8, 0.88, 1 } },
}
-- (3 and 2: you have it, white words on a red chip; 1: close to it, words only)
local THREAT = { [1] = { "High threat", 1, 0.6, 0.1, short = "Threat" },
    [2] = { "Aggro", 1, 0.25, 0.1, chip = true }, [3] = { "Aggro", 1, 0.1, 0.1, chip = true } }
local CHIP = { 0.7, 0.04, 0.04 }
local Readable = IMF.UnitPlate.Readable
local STEP = 0.1
local CAST_HOLD = 0.6
local LINGER = 0.3
local FADE = 8
local NONE = {}

local frame = CreateFrame("Frame", "ImmersedForeverTarget", UIParent)
frame:SetSize(IMF.DEFAULTS.target.width, 150)
frame:SetFrameStrata("LOW")
frame:EnableMouse(false)
frame:SetAlpha(0)
frame:Hide()

-- the backing behind the lines and the words (the player frame's)
local plate = IMF.UnitPlate.New(frame)

-- the axis everything hangs from: the health line's middle
local axis = CreateFrame("Frame", nil, frame)
axis:SetSize(1, 1)

local function Halves(height)
    local halves = {}
    for i, reverse in ipairs({ true, false }) do
        local side = i == 1 and -1 or 1
        local holder = CreateFrame("Frame", nil, frame)
        holder:SetHeight(height)
        local track = holder:CreateTexture(nil, "BACKGROUND")
        track:SetAllPoints()
        track:SetColorTexture(TRACK[1], TRACK[2], TRACK[3], TRACK[4])
        local bar = CreateFrame("StatusBar", nil, holder)
        bar:SetAllPoints()
        bar:SetStatusBarTexture(IMF.WHITE)
        bar:SetReverseFill(reverse)   -- (both fill outward from the middle)
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(1)
        halves[i] = { holder = holder, bar = bar, side = side }
    end
    return halves
end
local health = Halves(5)
local power = Halves(3)

-- (a bar method on both halves; false when the game refused a value)
local function Both(halves, method, ...)
    for _, h in ipairs(halves) do
        if not Try(h.bar[method], h.bar, ...) then return false end
    end
    return true
end

-- the diamond: the portrait in a turned square, the level under its foot,
-- the rank's dragon beside it, the raid mark over its top left
local tile = CreateFrame("Frame", nil, frame)
tile:SetSize(TILE, TILE)
tile:SetPoint("CENTER", axis, "CENTER")
local rim = tile:CreateTexture(nil, "BACKGROUND", nil, 0)
rim:SetTexture(IMF.WHITE)
rim:SetPoint("CENTER")
rim:SetSize(TILE * 1.3, TILE * 1.3)
rim:SetRotation(math.pi / 4)
local tileBg = tile:CreateTexture(nil, "BACKGROUND", nil, 1)
if not pcall(tileBg.SetAtlas, tileBg, "gamepad-actionbar-squareslot-bg") then tileBg:SetColorTexture(0.05, 0.05, 0.05, 1) end
tileBg:SetPoint("CENTER")
tileBg:SetSize(TILE * 1.2, TILE * 1.2)
tileBg:SetRotation(math.pi / 4)
local face = tile:CreateTexture(nil, "ARTWORK")
face:SetSize(ACROSS * 0.72, ACROSS * 0.72)
face:SetPoint("CENTER")
pcall(function()
    local mask = tile:CreateMaskTexture()
    mask:SetAtlas("progress-bar-diamond-pip-mask")
    mask:SetPoint("CENTER")
    mask:SetSize(ACROSS * 0.94, ACROSS * 0.94)
    face:AddMaskTexture(mask)
end)
local badge = tile:CreateTexture(nil, "OVERLAY", nil, 2)
badge:SetAtlas("UI-HUD-UnitFrame-SmallCircle")
badge:SetSize(22, 22)
badge:SetPoint("CENTER", tile, "CENTER", 0, -ACROSS / 2)
local level = tile:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
level:SetDrawLayer("OVERLAY", 3)
level:SetPoint("CENTER", badge, "CENTER", 0, -0.5)
local skull = tile:CreateTexture(nil, "OVERLAY", nil, 4)
skull:SetAtlas("UI-HUD-UnitFrame-Target-HighLevelTarget_Icon", true)
skull:SetPoint("CENTER", badge, "CENTER")
skull:Hide()
local dragon = tile:CreateTexture(nil, "OVERLAY", nil, 2)
dragon:SetSize(28, 26)
dragon:SetPoint("LEFT", tile, "CENTER", ACROSS / 2 - 6, 4)
dragon:Hide()
-- (the shimmer: light pulsing through the dragon on rares, elites and bosses)
local shine = tile:CreateTexture(nil, "OVERLAY", nil, 3)
shine:SetSize(28, 26)
shine:SetPoint("CENTER", dragon, "CENTER")
shine:SetBlendMode("ADD")
shine:SetAlpha(0)
local shimmer = tile:CreateAnimationGroup()
do
    local up = shimmer:CreateAnimation("Alpha")
    up:SetTarget(shine)
    up:SetFromAlpha(0)
    up:SetToAlpha(0.9)
    up:SetDuration(0.5)
    up:SetOrder(1)
    local down = shimmer:CreateAnimation("Alpha")
    down:SetTarget(shine)
    down:SetFromAlpha(0.9)
    down:SetToAlpha(0)
    down:SetDuration(0.7)
    down:SetOrder(2)
    local rest = shimmer:CreateAnimation("Alpha")
    rest:SetTarget(shine)
    rest:SetFromAlpha(0)
    rest:SetToAlpha(0)
    rest:SetDuration(1.8)
    rest:SetOrder(3)
    shimmer:SetLooping("REPEAT")
end
local mark = tile:CreateTexture(nil, "OVERLAY", nil, 5)
mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
mark:SetSize(16, 16)
mark:SetPoint("CENTER", tile, "CENTER", -ACROSS / 2 + 2, ACROSS / 2 - 2)
mark:Hide()

-- the words
local function Words(size, flags, justify)
    local fs = IMF.Text(frame, IMF.FONT_PLAIN, size, flags)
    fs:SetJustifyH(justify or "CENTER")
    return fs
end
local name = Words(16)
local kind = Words(11)
kind:SetTextColor(0.88, 0.88, 0.88)
local tot = Words(11, nil, "RIGHT")
local hpLeft, hpRight = Words(11, "OUTLINE", "LEFT"), Words(11, "OUTLINE", "RIGHT")
local threat, ppRight = Words(10, "OUTLINE", "LEFT"), Words(10, "OUTLINE", "RIGHT")
-- (the colour goes behind the word, not in it: white on red reads far better
-- than red on dark)
local chip = frame:CreateTexture(nil, "ARTWORK")
chip:SetColorTexture(CHIP[1], CHIP[2], CHIP[3], 1)
chip:SetPoint("TOPLEFT", threat, "TOPLEFT", -4, 1)
chip:SetPoint("BOTTOMRIGHT", threat, "BOTTOMRIGHT", 4, -1)
chip:Hide()
-- (wide: a dot between the health numbers and the percent)
local hpSep = Words(11, "OUTLINE", "CENTER")
hpSep:SetText("\194\183")
hpSep:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
hpSep:Hide()

-- what there is to do with it: quest, loot, taken (Signs.lua)
local signs = IMF.Signs.Row(frame)
function T.SignSize(s) return math.max(18, s.nameSize + 4) end

-- the cast: a thin line under the words, its icon at the left, the spell over it
local cast = CreateFrame("StatusBar", nil, frame)
cast:SetStatusBarTexture(IMF.WHITE)
cast:SetHeight(4)
cast.track = cast:CreateTexture(nil, "BACKGROUND")
cast.track:SetAllPoints()
cast.track:SetColorTexture(TRACK[1], TRACK[2], TRACK[3], TRACK[4])
cast.shield = cast:CreateTexture(nil, "ARTWORK", nil, 1)
cast.shield:SetAllPoints()
cast.shield:SetColorTexture(0.55, 0.55, 0.55, 1)
cast.shield:SetAlpha(0)
cast.icon = cast:CreateTexture(nil, "ARTWORK")
cast.icon:SetSize(18, 18)
cast.icon:SetPoint("RIGHT", cast, "LEFT", -5, 3)
cast.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
cast.text = IMF.Text(cast, IMF.FONT_PLAIN, 10, "OUTLINE")
cast.text:SetPoint("BOTTOM", cast, "TOP", 0, 2)
cast.time = IMF.Text(cast, IMF.FONT_PLAIN, 10, "OUTLINE")
cast.time:SetPoint("LEFT", cast, "RIGHT", 5, 0)
cast:Hide()

IMF.Movable(frame, "target", "Target frame")

---------------------------------------------------------------------------
-- Layout: placed again only when a setting changes
---------------------------------------------------------------------------
local debuffs, buffs, debuffFilter, perHalf

-- the backing's top and bottom, down from the frame's top: from over the
-- health line to under the numbers' columns (health, then power and threat,
-- then who it's targeting) and the name and its kind line, which are taller
-- (top: where the diamond starts; under: the numbers' offset from the axis,
-- negative; hs: the health numbers' size; small: the kind line's)
-- (wide: how far over the axis the diamond and the name's row reach)
function T.Above(s, lh)
    if s.layout == "stacked" then return ACROSS / 2 end
    return math.max(ACROSS / 2, lh / 2 + 3 + s.nameSize + 5)
end

function T.PlateSpan(s, top, lh, under, hs, small)
    if s.layout ~= "stacked" then
        -- (wide: from over the name's row to under the one row of numbers)
        local axisY = top + T.Above(s, lh)
        return axisY - (lh / 2 + 3 + s.nameSize + 4), axisY - under + hs + 5
    end
    local axisY = top + ACROSS / 2
    local columns = axisY - under + hs + 2 + (hs - 1) + math.max(s.showToT and (2 + small) or 0, s.signs and (2 + T.SignSize(s)) or 0)
    local named = axisY + ACROSS / 2 + 12 + s.nameSize + 2 + 2 + small
    return axisY - lh / 2 - 7, math.max(columns, named) + 5
end

local function Layout()
    local s = IMF.DB("target")
    local key = table.concat({ s.width, tostring(s.font), tostring(s.outline), s.nameSize, s.lineHeight,
        tostring(s.showPower), tostring(s.debuffs), tostring(s.buffs), s.auraSize, s.auraSize,
        tostring(debuffs), tostring(buffs), tostring(s.plate), tostring(s.plateAlpha), tostring(s.numberSize),
        tostring(s.showToT), tostring(s.layout), tostring(s.signs) }, "|")
    if frame.layoutKey == key then return end
    frame.layoutKey = key
    local W = math.max(200, math.min(600, s.width))
    local half = W / 2 - RADIUS
    local auraH = math.max(s.debuffs and s.auraSize or 0, s.buffs and s.auraSize or 0)
    local top = auraH > 0 and (auraH + 6) or 4
    local wide = s.layout ~= "stacked"
    frame.wide, frame.half = wide, half
    frame:SetWidth(W)
    local lh = math.max(2, math.min(12, s.lineHeight or 5))
    local above = T.Above(s, lh)
    axis:ClearAllPoints()
    axis:SetPoint("CENTER", frame, "TOP", 0, -(top + above))
    for _, h in ipairs(health) do
        h.holder:SetHeight(lh)
        h.holder:SetWidth(half)
        h.holder:ClearAllPoints()
        h.holder:SetPoint(h.side < 0 and "RIGHT" or "LEFT", axis, "CENTER", h.side * RADIUS, 0)
    end
    for i, h in ipairs(power) do
        h.holder:SetWidth(half)
        h.holder:ClearAllPoints()
        local above = health[i].holder
        if h.side < 0 then
            h.holder:SetPoint("TOPRIGHT", above, "BOTTOMRIGHT", 0, -2)
        else
            h.holder:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -2)
        end
    end
    -- fonts
    local file, outline = IMF.FontFile(s.font), s.outline or ""
    IMF.SetFont(name, file, s.nameSize, outline)
    name.key = nil   -- (FitName fits it again)
    local small = math.max(11, s.nameSize - 4)
    IMF.SetFont(kind, file, small, outline)
    IMF.SetFont(tot, file, small, outline)
    -- (the numbers' size, as the player frame's: the power and threat a point smaller)
    local hs = math.max(9, math.min(20, s.numberSize or 13))
    local ps = math.max(9, hs - 1)
    for _, fs in ipairs({ hpLeft, hpRight, hpSep }) do IMF.SetFont(fs, file, hs, "OUTLINE") end
    for _, fs in ipairs({ threat, ppRight }) do IMF.SetFont(fs, file, ps, "OUTLINE") end
    for _, fs in ipairs({ cast.text, cast.time }) do IMF.SetFont(fs, file, 12, "OUTLINE") end
    IMF.SetFont(level, file, 12, "OUTLINE")
    -- the numbers at the line's ends, under it
    local under = -(lh / 2 + (s.showPower and 6 or 3))
    local inner = RADIUS + 10   -- (the words' edge beside the diamond)
    for _, fs in ipairs({ hpLeft, hpRight, hpSep, threat, ppRight, name, kind, tot }) do fs:ClearAllPoints() end
    if wide then
        -- one row under the line: power, health · percent | threat, who
        -- it's targeting (the threat placed with the kind: Beside)
        -- (the percent by the diamond, the dot and the health chained to its
        -- left, so long numbers grow away from it instead of over it)
        hpRight:SetPoint("TOPRIGHT", axis, "CENTER", -inner, under)
        hpSep:SetPoint("TOPRIGHT", hpRight, "TOPLEFT", -4, 0)
        hpLeft:SetJustifyH("RIGHT")
        hpLeft:SetPoint("TOPRIGHT", hpSep, "TOPLEFT", -4, 0)
        threat:SetJustifyH("LEFT")   -- (placed with the kind: Beside)
        ppRight:SetJustifyH("LEFT")
        -- (held between the row's end and the health, so it's cut before it
        -- can run into it: the game hides how wide a creature's health is)
        ppRight:SetPoint("TOPLEFT", axis, "CENTER", -W / 2, under)
        ppRight:SetPoint("TOPRIGHT", hpLeft, "TOPLEFT", -8, 0)
        -- one row over it: the name has all of the left; what it is, then
        -- the icons, right of the diamond (the kind placed with its rank: Beside)
        local over = lh / 2 + 3
        name:SetJustifyH("RIGHT")
        name:SetWidth(half - 10)
        Try(name.SetWordWrap, name, false)
        name:SetPoint("BOTTOMRIGHT", axis, "CENTER", -inner, over)
        kind:SetJustifyH("LEFT")
        kind:SetWidth(half - 10)
        Try(kind.SetWordWrap, kind, false)
        kind:SetPoint("BOTTOMLEFT", axis, "CENTER", inner, over + 1)
        tot:SetJustifyH("RIGHT")
        tot:SetPoint("TOPRIGHT", axis, "CENTER", W / 2, under)
        Try(tot.SetWordWrap, tot, false)
    else
        hpLeft:SetJustifyH("LEFT")
        hpLeft:SetPoint("TOPLEFT", axis, "CENTER", -W / 2, under)
        hpRight:SetPoint("TOPRIGHT", axis, "CENTER", W / 2, under)
        threat:SetJustifyH("LEFT")
        threat:SetPoint("TOPLEFT", hpLeft, "BOTTOMLEFT", 0, -2)
        ppRight:SetJustifyH("RIGHT")
        ppRight:SetPoint("TOPRIGHT", hpRight, "BOTTOMRIGHT", 0, -2)
        -- the name under the level, then what it is, then what it's targeting
        name:SetJustifyH("CENTER")
        name:SetWidth(W * 0.6)
        Try(name.SetWordWrap, name, true)
        name:SetPoint("TOP", axis, "CENTER", 0, -(ACROSS / 2 + 12))
        kind:SetJustifyH("CENTER")
        kind:SetWidth(W * 0.6)
        Try(kind.SetWordWrap, kind, true)
        kind:SetPoint("TOP", name, "BOTTOM", 0, -2)
        -- (who it's targeting: at the right end, under the power numbers)
        tot:SetJustifyH("RIGHT")
        tot:SetWidth(W * 0.4)
        Try(tot.SetWordWrap, tot, true)
        tot:SetPoint("TOPRIGHT", ppRight, "BOTTOMRIGHT", 0, -2)
    end
    -- what there is to do with it: at the right end of the name's row (wide),
    -- or at the left end, under the threat
    signs:ClearAllPoints()
    if wide then
        signs:SetPoint("BOTTOMRIGHT", axis, "CENTER", W / 2, lh / 2 + 2)
    else
        signs:SetPoint("TOPLEFT", threat, "BOTTOMLEFT", 0, -2)
    end
    cast:SetWidth(W * 0.6)
    -- the auras over the line: debuffs from the left end, buffs from the diamond's right
    perHalf = math.max(1, math.floor((half - 4) / (math.max(s.auraSize, s.auraSize) + 2)))
    -- (mirrored: debuffs growing left from the diamond, buffs growing right)
    if debuffs then
        local corner = IMF.AuraFlow(debuffs, "horizontal", "left", "up", perHalf, s.auraSize, 2)
        debuffs:ClearAllPoints()
        debuffs:SetPoint(corner, axis, "CENTER", -(RADIUS + 4), above + 2)
    end
    if buffs then
        local corner = IMF.AuraFlow(buffs, "horizontal", "right", "up", perHalf, s.auraSize, 2)
        buffs:ClearAllPoints()
        buffs:SetPoint(corner, axis, "CENTER", RADIUS + 4, above + 2)
    end
    local height = top + ACROSS + 12 + s.nameSize + small + 4 + 24
    if wide then height = top + above + ACROSS / 2 + 12 + 30 end
    local plateTop, plateBottom = T.PlateSpan(s, top, lh, under, hs, small)
    plate:Place(s.plate or "band", math.max(0, math.min(1, s.plateAlpha or 0.6)), 0, W, plateTop, plateBottom,
        true, true)
    frame:SetHeight(math.max(height, plateBottom))
end

-- (the cast under the name, or under its kind when that shows; wide, under
-- the level's badge)
local function Stack(showKind)
    cast:ClearAllPoints()
    if frame.wide then
        cast:SetPoint("TOP", axis, "CENTER", 0, -(ACROSS / 2 + 26))
    else
        cast:SetPoint("TOP", showKind and kind or name, "BOTTOM", 0, -16)
    end
end

-- (a text's width as drawn; 0 when the game won't say)
local function Wide(fs)
    local ok, w = pcall(fs.GetStringWidth, fs)
    return ok and Number(w) and w or 0
end

-- (a name too long for its row gets smaller before it's cut, never under 12)
function T.NameSize(size, wide, room)
    if wide <= room then return size end
    return math.max(math.min(12, size), math.floor(size * room / wide))
end

-- Wide: the name, on the whole of the left half's row over the line
local function FitName(said)
    if not frame.wide then return end
    local s = IMF.DB("target")
    local room = frame.half - 10
    local key = not Secret(said) and (tostring(said) .. "|" .. tostring(frame.layoutKey)) or nil
    if not key or name.key ~= key then
        name.key = key
        local file, outline = IMF.FontFile(s.font), s.outline or ""
        IMF.SetFont(name, file, s.nameSize, outline)
        name:SetWidth(room * 4)   -- (uncut, to measure it)
        IMF.SetFont(name, file, T.NameSize(s.nameSize, Wide(name), room), outline)
        name:SetWidth(room)
    end
end

-- What there is to do with it (Signs.lua), then, wide, the right half's two
-- rows: what it is and the icons over the line, the threat and who it's
-- targeting under it. The kind and the threat start at the same place, clear of
-- the rank's dragon beside the diamond. When the first row gets too tight
-- only the first count stays, then the kind is cut; the name never is for it.
local DRAGON_EDGE = ACROSS / 2 - 6 + 28 + 4
local function Beside(unit, rank, showKind)
    local s = IMF.DB("target")
    local list = NONE
    if s.signs then list = unit == "player" and IMF.Signs.SAMPLE or IMF.Signs.Read(unit, s.signPvP) end
    local size, file, hs = T.SignSize(s), IMF.FontFile(s.font), math.max(12, math.min(20, s.numberSize or 13))
    local words = not s.signWords and 0 or nil
    local w = signs:Set(list, size, file, hs, words)
    if not frame.wide then return end
    local lh = math.max(2, math.min(12, s.lineHeight or 5))
    local x = rank and math.max(RADIUS + 10, DRAGON_EDGE) or (RADIUS + 10)
    local room = frame.half + RADIUS - x
    kind:ClearAllPoints()
    kind:SetPoint("BOTTOMLEFT", axis, "CENTER", x, lh / 2 + 4)
    kind:SetWidth(room * 2)   -- (uncut, to measure it)
    local said = showKind and Wide(kind) or 0
    if w > 0 and not words and #list > 1 and said + 8 + w > room then w = signs:Set(list, size, file, hs, 1) end
    kind:SetWidth(math.max(20, w > 0 and room - w - 8 or room))
    local t = Wide(threat)
    threat:ClearAllPoints()
    threat:SetPoint("TOPLEFT", axis, "CENTER", x, -(lh / 2 + (s.showPower and 6 or 3)))
    tot:SetWidth(math.max(30, t > 0 and room - t - 12 or room))
end

---------------------------------------------------------------------------
-- Reading the unit
---------------------------------------------------------------------------
local function Unit()
    if Flag(UnitExists, "target") then return "target" end
    if IMF.unlocked then return "player" end   -- (a stand-in to place it by)
end

local function Wanted(unit)
    if not unit then return false end
    if unit == "player" then return true end
    if IMF.DB("target").showFor == "enemies" then
        return Flag(function(u) return UnitCanAttack("player", u) end, unit)
    end
    return true
end

local function ReactionColor(unit)
    if Flag(UnitIsDead, unit) then return 0.5, 0.5, 0.5 end
    if Flag(UnitIsPlayer, unit) then
        local r, g, b = IMF.ClassColor(unit)
        if r then return r, g, b end
    end
    if Flag(UnitIsTapDenied, unit) then return 0.6, 0.6, 0.6 end
    local ok, r, g, b = pcall(UnitSelectionColor, unit, true)
    if ok and Number(r) then return r, g, b end
    return 1, 0.1, 0.1
end

-- the names' colour: white (the health line says friend or foe), or that
-- colour, light enough to read
function T.WordColor(choice, r, g, b)
    if choice == "tint" then return Readable(r, g, b) end
    return 1, 1, 1
end

local function Short(v)
    if not Number(v) then
        -- (a hidden one: only the game can shorten it)
        local ok, short = pcall(AbbreviateLargeNumbers, v)
        return ok and short or v
    end
    if AbbreviateLargeNumbers then return AbbreviateLargeNumbers(v) end
    if v >= 1e6 then return ("%.1fM"):format(v / 1e6) end
    if v >= 1e4 then return ("%.1fK"):format(v / 1e3) end
    return tostring(v)
end

-- "1,240", or textStyle "full": "1,240 / 2,000"
local function Numbers(fs, value, max, full)
    if not full then
        if not Try(fs.SetFormattedText, fs, "%s", Short(value)) then fs:SetText("") end
    elseif not Try(fs.SetFormattedText, fs, "%s / %s", Short(value), Short(max)) then fs:SetText("") end
end

local function Percent(fs, unit)
    local curve = CurveConstants and CurveConstants.ScaleTo100
    if curve and UnitHealthPercent then
        local ok, pct = pcall(UnitHealthPercent, unit, true, curve)
        if ok and Try(fs.SetFormattedText, fs, "%.0f%%", pct) then return end
    end
    local v, m = UnitHealth(unit), UnitHealthMax(unit)
    if Number(v) and Number(m) and m > 0 then fs:SetFormattedText("%.0f%%", v / m * 100) else fs:SetText("") end
end

local function Level(unit)
    local ok, v = pcall(UnitLevel, unit)
    if not ok or Secret(v) or type(v) ~= "number" then
        level:SetText("")
        skull:Hide()
        return
    end
    local hard = Flag(function(u) return UnitCanAttack("player", u) end, unit)
    -- (too high to tell: the skull is among the icons at the left, larger,
    -- when those show; the badge says "??" then)
    local listed = v <= 0 and hard and IMF.DB("target").signs and not Flag(UnitIsDead, unit)
    skull:SetShown(v <= 0 and not listed)
    level:SetText(v > 0 and v or listed and "??" or "")
    local diff = GetCreatureDifficultyColor or GetQuestDifficultyColor
    local c = hard and v > 0 and diff and diff(v)
    if listed then level:SetTextColor(Readable(1, 0.1, 0.1))
    elseif c then level:SetTextColor(Readable(c.r, c.g, c.b)) else level:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) end
end

local function Rank(unit)
    local ok, c = pcall(UnitClassification, unit)
    if not ok or Secret(c) then c = nil end
    return c and RANK[c]
end

local function Kind(unit, rank)
    local ok, text = pcall(function()
        if UnitIsPlayer(unit) then
            local c, r = UnitClass(unit), UnitRace(unit)
            if Secret(c) or Secret(r) then return nil end
            return (r and (r .. " ") or "") .. (c or "")
        end
        local t = UnitCreatureType(unit)
        if Secret(t) then t = nil end
        return ((rank and (rank.word .. " ")) or "") .. (t or "")
    end)
    kind:SetText(ok and text or "")
end

local function TargetOfTarget(unit)
    local s = IMF.DB("target")
    tot.has = false
    if not (s.showToT and unit ~= "player" and Flag(UnitExists, unit .. "target")) then
        tot:SetText("")
        return
    end
    tot.has = true
    if Flag(UnitIsUnit, unit .. "target", "player") then
        tot:SetText("Target: YOU")
        tot:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        return
    end
    if not Try(tot.SetFormattedText, tot, "Target: %s", UnitName(unit .. "target")) then
        tot:SetText("")
        tot.has = false
    end
    tot:SetTextColor(T.WordColor(s.nameColor, ReactionColor(unit .. "target")))
end

-- the threat: words under the health numbers, and the diamond's rim
local function Threat(unit)
    local s = IMF.DB("target")
    local status
    if s.showThreat and unit ~= "player" then
        local ok, v = pcall(UnitThreatSituation, "player", unit)
        if ok and Number(v) then status = v end
    end
    local t = status and THREAT[status]
    if not t then
        threat:SetText("")
        chip:Hide()
        return nil
    end
    local ok, _, _, pct = pcall(UnitDetailedThreatSituation, "player", unit)
    if ok and Number(pct) then threat:SetFormattedText("%s %d%%", t.short or t[1], pct) else threat:SetText(t[1]) end
    if t.chip then threat:SetTextColor(1, 1, 1) else threat:SetTextColor(Readable(t[2], t[3], t[4])) end
    chip:SetShown(t.chip and true or false)
    return t
end

local function Power(unit)
    local s = IMF.DB("target")
    if not s.showPower then return false end
    local ok, token = pcall(function()
        local _, t = UnitPowerType(unit)
        if Secret(t) then return nil end
        return t
    end)
    -- (an NPC's rage or energy is always empty, and the game can hide its
    -- size: only an NPC's mana is worth a line)
    if not Flag(UnitIsPlayer, unit) and unit ~= "player" and ok and token and token ~= "MANA" then return false end
    local max = UnitPowerMax(unit)
    if Number(max) and max <= 0 then return false end
    local c = (ok and token and POWER_COLORS[token]) or POWER_COLORS.MANA
    local value = UnitPower(unit)
    if not (Both(power, "SetMinMaxValues", 0, max) and Both(power, "SetValue", value)) then return false end
    for _, h in ipairs(power) do h.bar:SetStatusBarColor(c[1], c[2], c[3]) end
    if s.powerNumbers then
        -- (its value alone, "MP 540": beside the health there's no room for more)
        local label = ok and token and POWER_LABEL[token] or "MP"
        if not Try(ppRight.SetFormattedText, ppRight, "%s %s", label, Short(value)) then ppRight:SetText("") end
        ppRight:SetTextColor(Readable(c[1], c[2], c[3]))
    else
        ppRight:SetText("")
    end
    return true
end

---------------------------------------------------------------------------
-- Casts
---------------------------------------------------------------------------
local castState = { kind = nil, hold = nil, endMs = nil }

local function Casting(unit)
    local cname, text, texture, startMs, endMs, _, _, notInterruptible = UnitCastingInfo(unit)
    if Secret(cname) or cname ~= nil then return "cast", text, texture, startMs, endMs, notInterruptible end
    local chname, ctext, ctexture, cstart, cend, _, cnot = UnitChannelInfo(unit)
    if Secret(chname) or chname ~= nil then return "channel", ctext, ctexture, cstart, cend, cnot end
end

local function CastStop()
    castState.kind, castState.hold, castState.endMs = nil, nil, nil
    cast:Hide()
end

local function CastStart()
    local unit = Unit()
    if not (unit and IMF.DB("target").showCast) then return CastStop() end
    local k, text, texture, startMs, endMs, notInterruptible = Casting(unit)
    if not k then
        if not castState.hold then CastStop() end
        return
    end
    if not Try(cast.SetMinMaxValues, cast, startMs, endMs) then return CastStop() end
    local c = CAST_COLORS[k]
    cast:SetReverseFill(k == "channel")
    cast:SetStatusBarColor(c[1], c[2], c[3])
    cast:SetValue(GetTime() * 1000)
    if not Try(cast.shield.SetAlphaFromBoolean, cast.shield, notInterruptible, 0.85, 0) then cast.shield:SetAlpha(0) end
    if not Try(cast.text.SetText, cast.text, text) then cast.text:SetText("") end
    if not Try(cast.icon.SetTexture, cast.icon, texture) then cast.icon:SetTexture(nil) end
    castState.kind, castState.hold = k, nil
    castState.endMs = Number(endMs) and endMs or nil
    cast:Show()
end

local function CastInterrupted()
    local unit = Unit()
    if not castState.kind or (unit and Casting(unit)) then return end
    local c = CAST_COLORS.interrupted
    castState.kind, castState.hold = nil, GetTime() + CAST_HOLD
    cast:SetReverseFill(false)
    cast:SetMinMaxValues(0, 1)
    cast:SetValue(1)
    cast:SetStatusBarColor(c[1], c[2], c[3])
    cast.shield:SetAlpha(0)
    cast.text:SetText(INTERRUPTED or "Interrupted")
    cast.time:SetText("")
    cast:Show()
end

---------------------------------------------------------------------------
-- Auras
---------------------------------------------------------------------------
local freshAuras = false
local function Auras(unit)
    local s = IMF.DB("target")
    local filter = s.debuffsMineOnly and "HARMFUL|PLAYER" or "HARMFUL"
    local size = s.auraSize
    local max = math.min(s.auraMax or 8, perHalf or 6)
    if s.debuffs and (debuffs == nil or debuffFilter ~= filter or debuffs.size ~= size or debuffs.max ~= max) then
        if debuffs then debuffs:Hide() end
        debuffs = IMF.AuraRow(frame, filter, size, max) or false
        if debuffs then debuffs.size, debuffs.max = size, max end
        debuffFilter = filter
        frame.layoutKey = nil
    end
    if s.buffs and (buffs == nil or buffs.size ~= size or buffs.max ~= max) then
        if buffs then buffs:Hide() end
        buffs = IMF.AuraRow(frame, "HELPFUL", size, max) or false
        if buffs then buffs.size, buffs.max = size, max end
        frame.layoutKey = nil
    end
    local fresh = freshAuras
    freshAuras = false
    IMF.AuraShow(debuffs or nil, s.debuffs and unit or nil, fresh)
    IMF.AuraShow(buffs or nil, s.buffs and unit or nil, fresh)
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
local shownUnit, goneFor = nil, 0
local alpha, goal = 0, 0

local function Refresh()
    local s = IMF.DB("target")
    local unit = Unit()
    local on = s.enabled and Wanted(unit)
    IMF.Fade(_G.TargetFrame, on and s.hideGame and unit == "target" and true or false)
    if not on then
        goal = 0
        if shownUnit then
            shownUnit = nil
            Auras(nil)
            CastStop()
        end
        return
    end
    goal = 1
    if unit ~= shownUnit then
        shownUnit = unit
        CastStart()
    end
    Auras(unit)
    Layout()
    local hasPower = Power(unit)
    for _, h in ipairs(power) do h.holder:SetShown(hasPower) end
    if not hasPower then ppRight:SetText("") end
    local said = IMF.DisplayName(unit, s.nameFormat)
    Try(name.SetText, name, said)
    local r, g, b = ReactionColor(unit)
    name:SetTextColor(T.WordColor(s.nameColor, r, g, b))
    for _, h in ipairs(health) do h.bar:SetStatusBarColor(r, g, b) end
    local value, max = UnitHealth(unit), UnitHealthMax(unit)
    if not (Both(health, "SetMinMaxValues", 0, max) and Both(health, "SetValue", value)) then
        Both(health, "SetMinMaxValues", 0, 1)
        Both(health, "SetValue", 0)
    end
    if Flag(UnitIsDeadOrGhost, unit) then
        hpLeft:SetText(DEAD or "Dead")
        hpRight:SetText("")
        hpSep:Hide()
    else
        if s.healthNumbers then Numbers(hpLeft, value, max, s.textStyle == "full") else hpLeft:SetText("") end
        if s.healthPercent then Percent(hpRight, unit) else hpRight:SetText("") end
        hpSep:SetShown(frame.wide and s.healthNumbers and s.healthPercent or false)
    end
    pcall(SetPortraitTexture, face, unit)
    face:SetTexCoord(0, 1, 0, 1)
    Level(unit)
    local rank = Rank(unit)
    dragon:SetShown(rank ~= nil)
    if rank then
        pcall(dragon.SetAtlas, dragon, rank.icon)
        pcall(shine.SetAtlas, shine, rank.icon)
    end
    local glint = rank ~= nil and s.shimmer
    shine:SetShown(glint and true or false)
    if glint and not shimmer:IsPlaying() then shimmer:Play()
    elseif not glint and shimmer:IsPlaying() then shimmer:Stop() end
    -- (in a fight its kind steps aside, as the header's does)
    local fight = s.compactInCombat and IMF.InCombat()
    Kind(unit, rank)
    kind:SetShown(not fight)
    TargetOfTarget(unit)
    local t = Threat(unit)
    local tint = t and { t[2], t[3], t[4] } or (rank and rank.tint) or GOLD
    rim:SetVertexColor(tint[1], tint[2], tint[3], (t or rank) and 1 or 0.5)
    Stack(not fight)
    FitName(said)
    Beside(unit, rank, not fight)
    local ok, index = pcall(GetRaidTargetIndex, unit)
    local set = ok and SetRaidTargetIconTexture and pcall(SetRaidTargetIconTexture, mark, index)
    mark:SetShown(set and true or false)
end

local guard = IMF.Guard("The target frame")
local since = STEP
frame:SetScript("OnUpdate", function(_, elapsed)
    guard(function()
        since = since + elapsed
        if since >= STEP then
            since = 0
            Refresh()
        end
        -- in quickly, out after a moment (a quick change of target doesn't blink)
        if goal == 0 then goneFor = goneFor + elapsed else goneFor = 0 end
        local want = (goal == 1 or goneFor < LINGER) and (goal == 1 and 1 or alpha) or 0
        alpha = alpha + (want - alpha) * math.min(1, elapsed * FADE)
        if math.abs(alpha - want) < 0.01 then alpha = want end
        frame:SetAlpha(alpha)
        tile:SetScale(math.max(0.01, 0.6 + 0.4 * alpha))
        if castState.kind then
            local now = GetTime() * 1000
            cast:SetValue(now)
            if castState.endMs then
                cast.time:SetFormattedText("%.1f", math.max(0, (castState.endMs - now) / 1000))
            else
                cast.time:SetText("")
            end
        elseif castState.hold and GetTime() > castState.hold then
            CastStop()
        end
    end)
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_TARGET_CHANGED")
for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_DELAYED",
    "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_CHANNEL_UPDATE",
    "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "UNIT_SPELLCAST_INTERRUPTED" }) do
    pcall(events.RegisterUnitEvent, events, e, "target")
end
events:SetScript("OnEvent", function(_, event)
    if not IMF.DB("target").enabled then return end
    guard(function()
        if event == "PLAYER_TARGET_CHANGED" then
            IMF.Signs.Forget("target")
            freshAuras = true   -- (same token, someone else: the rows start over)
            castState.hold = nil
            shownUnit = nil
            since = STEP
            Refresh()
        elseif event == "UNIT_SPELLCAST_INTERRUPTED" then
            CastInterrupted()
        else
            CastStart()
        end
    end)
end)

-- Made easier to read after 1.24: a saved setting still at its old default
-- moves up, once; anything set by hand stays
local MOVED = { width = { 420, 460 }, nameSize = { 13, 16 }, numberSize = { 11, 13 }, lineHeight = { 5, 8 },
    plateAlpha = { 0.6, 0.8 }, outline = { "", "OUTLINE" } }
function T.Upgrade(s)
    if s.readable then return end
    for field, v in pairs(MOVED) do
        if s[field] == v[1] then s[field] = v[2] end
    end
    s.readable = true
end

function T.Apply()
    local s = IMF.DB("target")
    -- (here too: a profile saved before can be switched to at any time)
    if _G.ImmersedForeverDB then T.Upgrade(s) end
    IMF.Place(frame, "target")
    frame.layoutKey = nil
    shownUnit = nil
    since = STEP
    frame:SetShown(s.enabled and true or false)
    if not s.enabled then
        IMF.Fade(_G.TargetFrame, false)
        Auras(nil)
        CastStop()
    end
end
