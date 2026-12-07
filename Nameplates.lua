-- Nameplates with two looks.
-- * Calm (walking around): Immersion's: the name in gold (players in their
--   class colour), a thin health line under it, the level in a small circle.
-- * Combat (in a fight, on what you can attack): a readable plate: a thicker
--   health bar with the percent on it, a mana / rage / energy bar, the cast
--   bar with its icon and spell, your debuffs over the name and its buffs at
--   the side.
-- Each plate is a frame of ours anchored to the game's plate (only as an
-- anchor: the plate itself is never measured or changed); the game's own look
-- of it is drawn at alpha 0 (IMF.Fade). Health and casts can be secret: they
-- go to the bars as they are, never compared. Auras come from the game's own
-- aura container, which the game fills itself, so it works in a fight too.
-- Built on Improved Forever's Immersion nameplates (MIT, markgravity).
local IMF = ImmersedForever
local Try, Flag, Secret = IMF.Try, IMF.Flag, IMF.Secret

local N = IMF.Module("Nameplates")

local GOLD = { 1, 0.82, 0.45 }
local TITLE_COLOR = { 0.85, 0.82, 0.7 }
local TRACK = { 0, 0, 0, 0.6 }
local BADGE = 18
local CALM_LINE, COMBAT_LINE, POWER_H, CAST_H = 4, 9, 3, 10
local PLATE_DROP = 30          -- ours sits this far under the game's plate centre
local OTHER_SCALE, OTHER_ALPHA = 0.85, 0.7
local COMBAT_OTHER_ALPHA = 0.85
local FADE_SPEED = 8
local STEP = 0.1
local CAST_HOLD = 0.6
local DEBUFF_SIZE, DEBUFF_MAX = 20, 6
local BUFF_SIZE, BUFF_MAX = 16, 4
local CAST_COLORS = { cast = { 1, 0.8, 0.2 }, channel = { 0.3, 0.9, 0.4 }, interrupted = { 1, 0.2, 0.2 } }
local POWER_COLORS = { MANA = { 0.2, 0.5, 1 }, RAGE = { 1, 0.15, 0.15 }, ENERGY = { 1, 0.9, 0.25 },
    FOCUS = { 1, 0.5, 0.25 }, RUNIC_POWER = { 0, 0.82, 1 } }

local function Same(other)
    return function(unit) return UnitIsUnit(unit, other) end
end
local IsTarget, IsSoft = Same("target"), Same("softinteract")

local function CanAttack(unit)
    return Flag(function(u) return UnitCanAttack("player", u) end, unit)
end

local function Teammate(unit)
    return Flag(function(u) return UnitInParty(u) == true or (UnitInRaid(u) or nil) ~= nil end, unit)
end

---------------------------------------------------------------------------
-- Building a plate
---------------------------------------------------------------------------
local pool = {}

local function Bar(parent, layer)
    local b = CreateFrame("StatusBar", nil, parent)
    b:SetStatusBarTexture(IMF.WHITE)
    b:SetMinMaxValues(0, 1)
    b:SetValue(1)
    b.track = b:CreateTexture(nil, "BACKGROUND")
    b.track:SetAllPoints()
    b.track:SetColorTexture(TRACK[1], TRACK[2], TRACK[3], TRACK[4])
    return b
end

local function StyleAura(size)
    return function(b)
        b:SetSize(size, size)
        local icon = b:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints()
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        count:SetPoint("BOTTOMRIGHT", 2, -1)
        local time = b:CreateFontString(nil, "OVERLAY")
        time:SetFont(STANDARD_TEXT_FONT, math.max(8, math.floor(size * 0.5)), "OUTLINE")
        time:SetPoint("CENTER", b, "CENTER", 0, 0)
        pcall(b.SetIcon, b, icon)
        pcall(b.SetApplicationCount, b, count)
        pcall(b.SetDurationText, b, time)
        local styles = Enum and Enum.CustomAuraButtonDispelTypeTextureStyle
        local border = b:CreateTexture(nil, "OVERLAY")
        border:SetPoint("CENTER")
        border:SetSize(size * 1.15, size * 1.15)
        pcall(b.AddDispelTypeTexture, b, border, {
            style = styles and styles.Border or 0,
            showWhenHarmful = true, showWithoutDispelType = true,
        })
    end
end

-- One aura row (the game's container), or nil when this client has none
local function AuraRow(p, filter, size, max)
    if not (AuraContainerSortMethod and AuraContainerSortDirection) then return nil end
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, p, "CustomAuraContainerTemplate")
    if not (ok and c) then return nil end
    pcall(c.AddAuraGroup, c, "auras", filter, {
        maxFrameCount = max,
        sortMethod = AuraContainerSortMethod.Expiration,
        sortDirection = AuraContainerSortDirection.Reverse,
        layout = { elementSpacing = 2, groupSpacing = 0, elementWidth = size, elementHeight = size },
        initializeFrame = StyleAura(size),
    })
    c:Hide()
    return c
end

local function Build()
    local p = CreateFrame("Frame", nil, UIParent)
    p:SetFrameStrata("LOW")
    p:EnableMouse(false)
    p:Hide()
    p.health = Bar(p)
    p.health:SetPoint("TOPLEFT")
    p.health:SetPoint("TOPRIGHT")
    p.pct = IMF.Text(p.health, IMF.FONT_PLAIN, 9, "OUTLINE")
    p.pct:SetPoint("CENTER", p.health, "CENTER", 0, 0)
    p.power = Bar(p)
    p.power:SetPoint("TOPLEFT", p.health, "BOTTOMLEFT", 0, -1)
    p.power:SetPoint("TOPRIGHT", p.health, "BOTTOMRIGHT", 0, -1)
    p.power:SetHeight(POWER_H)
    p.name = IMF.Text(p, IMF.FONT, 15)
    p.title = IMF.Text(p, IMF.FONT, 11)
    p.title:SetTextColor(TITLE_COLOR[1], TITLE_COLOR[2], TITLE_COLOR[3])
    p.badge = p:CreateTexture(nil, "OVERLAY", nil, 2)
    p.badge:SetAtlas("UI-HUD-UnitFrame-SmallCircle")
    p.badge:SetSize(BADGE, BADGE)
    p.badge:SetPoint("LEFT", p.health, "RIGHT", 2, 0)
    p.level = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    p.level:SetDrawLayer("OVERLAY", 3)
    p.level:SetPoint("CENTER", p.badge, "CENTER", 0, -0.5)
    p.skull = p:CreateTexture(nil, "OVERLAY", nil, 4)
    p.skull:SetAtlas("UI-HUD-UnitFrame-Target-HighLevelTarget_Icon", true)
    p.skull:SetPoint("CENTER", p.badge, "CENTER")
    p.skull:Hide()
    p.mark = p:CreateTexture(nil, "OVERLAY", nil, 5)
    p.mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    p.mark:SetSize(16, 16)
    p.mark:Hide()
    -- the cast bar: icon at its left, the spell's name on it
    local cb = Bar(p)
    cb:SetHeight(CAST_H)
    cb.shield = cb:CreateTexture(nil, "ARTWORK", nil, 1)
    cb.shield:SetAllPoints()
    cb.shield:SetColorTexture(0.6, 0.6, 0.6, 1)
    cb.shield:SetAlpha(0)
    cb.iconRim = cb:CreateTexture(nil, "BACKGROUND", nil, 1)
    cb.iconRim:SetColorTexture(0, 0, 0, 0.9)
    cb.iconRim:SetSize(CAST_H + 6, CAST_H + 6)
    cb.iconRim:SetPoint("RIGHT", cb, "LEFT", -2, 0)
    cb.icon = cb:CreateTexture(nil, "ARTWORK")
    cb.icon:SetSize(CAST_H + 4, CAST_H + 4)
    cb.icon:SetPoint("CENTER", cb.iconRim, "CENTER")
    cb.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    cb.text = IMF.Text(cb, IMF.FONT_PLAIN, 9, "OUTLINE")
    cb.text:SetPoint("LEFT", cb, "LEFT", 3, 0)
    cb.text:SetPoint("RIGHT", cb, "RIGHT", -3, 0)
    cb.text:SetJustifyH("LEFT")
    cb:Hide()
    p.cast = cb
    p.alpha, p.goalAlpha, p.scale, p.goalScale, p.seen, p.size = 0, 1, 1, 1, 1, 1
    return p
end

---------------------------------------------------------------------------
-- Looks
---------------------------------------------------------------------------
local function CombatLook(unit)
    local mode = IMF.DB("plates").combatLook
    if mode == "never" or not CanAttack(unit) then return false end
    if mode == "always" then return true end
    return IMF.InCombat()
end

local function Title(unit)
    local ok, t = pcall(function()
        local v
        if Flag(UnitIsPlayer, unit) then
            v = GetGuildInfo(unit)
        else
            local data = C_TooltipInfo and C_TooltipInfo.GetUnit and C_TooltipInfo.GetUnit(unit)
            local line = data and data.lines and data.lines[2]
            v = line and line.leftText
            if type(v) == "string" and not Secret(v) and v:find("%d") then v = nil end
        end
        if Secret(v) or type(v) ~= "string" or v == "" then return nil end
        return "<" .. v .. ">"
    end)
    return ok and t or nil
end

local function BarColor(unit)
    local s = IMF.DB("plates")
    local player = Flag(UnitIsPlayer, unit)
    if Flag(UnitIsDead, unit) and not player then return 0.5, 0.5, 0.5 end
    if player and s.classColors then
        local r, g, b = IMF.ClassColor(unit)
        if r then return r, g, b end
    end
    if Flag(UnitIsTapDenied, unit) then return 0.6, 0.6, 0.6 end
    local friend = Flag(function(u) return UnitIsFriend("player", u) end, unit)
    local threat = Flag(function(u) return UnitThreatSituation("player", u) ~= nil end, unit)
    if threat and not friend then return 1, 0.1, 0.1 end
    if player and friend then return 0.67, 0.67, 1 end
    local ok, r, g, b = pcall(UnitSelectionColor, unit, true)
    if ok and r and not Secret(r) then return r, g, b end
    return 1, 0.1, 0.1
end

local function NameColor(unit)
    local s = IMF.DB("plates")
    if Flag(UnitIsDeadOrGhost, unit) then return 0.5, 0.5, 0.5 end
    if Flag(UnitIsPlayer, unit) then
        if Teammate(unit) then return 0.2, 1, 0.6 end
        if s.classColors then
            local r, g, b = IMF.ClassColor(unit)
            if r then return r, g, b end
        end
        return 1, 1, 1
    end
    return GOLD[1], GOLD[2], GOLD[3]
end

-- Places the pieces for the look (only when the look or the pieces change)
local function Layout(p, combat, showBar, hasTitle, castShown)
    local s = IMF.DB("plates")
    local key = (combat and "c" or "k") .. (showBar and 1 or 0) .. (hasTitle and 1 or 0) .. (castShown and 1 or 0)
        .. s.width .. s.nameSize .. (s.power and 1 or 0) .. tostring(s.font) .. tostring(s.outline)
    if p.layoutKey == key then return end
    p.layoutKey = key
    local W = math.max(60, math.min(300, s.width))
    local lineH = combat and COMBAT_LINE or CALM_LINE
    p:SetSize(W, lineH)
    p.health:SetHeight(lineH)
    local size = combat and math.max(8, s.nameSize - 3) or s.nameSize
    local file, outline = IMF.FontFile(s.font), s.outline or ""
    IMF.SetFont(p.name, file, size, outline)
    IMF.SetFont(p.title, file, math.max(8, math.floor(size * 0.72 + 0.5)), outline)
    p.name:SetWidth(W * 2.2)
    p.title:SetWidth(W * 2.2)
    p.name:ClearAllPoints()
    p.title:ClearAllPoints()
    if showBar then
        if hasTitle and not combat then
            p.title:SetPoint("BOTTOM", p, "TOP", 0, 5)
            p.name:SetPoint("BOTTOM", p.title, "TOP", 0, 1)
        else
            p.name:SetPoint("BOTTOM", p, "TOP", 0, combat and 3 or 6)
        end
    else
        p.name:SetPoint("CENTER", p, "CENTER", 0, hasTitle and 6 or 0)
        p.title:SetPoint("TOP", p.name, "BOTTOM", 0, -1)
    end
    p.health:SetShown(showBar)
    p.badge:SetShown(showBar)
    p.pct:SetShown(combat and s.healthText and true or false)
    local power = combat and s.power and showBar
    p.power:SetShown(power and true or false)
    -- the cast bar under the health (and the power)
    p.cast:ClearAllPoints()
    local below = power and p.power or p.health
    p.cast:SetPoint("TOPLEFT", below, "BOTTOMLEFT", CAST_H + 8, -3)
    p.cast:SetPoint("TOPRIGHT", below, "BOTTOMRIGHT", 0, -3)
    -- debuffs over the name, buffs at the side
    if p.debuffs then
        p.debuffs:ClearAllPoints()
        p.debuffs:SetPoint("TOPLEFT", p, "TOPLEFT", 0, size + DEBUFF_SIZE + 8)
    end
    if p.buffs then
        p.buffs:ClearAllPoints()
        p.buffs:SetPoint("TOPLEFT", p, "TOPRIGHT", BADGE + 4, BUFF_SIZE / 2 - lineH / 2 + 2)
    end
end

---------------------------------------------------------------------------
-- Auras
---------------------------------------------------------------------------
local function Auras(p, unit, combat)
    local s = IMF.DB("plates")
    local wantDebuffs = unit and combat and s.debuffs
    local wantBuffs = unit and combat and s.buffs
    local filter = s.debuffsMineOnly and "HARMFUL|PLAYER" or "HARMFUL"
    if wantDebuffs and (p.debuffs == nil or p.debuffFilter ~= filter) then
        if p.debuffs then p.debuffs:Hide() end
        p.debuffs = AuraRow(p, filter, DEBUFF_SIZE, DEBUFF_MAX) or false
        p.debuffFilter = filter
        p.layoutKey = nil
    end
    if wantBuffs and p.buffs == nil then
        p.buffs = AuraRow(p, "HELPFUL", BUFF_SIZE, BUFF_MAX) or false
        p.layoutKey = nil
    end
    for _, pair in ipairs({ { p.debuffs, wantDebuffs }, { p.buffs, wantBuffs } }) do
        local c, on = pair[1], pair[2] and true or false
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
-- Casts
---------------------------------------------------------------------------
local demo
local function Casting(unit)
    if demo then
        local now = GetTime() * 1000
        if now < demo.endMs then return "cast", demo.text, demo.icon, demo.startMs, demo.endMs, false end
        demo = nil
    end
    local cname, text, texture, startMs, endMs, _, _, notInterruptible = UnitCastingInfo(unit)
    if Secret(cname) or cname ~= nil then return "cast", text, texture, startMs, endMs, notInterruptible end
    local chname, ctext, ctexture, cstart, cend, _, cnot = UnitChannelInfo(unit)
    if Secret(chname) or chname ~= nil then return "channel", ctext, ctexture, cstart, cend, cnot end
end

local function CastStop(p)
    p.castKind, p.castHold = nil, nil
    p.cast:Hide()
end

local function CastStart(p)
    local unit = p.unit
    if not (unit and IMF.DB("plates").cast) then return CastStop(p) end
    local kind, text, texture, startMs, endMs, notInterruptible = Casting(unit)
    if not kind then
        if not p.castHold then CastStop(p) end
        return
    end
    local cb = p.cast
    if not Try(cb.SetMinMaxValues, cb, startMs, endMs) then return CastStop(p) end
    p.castKind, p.castHold = kind, nil
    local c = CAST_COLORS[kind] or CAST_COLORS.cast
    cb:SetReverseFill(kind == "channel")
    cb:SetStatusBarColor(c[1], c[2], c[3], 1)
    cb:SetValue(GetTime() * 1000)
    if not Try(cb.shield.SetAlphaFromBoolean, cb.shield, notInterruptible, 0.85, 0) then cb.shield:SetAlpha(0) end
    if not Try(cb.text.SetText, cb.text, text) then cb.text:SetText("") end
    if not Try(cb.icon.SetTexture, cb.icon, texture) then cb.icon:SetTexture(nil) end
    cb:Show()
end

local function CastInterrupted(p)
    if not p.castKind or Casting(p.unit) then return end
    local cb = p.cast
    local c = CAST_COLORS.interrupted
    p.castKind, p.castHold = nil, GetTime() + CAST_HOLD
    cb:SetReverseFill(false)
    cb:SetMinMaxValues(0, 1)
    cb:SetValue(1)
    cb:SetStatusBarColor(c[1], c[2], c[3], 1)
    cb.shield:SetAlpha(0)
    cb.text:SetText(INTERRUPTED or "Interrupted")
    cb:Show()
end

local function CastTick(p)
    if p.castKind then
        p.cast:SetValue(GetTime() * 1000)
        if p.demoCast and (not demo or GetTime() * 1000 > demo.endMs) then
            p.demoCast = nil
            CastStop(p)
        end
    elseif not p.castHold or GetTime() > p.castHold then
        if p.cast:IsShown() then CastStop(p) end
    end
end

---------------------------------------------------------------------------
-- Refresh: everything that can change, a few times a second
---------------------------------------------------------------------------
local function Level(p, unit)
    local ok, l, r, g, b = pcall(function()
        local v = UnitLevel(unit)
        if Secret(v) then error("secret") end
        if not v or v <= 0 then return nil end
        if not UnitCanAttack("player", unit) then return v, GOLD[1], GOLD[2], GOLD[3] end
        local color = (GetCreatureDifficultyColor or GetQuestDifficultyColor)(v)
        return v, color.r, color.g, color.b
    end)
    p.skull:SetShown(ok and not l and p.badge:IsShown())
    if ok and l then
        p.level:SetText(l)
        p.level:SetTextColor(r, g, b)
    else
        p.level:SetText("")
    end
end

local function Mark(p, unit)
    local ok, index = pcall(GetRaidTargetIndex, unit)
    local set = ok and SetRaidTargetIconTexture and pcall(SetRaidTargetIconTexture, p.mark, index)
    p.mark:SetShown(set and true or false)
    if set then
        p.mark:ClearAllPoints()
        p.mark:SetPoint("RIGHT", p.health, "LEFT", -3, 0)
    end
end

local function Percent(p, unit)
    local curve = CurveConstants and CurveConstants.ScaleTo100
    if curve and UnitHealthPercent then
        local ok, pct = pcall(UnitHealthPercent, unit, true, curve)
        if ok and Try(p.pct.SetFormattedText, p.pct, "%.0f%%", pct) then return end
    end
    local v, m = UnitHealth(unit), UnitHealthMax(unit)
    if IMF.Number(v) and IMF.Number(m) and m > 0 then
        p.pct:SetFormattedText("%.0f%%", v / m * 100)
    else
        p.pct:SetText("")
    end
end

local function Power(p, unit)
    local ok, token = pcall(function()
        local _, t = UnitPowerType(unit)
        if Secret(t) then return nil end
        return t
    end)
    local max = UnitPowerMax(unit)
    -- (a known zero: no bar; a secret: shown, the bar sorts it out)
    if IMF.Number(max) and max <= 0 then
        p.power:Hide()
        return
    end
    local c = (ok and token and POWER_COLORS[token]) or POWER_COLORS.MANA
    p.power:SetStatusBarColor(c[1], c[2], c[3])
    if not Try(p.power.SetMinMaxValues, p.power, 0, max) or not Try(p.power.SetValue, p.power, UnitPower(unit)) then
        p.power:Hide()
    end
end

local function Refresh(p)
    local unit = p.unit
    if not unit then return end
    local s = IMF.DB("plates")
    local target = Flag(IsTarget, unit)
    local combat = CombatLook(unit)
    local attackable = CanAttack(unit)
    local showBar = attackable or combat or s.friendlyBars
    if p.titleUnit ~= unit then p.titleUnit, p.titleText = unit, Title(unit) end
    local hasTitle = (not combat) and p.titleText ~= nil
    Layout(p, combat, showBar, hasTitle, p.cast:IsShown())
    Try(p.name.SetText, p.name, UnitName(unit))
    local nr, ng, nb = NameColor(unit)
    p.name:SetTextColor(nr, ng, nb)
    p.title:SetText(hasTitle and p.titleText or "")
    p.title:SetShown(hasTitle)
    Mark(p, unit)
    if showBar then
        local value, max = UnitHealth(unit), UnitHealthMax(unit)
        if not Try(p.health.SetMinMaxValues, p.health, 0, max) or not Try(p.health.SetValue, p.health, value) then
            p.health:SetMinMaxValues(0, 1)
            p.health:SetValue(0)
        end
        p.health:SetStatusBarColor(BarColor(unit))
        Level(p, unit)
        if combat and s.healthText then Percent(p, unit) end
        if combat and s.power then Power(p, unit) end
    else
        p.skull:Hide()
        p.level:SetText("")
    end
    Auras(p, unit, combat)
    p.goalAlpha = target and 1 or (combat and COMBAT_OTHER_ALPHA or OTHER_ALPHA)
    p.goalScale = (target and 1 or OTHER_SCALE) * math.max(0.5, math.min(2, s.scale or 1))
end

---------------------------------------------------------------------------
-- The game's plates in play: unit -> { game, ours }
---------------------------------------------------------------------------
local active = {}

local function HideGame(game, on)
    local ok, unitFrame = pcall(function() return game.UnitFrame end)
    if ok and type(unitFrame) == "table" then pcall(IMF.Fade, unitFrame, on) end
end

local function IsCreature(unit)
    local ok, kind = pcall(function()
        local guid = UnitGUID(unit)
        if Secret(guid) or type(guid) ~= "string" then return false end
        return guid:find("^Creature") or guid:find("^Player") or guid:find("^Vehicle") or guid:find("^Pet")
    end)
    return ok and kind and true or false
end

local function EditMode()
    return EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive
        and EditModeManagerFrame:IsEditModeActive() or false
end

local function Wanted(unit)
    if not IMF.DB("plates").enabled or EditMode() then return false end
    if Flag(UnitNameplateShowsWidgetsOnly, unit) then return false end
    -- (the fishing bobber and other soft-interact objects stay the game's)
    if Flag(IsSoft, unit) and not Flag(IsTarget, unit) and not IsCreature(unit) then return false end
    return true
end

local function Release(unit)
    local a = active[unit]
    if not a then return end
    active[unit] = nil
    HideGame(a.game, false)
    local p = a.ours
    if p then
        Auras(p, nil, false)
        CastStop(p)
        p:Hide()
        p.unit, p.game, p.layoutKey = nil, nil, nil
        pool[#pool + 1] = p
    end
end

local function Add(unit)
    Release(unit)
    local game = C_NamePlate.GetNamePlateForUnit(unit)
    if not game then return end
    local a = { game = game }
    active[unit] = a
    if not Wanted(unit) then return end
    local p = table.remove(pool) or Build()
    a.ours = p
    p.unit, p.game = unit, game
    p.titleUnit, p.layoutKey = nil, nil
    p.alpha, p.scale, p.seen, p.size = 0, OTHER_SCALE, 1, 1
    HideGame(game, true)
    p:ClearAllPoints()
    p:SetPoint("CENTER", game, "CENTER", 0, -PLATE_DROP)
    Refresh(p)
    CastStart(p)
end

local guard = IMF.Guard("The nameplates")
local function Safe(fn, ...)
    local ok = guard(fn, ...)
    if ok == false then
        for u in pairs(active) do pcall(Release, u) end
    end
end

-- Behind an object the game dims its plate: ours fades out then; far away the
-- game shrinks it: ours gets a little smaller (only read, in a pcall)
local OCCLUDED_LOW, OCCLUDED_HIGH = 0.25, 0.45
local NEAR_SCALE, FAR_MIN = 0.57, 0.6
local function Seen(game)
    local ok, a, sc = pcall(function() return game:GetAlpha(), game:GetScale() end)
    if not ok or type(a) ~= "number" or type(sc) ~= "number" or Secret(a) or Secret(sc) then return 1, 1 end
    local size = math.max(FAR_MIN, math.min(1, sc / NEAR_SCALE))
    if sc < NEAR_SCALE * 0.8 then return 1, size end
    return math.max(0, math.min(1, (a - OCCLUDED_LOW) / (OCCLUDED_HIGH - OCCLUDED_LOW))), size
end

local function Ease(p, elapsed)
    local k = math.min(1, elapsed * FADE_SPEED)
    local seen, size = Seen(p.game)
    p.seen = p.seen + (seen - p.seen) * k
    p.size = p.size + (size - p.size) * k
    p.alpha = p.alpha + (p.goalAlpha - p.alpha) * k
    p.scale = p.scale + (p.goalScale - p.scale) * k
    local a = p.alpha * p.seen
    p:SetScale(math.max(0.01, p.scale * p.size))
    p:SetAlpha(a)
    p:SetShown(a > 0.01)
end

local events = CreateFrame("Frame")
local CAST_EVENTS = {
    UNIT_SPELLCAST_START = CastStart, UNIT_SPELLCAST_STOP = CastStart, UNIT_SPELLCAST_FAILED = CastStart,
    UNIT_SPELLCAST_DELAYED = CastStart, UNIT_SPELLCAST_CHANNEL_START = CastStart,
    UNIT_SPELLCAST_CHANNEL_STOP = CastStart, UNIT_SPELLCAST_CHANNEL_UPDATE = CastStart,
    UNIT_SPELLCAST_INTERRUPTIBLE = CastStart, UNIT_SPELLCAST_NOT_INTERRUPTIBLE = CastStart,
    UNIT_SPELLCAST_INTERRUPTED = CastInterrupted,
}
for e in pairs(CAST_EVENTS) do pcall(events.RegisterEvent, events, e) end
for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "RAID_TARGET_UPDATE", "UNIT_NAME_UPDATE" }) do
    pcall(events.RegisterEvent, events, e)
end

events:SetScript("OnEvent", function(_, event, unit)
    local onCast = CAST_EVENTS[event]
    if onCast then
        local a = unit and active[unit]
        if a and a.ours then Safe(onCast, a.ours) end
        return
    end
    if event == "NAME_PLATE_UNIT_ADDED" then
        Safe(Add, unit)
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        Safe(Release, unit)
    else
        for _, a in pairs(active) do
            if a.ours then Safe(Refresh, a.ours) end
        end
    end
end)

local since = 0
events:SetScript("OnUpdate", function(_, elapsed)
    since = since + elapsed
    local data = since >= STEP
    if data then since = 0 end
    for _, a in pairs(active) do
        local p = a.ours
        if p then
            if data then Safe(Refresh, p) end
            Safe(Ease, p, elapsed)
            Safe(CastTick, p)
        end
    end
end)

-- Settings changed: every plate in play taken again
function N.Apply()
    local units = {}
    for u in pairs(active) do units[#units + 1] = u end
    for _, u in ipairs(units) do Safe(Release, u) end
    for _, p in ipairs(pool) do p.layoutKey = nil end
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
    for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
        local ok, u = pcall(function() return plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit) end)
        if ok and type(u) == "string" and not Secret(u) then Safe(Add, u) end
    end
end

-- /imf test: a made-up cast on every plate in play
function N.Demo()
    local now = GetTime() * 1000
    demo = { text = "Fireball", icon = 135812, startMs = now, endMs = now + 2500 }
    for _, a in pairs(active) do
        if a.ours then
            a.ours.demoCast = true
            Safe(CastStart, a.ours)
        end
    end
end
