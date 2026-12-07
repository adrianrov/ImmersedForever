-- You and your pet, in the target frame's look: the portrait in a diamond on
-- a health line, the power line under it, then your experience. Where it sits
-- decides its shape:
-- * left of the screen: the diamond at the left end, the lines running right;
-- * right of the screen: mirrored, the diamond at the right end;
-- * in the middle: the target's shape, the lines out both ways.
-- "Auto" picks from where you've put it. Your pet rides under you in the same
-- shape, smaller. The diamond's rim tells your state: red in a fight, blue
-- while resting, gold otherwise. Your debuffs sit over the line's start.
-- Health and power can be secret in a fight: they go to the bars and the text
-- as they are (SetFormattedText), never compared or counted.
local IMF = ImmersedForever
local Try, Flag, Secret, Number = IMF.Try, IMF.Flag, IMF.Secret, IMF.Number

local P = IMF.Module("PlayerFrame")

local GOLD = { 1, 0.82, 0.45 }
local TRACK = { 0, 0, 0, 0.55 }
local POWER_COLORS = { MANA = { 0.25, 0.55, 1 }, RAGE = { 1, 0.2, 0.2 }, ENERGY = { 1, 0.9, 0.25 },
    FOCUS = { 1, 0.5, 0.25 }, RUNIC_POWER = { 0, 0.82, 1 }, HAPPINESS = { 0.3, 0.9, 0.3 } }
local XP, RESTED = { 0.6, 0.35, 0.9 }, { 0.3, 0.55, 1 }
local STATE = { combat = { 1, 0.3, 0.25 }, resting = { 0.4, 0.8, 1 } }
local STEP = 0.1
local PET_GAP = 6

local frame = CreateFrame("Frame", "ImmersedForeverPlayer", UIParent)
frame:SetSize(IMF.DEFAULTS.player.width, 100)
frame:SetFrameStrata("LOW")
frame:EnableMouse(false)
frame:Hide()

---------------------------------------------------------------------------
-- A block: one unit's diamond and lines, laid out for a side
---------------------------------------------------------------------------
local Block = {}
Block.__index = Block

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
        bar:SetReverseFill(reverse)
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(1)
        halves[i] = { holder = holder, bar = bar }
    end
    return halves
end

function Block.New(parent, tileSize, opts)
    local b = setmetatable({ opts = opts or {} }, Block)
    b.tileSize = tileSize
    b.across = tileSize * 1.2 * math.sqrt(2)
    b.radius = b.across / 2 * 0.9
    b.root = CreateFrame("Frame", nil, parent)
    b.root:SetSize(10, 10)
    b.axis = CreateFrame("Frame", nil, b.root)
    b.axis:SetSize(1, 1)
    b.health = Line(b.root, opts.lineH or 5)
    b.power = Line(b.root, opts.powerH or 2)
    if opts.xp then b.xp = Line(b.root, 2) end
    -- the diamond
    local tile = CreateFrame("Frame", nil, b.root)
    tile:SetSize(tileSize, tileSize)
    tile:SetPoint("CENTER", b.axis, "CENTER")
    tile:SetFrameLevel(b.health[1].bar:GetFrameLevel() + 4)
    b.rim = tile:CreateTexture(nil, "BACKGROUND", nil, 0)
    b.rim:SetTexture(IMF.WHITE)
    b.rim:SetPoint("CENTER")
    b.rim:SetSize(tileSize * 1.3, tileSize * 1.3)
    b.rim:SetRotation(math.pi / 4)
    local bg = tile:CreateTexture(nil, "BACKGROUND", nil, 1)
    if not pcall(bg.SetAtlas, bg, "gamepad-actionbar-squareslot-bg") then bg:SetColorTexture(0.05, 0.05, 0.05, 1) end
    bg:SetPoint("CENTER")
    bg:SetSize(tileSize * 1.2, tileSize * 1.2)
    bg:SetRotation(math.pi / 4)
    b.face = tile:CreateTexture(nil, "ARTWORK")
    b.face:SetSize(b.across * 0.72, b.across * 0.72)
    b.face:SetPoint("CENTER")
    pcall(function()
        local mask = tile:CreateMaskTexture()
        mask:SetAtlas("progress-bar-diamond-pip-mask")
        mask:SetPoint("CENTER")
        mask:SetSize(b.across * 0.94, b.across * 0.94)
        b.face:AddMaskTexture(mask)
    end)
    if opts.level then
        local badge = tile:CreateTexture(nil, "OVERLAY", nil, 2)
        badge:SetAtlas("UI-HUD-UnitFrame-SmallCircle")
        badge:SetSize(20, 20)
        badge:SetPoint("CENTER", tile, "CENTER", 0, -b.across / 2)
        b.level = tile:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        b.level:SetDrawLayer("OVERLAY", 3)
        b.level:SetPoint("CENTER", badge, "CENTER", 0, -0.5)
    end
    b.tile = tile
    -- the words
    local function Words(size, flags)
        return IMF.Text(b.root, IMF.FONT_PLAIN, size, flags)
    end
    b.name = Words(opts.nameSize or 12)
    b.hpNum, b.hpPct = Words(11, "OUTLINE"), Words(11, "OUTLINE")
    b.ppNum, b.extra = Words(10, "OUTLINE"), Words(10, "OUTLINE")
    return b
end

-- (a line laid along the side: one half used at a side, both in the middle)
local function LayLine(b, halves, side, W, below, gap)
    local len = W - b.across / 2 - b.radius
    local L, R = halves[1], halves[2]
    for _, h in ipairs(halves) do h.holder:ClearAllPoints() end
    if side == "center" then
        local half = W / 2 - b.radius
        for i, h in ipairs(halves) do
            h.holder:SetWidth(half)
            if below then
                local up = below[i].holder
                if i == 1 then h.holder:SetPoint("TOPRIGHT", up, "BOTTOMRIGHT", 0, -gap)
                else h.holder:SetPoint("TOPLEFT", up, "BOTTOMLEFT", 0, -gap) end
            else
                h.holder:SetPoint(i == 1 and "RIGHT" or "LEFT", b.axis, "CENTER", (i == 1 and -1 or 1) * b.radius, 0)
            end
            h.used = true
        end
        return
    end
    -- (left: the right half, filling away from the diamond; right: the left half)
    local use, skip = side == "left" and R or L, side == "left" and L or R
    skip.used = false
    use.used = true
    use.holder:SetWidth(len)
    if below then
        local up = (side == "left" and below[2] or below[1]).holder
        if side == "left" then use.holder:SetPoint("TOPLEFT", up, "BOTTOMLEFT", 0, -gap)
        else use.holder:SetPoint("TOPRIGHT", up, "BOTTOMRIGHT", 0, -gap) end
    else
        if side == "left" then use.holder:SetPoint("LEFT", b.axis, "CENTER", b.radius, 0)
        else use.holder:SetPoint("RIGHT", b.axis, "CENTER", -b.radius, 0) end
    end
end

function Block:Layout(side, W, file, outline, showPower, showXP)
    local key = table.concat({ side, W, tostring(file), tostring(outline), tostring(showPower), tostring(showXP) }, "|")
    if self.key == key then return end
    self.key = key
    local a = self.across
    self.root:SetSize(W, a + 30)
    self.axis:ClearAllPoints()
    local x = side == "left" and a / 2 or side == "right" and (W - a / 2) or W / 2
    self.axis:SetPoint("CENTER", self.root, "TOPLEFT", x, -a / 2 - (self.opts.top or 14))
    LayLine(self, self.health, side, W)
    LayLine(self, self.power, side, W, self.health, 2)
    if self.xp then LayLine(self, self.xp, side, W, showPower and self.power or self.health, 2) end
    for _, fs in ipairs({ self.hpNum, self.hpPct }) do IMF.SetFont(fs, file, 11, "OUTLINE") end
    for _, fs in ipairs({ self.ppNum, self.extra }) do IMF.SetFont(fs, file, 10, "OUTLINE") end
    IMF.SetFont(self.name, file, self.opts.nameSize or 12, outline)
    -- the words: the numbers near the diamond, the percent at the far end,
    -- the name over the line's start; in the middle as the target has them
    local lh = self.opts.lineH or 5
    local under = -(lh / 2 + 3 + (showPower and (self.opts.powerH or 2) + 2 or 0) + (showXP and 4 or 0))
    -- (the line's far end, from the diamond's centre; in the middle: both ends)
    local near, far = -W / 2, W / 2
    if side == "left" then far = W - a / 2
    elseif side == "right" then far = -(W - a / 2) end
    local function At(fs, point, xo, yo)
        fs:ClearAllPoints()
        fs:SetPoint(point, self.axis, "CENTER", xo, yo)
    end
    if side == "left" then
        self.hpNum:SetJustifyH("LEFT")
        self.hpPct:SetJustifyH("RIGHT")
        At(self.hpNum, "TOPLEFT", self.radius + 2, under)
        At(self.hpPct, "TOPRIGHT", far, under)
        At(self.name, "BOTTOMLEFT", self.radius + 2, lh / 2 + 3)
    elseif side == "right" then
        self.hpNum:SetJustifyH("RIGHT")
        self.hpPct:SetJustifyH("LEFT")
        At(self.hpNum, "TOPRIGHT", -(self.radius + 2), under)
        At(self.hpPct, "TOPLEFT", far, under)
        At(self.name, "BOTTOMRIGHT", -(self.radius + 2), lh / 2 + 3)
    else
        At(self.hpNum, "TOPLEFT", near, under)
        At(self.hpPct, "TOPRIGHT", far, under)
        At(self.name, "BOTTOM", 0, a / 2 + 2)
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
    self.height = a + (self.opts.top or 14) + 26
end

local function Both(halves, method, ...)
    for _, h in ipairs(halves) do
        if h.used and not Try(h.bar[method], h.bar, ...) then return false end
    end
    return true
end
local function ShowLine(halves, on)
    for _, h in ipairs(halves) do h.holder:SetShown(on and h.used or false) end
end
local function ColorLine(halves, r, g, b)
    for _, h in ipairs(halves) do h.bar:SetStatusBarColor(r, g, b) end
end

local function Short(v)
    if not Number(v) then return v end
    if AbbreviateLargeNumbers then return AbbreviateLargeNumbers(v) end
    if v >= 1e6 then return ("%.1fM"):format(v / 1e6) end
    if v >= 1e4 then return ("%.1fK"):format(v / 1e3) end
    return tostring(v)
end
local function Numbers(fs, value, max)
    if not Try(fs.SetFormattedText, fs, "%s / %s", Short(value), Short(max)) then fs:SetText("") end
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

function Block:Refresh(unit, s, showPower, showXP)
    -- health, in your class colour (the pet's in green)
    local r, g, b = IMF.ClassColor(unit)
    if not r or self.opts.pet then r, g, b = 0.3, 0.85, 0.35 end
    if Flag(UnitIsDeadOrGhost, unit) then r, g, b = 0.5, 0.5, 0.5 end
    ColorLine(self.health, r, g, b)
    local value, max = UnitHealth(unit), UnitHealthMax(unit)
    if not (Both(self.health, "SetMinMaxValues", 0, max) and Both(self.health, "SetValue", value)) then
        Both(self.health, "SetMinMaxValues", 0, 1)
        Both(self.health, "SetValue", 0)
    end
    ShowLine(self.health, true)
    if Flag(UnitIsDeadOrGhost, unit) then
        self.hpNum:SetText(DEAD or "Dead")
        self.hpPct:SetText("")
    else
        if s.healthNumbers and not self.opts.pet then Numbers(self.hpNum, value, max) else self.hpNum:SetText("") end
        if s.healthPercent then Percent(self.hpPct, unit) else self.hpPct:SetText("") end
    end
    -- power
    local hasPower = false
    if showPower then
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
                if s.powerNumbers and not self.opts.pet then
                    Numbers(self.ppNum, pv, pmax)
                    self.ppNum:SetTextColor(c[1], c[2], c[3])
                else
                    self.ppNum:SetText("")
                end
            end
        end
    end
    ShowLine(self.power, hasPower)
    if not hasPower then self.ppNum:SetText("") end
    -- experience (yours, not at the top level): purple, blue while rested
    if self.xp then
        local cur, top = UnitXP and UnitXP(unit), UnitXPMax and UnitXPMax(unit)
        local on = showXP and Number(cur) and Number(top) and top > 0
            and not (IsXPUserDisabled and IsXPUserDisabled())
        ShowLine(self.xp, on)
        if on then
            Both(self.xp, "SetMinMaxValues", 0, top)
            Both(self.xp, "SetValue", cur)
            local rested = GetXPExhaustion and GetXPExhaustion()
            local c = Number(rested) and rested > 0 and RESTED or XP
            ColorLine(self.xp, c[1], c[2], c[3])
            self.extra:SetFormattedText("XP %d%%", math.floor(cur / top * 100))
            self.extra:SetTextColor(c[1], c[2], c[3])
        else
            self.extra:SetText("")
        end
    end
    -- the diamond
    pcall(SetPortraitTexture, self.face, unit)
    self.face:SetTexCoord(0, 1, 0, 1)
    if self.level then
        local ok, l = pcall(UnitLevel, unit)
        self.level:SetText(ok and Number(l) and l > 0 and l or "")
        self.level:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    end
    local state = (Flag(UnitAffectingCombat, unit) and STATE.combat)
        or (not self.opts.pet and IsResting and IsResting() and STATE.resting) or nil
    local c = state or GOLD
    self.rim:SetVertexColor(c[1], c[2], c[3], state and 1 or 0.55)
    -- the name
    if s.showName or self.opts.pet then
        Try(self.name.SetText, self.name, UnitName(unit))
        self.name:SetTextColor(r, g, b)
    else
        self.name:SetText("")
    end
end

local you = Block.New(frame, 30, { lineH = 5, powerH = 3, xp = true, level = true, nameSize = 13, top = 26 })
local pet = Block.New(frame, 20, { lineH = 3, powerH = 2, nameSize = 11, pet = true, top = 12 })

IMF.Movable(frame, "player", "You and your pet")

---------------------------------------------------------------------------
-- Your debuffs, over the line's start
---------------------------------------------------------------------------
local debuffs, buffs
local function Auras(s, side, W)
    local size = s.auraSize
    if s.debuffs and (debuffs == nil or debuffs.size ~= size) then
        if debuffs then debuffs:Hide() end
        debuffs = IMF.AuraRow(frame, "HARMFUL", size, s.auraMax) or false
        if debuffs then debuffs.size = size end
        frame.auraKey = nil
    end
    if s.buffs and (buffs == nil or buffs.size ~= size) then
        if buffs then buffs:Hide() end
        buffs = IMF.AuraRow(frame, "HELPFUL", size, s.auraMax) or false
        if buffs then buffs.size = size end
        frame.auraKey = nil
    end
    local key = side .. W .. size .. tostring(debuffs) .. tostring(buffs) .. tostring(s.debuffs) .. tostring(s.buffs)
    if frame.auraKey ~= key then
        frame.auraKey = key
        -- (over the diamond's top: debuffs first, then buffs after them)
        local x = side == "right" and 0 or (side == "left" and you.across + 4 or 0)
        local y = -(you.opts.top - 2)
        if debuffs then
            debuffs:ClearAllPoints()
            debuffs:SetPoint("TOPLEFT", frame, "TOPLEFT", x, y + size)
        end
        if buffs then
            buffs:ClearAllPoints()
            buffs:SetPoint("TOPLEFT", frame, "TOPLEFT", x, y + size * 2 + 4)
        end
    end
    IMF.AuraShow(debuffs or nil, s.debuffs and "player" or nil)
    IMF.AuraShow(buffs or nil, s.buffs and "player" or nil)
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

local function Refresh()
    local s = IMF.DB("player")
    local side = Side(s)
    local W = math.max(160, math.min(600, s.width))
    local file, outline = IMF.FontFile(s.font), s.outline or ""
    frame:SetWidth(W)
    you:Layout(side, W, file, outline, s.showPower, s.showXP)
    you.root:ClearAllPoints()
    you.root:SetPoint("TOPLEFT", frame, "TOPLEFT")
    you:Refresh("player", s, s.showPower, s.showXP)
    local hasPet = s.showPet and Flag(UnitExists, "pet")
    pet.root:SetShown(hasPet and true or false)
    local h = you.height
    if hasPet then
        local pw = math.max(120, math.floor(W * 0.6))
        pet:Layout(side, pw, file, outline, true, false)
        pet.root:ClearAllPoints()
        local x = side == "right" and (W - pw) or side == "center" and (W - pw) / 2 or 0
        pet.root:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -(h + PET_GAP))
        pet:Refresh("pet", s, true, false)
        h = h + PET_GAP + pet.height
    end
    frame:SetHeight(h)
    Auras(s, side, W)
end

local guard = IMF.Guard("The player frame")
local since = STEP
frame:SetScript("OnUpdate", function(_, elapsed)
    since = since + elapsed
    if since < STEP then return end
    since = 0
    guard(Refresh)
end)

-- The default place: the screen's bottom left
local function DefaultPlace(s)
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    s.x = math.floor(-w / 2 + 40 + (s.width or 300) / 2)
    s.y = math.floor(-h / 2 + 150)
    s.placed = true
end

function P.Apply()
    local s = IMF.DB("player")
    if not s.placed then DefaultPlace(s) end
    IMF.Place(frame, "player")
    you.key, pet.key, frame.auraKey = nil, nil, nil
    since = STEP
    local on = s.enabled and true or false
    frame:SetShown(on)
    IMF.Fade(_G.PlayerFrame, on and s.hideGame and true or false)
    IMF.Fade(_G.PetFrame, on and s.hideGame and s.showPet and true or false)
    if not on then
        IMF.AuraShow(debuffs or nil, nil)
        IMF.AuraShow(buffs or nil, nil)
    end
end
