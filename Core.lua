-- Immersed Forever: core. Saved settings, colours, small helpers shared by the
-- modules, the movers (drag a piece anywhere with the touchpad), and /imf.
--
-- Forever rules this addon follows (learned from Improved Forever, MIT):
-- * Health, cast times and other combat values can be "secret". They are
--   only handed to widgets (StatusBar:SetValue, FontString:SetFormattedText),
--   never compared or used in arithmetic.
-- * The game's own frames are never changed from addon code (that taints
--   them). To hide one, an alpha animation of ours draws it at 0 (Fade).
local ADDON = ...
local IMF = {}
_G.ImmersedForever = IMF
IMF.name = ADDON or "ImmersedForever"
IMF.version = "0.8.3"

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------
IMF.DEFAULTS = {
    arrow = {
        enabled = true, x = 0, y = 250, scale = 1.0,
        colorMode = "direction",  -- "direction" (green ahead -> red behind) or "fixed"
        color = "gold", textColor = "gold",
        showName = true, showYards = true, combatSmall = true, useTracked = true,
        font = "morpheus", nameSize = 15, yardsSize = 14, background = false, flourish = true,
    },
    compass = {
        enabled = true, x = 0, y = 330, width = 440, scale = 1.0, fov = 180,
        bgAlpha = 0.55, tickColor = "white", letterColor = "gold",
        questColor = "gold", otherQuestColor = "white", partyColor = "class",
        showOtherQuests = true, showParty = true, showPartyNames = true, showDistance = true,
        hideInCombat = false, runes = true, facingGlow = true,
    },
    cast = {
        enabled = true, x = 0, y = -150, width = 340, scale = 1.0, matchTarget = true,
        castColor = "gold", channelColor = "green", textColor = "gold",
        showName = true, showTimer = true, hideGame = true,
    },
    plates = {
        enabled = true, combatLook = "combat",  -- "combat", "always", "never"
        width = 130, scale = 1.0, nameSize = 15,
        healthText = true, power = true, cast = true,
        debuffs = true, debuffsMineOnly = true, buffs = true,
        classColors = true, friendlyBars = false,
        font = "friz", outline = "OUTLINE",
    },
    target = {
        enabled = true, x = 0, y = 170, scale = 1.0, width = 340, showFor = "all", hideGame = true,
        font = "friz", outline = "", nameSize = 15, lineHeight = 5, compactInCombat = true, shimmer = true,
        nameFormat = "first",
        healthNumbers = true, healthPercent = true, showPower = true, powerNumbers = true, showCast = true,
        showToT = true, showThreat = true,
        debuffs = true, debuffsMineOnly = false, buffs = true, auraSize = 22, auraMax = 8,
    },
    player = {
        enabled = true, x = 0, y = 0, placed = false, scale = 1.0, width = 300, align = "auto", hideGame = true,
        font = "friz", outline = "", showName = false, healthNumbers = true, healthPercent = true,
        showPower = true, powerNumbers = true, showXP = true, showPet = true,
        debuffs = true, buffs = true, auraSize = 22, auraMax = 8,
        numberLabels = "short", xpText = "both", showRested = true,
        namePos = "top", nameFormat = "first",
        auraSides = "buffsLeft", auraAt = "top", auraOrder = "debuffsNear", hideGameAuras = false,
        auraAxis = "horizontal", auraGrowX = "auto", auraGrowY = "auto", auraSpacing = 3, auraPerLine = 8,
        hpPctPos = "numbers",
        castInFrame = true, heartbeat = true, zzz = true,
    },
    sidebar = {
        enabled = true, x = 0, y = 0, placed = false, scale = 1.0,
        align = "right", grow = "up", gap = 14, deco = "left", minWidth = 240, tooltipAt = "top",
        collapsed = false, showTab = true, tabOnlyCollapsed = false, toggleChord = "view_double", maxWidth = 360, overflow = "wrap", sameWidth = true, flourish = true,
        collapseInCombat = false, tooltipWhenCollapsed = true,
        quests = true, allObjectives = true, showDistance = true, maxLines = 16, hideGameTracker = true,
        tooltip = true,
        titleFont = "morpheus", titleSize = 20, textFont = "friz", textSize = 13,
    },
    general = { auraTooltips = false },
    glyphs = { style = "auto" },
    bar = {
        enabled = true, dock = true, dockGap = 4, x = 0, y = -250, scale = 1.0,
        faceSize = 32, dpadSize = 32, spacing = 4, glyphSize = 36, iconFit = 0.62, gap = 60,
        glyphs = true, emptyGlyphs = true, triggers = true, cooldownText = true, classActions = true,
        hideGame = true, layout = 3,
    },
    custom = {},   -- custom colours set with /imf color: key -> { r, g, b }
}

local function Merge(into, from)
    for k, v in pairs(from) do
        if type(v) == "table" then
            if type(into[k]) ~= "table" then into[k] = {} end
            Merge(into[k], v)
        elseif into[k] == nil then
            into[k] = v
        end
    end
end

function IMF.DB(section)
    local db = _G.ImmersedForeverDB
    if not db then return IMF.DEFAULTS[section] end
    return section and db[section] or db
end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
function IMF.Secret(v)
    return type(issecretvalue) == "function" and issecretvalue(v) or false
end
local Secret = IMF.Secret

function IMF.Number(v)
    return type(v) == "number" and not Secret(v)
end

-- (a widget method fed a value that may be secret: never let one error stop an update)
function IMF.Try(fn, ...)
    return pcall(fn, ...)
end

-- A yes / no from the API: false when it errors or says a secret (never compared)
function IMF.Flag(fn, ...)
    if not fn then return false end
    local ok, v = pcall(fn, ...)
    if not ok or Secret(v) then return false end
    return v == true
end

function IMF.Print(msg)
    print("|cffffd173Immersed Forever|r: " .. tostring(msg))
end

function IMF.InCombat()
    return (InCombatLockdown and InCombatLockdown()) or IMF.Flag(UnitAffectingCombat, "player")
end

-- Fonts: Morpheus (the quest and header font) for Latin clients, the game's otherwise
local locale = GetLocale and GetLocale() or "enUS"
local LATIN = not (locale == "ruRU" or locale == "koKR" or locale == "zhCN" or locale == "zhTW")
IMF.FONT = LATIN and "Fonts\\MORPHEUS.TTF" or STANDARD_TEXT_FONT
IMF.FONT_PLAIN = STANDARD_TEXT_FONT
IMF.WHITE = "Interface\\Buttons\\WHITE8x8"

-- Fonts to choose from (the game's own files)
IMF.FONTS = {
    { key = "friz", name = "Friz Quadrata (the game's)", file = "Fonts\\FRIZQT__.TTF" },
    { key = "arial", name = "Arial Narrow", file = "Fonts\\ARIALN.TTF" },
    { key = "morpheus", name = "Morpheus (quest titles)", file = "Fonts\\MORPHEUS.TTF" },
    { key = "skurri", name = "Skurri", file = "Fonts\\skurri.ttf" },
}
function IMF.FontFile(key)
    for _, f in ipairs(IMF.FONTS) do
        if f.key == key then
            -- (Morpheus has Latin letters only)
            if key == "morpheus" and not LATIN then return STANDARD_TEXT_FONT end
            return f.file
        end
    end
    return STANDARD_TEXT_FONT
end

-- A font set on a string, the game's standard one if the file can't be used
function IMF.SetFont(fs, file, size, flags)
    if not (file and fs:SetFont(file, size, flags or "")) then fs:SetFont(STANDARD_TEXT_FONT, size, flags or "") end
end

function IMF.Text(parent, font, size, flags, layer)
    local s = parent:CreateFontString(nil, layer or "OVERLAY")
    if not (font and s:SetFont(font, size, flags or "")) then s:SetFont(STANDARD_TEXT_FONT, size, flags or "") end
    s:SetShadowOffset(1, -1)
    s:SetShadowColor(0, 0, 0, 1)
    s:SetWordWrap(false)
    return s
end

-- A unit's name: "first" (the game's name), "full" (with a player's last
-- name: UnitFullName's second answer, which Forever fills where WoW has a
-- realm), "firstInitial" ("Chata R.") or "initialLast" ("C. Rogfire").
-- Secret strings go through as they are, never joined or cut.
function IMF.DisplayName(unit, format)
    local name = UnitName(unit)
    if format == "first" or format == nil then return name end
    if type(name) ~= "string" or Secret(name) then return name end
    local ok, _, last
    if IMF.Flag(UnitIsPlayer, unit) then ok, _, last = pcall(UnitFullName, unit) end
    if not (ok and type(last) == "string" and last ~= "" and not Secret(last)) then return name end
    if format == "full" then return name .. " " .. last end
    local function Initial(w)
        local first = w:match("^[%z\1-\127\194-\244][\128-\191]*") or w:sub(1, 1)
        return first .. "."
    end
    if format == "firstInitial" then return name .. " " .. Initial(last) end
    if format == "initialLast" then return Initial(name) .. " " .. last end
    return name
end

-- A dark band behind words, as the sidebar's cards have: Spoken's subtitle
-- band when Spoken is installed, else a dark strip fading at its ends
function IMF.Band(parent)
    local band = CreateFrame("Frame", nil, parent)
    band:SetFrameLevel(math.max(0, parent:GetFrameLevel() - 1))
    local spoken = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Spoken")
    if spoken then
        local t = band:CreateTexture(nil, "BACKGROUND")
        t:SetAllPoints()
        t:SetTexture("Interface\\AddOns\\Spoken\\Textures\\SubtitleBand")
        return band
    end
    local a = 0.55
    local l, m, r = band:CreateTexture(nil, "BACKGROUND"), band:CreateTexture(nil, "BACKGROUND"),
        band:CreateTexture(nil, "BACKGROUND")
    for _, t in ipairs({ l, m, r }) do t:SetTexture(IMF.WHITE) end
    l:SetPoint("TOPLEFT")
    l:SetPoint("BOTTOMLEFT")
    l:SetWidth(60)
    r:SetPoint("TOPRIGHT")
    r:SetPoint("BOTTOMRIGHT")
    r:SetWidth(60)
    m:SetPoint("TOPLEFT", l, "TOPRIGHT")
    m:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT")
    m:SetVertexColor(0, 0, 0, a)
    if not pcall(function()
        l:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, a))
        r:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, a), CreateColor(0, 0, 0, 0))
    end) then
        l:SetVertexColor(0, 0, 0, a / 2)
        r:SetVertexColor(0, 0, 0, a / 2)
    end
    return band
end

-- Your casts drawn on your player frame (the cast bar steps aside)
function IMF.CastInFrame()
    local p = IMF.DB("player")
    return p and p.enabled and p.castInFrame and true or false
end

---------------------------------------------------------------------------
-- Colours: presets you pick from a list (controller-friendly), "class" where
-- it makes sense, or your own hex with /imf color <setting> <rrggbb>
---------------------------------------------------------------------------
IMF.COLORS = {
    { key = "gold",   name = "Gold",       rgb = { 1, 0.82, 0.45 } },
    { key = "white",  name = "White",      rgb = { 1, 1, 1 } },
    { key = "silver", name = "Silver",     rgb = { 0.72, 0.75, 0.8 } },
    { key = "green",  name = "Green",      rgb = { 0.3, 0.85, 0.3 } },
    { key = "teal",   name = "Teal",       rgb = { 0.2, 1, 0.75 } },
    { key = "sky",    name = "Sky blue",   rgb = { 0.4, 0.75, 1 } },
    { key = "blue",   name = "Blue",       rgb = { 0.25, 0.45, 1 } },
    { key = "purple", name = "Purple",     rgb = { 0.7, 0.45, 1 } },
    { key = "pink",   name = "Pink",       rgb = { 1, 0.5, 0.8 } },
    { key = "red",    name = "Red",        rgb = { 1, 0.25, 0.25 } },
    { key = "orange", name = "Orange",     rgb = { 1, 0.55, 0.15 } },
    { key = "yellow", name = "Yellow",     rgb = { 1, 0.9, 0.2 } },
}
local BY_KEY = {}
for _, c in ipairs(IMF.COLORS) do BY_KEY[c.key] = c end

-- r, g, b for a colour setting's value (a preset key, or "custom:<setting>")
function IMF.Color(value, fallback)
    if type(value) == "string" and value:sub(1, 7) == "custom:" then
        local c = IMF.DB("custom")[value:sub(8)]
        if type(c) == "table" then return c[1], c[2], c[3] end
    end
    local c = BY_KEY[value] or BY_KEY[fallback or "white"]
    return c.rgb[1], c.rgb[2], c.rgb[3]
end

function IMF.ClassColor(unit)
    local ok, _, class = pcall(UnitClass, unit)
    if not ok or Secret(class) or not class then return nil end
    local c = (C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(class))
        or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
    if not c then return nil end
    return c.r, c.g, c.b
end

---------------------------------------------------------------------------
-- Auras (shared by the nameplates and the target frame)
---------------------------------------------------------------------------
-- (the debuff border's art has empty padding round it: drawn at 40/30 of the
-- icon its inner edge meets the icon's, as Improved Forever sizes it)
local BORDER_OUT = 40 / 30
IMF.auraButtons = {}
IMF.ownAura = {}
local function StyleAura(size, harmful)
    return function(b)
        b:SetSize(size, size)
        -- (known as ours: its tooltip hidden while you play on the controller,
        -- the icon still clickable; IMF tooltip watch below)
        IMF.auraButtons[#IMF.auraButtons + 1] = b
        IMF.ownAura[b] = true
        local back = b:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints()
        back:SetColorTexture(0, 0, 0, 0.9)
        local icon = b:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", 1, -1)
        icon:SetPoint("BOTTOMRIGHT", -1, 1)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        count:SetPoint("BOTTOMRIGHT", 2, -1)
        local time = b:CreateFontString(nil, "OVERLAY")
        time:SetFont(STANDARD_TEXT_FONT, math.max(8, math.floor(size * 0.45)), "OUTLINE")
        time:SetPoint("CENTER", b, "CENTER", 0, 0)
        -- (the time left as a dark sweep, as the game's own buttons show it)
        pcall(function()
            local sweep = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
            sweep:SetPoint("TOPLEFT", 1, -1)
            sweep:SetPoint("BOTTOMRIGHT", -1, 1)
            sweep:SetHideCountdownNumbers(true)
            sweep:SetDrawEdge(false)
            sweep:SetDrawBling(false)
            sweep:SetReverse(true)
            sweep:SetSwipeColor(0, 0, 0, 0.5)
            b:SetDurationCooldown(sweep)
        end)
        pcall(b.SetIcon, b, icon)
        pcall(b.SetApplicationCount, b, count)
        pcall(b.SetDurationText, b, time)
        if harmful then
            local styles = Enum and Enum.CustomAuraButtonDispelTypeTextureStyle
            local border = b:CreateTexture(nil, "OVERLAY")
            border:SetPoint("CENTER")
            border:SetSize(size * BORDER_OUT, size * BORDER_OUT)
            pcall(b.AddDispelTypeTexture, b, border, {
                style = styles and styles.Border or 0,
                showWhenHarmful = true, showWithoutDispelType = true,
            })
        end
    end
end

function IMF.AuraRow(p, filter, size, max, spacing)
    if not (AuraContainerSortMethod and AuraContainerSortDirection) then return nil end
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, p, "CustomAuraContainerTemplate")
    if not (ok and c) then return nil end
    pcall(c.AddAuraGroup, c, "auras", filter, {
        maxFrameCount = max,
        sortMethod = AuraContainerSortMethod.Expiration,
        sortDirection = AuraContainerSortDirection.Reverse,
        layout = { elementSpacing = spacing or 2, lineSpacing = spacing or 2, groupSpacing = 0,
            elementWidth = size, elementHeight = size },
        initializeFrame = StyleAura(size, filter:find("HARMFUL") ~= nil),
    })
    c:Hide()
    return c
end

-- How a row flows (the container's flow layout): `axis` "horizontal" or
-- "vertical", growing `growX` "left" / "right" and `growY` "up" / "down"
-- from its corner (that corner is returned, to anchor the row by), `perLine`
-- icons before it wraps. The directions' names are read from the game's own
-- tables; without them the row keeps the game's default flow.
local function EnumValue(tbl, names)
    if type(tbl) ~= "table" then return nil end
    for _, want in ipairs(names) do
        for k, v in pairs(tbl) do
            if type(k) == "string" and k:lower() == want then return v end
        end
    end
end
local DIR_NAMES = {
    right = { "right", "forward", "positive", "normal" }, left = { "left", "reverse", "backward", "negative" },
    down = { "down", "forward", "positive", "normal" }, up = { "up", "reverse", "backward", "negative" },
}
function IMF.AuraFlow(c, axis, growX, growY, perLine, size, spacing)
    local corner = (growY == "up" and "BOTTOM" or "TOP") .. (growX == "left" and "RIGHT" or "LEFT")
    if not c then return corner end
    local key = table.concat({ axis, growX, growY, perLine or 0, size or 0, spacing or 0 }, "|")
    if c.flowKey == key then return corner end
    c.flowKey = key
    local util = _G.AnchorUtil
    local ax = util and EnumValue(util.FlowLayoutAxis, { axis == "vertical" and "vertical" or "horizontal" })
    local dirs = util and util.FlowDirection
    local h, v = EnumValue(dirs, DIR_NAMES[growX == "left" and "left" or "right"]),
        EnumValue(dirs, DIR_NAMES[growY == "up" and "up" or "down"])
    if ax ~= nil then pcall(c.SetFlowLayoutAxis, c, ax) end
    if h ~= nil and v ~= nil then pcall(c.SetFlowLayoutGrowthDirection, c, h, v) end
    pcall(c.SetFlowLayoutAnchorPoint, c, corner)
    if perLine and size then pcall(c.SetFlowLayoutMaximumLineSize, c, perLine * (size + (spacing or 2))) end
    return corner
end

-- A row shown for `unit` or hidden (unit nil). `fresh`: the token now names
-- someone else (a new target): the row is emptied and filled again, or the
-- old auras would stay alongside the new ones.
function IMF.AuraShow(c, unit, fresh)
    if not c then return end
    local on = unit and true or false
    if on and (fresh or c.unit ~= unit) then
        if c.unit then pcall(c.SetUnit, c, nil) end
        pcall(c.SetEnabled, c, false)
        pcall(c.SetUnit, c, unit)
        c.unit = unit
    end
    if c:IsShown() ~= on or fresh then
        c:SetShown(on)
        pcall(c.SetEnabled, c, on)
    end
    if not on then c.unit = nil end
end

---------------------------------------------------------------------------
-- A game frame drawn at alpha 0 without touching it (see the note at the top)
---------------------------------------------------------------------------
local fader = CreateFrame("Frame")
local fades = {}
function IMF.Fade(region, hide)
    if type(region) ~= "table" or not region.GetObjectType then return end
    local group = fades[region]
    if not group then
        if not hide then return end
        local ok
        ok, group = pcall(function()
            local g = fader:CreateAnimationGroup()
            local a = g:CreateAnimation("Alpha")
            a:SetTarget(region)
            return g
        end)
        if not ok or not group then return end
        local a = group:GetAnimations()
        a:SetFromAlpha(0)
        a:SetToAlpha(0)
        a:SetDuration(3600)
        group:SetLooping("REPEAT")
        fades[region] = group
    end
    if hide and not group:IsPlaying() then
        group:Play()
    elseif not hide and group:IsPlaying() then
        group:Stop()
    end
end

-- A game frame hidden while any of several reasons wants it so (the sidebar
-- drawing the world tooltip, a hidden buff icon's tooltip...)
local reasons = {}
function IMF.FadeFor(region, reason, on)
    if not region then return end
    local r = reasons[region]
    if not r then
        r = {}
        reasons[region] = r
    end
    r[reason] = on and true or nil
    IMF.Fade(region, next(r) ~= nil)
end

-- Playing on the controller (the game's own answer: its interface style)?
function IMF.OnController()
    local style = C_InputInterfaceStyle and C_InputInterfaceStyle.GetCurrentStyle
    if style then
        local ok, v = pcall(style)
        if ok and type(v) == "number" and not Secret(v) then
            local pad = Enum and Enum.InputDeviceInterfaceType and Enum.InputDeviceInterfaceType.Gamepad or 1
            if v == pad then return true end
        end
    end
    return C_GamePad and C_GamePad.IsEnabled and C_GamePad.IsEnabled() or false
end

-- The tooltip watch. A buff's tooltip under a parked cursor while you play on
-- the controller is hidden, whoever owns it: we learn a tooltip is a buff's
-- from the game filling it (post-hooks only, nothing changed), not from the
-- icon, so a frame we can't see popping it is caught too. The game's own buff
-- frame, while shown, keeps its tooltips (its gamepad browsing uses them).
IMF.gameAuraFrames = {}
local function Owned(owner, set)
    for _ = 1, 8 do
        if not owner then return false end
        if set[owner] then return true end
        local ok, parent = pcall(owner.GetParent, owner)
        owner = ok and parent or nil
    end
    return false
end
local function Describe(owner)
    local names = {}
    for _ = 1, 6 do
        if not owner then break end
        local ok, n = pcall(owner.GetDebugName or owner.GetName, owner)
        names[#names + 1] = (ok and type(n) == "string" and not Secret(n)) and n or "?"
        local okp, parent = pcall(owner.GetParent, owner)
        owner = okp and parent or nil
    end
    return table.concat(names, " < ")
end
local auraTip = false
IMF.lastAuraTip = nil
local function MarkAura()
    auraTip = true
    local ok, owner = pcall(GameTooltip.GetOwner, GameTooltip)
    IMF.lastAuraTip = ok and owner and Describe(owner) or "no owner"
end
if GameTooltip then
    for _, m in ipairs({ "SetUnitAura", "SetUnitBuff", "SetUnitDebuff", "SetUnitBuffByAuraInstanceID",
        "SetUnitDebuffByAuraInstanceID", "SetUnitAuraByAuraInstanceID", "SetPlayerBuff" }) do
        if type(GameTooltip[m]) == "function" and hooksecurefunc then
            pcall(hooksecurefunc, GameTooltip, m, MarkAura)
        end
    end
    local tdp = _G.TooltipDataProcessor
    local types = Enum and Enum.TooltipDataType
    if tdp and tdp.AddTooltipPostCall and types and types.UnitAura then
        pcall(tdp.AddTooltipPostCall, types.UnitAura, function(tip)
            if tip == GameTooltip then MarkAura() end
        end)
    end
    local function Clear() auraTip = false end
    pcall(GameTooltip.HookScript, GameTooltip, "OnHide", Clear)
    pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipCleared", Clear)
end
local tipWatch = CreateFrame("Frame")
tipWatch:SetScript("OnUpdate", function()
    local hide = false
    if GameTooltip and GameTooltip:IsShown() then
        local ok, owner = pcall(GameTooltip.GetOwner, GameTooltip)
        owner = ok and owner or nil
        local p = IMF.DB("player")
        local gameHidden = p.enabled and p.hideGameAuras
        local ofGame = owner and Owned(owner, IMF.gameAuraFrames)
        if ofGame then
            hide = gameHidden and true or false
        elseif (auraTip or (owner and IMF.ownAura[owner])) and IMF.OnController()
            and not IMF.DB("general").auraTooltips then
            hide = true
        end
    end
    if hide ~= tipWatch.hidden then
        tipWatch.hidden = hide
        IMF.FadeFor(GameTooltip, "auraTips", hide)
    end
end)

---------------------------------------------------------------------------
-- Modules: each registers Apply() (settings changed) and runs after login
---------------------------------------------------------------------------
IMF.modules = {}
function IMF.Module(name)
    local m = { name = name }
    IMF.modules[#IMF.modules + 1] = m
    IMF[name] = m
    return m
end

function IMF.ApplyAll()
    for _, m in ipairs(IMF.modules) do
        if m.Apply then
            local ok, err = pcall(m.Apply)
            if not ok then IMF.Print(m.name .. ": " .. tostring(err)) end
        end
    end
end

-- One error said once, then that piece stops (an error every frame floods the
-- game's error handler, whose popup can taint the gamepad's focus)
function IMF.Guard(label)
    local broken = false
    return function(fn, ...)
        if broken then return end
        local ok, err = pcall(fn, ...)
        if not ok then
            broken = true
            IMF.Print(label .. " stopped after an error: " .. tostring(err))
        end
        return ok
    end
end

---------------------------------------------------------------------------
-- Movers: every piece sits at (x, y) from the screen's centre. /imf unlock
-- shows a handle on each to drag with the touchpad; the settings' sliders
-- move them with the controller.
---------------------------------------------------------------------------
IMF.movers = {}

function IMF.Place(frame, section)
    local s = IMF.DB(section)
    local scale = math.max(0.3, math.min(3, s.scale or 1))
    frame:SetScale(scale)
    frame:ClearAllPoints()
    -- (offsets are in the frame's own scale: x, y are kept in the screen's)
    frame:SetPoint("CENTER", UIParent, "CENTER", (s.x or 0) / scale, (s.y or 0) / scale)
end

function IMF.Movable(frame, section, label)
    local h = CreateFrame("Frame", nil, UIParent)
    h:SetFrameStrata("DIALOG")
    h:SetAllPoints(frame)
    h:EnableMouse(true)
    h:SetMovable(true)
    h:RegisterForDrag("LeftButton")
    h:Hide()
    local bg = h:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.2, 0.6, 1, 0.25)
    local text = IMF.Text(h, IMF.FONT_PLAIN, 12, "OUTLINE")
    text:SetPoint("CENTER")
    text:SetText(label)
    h:SetScript("OnDragStart", function()
        frame:SetMovable(true)
        frame:SetClampedToScreen(true)
        frame:StartMoving()
    end)
    h:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        local s = IMF.DB(section)
        local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local cx, cy = frame:GetCenter()
        local ux, uy = UIParent:GetCenter()
        s.x = math.floor((cx * scale - ux) + 0.5)
        s.y = math.floor((cy * scale - uy) + 0.5)
        if s.dock then s.dock = false end   -- (dragged: it stays where you put it)
        IMF.Place(frame, section)
    end)
    IMF.movers[#IMF.movers + 1] = { handle = h, frame = frame, section = section }
end

IMF.unlocked = false
function IMF.SetUnlocked(on)
    if on and IMF.InCombat() then
        IMF.Print("Can't unlock in combat.")
        return
    end
    IMF.unlocked = on and true or false
    for _, m in ipairs(IMF.movers) do m.handle:SetShown(IMF.unlocked) end
    IMF.ApplyAll()
    IMF.Print(IMF.unlocked and "Unlocked: drag the blue boxes with the touchpad, then /imf lock."
        or "Locked.")
end

---------------------------------------------------------------------------
-- /imf
---------------------------------------------------------------------------
local function ResetSection(section)
    local db = IMF.DB()
    if not IMF.DEFAULTS[section] or section == "custom" then return false end
    db[section] = {}
    Merge(db[section], IMF.DEFAULTS[section])
    return true
end

local COLOR_SETTINGS = {
    ["arrow.color"] = true, ["arrow.textColor"] = true,
    ["compass.tickColor"] = true, ["compass.letterColor"] = true, ["compass.questColor"] = true,
    ["compass.otherQuestColor"] = true, ["compass.partyColor"] = true,
    ["cast.castColor"] = true, ["cast.channelColor"] = true, ["cast.textColor"] = true,
}

BINDING_HEADER_IMMERSEDFOREVER = "Immersed Forever"
BINDING_NAME_IMMERSEDFOREVER_TOGGLESIDEBAR = "Collapse / expand the sidebar"

SLASH_IMMERSEDFOREVER1 = "/imf"
SLASH_IMMERSEDFOREVER2 = "/immersed"
SlashCmdList.IMMERSEDFOREVER = function(msg)
    local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    if cmd == "unlock" or cmd == "move" then
        IMF.SetUnlocked(true)
    elseif cmd == "lock" then
        IMF.SetUnlocked(false)
    elseif cmd == "reset" then
        if rest == "all" then
            for k in pairs(IMF.DEFAULTS) do if k ~= "custom" then ResetSection(k) end end
            IMF.Print("Everything reset.")
        elseif ResetSection(rest) then
            IMF.Print(rest .. " reset.")
        else
            IMF.Print("Usage: /imf reset arrow | compass | cast | plates | target | player | bar | sidebar | all")
            return
        end
        IMF.ApplyAll()
    elseif cmd == "color" or cmd == "colour" then
        local key, hex = rest:match("^(%S+)%s+#?(%x%x%x%x%x%x)$")
        if not (key and COLOR_SETTINGS[key]) then
            IMF.Print("Usage: /imf color <setting> <rrggbb>, e.g. /imf color compass.questColor 33ccff")
            local list = {}
            for k in pairs(COLOR_SETTINGS) do list[#list + 1] = k end
            table.sort(list)
            IMF.Print("Settings: " .. table.concat(list, ", "))
            return
        end
        local section, field = key:match("^(%w+)%.(%w+)$")
        IMF.DB("custom")[key] = { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255,
            tonumber(hex:sub(5, 6), 16) / 255 }
        IMF.DB(section)[field] = "custom:" .. key
        IMF.ApplyAll()
        IMF.Print(key .. " set to #" .. hex .. ".")
    elseif cmd == "sidebar" or cmd == "toggle" then
        if IMF.Sidebar and IMF.Sidebar.Toggle then IMF.Sidebar.Toggle() end
    elseif cmd == "test" then
        if IMF.CastBar and IMF.CastBar.Demo then IMF.CastBar.Demo() end
        if IMF.PlayerFrame and IMF.PlayerFrame.Demo then IMF.PlayerFrame.Demo() end
        if IMF.Nameplates and IMF.Nameplates.Demo then IMF.Nameplates.Demo() end
        IMF.Print("Showing a test cast.")
    elseif cmd == "tooltip" or cmd == "tip" then
        IMF.Print("last buff tooltip came from: " .. tostring(IMF.lastAuraTip or "none yet"))
        IMF.Print("on the controller: " .. tostring(IMF.OnController()))
    elseif cmd == "arrow" then
        if IMF.QuestArrow and IMF.QuestArrow.Probe then IMF.QuestArrow.Probe() end
    else
        if IMF.Options and IMF.Options.Open and IMF.Options.Open() then return end
        IMF.Print("Settings: Options > AddOns > Immersed Forever.")
        IMF.Print("/imf unlock | lock - move the pieces with the touchpad")
        IMF.Print("/imf reset <arrow|compass|cast|plates|target|player|bar|sidebar|all>")
        IMF.Print("/imf color <setting> <rrggbb> - any colour you like")
        IMF.Print("/imf sidebar - collapse / expand the sidebar")
        IMF.Print("/imf test - a test cast on the cast bar")
        IMF.Print("/imf arrow - where the arrow points and why")
        IMF.Print("/imf tooltip - what popped the last buff tooltip")
    end
end

---------------------------------------------------------------------------
-- Login
---------------------------------------------------------------------------
local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function(self, event, name)
    if event == "ADDON_LOADED" and name == IMF.name then
        _G.ImmersedForeverDB = _G.ImmersedForeverDB or {}
        Merge(_G.ImmersedForeverDB, IMF.DEFAULTS)
    elseif event == "PLAYER_LOGIN" then
        -- (0.4's two aura sizes are one now: the debuffs' carries over)
        local tg = _G.ImmersedForeverDB.target
        if tg and tg.debuffSize then
            tg.auraSize = tg.debuffSize
            tg.debuffSize, tg.buffSize = nil, nil
        end
        -- (0.8.0's bar had a smaller D-pad and tight tiles: 0.8.1's even layout)
        local bar = _G.ImmersedForeverDB.bar
        if bar and (bar.layout or 1) < 2 then
            if bar.faceSize == 34 and bar.dpadSize == 28 then bar.faceSize, bar.dpadSize = 32, 32 end
            if bar.gap == 70 then bar.gap = 60 end
            bar.layout = 2
        end
        -- (0.8.2: glyphs the size of the game's footer glyphs, spacing by the borders)
        if bar and bar.layout < 3 then
            if bar.glyphSize == 28 then bar.glyphSize = 36 end
            if bar.spacing == 8 then bar.spacing = 4 end
            bar.layout = 3
        end
        -- (0.3's chords are gone: their players move to the View double-tap)
        local sb = _G.ImmersedForeverDB.sidebar
        if sb and (sb.toggleChord == "lr_left" or sb.toggleChord == "lr_right" or sb.toggleChord == "sticks") then
            sb.toggleChord = "view_double"
        end
        if IMF.Options and IMF.Options.Build then
            local ok, err = pcall(IMF.Options.Build)
            if not ok then IMF.Print("settings panel: " .. tostring(err)) end
        end
        IMF.ApplyAll()
        if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("ImprovedForever_Immersion") then
            IMF.Print("Improved Forever: Immersion is also on. Turn off its quest arrow, cast bar and nameplates "
                .. "(or the module) so they don't show twice.")
        end
        self:UnregisterEvent("PLAYER_LOGIN")
    end
end)
