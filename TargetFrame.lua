-- The target frame: everything about your target, laid out to be read at a
-- glance on the Deck's screen.
--   [portrait]  Name                       Elite
--   [ level ]   Beast              Targeting: YOU
--   [=========== 12.3k / 20k ========== 62% ====]   health
--   [======== 540 / 1000 ========]                  mana / rage / energy
--   [icon] Fireball ................... 1.4         cast (grey: can't interrupt)
--   [debuffs: mine first, borders by type]
--   [buffs]
-- Threat shows as a coloured edge and words ("Aggro", "High threat").
-- Health, power and casts can be secret in a fight: they go to the bars and
-- the text as they are (SetFormattedText), never compared or counted.
local IMF = ImmersedForever
local Try, Flag, Secret, Number = IMF.Try, IMF.Flag, IMF.Secret, IMF.Number

local T = IMF.Module("TargetFrame")

local PORTRAIT = 46
local GOLD = { 1, 0.82, 0.45 }
local POWER_COLORS = { MANA = { 0.2, 0.5, 1 }, RAGE = { 1, 0.15, 0.15 }, ENERGY = { 1, 0.9, 0.25 },
    FOCUS = { 1, 0.5, 0.25 }, RUNIC_POWER = { 0, 0.82, 1 } }
local CAST_COLORS = { cast = { 1, 0.75, 0.2 }, channel = { 0.3, 0.9, 0.4 }, interrupted = { 1, 0.2, 0.2 } }
local CLASSIFICATION = { elite = "Elite", rareelite = "Rare Elite", rare = "Rare", worldboss = "Boss" }
local CLASS_COLOR = { elite = { 1, 0.82, 0 }, rareelite = { 0.8, 0.8, 1 }, rare = { 0.8, 0.8, 1 },
    worldboss = { 1, 0.3, 0.2 } }
local THREAT = { [1] = { "High threat", 1, 0.6, 0.1 }, [2] = { "Aggro", 1, 0.25, 0.1 }, [3] = { "Aggro", 1, 0.1, 0.1 } }
local STEP = 0.1
local CAST_HOLD = 0.6

local frame = CreateFrame("Frame", "ImmersedForeverTarget", UIParent)
frame:SetSize(IMF.DEFAULTS.target.width, 120)
frame:SetFrameStrata("LOW")
frame:EnableMouse(false)
frame:SetAlpha(0)
frame:Hide()

-- (a soft dark backing, and a coloured edge for threat)
local back = frame:CreateTexture(nil, "BACKGROUND")
back:SetPoint("TOPLEFT", -8, 8)
back:SetPoint("BOTTOMRIGHT", 8, -8)
back:SetColorTexture(0, 0, 0, 0.45)
local edge = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
edge:SetPoint("TOPLEFT", back, "TOPLEFT")
edge:SetPoint("BOTTOMLEFT", back, "BOTTOMLEFT")
edge:SetWidth(3)
edge:SetColorTexture(1, 0.2, 0.1, 1)
edge:Hide()

-- the portrait: round, in a turned gold square, the level in a circle under it
local port = CreateFrame("Frame", nil, frame)
port:SetSize(PORTRAIT, PORTRAIT)
port:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -4)
local rim = port:CreateTexture(nil, "BACKGROUND")
rim:SetTexture(IMF.WHITE)
rim:SetSize(PORTRAIT * 0.78, PORTRAIT * 0.78)
rim:SetPoint("CENTER")
rim:SetRotation(math.rad(45))
local inner = port:CreateTexture(nil, "BORDER")
inner:SetTexture(IMF.WHITE)
inner:SetSize(PORTRAIT * 0.7, PORTRAIT * 0.7)
inner:SetPoint("CENTER")
inner:SetRotation(math.rad(45))
inner:SetVertexColor(0.05, 0.05, 0.05, 1)
local face = port:CreateTexture(nil, "ARTWORK")
face:SetSize(PORTRAIT * 0.78, PORTRAIT * 0.78)
face:SetPoint("CENTER")
pcall(function()
    local mask = port:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(face)
    face:AddMaskTexture(mask)
end)
local badge = port:CreateTexture(nil, "OVERLAY", nil, 2)
badge:SetAtlas("UI-HUD-UnitFrame-SmallCircle")
badge:SetSize(20, 20)
badge:SetPoint("CENTER", port, "BOTTOM", 0, 2)
local level = port:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
level:SetDrawLayer("OVERLAY", 3)
level:SetPoint("CENTER", badge, "CENTER", 0, -0.5)
local skull = port:CreateTexture(nil, "OVERLAY", nil, 4)
skull:SetAtlas("UI-HUD-UnitFrame-Target-HighLevelTarget_Icon", true)
skull:SetPoint("CENTER", badge, "CENTER")
skull:Hide()
local mark = port:CreateTexture(nil, "OVERLAY", nil, 5)
mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
mark:SetSize(18, 18)
mark:SetPoint("CENTER", port, "TOPLEFT", 4, -4)
mark:Hide()

-- the words
local name = IMF.Text(frame, IMF.FONT_PLAIN, 15)
name:SetJustifyH("LEFT")
local class = IMF.Text(frame, IMF.FONT_PLAIN, 11)
class:SetJustifyH("RIGHT")
local kind = IMF.Text(frame, IMF.FONT_PLAIN, 11)
kind:SetJustifyH("LEFT")
kind:SetTextColor(0.8, 0.8, 0.8)
local tot = IMF.Text(frame, IMF.FONT_PLAIN, 11)
tot:SetJustifyH("RIGHT")
local threat = IMF.Text(frame, IMF.FONT_PLAIN, 10, "OUTLINE")
threat:SetJustifyH("RIGHT")

local function Bar(height)
    local b = CreateFrame("StatusBar", nil, frame)
    b:SetStatusBarTexture(IMF.WHITE)
    b:SetMinMaxValues(0, 1)
    b:SetValue(1)
    b:SetHeight(height)
    b.track = b:CreateTexture(nil, "BACKGROUND")
    b.track:SetAllPoints()
    b.track:SetColorTexture(0, 0, 0, 0.65)
    b.left = IMF.Text(b, IMF.FONT_PLAIN, 11, "OUTLINE")
    b.left:SetPoint("LEFT", b, "LEFT", 4, 0)
    b.right = IMF.Text(b, IMF.FONT_PLAIN, 11, "OUTLINE")
    b.right:SetPoint("RIGHT", b, "RIGHT", -4, 0)
    return b
end
local health = Bar(18)
local power = Bar(8)
local cast = Bar(14)
cast.shield = cast:CreateTexture(nil, "ARTWORK", nil, 1)
cast.shield:SetAllPoints()
cast.shield:SetColorTexture(0.55, 0.55, 0.55, 1)
cast.shield:SetAlpha(0)
cast.iconRim = cast:CreateTexture(nil, "BACKGROUND", nil, 1)
cast.iconRim:SetColorTexture(0, 0, 0, 0.9)
cast.iconRim:SetSize(20, 20)
cast.iconRim:SetPoint("RIGHT", cast, "LEFT", -3, 0)
cast.icon = cast:CreateTexture(nil, "ARTWORK")
cast.icon:SetSize(18, 18)
cast.icon:SetPoint("CENTER", cast.iconRim, "CENTER")
cast.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
cast:Hide()

IMF.Movable(frame, "target", "Target frame")

---------------------------------------------------------------------------
-- Reading the unit
---------------------------------------------------------------------------
local function Unit()
    if Flag(UnitExists, "target") then return "target" end
    if IMF.unlocked then return "player" end   -- (a stand-in to place it by)
end

local function Wanted(unit)
    local s = IMF.DB("target")
    if not unit then return false end
    if unit == "player" then return true end
    if s.showFor == "enemies" then
        return Flag(function(u) return UnitCanAttack("player", u) end, unit)
    end
    return true
end

local function ReactionColor(unit)
    local player = Flag(UnitIsPlayer, unit)
    if Flag(UnitIsDead, unit) then return 0.5, 0.5, 0.5 end
    if player then
        local r, g, b = IMF.ClassColor(unit)
        if r then return r, g, b end
    end
    if Flag(UnitIsTapDenied, unit) then return 0.6, 0.6, 0.6 end
    local ok, r, g, b = pcall(UnitSelectionColor, unit, true)
    if ok and Number(r) then return r, g, b end
    return 1, 0.1, 0.1
end

-- (a number shortened when it's readable: 12345 -> 12.3K; a secret goes as it is)
local function Short(v)
    if not Number(v) then return v end
    if AbbreviateLargeNumbers then return AbbreviateLargeNumbers(v) end
    if v >= 1e6 then return ("%.1fM"):format(v / 1e6) end
    if v >= 1e4 then return ("%.1fK"):format(v / 1e3) end
    return tostring(v)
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

local function Numbers(fs, value, max)
    if not Try(fs.SetFormattedText, fs, "%s / %s", Short(value), Short(max)) then fs:SetText("") end
end

local function Level(unit)
    local ok, v = pcall(UnitLevel, unit)
    if not ok or Secret(v) or type(v) ~= "number" then
        level:SetText("")
        skull:Hide()
        return
    end
    skull:SetShown(v <= 0)
    if v <= 0 then
        level:SetText("")
        return
    end
    level:SetText(v)
    local c = Flag(function(u) return UnitCanAttack("player", u) end, unit)
        and (GetCreatureDifficultyColor or GetQuestDifficultyColor)
        and (GetCreatureDifficultyColor or GetQuestDifficultyColor)(v)
    if c then level:SetTextColor(c.r, c.g, c.b) else level:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) end
end

local function Kind(unit)
    local ok, text = pcall(function()
        if UnitIsPlayer(unit) then
            local c = UnitClass(unit)
            local r = UnitRace(unit)
            if Secret(c) or Secret(r) then return nil end
            return (c or "") .. (r and (" (" .. r .. ")") or "")
        end
        local t = UnitCreatureType(unit)
        if Secret(t) then return nil end
        return t
    end)
    kind:SetText(ok and text or "")
end

local function Classification(unit)
    local ok, c = pcall(UnitClassification, unit)
    if not ok or Secret(c) then c = nil end
    local word = c and CLASSIFICATION[c]
    class:SetText(word or "")
    local col = c and CLASS_COLOR[c] or GOLD
    class:SetTextColor(col[1], col[2], col[3])
    rim:SetVertexColor(col[1], col[2], col[3], word and 1 or 0.8)
end

local function TargetOfTarget(unit)
    local s = IMF.DB("target")
    if not (s.showToT and unit ~= "player" and Flag(UnitExists, unit .. "target")) then
        tot:SetText("")
        return
    end
    if Flag(UnitIsUnit, unit .. "target", "player") then
        tot:SetText("Targeting: YOU")
        tot:SetTextColor(1, 0.3, 0.2)
        return
    end
    if not Try(tot.SetFormattedText, tot, "Targeting: %s", UnitName(unit .. "target")) then tot:SetText("") end
    local r, g, b = ReactionColor(unit .. "target")
    tot:SetTextColor(r, g, b)
end

local function Threat(unit)
    local s = IMF.DB("target")
    local status
    if s.showThreat and unit ~= "player" then
        local ok, v = pcall(UnitThreatSituation, "player", unit)
        if ok and Number(v) then status = v end
    end
    local t = status and THREAT[status]
    edge:SetShown(t ~= nil)
    if not t then
        threat:SetText("")
        return
    end
    edge:SetColorTexture(t[2], t[3], t[4], 1)
    local ok, _, _, pct = pcall(UnitDetailedThreatSituation, "player", unit)
    if ok and Number(pct) then
        threat:SetFormattedText("%s  %d%%", t[1], pct)
    else
        threat:SetText(t[1])
    end
    threat:SetTextColor(t[2], t[3], t[4])
end

local function Power(unit)
    local ok, token = pcall(function()
        local _, t = UnitPowerType(unit)
        if Secret(t) then return nil end
        return t
    end)
    local max = UnitPowerMax(unit)
    if Number(max) and max <= 0 then return false end
    local c = (ok and token and POWER_COLORS[token]) or POWER_COLORS.MANA
    power:SetStatusBarColor(c[1], c[2], c[3])
    local value = UnitPower(unit)
    if not (Try(power.SetMinMaxValues, power, 0, max) and Try(power.SetValue, power, value)) then return false end
    if IMF.DB("target").powerNumbers then Numbers(power.right, value, max) else power.right:SetText("") end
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
    if not Try(cast.left.SetText, cast.left, text) then cast.left:SetText("") end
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
    cast.left:SetText(INTERRUPTED or "Interrupted")
    cast.right:SetText("")
    cast:Show()
end

---------------------------------------------------------------------------
-- Auras
---------------------------------------------------------------------------
local debuffs, buffs, debuffFilter
local function Auras(unit)
    local s = IMF.DB("target")
    local filter = s.debuffsMineOnly and "HARMFUL|PLAYER" or "HARMFUL"
    if s.debuffs and (debuffs == nil or debuffFilter ~= filter or debuffs.size ~= s.debuffSize) then
        if debuffs then debuffs:Hide() end
        debuffs = IMF.AuraRow(frame, filter, s.debuffSize, s.auraMax) or false
        if debuffs then debuffs.size = s.debuffSize end
        debuffFilter = filter
        frame.layoutKey = nil
    end
    if s.buffs and (buffs == nil or buffs.size ~= s.buffSize) then
        if buffs then buffs:Hide() end
        buffs = IMF.AuraRow(frame, "HELPFUL", s.buffSize, s.auraMax) or false
        if buffs then buffs.size = s.buffSize end
        frame.layoutKey = nil
    end
    for _, pair in ipairs({ { debuffs, s.debuffs }, { buffs, s.buffs } }) do
        local c, on = pair[1], (unit and pair[2]) and true or false
        if c then
            if on and c.unit ~= unit then
                pcall(c.SetUnit, c, unit)
                c.unit = unit
            end
            if c:IsShown() ~= on then
                c:SetShown(on)
                pcall(c.SetEnabled, c, on)
            end
            if not on then c.unit = nil end
        end
    end
end

---------------------------------------------------------------------------
-- Layout: placed again only when what shows changes
---------------------------------------------------------------------------
local function Layout(showPower)
    local s = IMF.DB("target")
    local key = table.concat({ s.width, tostring(s.font), tostring(s.outline), s.nameSize, tostring(s.portrait),
        tostring(showPower), tostring(s.showCast), tostring(s.debuffs), tostring(s.buffs), s.debuffSize, s.buffSize }, "|")
    if frame.layoutKey == key then return end
    frame.layoutKey = key
    local W = math.max(180, math.min(500, s.width))
    frame:SetWidth(W)
    local file, outline = IMF.FontFile(s.font), s.outline or ""
    IMF.SetFont(name, file, s.nameSize, outline)
    for _, fs in ipairs({ class, kind, tot }) do IMF.SetFont(fs, file, math.max(9, s.nameSize - 4), outline) end
    for _, fs in ipairs({ health.left, health.right, power.left, power.right, cast.left, cast.right }) do
        IMF.SetFont(fs, file, (fs == health.left or fs == health.right) and 11 or 10, "OUTLINE")
    end
    port:SetShown(s.portrait and true or false)
    local x = s.portrait and (PORTRAIT + 10) or 0
    name:ClearAllPoints()
    name:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -4)
    name:SetPoint("RIGHT", class, "LEFT", -6, 0)
    class:ClearAllPoints()
    class:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -6)
    kind:ClearAllPoints()
    kind:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -3)
    tot:ClearAllPoints()
    tot:SetPoint("TOPRIGHT", class, "BOTTOMRIGHT", 0, -5)
    threat:ClearAllPoints()
    threat:SetPoint("BOTTOMRIGHT", health, "TOPRIGHT", 0, 2)
    local top = s.portrait and -(PORTRAIT + 6) or -(s.nameSize + 22)
    health:ClearAllPoints()
    health:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, top)
    health:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, top)
    local below = health
    power:ClearAllPoints()
    if showPower then
        power:SetPoint("TOPLEFT", health, "BOTTOMLEFT", 0, -2)
        power:SetPoint("TOPRIGHT", health, "BOTTOMRIGHT", 0, -2)
        below = power
    end
    cast:ClearAllPoints()
    cast:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 24, -5)
    cast:SetPoint("TOPRIGHT", below, "BOTTOMRIGHT", 0, -5)
    local y = -(-top + 18 + (showPower and 10 or 0) + (s.showCast and 21 or 2) + 4)
    if debuffs then
        debuffs:ClearAllPoints()
        debuffs:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, y)
        if s.debuffs then y = y - s.debuffSize - 4 end
    end
    if buffs then
        buffs:ClearAllPoints()
        buffs:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, y)
        if s.buffs then y = y - s.buffSize - 4 end
    end
    frame:SetHeight(-y)
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
local shownUnit
local function GameFrames(hide)
    IMF.Fade(_G.TargetFrame, hide)
end

local function Refresh()
    local s = IMF.DB("target")
    local unit = Unit()
    local on = s.enabled and Wanted(unit)
    GameFrames(on and s.hideGame and unit == "target" and true or false)
    if not on then
        if shownUnit then
            shownUnit = nil
            Auras(nil)
            CastStop()
        end
        frame:SetAlpha(0)
        return
    end
    if unit ~= shownUnit then
        shownUnit = unit
        CastStart()
    end
    local hasPower = s.showPower and Power(unit)
    Layout(hasPower)
    power:SetShown(hasPower and true or false)
    Try(name.SetText, name, UnitName(unit))
    local r, g, b = ReactionColor(unit)
    name:SetTextColor(r, g, b)
    health:SetStatusBarColor(r, g, b)
    local value, max = UnitHealth(unit), UnitHealthMax(unit)
    if not (Try(health.SetMinMaxValues, health, 0, max) and Try(health.SetValue, health, value)) then
        health:SetMinMaxValues(0, 1)
        health:SetValue(0)
    end
    if Flag(UnitIsDeadOrGhost, unit) then
        health.left:SetText(DEAD or "Dead")
        health.right:SetText("")
    else
        if s.healthNumbers then Numbers(health.left, value, max) else health.left:SetText("") end
        if s.healthPercent then Percent(health.right, unit) else health.right:SetText("") end
    end
    pcall(SetPortraitTexture, face, unit)
    Level(unit)
    Kind(unit)
    Classification(unit)
    TargetOfTarget(unit)
    Threat(unit)
    local ok, index = pcall(GetRaidTargetIndex, unit)
    local set = ok and SetRaidTargetIconTexture and pcall(SetRaidTargetIconTexture, mark, index)
    mark:SetShown(set and true or false)
    Auras(unit)
    frame:SetAlpha(1)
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
        if castState.kind then
            local now = GetTime() * 1000
            cast:SetValue(now)
            if castState.endMs then
                cast.right:SetFormattedText("%.1f", math.max(0, (castState.endMs - now) / 1000))
            else
                cast.right:SetText("")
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

function T.Apply()
    local s = IMF.DB("target")
    IMF.Place(frame, "target")
    frame.layoutKey = nil
    shownUnit = nil
    since = STEP
    frame:SetShown(s.enabled and true or false)
    if not s.enabled then
        GameFrames(false)
        Auras(nil)
        CastStop()
    end
end
