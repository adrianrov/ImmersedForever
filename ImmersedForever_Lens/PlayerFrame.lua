-- You and your pet, in the target frame's look: the portrait in a diamond on
-- a health line, the power line under it, then your experience. Where it sits
-- decides its shape:
-- * left of the screen: the diamond at the left end, the lines running right;
-- * right of the screen: mirrored, the diamond at the right end;
-- * in the middle: the target's shape, the lines out both ways.
-- "Auto" picks from where you've put it. Your pet rides under you, smaller.
--
-- Your casts can live here too (castInFrame): a thin cast line lights over
-- the health line, and the spell's icon rises out of your portrait with its
-- name beside it, sinking back in when it ends; the separate cast bar steps
-- aside. The rim tells your state (red in a fight, blue resting) and beats
-- when your health runs low; little z's drift up while you rest.
-- Health and power can be secret in a fight: they go to the bars and the text
-- as they are (SetFormattedText), never compared or counted.
local IMF = ImmersedForever
local Try, Flag, Secret, Number = IMF.Try, IMF.Flag, IMF.Secret, IMF.Number

local P = IMF.Module("PlayerFrame")

local GOLD = { 1, 0.82, 0.45 }
local TRACK = { 0, 0, 0, 0.55 }
local POWER_COLORS = { MANA = { 0.25, 0.55, 1 }, RAGE = { 1, 0.2, 0.2 }, ENERGY = { 1, 0.9, 0.25 },
    FOCUS = { 1, 0.5, 0.25 }, RUNIC_POWER = { 0, 0.82, 1 }, HAPPINESS = { 0.3, 0.9, 0.3 } }
local POWER_LABEL = { MANA = { "MP", "Mana" }, RAGE = { "RP", "Rage" }, ENERGY = { "EP", "Energy" },
    FOCUS = { "FP", "Focus" }, RUNIC_POWER = { "RP", "Runic" } }
-- (experience purple; while rested the line takes the rested colour, teal by
-- default: the old blue read as a second mana line. The rested bonus is a
-- paler stretch of that colour past what you have, as the game draws it)
local XP = { 0.62, 0.32, 0.92 }
P.RESTED_COLORS = {
    { "teal", "Teal", { 0.15, 0.85, 0.72 } },
    { "blue", "Blue (as mana)", { 0.3, 0.55, 1 } },
    { "gold", "Gold", { 1, 0.72, 0.2 } },
    { "pink", "Pink", { 1, 0.45, 0.78 } },
}
function P.RestedColor(key)
    for _, c in ipairs(P.RESTED_COLORS) do
        if c[1] == key then return c[3] end
    end
    return P.RESTED_COLORS[1][3]
end
local RESTED_ALPHA = 0.4
local XP_BUBBLES = 10     -- (the line cut in tenths, as the game's bar is)
local STATE = { combat = { 1, 0.3, 0.25 }, resting = { 0.4, 0.8, 1 } }
local CAST_COLORS = { cast = { 1, 0.75, 0.2 }, channel = { 0.3, 0.9, 0.4 }, interrupted = { 1, 0.2, 0.2 } }
local STEP = 0.1
local PET_GAP = 6
local RISE = 30           -- (how high the cast's icon rises over the portrait)
local CAST_HOLD, CAST_FADE = 0.6, 0.3

local frame = CreateFrame("Frame", "ImmersedForeverPlayer", UIParent)
frame:SetSize(IMF.DEFAULTS.player.width, 100)
frame:SetFrameStrata("LOW")
frame:EnableMouse(false)
frame:Hide()

---------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------
local function Line(parent, height)
    local halves = {}
    for i, reverse in ipairs({ true, false }) do
        local holder = CreateFrame("Frame", nil, parent)
        holder:SetHeight(height)
        local track = holder:CreateTexture(nil, "BACKGROUND")
        track:SetAllPoints()
        track:SetColorTexture(TRACK[1], TRACK[2], TRACK[3], TRACK[4])
        local bar = CreateFrame("StatusBar", nil, holder)
        bar:SetAllPoints()
        bar:SetStatusBarTexture(IMF.WHITE)
        bar:SetReverseFill(reverse)   -- (each half fills away from the diamond)
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(1)
        halves[i] = { holder = holder, bar = bar, reverse = reverse }
    end
    return halves
end

-- The experience line's extras: the rested stretch under the bar, and dark
-- notches cutting it in tenths (a look no other line has)
local function XPExtras(halves)
    for _, h in ipairs(halves) do
        local rested = CreateFrame("StatusBar", nil, h.holder)
        rested:SetAllPoints()
        rested:SetStatusBarTexture(IMF.WHITE)
        rested:SetReverseFill(h.reverse)
        rested:SetMinMaxValues(0, 1)
        rested:SetValue(0)
        local level = h.holder:GetFrameLevel()
        rested:SetFrameLevel(level + 1)
        h.bar:SetFrameLevel(level + 2)
        h.rested = rested
        local notches = CreateFrame("Frame", nil, h.holder)
        notches:SetAllPoints()
        notches:SetFrameLevel(level + 3)
        h.notches = {}
        for n = 1, XP_BUBBLES - 1 do
            local t = notches:CreateTexture(nil, "OVERLAY")
            t:SetColorTexture(0, 0, 0, 0.85)
            t:SetWidth(1)
            h.notches[n] = t
        end
        local function Place()
            local w = h.holder:GetWidth()
            if not Number(w) or w <= 0 then return end
            for n, t in ipairs(h.notches) do
                t:ClearAllPoints()
                t:SetPoint("TOP", h.holder, "TOPLEFT", math.floor(w * n / XP_BUBBLES + 0.5), 0)
                t:SetPoint("BOTTOM", h.holder, "BOTTOMLEFT", math.floor(w * n / XP_BUBBLES + 0.5), 0)
            end
        end
        h.holder:SetScript("OnSizeChanged", Place)
        Place()
    end
end
P.XP_BUBBLES = XP_BUBBLES

local function Both(halves, method, ...)
    for _, h in ipairs(halves) do
        if h.used and not Try(h.bar[method], h.bar, ...) then return false end
    end
    return true
end
local function ShowLine(halves, on)
    for _, h in ipairs(halves) do h.holder:SetShown(on and h.used or false) end
end
local function ColorLine(halves, r, g, b, a)
    for _, h in ipairs(halves) do h.bar:SetStatusBarColor(r, g, b, a or 1) end
end

local function Diamond(parent, size)
    local tile = CreateFrame("Frame", nil, parent)
    tile:SetSize(size, size)
    local across = size * 1.2 * math.sqrt(2)
    tile.rim = tile:CreateTexture(nil, "BACKGROUND", nil, 0)
    tile.rim:SetTexture(IMF.WHITE)
    tile.rim:SetPoint("CENTER")
    tile.rim:SetSize(size * 1.3, size * 1.3)
    tile.rim:SetRotation(math.pi / 4)
    local bg = tile:CreateTexture(nil, "BACKGROUND", nil, 1)
    if not pcall(bg.SetAtlas, bg, "gamepad-actionbar-squareslot-bg") then bg:SetColorTexture(0.05, 0.05, 0.05, 1) end
    bg:SetPoint("CENTER")
    bg:SetSize(size * 1.2, size * 1.2)
    bg:SetRotation(math.pi / 4)
    tile.face = tile:CreateTexture(nil, "ARTWORK")
    tile.face:SetSize(across * 0.72, across * 0.72)
    tile.face:SetPoint("CENTER")
    pcall(function()
        local mask = tile:CreateMaskTexture()
        mask:SetAtlas("progress-bar-diamond-pip-mask")
        mask:SetPoint("CENTER")
        mask:SetSize(across * 0.94, across * 0.94)
        tile.face:AddMaskTexture(mask)
    end)
    tile.across = across
    return tile
end

local Plate = IMF.UnitPlate   -- (Plate.lua: the backing behind the lines)

---------------------------------------------------------------------------
-- A block: one unit's diamond and lines, laid out for a side
---------------------------------------------------------------------------
local Block = {}
Block.__index = Block

function Block.New(parent, tileSize, opts)
    local b = setmetatable({ opts = opts or {} }, Block)
    b.root = CreateFrame("Frame", nil, parent)
    b.root:SetSize(10, 10)
    b.axis = CreateFrame("Frame", nil, b.root)
    b.axis:SetSize(1, 1)
    b.health = Line(b.root, opts.lineH or 5)
    b.power = Line(b.root, opts.powerH or 2)
    if opts.xp then
        b.xp = Line(b.root, opts.xpH or 3)
        XPExtras(b.xp)
    end
    if opts.cast then
        b.cast = Line(b.root, 3)
        for _, h in ipairs(b.cast) do
            h.shield = h.bar:CreateTexture(nil, "OVERLAY")
            h.shield:SetAllPoints()
            h.shield:SetColorTexture(0.55, 0.55, 0.55, 1)
            h.shield:SetAlpha(0)
            h.holder:Hide()
        end
    end
    if opts.plate then b.plate = Plate.New(b.root) end
    b.tile = Diamond(b.root, tileSize)
    b.tile:SetPoint("CENTER", b.axis, "CENTER")
    b.tile:SetFrameLevel(b.health[1].bar:GetFrameLevel() + 4)
    b.across = b.tile.across
    b.radius = b.across / 2 * 0.9
    if opts.level then
        local badge = b.tile:CreateTexture(nil, "OVERLAY", nil, 2)
        badge:SetAtlas("UI-HUD-UnitFrame-SmallCircle")
        badge:SetSize(20, 20)
        badge:SetPoint("CENTER", b.tile, "CENTER", 0, -b.across / 2)
        b.level = b.tile:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        b.level:SetDrawLayer("OVERLAY", 3)
        b.level:SetPoint("CENTER", badge, "CENTER", 0, -0.5)
    end
    local function Words(size, flags)
        return IMF.Text(b.root, IMF.FONT_PLAIN, size, flags)
    end
    b.name = Words(opts.nameSize or 12)
    b.hpNum, b.hpPct = Words(11, "OUTLINE"), Words(11, "OUTLINE")
    b.ppNum, b.extra = Words(10, "OUTLINE"), Words(10, "OUTLINE")
    -- (a line under the experience: rested, what's left to the level)
    if opts.xp then
        b.more = Words(10, "OUTLINE")
        -- (never shown: words are measured on it, so a secret never is)
        b.ruler = Words(10, "OUTLINE")
        b.ruler:Hide()
    end
    for _, fs in ipairs({ b.extra, b.more }) do
        if fs.SetWordWrap then fs:SetWordWrap(false) end
    end
    return b
end

-- (a line laid along the side: one half used at a side, both in the middle;
-- `rel` lays it against another line, under it, or over it with `over`)
local function LayLine(b, halves, side, W, rel, gap, over)
    local len = W - b.across / 2 - b.radius
    for _, h in ipairs(halves) do h.holder:ClearAllPoints() end
    local function Against(h, other, left)
        local o = other.holder
        if over then
            if left then h.holder:SetPoint("BOTTOMRIGHT", o, "TOPRIGHT", 0, gap)
            else h.holder:SetPoint("BOTTOMLEFT", o, "TOPLEFT", 0, gap) end
        else
            if left then h.holder:SetPoint("TOPRIGHT", o, "BOTTOMRIGHT", 0, -gap)
            else h.holder:SetPoint("TOPLEFT", o, "BOTTOMLEFT", 0, -gap) end
        end
    end
    if side == "center" then
        for i, h in ipairs(halves) do
            h.holder:SetWidth(W / 2 - b.radius)
            h.used = true
            if rel then Against(h, rel[i], i == 1)
            else h.holder:SetPoint(i == 1 and "RIGHT" or "LEFT", b.axis, "CENTER", (i == 1 and -1 or 1) * b.radius, 0) end
        end
        return
    end
    local L, R = halves[1], halves[2]
    local use, skip = side == "left" and R or L, side == "left" and L or R
    skip.used, use.used = false, true
    use.holder:SetWidth(len)
    if rel then Against(use, side == "left" and rel[2] or rel[1], side ~= "left")
    elseif side == "left" then use.holder:SetPoint("LEFT", b.axis, "CENTER", b.radius, 0)
    else use.holder:SetPoint("RIGHT", b.axis, "CENTER", -b.radius, 0) end
end

-- Lays the block out; `top` is the room over the diamond (auras, the icon)
function Block:Layout(side, W, s, top, nameLift)
    local key = table.concat({ side, W, tostring(nameLift), tostring(s.font), tostring(s.outline), tostring(s.showPower),
        tostring(s.showXP), tostring(s.namePos), top or 0, tostring(s.showName), tostring(s.plate),
        tostring(s.plateAlpha), tostring(s.numberSize), tostring(s.textStyle), tostring(self:MoreLine(s)) }, "|")
    if self.key == key then return end
    self.key = key
    local a = self.across
    local lh = self.opts.lineH or 5
    local showPower = s.showPower or self.opts.pet
    local showXP = s.showXP and self.xp
    top = top or (self.opts.top or 12)
    self.axis:ClearAllPoints()
    local x = side == "left" and a / 2 or side == "right" and (W - a / 2) or W / 2
    self.axis:SetPoint("CENTER", self.root, "TOPLEFT", x, -(top + a / 2))
    LayLine(self, self.health, side, W)
    LayLine(self, self.power, side, W, self.health, 2)
    if self.xp then LayLine(self, self.xp, side, W, showPower and self.power or self.health, 2) end
    if self.cast then LayLine(self, self.cast, side, W, self.health, 3, true) end
    local file, outline = IMF.FontFile(s.font), s.outline or ""
    -- (the numbers' size: the setting where there is one, the power and
    -- experience a point smaller)
    local hs = math.max(9, math.min(20, s.numberSize or 11))
    local ps = hs - 1
    for _, fs in ipairs({ self.hpNum, self.hpPct }) do IMF.SetFont(fs, file, hs, "OUTLINE") end
    for _, fs in ipairs({ self.ppNum, self.extra, self.more }) do IMF.SetFont(fs, file, ps, "OUTLINE") end
    IMF.SetFont(self.name, file, self.opts.nameSize or 12, outline)
    -- the numbers near the diamond (or the left end), the percent at the far end
    local under = -(lh / 2 + 3 + (showPower and (self.opts.powerH or 2) + 2 or 0) + (showXP and (self.opts.xpH or 3) + 2 or 0))
    local function At(fs, point, xo, yo, justify)
        fs:ClearAllPoints()
        fs:SetPoint(point, self.axis, "CENTER", xo, yo)
        if justify then fs:SetJustifyH(justify) end
    end
    local r = self.radius + 2
    if side == "left" then
        At(self.hpNum, "TOPLEFT", r, under, "LEFT")
        At(self.hpPct, "TOPRIGHT", W - a / 2, under, "RIGHT")
    elseif side == "right" then
        At(self.hpNum, "TOPRIGHT", -r, under, "RIGHT")
        At(self.hpPct, "TOPLEFT", -(W - a / 2), under, "LEFT")
    else
        At(self.hpNum, "TOPLEFT", -W / 2, under, "LEFT")
        At(self.hpPct, "TOPRIGHT", W / 2, under, "RIGHT")
    end
    self.ppNum:ClearAllPoints()
    self.extra:ClearAllPoints()
    if side == "right" then
        self.ppNum:SetPoint("TOPRIGHT", self.hpNum, "BOTTOMRIGHT", 0, -2)
        self.extra:SetPoint("TOPLEFT", self.hpPct, "BOTTOMLEFT", 0, -2)
    else
        self.ppNum:SetPoint("TOPLEFT", self.hpNum, "BOTTOMLEFT", 0, -2)
        self.extra:SetPoint("TOPRIGHT", self.hpPct, "BOTTOMRIGHT", 0, -2)
    end
    -- (the experience's words never run into the diamond: in the middle
    -- they keep to their half. At a side the health has the first row alone,
    -- the experience shares the power's row and takes what that leaves
    -- (Refresh), and its second line has a whole row; too long, a shorter
    -- text is used. The rows are laid from the axis there: hung from the
    -- percent, empty while it's beside the numbers, the experience slid up
    -- over the health's words)
    self.lineW = side ~= "center" and self.xp and math.floor(W - a / 2 - r) or nil
    self.textW = self.lineW or math.floor(W / 2 - self.radius - 4)
    self.fontFile, self.hs, self.ps = file, hs, ps
    if self.lineW then
        local row2 = under - hs - 2
        if side == "left" then
            At(self.ppNum, "TOPLEFT", r, row2, "LEFT")
            At(self.extra, "TOPRIGHT", W - a / 2, row2, "RIGHT")
        else
            At(self.ppNum, "TOPRIGHT", -r, row2, "RIGHT")
            At(self.extra, "TOPLEFT", -(W - a / 2), row2, "LEFT")
        end
    end
    local moreLine = self:MoreLine(s)
    for _, fs in ipairs({ self.extra, self.more }) do fs:SetWidth(self.textW) end
    if self.more then
        self.more:ClearAllPoints()
        self.more:SetShown(moreLine)
        local row3 = under - hs - 2 - ps - 2
        if self.lineW and side == "left" then At(self.more, "TOPRIGHT", W - a / 2, row3, "RIGHT")
        elseif self.lineW then At(self.more, "TOPLEFT", -(W - a / 2), row3, "LEFT")
        else   -- (in the middle)
            self.more:SetPoint("TOPRIGHT", self.extra, "BOTTOMRIGHT", 0, -2)
            self.more:SetJustifyH("RIGHT")
        end
    end
    if side ~= "right" then self.extra:SetJustifyH("RIGHT") else self.extra:SetJustifyH("LEFT") end
    local moreH = moreLine and (ps + 2) or 0
    local words = -under + hs + ps + 5 + moreH
    -- the name: over the line (top) or under the numbers (bottom)
    local bottom = s.namePos == "bottom" and not self.opts.pet
    local nameH = (self.opts.nameSize or 12) + 4
    -- (in the middle the name sits between the columns, or under them all
    -- when the experience has its second line)
    local nameY = a / 2 + 12
    if moreLine then nameY = math.max(nameY, words) end
    if side == "center" then
        if bottom then At(self.name, "TOP", 0, -nameY, "CENTER")
        else At(self.name, "BOTTOM", 0, math.max(a / 2 + 2, nameLift or 0), "CENTER") end
    elseif bottom then
        self.name:ClearAllPoints()
        -- (under the experience's second line too, when it's there)
        if side == "left" then self.name:SetPoint("TOPLEFT", self.ppNum, "BOTTOMLEFT", 0, -3 - moreH)
        else self.name:SetPoint("TOPRIGHT", self.ppNum, "BOTTOMRIGHT", 0, -3 - moreH) end
    else
        if side == "left" then At(self.name, "BOTTOMLEFT", r, lh / 2 + 6, "LEFT")
        else At(self.name, "BOTTOMRIGHT", -r, lh / 2 + 6, "RIGHT") end
    end
    self.height = top + a / 2 + math.max(nameY, words) + (bottom and nameH or 0)
    if self.plate then
        -- (from over the health line, and the name when it's over it at a
        -- side, to under the words; down from the block's top)
        local axisY = top + a / 2
        local named = (s.showName or self.opts.pet) and true or false
        local plateTop = axisY - lh / 2 - 7
        if named and not bottom and side ~= "center" then plateTop = plateTop - nameH end
        local plateBottom = axisY - under + hs + ps + 6 + moreH
        if named and bottom then
            if side == "center" then plateBottom = math.max(plateBottom, axisY + nameY + nameH)
            else plateBottom = plateBottom + nameH + 3 end
        end
        plateBottom = plateBottom + 4
        local x1 = side == "left" and a / 2 or 0
        local x2 = side == "right" and (W - a / 2) or W
        self.plate:Place(s.plate or "band", math.max(0, math.min(1, s.plateAlpha or 0.6)), x1, x2,
            plateTop, plateBottom, side ~= "left", side ~= "right")
        self.height = math.max(self.height, plateBottom)
    end
    -- (its real size: anchored by a right edge, a block 10 wide drew itself
    -- over whatever was to its right)
    self.root:SetSize(W, self.height)
end

-- Whether the experience has its second line: it's showing, and there's
-- rested or what's left to say (set by Refresh; a change lays it out again).
-- The short words have none: the line's colour and paler stretch tell rested
function Block:MoreLine(s)
    return (self.more and s.textStyle ~= "short" and self.xpOn and s.showXP and (s.showRested or s.xpToGo)) and true or false
end

local Fit
local function Short(v)
    if not Number(v) then return v end
    if AbbreviateLargeNumbers then return AbbreviateLargeNumbers(v) end
    if v >= 1e6 then return ("%.1fM"):format(v / 1e6) end
    if v >= 1e4 then return ("%.1fK"):format(v / 1e3) end
    return tostring(v)
end
-- (`short`: the value alone)
local function Numbers(fs, value, max, label, short)
    if short then
        if not Try(fs.SetFormattedText, fs, label and (label .. " %s") or "%s", Short(value)) then fs:SetText("") end
        return
    end
    local fmt = label and (label .. " %s / %s") or "%s / %s"
    if not Try(fs.SetFormattedText, fs, fmt, Short(value), Short(max)) then fs:SetText("") end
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

-- The health's words: the numbers, and the percent beside them ("numbers")
-- or at the line's far end ("end"); one string when together (the values
-- can be secret: SetFormattedText takes them as they are)
-- (`tight`: no room for the percent at the far end, it goes beside them)
local function HealthText(self, unit, value, max, s, label, short, tight)
    local pct
    local curve = CurveConstants and CurveConstants.ScaleTo100
    if curve and UnitHealthPercent then
        local ok, v = pcall(UnitHealthPercent, unit, true, curve)
        if ok then pct = v end
    end
    if pct == nil and Number(value) and Number(max) and max > 0 then pct = value / max * 100 end
    local together = tight or s.hpPctPos ~= "end"
    if s.healthNumbers and together and s.healthPercent and pct ~= nil then
        local lead, ok = label and (label .. " ") or "", nil
        if short then ok = Try(self.hpNum.SetFormattedText, self.hpNum, lead .. "%s  %.0f%%", Short(value), pct)
        else ok = Try(self.hpNum.SetFormattedText, self.hpNum, lead .. "%s / %s   %.0f%%", Short(value), Short(max), pct) end
        if ok then
            self.hpPct:SetText("")
            return
        end
    end
    if s.healthNumbers then Numbers(self.hpNum, value, max, label, short)
    elseif together and s.healthPercent then
        -- (no numbers: the percent takes their place, by the diamond)
        if not (pct ~= nil and Try(self.hpNum.SetFormattedText, self.hpNum, "%.0f%%", pct)) then self.hpNum:SetText("") end
        self.hpPct:SetText("")
        return
    else self.hpNum:SetText("") end
    if s.healthPercent and not together then Percent(self.hpPct, unit) else self.hpPct:SetText("") end
end

-- The experience's words, longest first: Fit shows the first that fits
function P.XPTexts(s, cur, top)
    local pct = math.floor(cur / top * 100)
    local both = ("XP %s / %s (%d%%)"):format(Short(cur), Short(top), pct)
    local numbers = ("XP %s / %s"):format(Short(cur), Short(top))
    local percent = ("XP %d%%"):format(pct)
    if s.textStyle == "short" then return { percent } end
    if s.xpText == "numbers" then return { numbers, percent } end
    if s.xpText == "percent" then return { percent } end
    return { both, numbers, percent }
end

-- Its second line: "+3,200 rested (14%)  ·  12,769 to level" (each part a
-- setting; rested as a share of the level); shorter forms after it
-- Where the rested stretch ends: past what you have, never past the level
function P.RestedTo(cur, top, rested)
    if not (Number(rested) and rested > 0) then return 0 end
    return math.min(top, cur + rested)
end

function P.MoreTexts(s, cur, top, rested)
    local r = s.showRested and rested > 0 and ("+%s rested"):format(Short(rested)) or nil
    local rPct = r and ("%s (%d%%)"):format(r, math.floor(rested / top * 100 + 0.5)) or nil
    local go = s.xpToGo and top > cur and ("%s to level"):format(Short(top - cur)) or nil
    local DOT = "  \194\183  "
    if r and go then return { rPct .. DOT .. go, r .. DOT .. go, r } end
    if r then return { rPct, r } end
    return { go or "" }
end

-- (the first text that fits the width; the last whatever its size)
Fit = function(fs, width, texts)
    for i, text in ipairs(texts) do
        fs:SetText(text)
        if i == #texts or not width or width <= 0 then return text end
        local measure = fs.GetUnboundedStringWidth or fs.GetStringWidth
        local ok, w = pcall(measure, fs)
        if not (ok and Number(w)) or w <= width then return text end
    end
end

-- (the short words keep to the two letters: "HP", never "Health")
local function Label(s, short, long, brief)
    if s.numberLabels == "short" or (brief and s.numberLabels == "long") then return short end
    if s.numberLabels == "long" then return long end
    return nil
end

-- How wide a text would be at a size (nil when it can't be told)
function Block:Measure(text, size)
    IMF.SetFont(self.ruler, self.fontFile, size, "OUTLINE")
    self.ruler:SetText(text)
    local ok, w = pcall(self.ruler.GetUnboundedStringWidth or self.ruler.GetStringWidth, self.ruler)
    return ok and Number(w) and w or nil
end

-- Whether a value's words ("HP 814 / 814") are cut to the value alone: asked
-- for (textStyle "short"), or at a side where the whole wouldn't leave `rest`
-- (a text on the same row) its room. Judged at the fullest the value can be,
-- so it doesn't flip as it changes; while the most is secret, as it last was.
-- Also the width it may take, and whether even the value alone leaves `rest`
-- no room.
local ROW_GAP = 10
function Block:Brief(key, s, max, label, short, rest, size)
    if not self.lineW then return s.textStyle == "short" end
    self.brief = self.brief or {}
    local last = self.brief[key] or { short = s.textStyle == "short", width = self.lineW * 0.45 }
    if not Number(max) then return s.textStyle == "short" or last.short, last.width, last.tight end
    local most = tostring(Short(max))
    local id = table.concat({ most, tostring(label), tostring(short), rest, size, self.lineW,
        tostring(self.fontFile), tostring(s.textStyle) }, "|")
    if last.id == id then return last.short, last.width, last.tight end
    local lead, brief = label and (label .. " ") or "", s.textStyle == "short"
    local width = self:Measure(lead .. most .. " / " .. most, size) or last.width
    local others = ROW_GAP + (self:Measure(rest, size) or 0)
    if not brief and width + others > self.lineW then brief = true end
    if brief then width = self:Measure((short and (short .. " ") or "") .. most, size) or last.width end
    local tight = width + others > self.lineW
    self.brief[key] = { id = id, short = brief, width = width, tight = tight }
    return brief, width, tight
end

function Block:Refresh(unit, s)
    local pet = self.opts.pet
    local r, g, b = IMF.ClassColor(unit)
    if not r or pet then r, g, b = 0.3, 0.85, 0.35 end
    local dead = Flag(UnitIsDeadOrGhost, unit)
    if dead then r, g, b = 0.5, 0.5, 0.5 end
    ColorLine(self.health, r, g, b)
    local value, max = UnitHealth(unit), UnitHealthMax(unit)
    if not (Both(self.health, "SetMinMaxValues", 0, max) and Both(self.health, "SetValue", value)) then
        Both(self.health, "SetMinMaxValues", 0, 1)
        Both(self.health, "SetValue", 0)
    end
    ShowLine(self.health, true)
    if dead then
        self.hpNum:SetText(DEAD or "Dead")
        self.hpPct:SetText("")
    elseif pet then
        self.hpNum:SetText("")
        if s.healthPercent then Percent(self.hpPct, unit) else self.hpPct:SetText("") end
    else
        local short, _, tight = self:Brief("health", s, max, Label(s, "HP", "Health"), Label(s, "HP", "Health", true),
            s.healthPercent and "100%" or "", self.hs)
        HealthText(self, unit, value, max, s, Label(s, "HP", "Health", short), short, tight)
        self.hpNum:SetTextColor(r, g, b)
    end
    -- power
    local hasPower = false
    local powerW = 0   -- (at a side: what its words take of the row)
    if s.showPower or pet then
        local ok, token = pcall(function()
            local _, t = UnitPowerType(unit)
            if Secret(t) then return nil end
            return t
        end)
        local pmax = UnitPowerMax(unit)
        if not (Number(pmax) and pmax <= 0) then
            local c = (ok and token and POWER_COLORS[token]) or POWER_COLORS.MANA
            local pv = UnitPower(unit)
            if Both(self.power, "SetMinMaxValues", 0, pmax) and Both(self.power, "SetValue", pv) then
                hasPower = true
                ColorLine(self.power, c[1], c[2], c[3])
                if s.powerNumbers and not pet then
                    local names = ok and token and POWER_LABEL[token] or POWER_LABEL.MANA
                    local short, width = self:Brief("power", s, pmax, Label(s, names[1], names[2]),
                        Label(s, names[1], names[2], true), s.showXP and self.xp and "XP 100%" or "", self.ps)
                    powerW = width or 0
                    Numbers(self.ppNum, pv, pmax, Label(s, names[1], names[2], short), short)
                    self.ppNum:SetTextColor(c[1], c[2], c[3])
                else
                    self.ppNum:SetText("")
                end
            end
        end
    end
    ShowLine(self.power, hasPower)
    if not hasPower then self.ppNum:SetText("") end
    -- experience (yours, not at the top level): purple, the rested colour
    -- while rested, notched in tenths, the bonus a paler stretch after it
    if self.xp then
        local cur, top = UnitXP and UnitXP(unit), UnitXPMax and UnitXPMax(unit)
        local on = s.showXP and Number(cur) and Number(top) and top > 0
            and not (IsXPUserDisabled and IsXPUserDisabled())
        ShowLine(self.xp, on)
        if on then
            Both(self.xp, "SetMinMaxValues", 0, top)
            Both(self.xp, "SetValue", cur)
            local rested = GetXPExhaustion and GetXPExhaustion()
            local isRested = Number(rested) and rested > 0
            local c = isRested and P.RestedColor(s.restedColor) or XP
            ColorLine(self.xp, c[1], c[2], c[3])
            local upTo = P.RestedTo(cur, top, (s.showRested and isRested) and rested or 0)
            for _, h in ipairs(self.xp) do
                if h.rested then
                    Try(h.rested.SetStatusBarColor, h.rested, c[1], c[2], c[3], RESTED_ALPHA)
                    Try(h.rested.SetMinMaxValues, h.rested, 0, top)
                    Try(h.rested.SetValue, h.rested, upTo)
                end
            end
            local texts, room = P.XPTexts(s, cur, top), self.textW
            if self.lineW then
                -- (at a side: what the power's words leave; no room for even
                -- the percent, none: the line still shows it)
                room = math.max(1, self.lineW - (powerW > 0 and powerW + ROW_GAP or 0))
                self.extra:SetWidth(room)
                texts[#texts + 1] = ""
            end
            Fit(self.extra, room, texts)
            self.extra:SetTextColor(c[1], c[2], c[3])
            Fit(self.more, self.textW, P.MoreTexts(s, cur, top, isRested and rested or 0))
            self.more:SetTextColor(c[1], c[2], c[3])
        else
            self.extra:SetText("")
            self.more:SetText("")
        end
        self.xpOn = on and true or false
    end
    -- the diamond
    pcall(SetPortraitTexture, self.tile.face, unit)
    self.tile.face:SetTexCoord(0, 1, 0, 1)
    if self.level then
        local ok, l = pcall(UnitLevel, unit)
        self.level:SetText(ok and Number(l) and l > 0 and l or "")
        self.level:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    end
    local state = (Flag(UnitAffectingCombat, unit) and STATE.combat)
        or (not pet and not self.opts.party and IsResting and IsResting() and STATE.resting) or nil
    local c = state or GOLD
    self.tile.rim:SetVertexColor(c[1], c[2], c[3], state and 1 or 0.55)
    -- the name
    if s.showName or pet then
        Try(self.name.SetText, self.name, IMF.DisplayName(unit, pet and "first" or s.nameFormat))
        self.name:SetTextColor(r, g, b)
    else
        self.name:SetText("")
    end
end

-- (for the party frames: the same pieces)
IMF.UnitBlock = Block

local you = Block.New(frame, 30, { lineH = 5, powerH = 3, xp = true, level = true, nameSize = 13, cast = true,
    plate = true })
local pet = Block.New(frame, 20, { lineH = 3, powerH = 2, nameSize = 11, pet = true, top = 14 })

IMF.Movable(frame, "player", "You")

-- (your pet's own place, when it's free: dragged like the rest)
local petHolder = CreateFrame("Frame", "ImmersedForeverPet", UIParent)
petHolder:SetSize(200, 40)
petHolder:SetFrameStrata("LOW")
petHolder:Hide()
-- (moved: it leaves the corner, or your side, for where you put it)
IMF.Movable(petHolder, "pet", "Your pet", { moved = function() IMF.DB("player").petAt = "free" end })
frame:HookScript("OnHide", function() petHolder:Hide() end)
-- (1.8.0: "beside you" drew over you; the corner, larger, once)
IMF.OnLogin(function()
    local s = _G.ImmersedForeverDB and _G.ImmersedForeverDB.player
    if not s or s.pet18 then return end
    s.pet18 = true
    if s.petAt == nil or s.petAt == "side" then s.petAt = "corner" end
    if s.petWidth == nil or s.petWidth == 200 then s.petWidth = 240 end
end)

---------------------------------------------------------------------------
-- Flair: the heartbeat (the rim beating red when your health runs low) and
-- the z's of rest
---------------------------------------------------------------------------
-- (under 30% health: 1, else 0, read through a curve so a secret works too)
local lowCurve
pcall(function()
    local c = C_CurveUtil.CreateCurve()
    c:SetType(Enum.LuaCurveType.Linear)
    c:AddPoint(0, 1)
    c:AddPoint(0.29, 1)
    c:AddPoint(0.31, 0)
    c:AddPoint(1, 0)
    lowCurve = c
end)

-- A heartbeat for a diamond: a red glow behind it, beating, shown while the
-- unit's health is low (yours, your pet's, a party member's)
function IMF.LowHealthGlow(tile, size)
    local beat = CreateFrame("Frame", nil, tile)
    beat:SetAllPoints()
    beat:SetFrameLevel(math.max(0, tile:GetFrameLevel() - 1))
    -- (a soft glow: three diamonds, each larger and fainter, behind the
    -- portrait; the holder carries what the health says, the pulse rides
    -- on a frame of its own so the two never fight)
    local pulse = CreateFrame("Frame", nil, beat)
    pulse:SetAllPoints()
    local glow = beat   -- (on/off: the holder's alpha)
    local layers = {}
    for i, k in ipairs({ { 1.35, 0.55 }, { 1.65, 0.3 }, { 2.0, 0.15 } }) do
        local t = pulse:CreateTexture(nil, "BACKGROUND", nil, -i)
        t:SetTexture(IMF.DIAMOND)
        t:SetPoint("CENTER")
        t:SetSize(size * k[1], size * k[1])
        t:SetBlendMode("ADD")
        t:SetVertexColor(1, 0.12, 0.08, k[2])
        layers[i] = t
    end
    beat:SetAlpha(0)
    -- (a slow breath: in and out, eased, with the glow swelling a little)
    local g = pulse:CreateAnimationGroup()
    local up = g:CreateAnimation("Alpha")
    up:SetFromAlpha(0.35)
    up:SetToAlpha(1)
    up:SetDuration(0.55)
    up:SetOrder(1)
    up:SetSmoothing("IN_OUT")
    local grow = g:CreateAnimation("Scale")
    if grow.SetScaleFrom then
        grow:SetScaleFrom(1, 1)
        grow:SetScaleTo(1.12, 1.12)
    else
        grow:SetScale(1.12, 1.12)
    end
    grow:SetDuration(0.55)
    grow:SetOrder(1)
    grow:SetSmoothing("IN_OUT")
    local down = g:CreateAnimation("Alpha")
    down:SetFromAlpha(1)
    down:SetToAlpha(0.35)
    down:SetDuration(0.75)
    down:SetOrder(2)
    down:SetSmoothing("IN_OUT")
    local shrink = g:CreateAnimation("Scale")
    if shrink.SetScaleFrom then
        shrink:SetScaleFrom(1.12, 1.12)
        shrink:SetScaleTo(1, 1)
    else
        shrink:SetScale(1 / 1.12, 1 / 1.12)
    end
    shrink:SetDuration(0.75)
    shrink:SetOrder(2)
    shrink:SetSmoothing("IN_OUT")
    g:SetLooping("REPEAT")
    g:Play()
    local hb = { glow = glow }
    -- (on: the setting; the unit dead or gone: no beat)
    function hb:Update(unit, on)
        if not on or not Flag(UnitExists, unit) or Flag(UnitIsDeadOrGhost, unit) then
            glow:SetAlpha(0)
            return
        end
        if lowCurve and UnitHealthPercent then
            local ok, v = pcall(UnitHealthPercent, unit, true, lowCurve)
            if ok and Try(glow.SetAlpha, glow, v) then return end
        end
        local v, m = UnitHealth(unit), UnitHealthMax(unit)
        glow:SetAlpha((Number(v) and Number(m) and m > 0 and v / m < 0.3) and 0.85 or 0)
    end
    return hb
end

local youBeat = IMF.LowHealthGlow(you.tile, 30)
local petBeat = IMF.LowHealthGlow(pet.tile, 20)
local function Heartbeat(s)
    youBeat:Update("player", s.heartbeat)
    petBeat:Update("pet", s.heartbeat and s.showPet)
end

-- (the z's: moved by hand each frame, each on its own phase, so nothing
-- snaps back between steps; in the frame's plain font with an outline)
local zzz = CreateFrame("Frame", nil, you.tile)
zzz:SetSize(1, 1)
zzz:SetPoint("CENTER", you.tile, "TOPRIGHT", 0, 0)
zzz:Hide()
local Z_LIFE, Z_RISE_X, Z_RISE_Y = 2.4, 14, 24
local zs = {}
for i = 1, 3 do
    local z = IMF.Text(zzz, IMF.FONT_PLAIN, 9 + i * 2, "OUTLINE")
    z:SetText(i == 3 and "Z" or "z")
    z:SetTextColor(STATE.resting[1], STATE.resting[2], STATE.resting[3])
    zs[i] = { fs = z, offset = (i - 1) * Z_LIFE / 3 }
end
local zClock = 0
local function ZzzTick(elapsed)
    if not zzz:IsShown() then return end
    zClock = zClock + elapsed
    for _, z in ipairs(zs) do
        local t = ((zClock + z.offset) % Z_LIFE) / Z_LIFE
        local a = math.min(1, t / 0.2) * math.min(1, (1 - t) / 0.35)
        z.fs:ClearAllPoints()
        z.fs:SetPoint("CENTER", zzz, "CENTER", Z_RISE_X * t + 2 * math.sin(t * 6.28), Z_RISE_Y * t)
        z.fs:SetAlpha(0.9 * a)
    end
end

-- (bubbles under water, the z's way: each rising on its own phase, wobbling,
-- swelling a little as it goes; a round with a bright fleck, cut by a mask)
local bubbles = CreateFrame("Frame", nil, you.tile)
bubbles:SetSize(1, 1)
bubbles:SetPoint("CENTER", you.tile, "TOP", 0, -4)
bubbles:Hide()
local B_LIFE, B_RISE = 2.2, 34
local bs = {}
for i = 1, 6 do
    local size = 4 + (i % 3) * 2
    local b = bubbles:CreateTexture(nil, "OVERLAY")
    b:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    b:SetSize(size, size)
    b:SetVertexColor(0.55, 0.8, 1)
    local fleck = bubbles:CreateTexture(nil, "OVERLAY", nil, 1)
    fleck:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    fleck:SetSize(size * 0.35, size * 0.35)
    fleck:SetVertexColor(1, 1, 1)
    fleck:SetPoint("CENTER", b, "CENTER", -size * 0.18, size * 0.18)
    bs[i] = { tex = b, fleck = fleck, size = size, x = ((i * 37) % 22) - 11, offset = (i - 1) * B_LIFE / 6,
        wobble = 1.5 + (i % 2) }
end
local bClock = 0
local function BubbleTick(elapsed)
    if not bubbles:IsShown() then return end
    bClock = bClock + elapsed
    for _, b in ipairs(bs) do
        local t = ((bClock + b.offset) % B_LIFE) / B_LIFE
        local a = math.min(1, t / 0.15) * math.min(1, (1 - t) / 0.3)
        local grow = 0.7 + 0.5 * t
        b.tex:SetSize(b.size * grow, b.size * grow)
        b.tex:ClearAllPoints()
        b.tex:SetPoint("CENTER", bubbles, "CENTER", b.x + b.wobble * math.sin(t * 12 + b.offset * 5), B_RISE * t)
        b.tex:SetAlpha(0.55 * a)
        b.fleck:SetAlpha(0.8 * a)
    end
end

---------------------------------------------------------------------------
-- Your casts on the frame
---------------------------------------------------------------------------
local icon = Diamond(frame, 22)
icon:SetFrameLevel(you.tile:GetFrameLevel() + 2)
icon:SetAlpha(0)
local spell = IMF.Text(frame, IMF.FONT, 13)
-- (the time drawn on the icon's own frame, so the icon never covers it)
local timer = IMF.Text(icon, IMF.FONT_PLAIN, 12, "OUTLINE")
local cs = { kind = nil, hold = nil, fade = nil, endMs = nil, rise = 0, demo = nil }

local function Casting()
    local d = cs.demo
    if d then
        if GetTime() * 1000 < d.endMs then return "cast", d.text, d.icon, d.startMs, d.endMs, false end
        cs.demo = nil
    end
    local cname, text, texture, startMs, endMs, _, _, notInterruptible = UnitCastingInfo("player")
    if Secret(cname) or cname ~= nil then return "cast", text, texture, startMs, endMs, notInterruptible end
    local chname, ctext, ctexture, cstart, cend, _, cnot = UnitChannelInfo("player")
    if Secret(chname) or chname ~= nil then return "channel", ctext, ctexture, cstart, cend, cnot end
end

local function CastStart()
    if not IMF.CastInFrame() then return false end
    local k, text, texture, startMs, endMs, notInterruptible = Casting()
    if not k then return false end
    if not Both(you.cast, "SetMinMaxValues", startMs, endMs) then return false end
    Both(you.cast, "SetValue", GetTime() * 1000)
    local c = CAST_COLORS[k]
    ColorLine(you.cast, c[1], c[2], c[3])
    for _, h in ipairs(you.cast) do
        if not Try(h.shield.SetAlphaFromBoolean, h.shield, notInterruptible, 0.7, 0) then h.shield:SetAlpha(0) end
    end
    ShowLine(you.cast, true)
    if not Try(icon.face.SetTexture, icon.face, texture) then icon.face:SetTexture(nil) end
    icon.face:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon.rim:SetVertexColor(c[1], c[2], c[3])
    if not Try(spell.SetText, spell, text) then spell:SetText("") end
    spell:SetTextColor(c[1], c[2], c[3])
    cs.kind, cs.hold, cs.fade = k, nil, nil
    cs.endMs = Number(endMs) and endMs or nil
    return true
end

local function CastEnd(interrupted)
    if interrupted then
        local c = CAST_COLORS.interrupted
        Both(you.cast, "SetMinMaxValues", 0, 1)
        Both(you.cast, "SetValue", 1)
        ColorLine(you.cast, c[1], c[2], c[3])
        for _, h in ipairs(you.cast) do h.shield:SetAlpha(0) end
        icon.rim:SetVertexColor(c[1], c[2], c[3])
        spell:SetText(INTERRUPTED or "Interrupted")
        spell:SetTextColor(c[1], c[2], c[3])
        cs.kind, cs.hold, cs.fade = nil, GetTime() + CAST_HOLD, nil
    else
        if cs.kind == "cast" then
            Both(you.cast, "SetMinMaxValues", 0, 1)
            Both(you.cast, "SetValue", 1)
        end
        cs.kind, cs.hold, cs.fade = nil, nil, CAST_FADE
    end
    timer:SetText("")
end

local function PlaceCast(side)
    local a = you.across
    icon:ClearAllPoints()
    icon:SetPoint("CENTER", you.axis, "CENTER", 0, cs.rise * (a / 2 + RISE))
    icon:SetAlpha(cs.rise)
    spell:ClearAllPoints()
    timer:ClearAllPoints()
    local bar = IMF.GamepadBar
    if bar and bar.docked and side == "center" then
        -- (the gamepad bar docked over the frame: the icon rises into the gap
        -- between its diamonds; its name over it, its time under it)
        spell:SetPoint("BOTTOM", icon, "TOP", 0, 4)
        timer:SetPoint("TOP", icon, "BOTTOM", 0, -2)
    elseif side == "right" then
        spell:SetPoint("RIGHT", icon, "LEFT", -12, 0)
        timer:SetPoint("LEFT", icon, "RIGHT", 10, 0)
    else
        spell:SetPoint("LEFT", icon, "RIGHT", 12, 0)
        timer:SetPoint("RIGHT", icon, "LEFT", -10, 0)
    end
    spell:SetAlpha(cs.rise)
    timer:SetAlpha(1)   -- (on the icon: it fades with it)
end

local function CastTick(elapsed, side)
    local alpha = 1
    if cs.kind then
        local now = GetTime() * 1000
        Both(you.cast, "SetValue", now)
        if cs.endMs then timer:SetFormattedText("%.1f", math.max(0, (cs.endMs - now) / 1000)) else timer:SetText("") end
        if cs.demo and not Casting() then CastEnd(false) end
    elseif cs.hold then
        if GetTime() > cs.hold then cs.hold, cs.fade = nil, CAST_FADE end
    elseif cs.fade then
        cs.fade = cs.fade - elapsed
        alpha = math.max(0, cs.fade / CAST_FADE)
        if cs.fade <= 0 then
            cs.fade = nil
            ShowLine(you.cast, false)
        end
    end
    local goal = (cs.kind or cs.hold or cs.fade) and 1 or 0
    cs.rise = cs.rise + (goal - cs.rise) * math.min(1, elapsed * 10)
    if math.abs(cs.rise - goal) < 0.01 then cs.rise = goal end
    for _, h in ipairs(you.cast) do h.holder:SetAlpha(alpha) end
    PlaceCast(side)
    -- (your name steps aside while the spell's name is up)
    you.name:SetAlpha(1 - cs.rise)
end

local castEvents = CreateFrame("Frame")
for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTIBLE",
    "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" }) do
    pcall(castEvents.RegisterUnitEvent, castEvents, e, "player")
end

---------------------------------------------------------------------------
-- Your buffs and debuffs
-- * in the middle: one side each over the line (buffs left, debuffs right,
--   or swapped);
-- * at a side: both rows over the frame or under it, debuffs or buffs nearer.
---------------------------------------------------------------------------
local debuffs, buffs

-- How many icons a kind shows: so many per line, so many lines (as the
-- game's own buff frame: icons per row and rows), past that they're left out
function P.AuraCount(s)
    local per = math.max(1, math.floor(s.auraPerLine or 8))
    local rows = math.max(1, math.floor(s.auraRows or 2))
    return math.min(40, per * rows)
end

-- The room a kind's whole stack takes (every icon there), width and height
function P.AuraExtent(s, axis)
    local n = P.AuraCount(s)
    local per = math.max(1, math.floor(s.auraPerLine or 8))
    local step = s.auraSize + s.auraSpacing
    local along, lines = math.min(n, per), math.ceil(n / per)
    local a, b = along * step - s.auraSpacing, lines * step - s.auraSpacing
    if axis == "vertical" then return b, a end
    return a, b
end

-- Where icon i (from 1) of a stack sits, from its corner: x right, y up
-- (the flow the game's container uses: along the axis, then the next line)
function P.AuraSpot(i, axis, gx, gy, perLine, size, spacing)
    local per = math.max(1, math.floor(perLine or 8))
    local along, line = (i - 1) % per, math.floor((i - 1) / per)
    local step = size + (spacing or 2)
    local x, y
    if axis == "vertical" then x, y = line * step, along * step
    else x, y = along * step, line * step end
    if gx == "left" then x = -x - size end
    if gy == "down" then y = -y - size end
    return x, y
end

local function Rows(s)
    local size = s.auraSize
    local max = P.AuraCount(s)
    local function Stale(row)
        return row == nil or (row and (row.size ~= size or row.spacing ~= s.auraSpacing or row.max ~= max))
    end
    if s.debuffs and Stale(debuffs) then
        if debuffs then debuffs:Hide() end
        debuffs = IMF.AuraRow(frame, "HARMFUL", size, max, s.auraSpacing) or false
        if debuffs then debuffs.size, debuffs.spacing, debuffs.max = size, s.auraSpacing, max end
        frame.auraKey = nil
    end
    if s.buffs and Stale(buffs) then
        if buffs then buffs:Hide() end
        buffs = IMF.AuraRow(frame, "HELPFUL", size, max, s.auraSpacing) or false
        if buffs then buffs.size, buffs.spacing, buffs.max = size, s.auraSpacing, max end
        frame.auraKey = nil
    end
end

-- (the kinds that show, nearest first: "buff" / "debuff")
local function Kinds(s)
    local list = {}
    local near, far = "debuff", "buff"
    if s.auraOrder == "buffsNear" then near, far = "buff", "debuff" end
    for _, k in ipairs({ near, far }) do
        if s[k .. "s"] then list[#list + 1] = k end
    end
    return list
end

-- (a kind's stack height, every icon there)
local function StackH(s, k)
    local _, h = P.AuraExtent(s, s[k .. "Axis"] or "horizontal")
    return h
end

-- (in the middle with the name over the diamond: once the stacks take
-- more than one line, the name goes over them, so they never run into it;
-- how high its foot sits over the diamond's centre, or nil)
local NAME_SIZE = 13
local function NameLift(s, side)
    if side ~= "center" or not s.showName or s.namePos == "bottom" then return nil end
    local h = 0
    for _, k in ipairs(Kinds(s)) do h = math.max(h, StackH(s, k)) end
    if h <= s.auraSize then return nil end
    return 9 + h + 3
end

-- (the room the auras take over the diamond, for the layout; in the middle
-- the stacks start on the line, 9 over the diamond's centre)
local function AuraRoom(s, side, across)
    local kinds = Kinds(s)
    if #kinds == 0 then return 0 end
    if side == "center" then
        local h = 0
        for _, k in ipairs(kinds) do h = math.max(h, StackH(s, k)) end
        local room = h + 9 - (across or 0) / 2 + 4
        -- (the name over the diamond sits over the stacks once they wrap)
        if NameLift(s, side) then room = room + (NAME_SIZE + 4) end
        return math.max(s.auraSize + 10, room)
    end
    if s.auraAt == "bottom" then return 0 end
    local h = 6
    for _, k in ipairs(kinds) do h = h + StackH(s, k) + s.auraSpacing + 2 end
    return h
end

-- (under the frame at a side: the room both stacks take)
local function AuraUnder(s)
    local h = 0
    for _, k in ipairs(Kinds(s)) do h = h + StackH(s, k) + 4 end
    return h
end

-- (which way a row grows: "auto" away from the diamond, and away from the
-- frame vertically: up when over it, down when under it)
-- (buffs and debuffs each have their own: "toward" grows in to the diamond)
local FLIP = { left = "right", right = "left", up = "down", down = "up" }
local function Grow(s, k, awayX, awayY)
    local wantX, wantY = s[k .. "GrowX"] or "auto", s[k .. "GrowY"] or "auto"
    local gx = (wantX == "auto" and awayX) or (wantX == "toward" and FLIP[awayX]) or wantX
    local gy = (wantY == "auto" and awayY) or (wantY == "toward" and FLIP[awayY]) or wantY
    return gx, gy
end

-- The preview while the layout is unlocked: every place of each kind
-- filled with a stand-in icon (buffs gold-edged, debuffs red), laid out as
-- the real ones flow, so you see how far they stack before you play
local PREVIEW_ICON = { buff = "Interface\\Icons\\Spell_Holy_WordFortitude",
    debuff = "Interface\\Icons\\Spell_Shadow_ShadowWordPain" }
local PREVIEW_EDGE = { buff = { 0.85, 0.7, 0.3 }, debuff = { 0.8, 0.1, 0.1 } }
local previews = {}
local function Preview(k)
    local p = previews[k]
    if p then return p end
    p = CreateFrame("Frame", nil, frame)
    p:SetSize(1, 1)
    p:SetFrameLevel(frame:GetFrameLevel() + 5)
    p.icons = {}
    p:Hide()
    previews[k] = p
    return p
end
local function PreviewIcon(p, k, i)
    local ic = p.icons[i]
    if ic then return ic end
    ic = CreateFrame("Frame", nil, p)
    ic.edge = ic:CreateTexture(nil, "BACKGROUND")
    ic.edge:SetAllPoints()
    local c = PREVIEW_EDGE[k]
    ic.edge:SetColorTexture(c[1], c[2], c[3], 0.9)
    ic.tex = ic:CreateTexture(nil, "ARTWORK")
    ic.tex:SetPoint("TOPLEFT", 1, -1)
    ic.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    ic.tex:SetTexture(PREVIEW_ICON[k])
    ic.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ic.num = ic:CreateFontString(nil, "OVERLAY")
    IMF.SetFont(ic.num, IMF.FontFile("friz"), 10, "OUTLINE")
    ic.num:SetPoint("BOTTOMRIGHT", -1, 1)
    ic.num:SetText(tostring(i))
    p.icons[i] = ic
    return ic
end
local function FillPreview(p, s, k, gx, gy)
    local n = P.AuraCount(s)
    local axis = s[k .. "Axis"] or "horizontal"
    for i = 1, math.max(n, #p.icons) do
        local ic = i <= n and PreviewIcon(p, k, i) or p.icons[i]
        if i <= n then
            local x, y = P.AuraSpot(i, axis, gx, gy, s.auraPerLine, s.auraSize, s.auraSpacing)
            ic:SetSize(s.auraSize, s.auraSize)
            ic:ClearAllPoints()
            ic:SetPoint("BOTTOMLEFT", p, "CENTER", x, y)
            ic:Show()
        else
            ic:Hide()
        end
    end
end

-- (whether the stand-ins show instead of your real buffs)
function P.Previewing() return IMF.unlocked and true or false end

-- (a kind's real row, or nil)
local function RowOf(k)
    local row
    if k == "buff" then row = buffs else row = debuffs end
    return row or nil
end

local function Anchor(s, k, gx, gy, x, y)
    local axis = s[k .. "Axis"] or "horizontal"
    local row = RowOf(k)
    local corner = IMF.AuraFlow(row, axis, gx, gy, s.auraPerLine, s.auraSize, s.auraSpacing)
    if row then
        row:ClearAllPoints()
        row:SetPoint(corner, frame, "TOPLEFT", x, y)
    end
    -- (the preview: its centre on the same corner, the icons laid from it)
    local p = Preview(k)
    p:ClearAllPoints()
    p:SetPoint("CENTER", frame, "TOPLEFT", x, y)
    FillPreview(p, s, k, gx, gy)
end

local function PlaceAuras(s, side, W, blockH, top)
    local key = table.concat({ side, W, s.auraSize, tostring(debuffs), tostring(buffs), tostring(s.debuffs),
        tostring(s.buffs), tostring(s.auraSides), tostring(s.auraAt), tostring(s.auraOrder), blockH, top,
        tostring(s.buffAxis), tostring(s.buffGrowX), tostring(s.buffGrowY), tostring(s.debuffAxis),
        tostring(s.debuffGrowX), tostring(s.debuffGrowY), s.auraSpacing, s.auraPerLine, P.AuraCount(s) }, "|")
    if frame.auraKey == key then return end
    frame.auraKey = key
    local gap = s.auraSpacing + 2
    if side == "center" then
        -- (each side on its half of the line, growing outward from the diamond)
        local leftK, rightK = "buff", "debuff"
        if s.auraSides == "debuffsLeft" then leftK, rightK = "debuff", "buff" end
        local y = -(top + you.across / 2) + 9
        local gx, gy = Grow(s, leftK, "left", "up")
        Anchor(s, leftK, gx, gy, gx == "left" and (W / 2 - you.radius - 4) or 0, y)
        gx, gy = Grow(s, rightK, "right", "up")
        Anchor(s, rightK, gx, gy, gx == "right" and (W / 2 + you.radius + 4) or W, y)
        return
    end
    -- (at a side: from the diamond's side of the frame, growing away from
    -- it, each stack past the one nearer the frame)
    local awayX = side == "left" and "right" or "left"
    local x = side == "left" and (you.across + 4) or (W - you.across - 4)
    local used = 0
    for _, k in ipairs(Kinds(s)) do
        if s.auraAt == "bottom" then
            local gx, gy = Grow(s, k, awayX, "down")
            local y0 = -(blockH + 2 + used)
            Anchor(s, k, gx, gy, x, gy == "down" and y0 or (y0 - StackH(s, k)))
        else
            local gx, gy = Grow(s, k, awayX, "up")
            local y0 = -top + 4 + used
            Anchor(s, k, gx, gy, x, gy == "up" and y0 or (y0 + StackH(s, k)))
        end
        used = used + StackH(s, k) + gap
    end
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
local function Side(s)
    if s.align == "left" or s.align == "right" or s.align == "center" then return s.align end
    if (s.x or 0) < -80 then return "left" end
    if (s.x or 0) > 80 then return "right" end
    return "center"
end

local shownSide = "center"
local function Refresh()
    local s = IMF.DB("player")
    local side = Side(s)
    shownSide = side
    local W = math.max(160, math.min(600, s.width))
    frame:SetWidth(W)
    Rows(s)
    -- (over the diamond: the auras' room, and at least the rising icon's)
    local top = math.max(AuraRoom(s, side, you.across), s.castInFrame and (RISE - 6) or 0, 14)
    you:Layout(side, W, s, top, NameLift(s, side))
    you.root:ClearAllPoints()
    you.root:SetPoint("TOPLEFT", frame, "TOPLEFT")
    you:Refresh("player", s)
    local h = you.height
    local blockH = h
    if s.auraAt == "bottom" and side ~= "center" then h = h + AuraUnder(s) end
    -- Your pet never changes your frame's size (it's placed by its centre:
    -- growing it moved you). Beside you (the default): on your health line,
    -- past the end nearest the screen's middle side, its diamond nearest
    -- yours; under you; or wherever you drag it (free).
    local hasPet = s.showPet and Flag(UnitExists, "pet")
    pet.root:SetShown(hasPet and true or false)
    local at = s.petAt or "corner"
    local own = at == "free" or at == "corner"
    petHolder:SetShown(hasPet and own and true or false)
    if hasPet then
        local pw, petSide
        local PET_TOP = 14
        local scale = math.max(0.6, math.min(2.5, s.petScale or 1.3))
        pet.root:ClearAllPoints()
        pet.root:SetScale(scale)
        if own then
            pw = math.max(140, math.min(420, s.petWidth or 240))
            petSide = "left"
            pet:Layout(petSide, pw, s, PET_TOP)
            petHolder:SetSize(pw * scale, pet.height * scale)
            pet.root:SetParent(petHolder)
            pet.root:SetPoint("TOPLEFT", petHolder, "TOPLEFT")
            -- (the corner: the bottom-left of the screen, a distance in from
            -- each edge, both settings; free: where it was dragged)
            if at == "corner" then
                petHolder:ClearAllPoints()
                petHolder:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", s.petX or 30, s.petY or 30)
            end
        elseif at == "below" then
            pw = math.max(120, math.floor(W * 0.5))
            petSide = side
            pet:Layout(petSide, pw, s, PET_TOP)
            pet.root:SetParent(frame)
            local x = side == "right" and (W - pw) or side == "center" and (W - pw) / 2 or 0
            pet.root:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -(h + PET_GAP))
        else
            pw = math.max(140, math.min(420, s.petWidth or 240))
            petSide = side == "left" and "left" or "right"
            pet:Layout(petSide, pw, s, PET_TOP)
            pet.root:SetParent(frame)
            -- (the two diamonds' centres on one line)
            local dy = -(top + you.across / 2) + (PET_TOP + pet.across / 2)
            if side == "left" then pet.root:SetPoint("TOPLEFT", frame, "TOPRIGHT", 18, dy)
            else pet.root:SetPoint("TOPRIGHT", frame, "TOPLEFT", -18, dy) end
        end
        pet:Refresh("pet", s)
    end
    frame:SetHeight(h)
    PlaceAuras(s, side, W, blockH, top)
    -- (unlocked: the stand-ins show where yours would, yours step aside)
    local preview = P.Previewing()
    IMF.AuraShow(debuffs or nil, s.debuffs and not preview and "player" or nil)
    IMF.AuraShow(buffs or nil, s.buffs and not preview and "player" or nil)
    for k, p in pairs(previews) do p:SetShown(preview and s[k .. "s"] and true or false) end
    Heartbeat(s)
    bubbles:SetShown(s.bubbles and IMF.underwater and true or false)
    zzz:SetShown(s.zzz and IsResting and IsResting() and not IMF.InCombat() and not IMF.underwater and true or false)
    if zzz.font ~= s.font then
        zzz.font = s.font
        for i, z in ipairs(zs) do IMF.SetFont(z.fs, IMF.FontFile(s.font), 9 + i * 2, "OUTLINE") end
    end
end

---------------------------------------------------------------------------
-- Faded while idle (an option, like the gamepad bar's): nothing on the frame
-- changes for a while (health, power, experience, level, your buffs, a
-- cast) and nobody has you targeted, and it eases down; the next change,
-- or any gamepad button pressed (idlePress, as the bar wakes), brings it
-- straight back. Values that are secret (in a fight) aren't
-- compared: being targeted, or "Never in a fight", keeps it up there.
---------------------------------------------------------------------------
local FADE_OUT, FADE_IN = 0.8, 0.12   -- (seconds from full to faded, and back)
P.alpha, P.lastChange = 1, 0

-- The frame's alpha this frame: full while busy and for `idleDelay`
-- seconds after, then eased to `idleAlpha`
function P.IdleAlpha(s, elapsed, busy)
    local now = GetTime()
    local goal = 1
    if s.idleFade and not IMF.unlocked then
        if busy or (s.idleCombat and IMF.InCombat()) then P.lastChange = now end
        if now - P.lastChange >= (s.idleDelay or 8) then
            goal = math.max(0, math.min(1, s.idleAlpha or 0.4))
        end
    end
    -- (a calmer screen asked for, while fishing: down there whatever changes)
    local hush = IMF.HushAlpha and IMF.HushAlpha()
    if hush and not IMF.unlocked then goal = math.min(goal, hush) end
    local a = P.alpha
    if goal < a then a = math.max(goal, a - (elapsed or 0) * (1 - goal) / FADE_OUT)
    elseif goal > a then a = math.min(goal, a + (elapsed or 0) / FADE_IN) end
    P.alpha = a
    return a
end

-- Full again (and the wait restarted): it just came up, or a setting changed
function P.Wake()
    P.alpha, P.lastChange = 1, GetTime()
end

-- What the frame shows, as one string; nil when any of it is secret
local function Value(fn, ...)
    if not fn then return 0 end
    local ok, v = pcall(fn, ...)
    if not ok then return 0 end
    return v
end
function P.Snapshot(s)
    local list = { Value(UnitHealth, "player"), Value(UnitHealthMax, "player"), Value(UnitPower, "player"),
        Value(UnitPowerMax, "player"), Value(UnitXP, "player"), Value(UnitXPMax, "player"),
        Value(GetXPExhaustion), Value(UnitLevel, "player") }
    if s.showPet and Flag(UnitExists, "pet") then
        list[#list + 1] = Value(UnitHealth, "pet")
        list[#list + 1] = Value(UnitPower, "pet")
    end
    for i, v in ipairs(list) do
        if Secret(v) then return nil end
        list[i] = tostring(v)
    end
    return table.concat(list, "|")
end

-- Someone has you targeted: your target, a unit with a nameplate, or a
-- foe that counts you on its threat list
function P.Targeted()
    if Flag(UnitIsUnit, "targettarget", "player") then return true end
    local ok, t = pcall(UnitThreatSituation, "player")
    if ok and t ~= nil then return true end
    for i = 1, 40 do
        local u = "nameplate" .. i
        if Flag(UnitExists, u) and Flag(UnitIsUnit, u .. "target", "player") then return true end
    end
    return false
end

local lastSnap, auraChanged
local auraEvents = CreateFrame("Frame")
pcall(auraEvents.RegisterUnitEvent, auraEvents, "UNIT_AURA", "player")
auraEvents:SetScript("OnEvent", function() auraChanged = true end)

-- (each step: did anything change, or is anyone looking at you)
local function Busy(s)
    if not s.idleFade then return false end
    local snap = P.Snapshot(s)
    local changed = snap ~= nil and lastSnap ~= nil and snap ~= lastSnap
    if snap ~= nil then lastSnap = snap end
    local busy = changed or auraChanged or (cs.kind and true) or P.Targeted()
    auraChanged = false
    return busy and true or false
end

-- (for the tests: lay it out now; the stand-ins by kind)
P.Refresh, P.previews = Refresh, previews

local guard = IMF.Guard("The player frame")
local since = STEP
frame:SetScript("OnUpdate", function(_, elapsed)
    guard(function()
        since = since + elapsed
        local busy = false
        if since >= STEP then
            since = 0
            Refresh()
            busy = Busy(IMF.DB("player"))
        end
        local s = IMF.DB("player")
        -- (a press is checked every frame: a quick tap falls between steps)
        if not busy and s.idleFade and s.idlePress then busy = IMF.PadPressed() end
        local a = P.IdleAlpha(s, elapsed, busy)
        frame:SetAlpha(a)
        petHolder:SetAlpha(a)
        CastTick(elapsed, shownSide)
        ZzzTick(elapsed)
        BubbleTick(elapsed)
    end)
end)

castEvents:SetScript("OnEvent", function(_, event)
    if not IMF.CastInFrame() then return end
    guard(function()
        if event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED" then
            if cs.kind and not Casting() then CastEnd(true) end
        elseif event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
            if not CastStart() and cs.kind then CastEnd(false) end
        else
            CastStart()
        end
    end)
end)

-- The default place: the screen's bottom left
local function DefaultPlace(s)
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    s.x = math.floor(-w / 2 + 40 + (s.width or 300) / 2)
    s.y = math.floor(-h / 2 + 150)
    s.placed = true
end

-- (the game's own buffs and debuffs, at alpha 0 when you'd rather have ours)
local function GameAuras(hide)
    for _, f in ipairs({ _G.BuffFrame, _G.DebuffFrame, _G.TemporaryEnchantFrame }) do IMF.Fade(f, hide) end
end

function P.Apply()
    for _, f in ipairs({ _G.BuffFrame, _G.DebuffFrame, _G.TemporaryEnchantFrame }) do
        if f then IMF.gameAuraFrames[f] = true end
    end
    local s = IMF.DB("player")
    if not s.placed then DefaultPlace(s) end
    IMF.Place(frame, "player")
    IMF.Place(petHolder, "pet")
    you.key, pet.key, frame.auraKey = nil, nil, nil
    since = STEP
    P.Wake()
    local on = s.enabled and true or false
    frame:SetShown(on)
    IMF.Fade(_G.PlayerFrame, on and s.hideGame and true or false)
    IMF.Fade(_G.PetFrame, on and s.hideGame and s.showPet and true or false)
    GameAuras(on and s.hideGameAuras and true or false)
    if not on then
        IMF.AuraShow(debuffs or nil, nil)
        IMF.AuraShow(buffs or nil, nil)
    end
end

-- /imf test: a made-up cast, on the frame when casts live there
function P.Demo()
    if not IMF.CastInFrame() then return end
    local now = GetTime() * 1000
    cs.demo = { text = "Sinister Strike", icon = 136189, startMs = now, endMs = now + 2500 }
    CastStart()
end
