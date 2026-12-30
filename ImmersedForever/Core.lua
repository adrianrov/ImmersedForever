-- Immersed Forever: core. Saved settings, colours, small helpers shared by the
-- components, the movers (drag a piece anywhere with the touchpad), button
-- glyphs, the settings page and /imf. It shows nothing on its own: each
-- component (ImmersedForever_<Name>, e.g. ImmersedForever_Lens, the HUD)
-- is a separate addon that needs this one.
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
IMF.version = "1.27.0"

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------
IMF.DEFAULTS = {
    glyphs = { style = "auto" },
    menu = { accent = "gold", doubleStart = true, scale = 1.0, whatsNew = true },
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

IMF.Merge = Merge

-- A component's own settings, added to the shared saved table (filled in at
-- once if the table is already loaded, else when it loads)
function IMF.RegisterDefaults(defaults)
    for k, v in pairs(defaults) do
        -- (a section two files add to: both sets kept)
        if type(v) == "table" and type(IMF.DEFAULTS[k]) == "table" then
            for f, x in pairs(v) do IMF.DEFAULTS[k][f] = x end
        else
            IMF.DEFAULTS[k] = v
        end
    end
    if _G.ImmersedForeverDB then Merge(_G.ImmersedForeverDB, defaults) end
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
-- A white diamond, point to point across its square: the shape of a
-- cooldown sweep over a diamond tile (Cooldown:SetSwipeTexture)
IMF.DIAMOND = "Interface\\AddOns\\ImmersedForever\\Media\\Diamond"
IMF.PILL = "Interface\\AddOns\\ImmersedForever\\Media\\Pill"
-- White signs for small tags, eight 32 px squares in a row: a climbing
-- arrow, a bolt, a falling arrow, a tick, an hourglass, a moon, two empty
IMF.TAGS = "Interface\\AddOns\\ImmersedForever\\Media\\Tags"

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

-- A unit's raid marker (star, circle... skull) on a texture; answers whether
-- it has one. The game may say which one as a secret (its docs mark every
-- answer so): it can be drawn, never compared, so only "none" is told apart.
function IMF.RaidMark(texture, unit)
    if not (GetRaidTargetIndex and SetRaidTargetIconTexture) then return false end
    local ok, index = pcall(GetRaidTargetIndex, unit)
    if not ok or type(index) ~= "number" then return false end
    if not Secret(index) and (index < 1 or index > 8) then return false end
    return (pcall(SetRaidTargetIconTexture, texture, index))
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

---------------------------------------------------------------------------
-- A calmer screen: while a component asks for it (Creel, fishing), the HUD
-- pieces that don't matter now step back to an alpha, never hidden, and come
-- straight back in a fight or when it's over. IMF.Hush(reason, alpha) asks
-- (nil: done); IMF.HushAlpha() is the alpha asked for now (nil: none, or a
-- fight). A piece that sets its own alpha (the player frame, Quill) reads
-- HushAlpha in its own sums; the rest are handed to IMF.Hushable(frame) and
-- eased here.
---------------------------------------------------------------------------
local hushes = {}
function IMF.Hush(reason, alpha)
    hushes[reason] = alpha
end
function IMF.HushAlpha()
    if IMF.InCombat() or IMF.unlocked then return nil end
    local low
    for _, a in pairs(hushes) do
        if type(a) == "number" then low = math.min(low or 1, a) end
    end
    return low
end

local hushed = {}   -- (frame -> its alpha now, while it's hushed or easing back)
local hushList = {}
function IMF.Hushable(frame)
    if type(frame) ~= "table" or not frame.SetAlpha then return end
    for _, f in ipairs(hushList) do if f == frame then return end end
    hushList[#hushList + 1] = frame
end

-- (each frame's alpha one step on: down slowly, up quickly; a frame we
-- never touched is left alone)
function IMF.HushStep(elapsed)
    local goal = IMF.HushAlpha()
    for _, f in ipairs(hushList) do
        local a = hushed[f]
        if goal or a then
            a = a or 1
            local want = goal or 1
            if want < a then a = math.max(want, a - (elapsed or 0) * (1 - want) / 0.8)
            elseif want > a then a = math.min(want, a + (elapsed or 0) / 0.15) end
            pcall(f.SetAlpha, f, a)
            hushed[f] = (goal or a < 1) and a or nil
        end
    end
end
local hushDriver = CreateFrame("Frame")
hushDriver:SetScript("OnUpdate", function(_, elapsed) IMF.HushStep(elapsed) end)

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
            if not ok and IMF.LogError then IMF.LogError(m.name or "a module", err) end
            if not ok then IMF.Print(m.name .. ": " .. tostring(err)) end
        end
    end
end

-- One error said once, then that piece stops (an error every frame floods the
-- game's error handler, whose popup can taint the gamepad's focus). The
-- pieces stopped this session are in IMF.stopped (label: the error), for
-- /imf check.
IMF.stopped = {}
function IMF.Guard(label)
    local broken = false
    return function(fn, ...)
        if broken then return end
        local ok, err = pcall(fn, ...)
        if not ok then
            broken = true
            IMF.stopped[label] = tostring(err)
            IMF.Print(label .. " stopped after an error: " .. tostring(err))
            if IMF.LogError then IMF.LogError(label, err) end
        end
        return ok
    end
end

---------------------------------------------------------------------------
-- Movers: every piece sits at (x, y) from the screen's centre. The layout
-- editor (Layout.lua: /imf unlock, the settings' Edit layout) shows a box on
-- each to drag with the touchpad or nudge with the pad; the settings'
-- sliders move them too.
---------------------------------------------------------------------------

function IMF.Place(frame, section)
    local s = IMF.DB(section)
    local scale = math.max(0.3, math.min(3, s.scale or 1))
    frame:SetScale(scale)
    frame:ClearAllPoints()
    -- (offsets are in the frame's own scale: x, y are kept in the screen's)
    frame:SetPoint("CENTER", UIParent, "CENTER", (s.x or 0) / scale, (s.y or 0) / scale)
end

-- IMF.Movable, IMF.SetUnlocked and the editor itself: Layout.lua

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

-- Settings /imf color can set: each component adds its own
IMF.colorSettings = {}
function IMF.ColorSettings(keys)
    for _, k in ipairs(keys) do IMF.colorSettings[k] = true end
end

-- Components (the addons built on this core) add their own /imf words
IMF.commands, IMF.commandHelp = {}, {}
function IMF.Command(words, fn, help)
    for _, w in ipairs(type(words) == "table" and words or { words }) do IMF.commands[w] = fn end
    if help then IMF.commandHelp[#IMF.commandHelp + 1] = help end
end

local function Sections()
    local list = {}
    for k in pairs(IMF.DEFAULTS) do if k ~= "custom" then list[#list + 1] = k end end
    table.sort(list)
    return table.concat(list, " | ")
end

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
        -- (the settings in use kept first: Undo on the Profiles page)
        if (rest == "all" or (IMF.DEFAULTS[rest] and rest ~= "custom")) and IMF.Profiles then
            IMF.Profiles.Backup("Reset " .. rest)
        end
        if rest == "all" then
            for k in pairs(IMF.DEFAULTS) do if k ~= "custom" then ResetSection(k) end end
            IMF.Print("Everything reset.")
        elseif ResetSection(rest) then
            IMF.Print(rest .. " reset.")
        else
            IMF.Print("Usage: /imf reset " .. Sections() .. " | all")
            return
        end
        IMF.ApplyAll()
    elseif cmd == "color" or cmd == "colour" then
        local key, hex = rest:match("^(%S+)%s+#?(%x%x%x%x%x%x)$")
        if not (key and IMF.colorSettings[key]) then
            IMF.Print("Usage: /imf color <setting> <rrggbb>, e.g. /imf color compass.questColor 33ccff")
            local list = {}
            for k in pairs(IMF.colorSettings) do list[#list + 1] = k end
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
    elseif cmd == "gamestyle" then
        if rest == "reset" then IMF.Glyphs.ApplyToGame(true)
        elseif rest == "check" then IMF.Glyphs.ProbeGame()
        else IMF.Glyphs.ApplyToGame(false) end
    elseif cmd == "components" or cmd == "version" then
        IMF.Print("core " .. IMF.version)
        for _, c in ipairs(IMF.components) do IMF.Print(c.title .. " " .. tostring(c.version)) end
    elseif IMF.commands[cmd] then
        IMF.commands[cmd](rest)
    else
        if IMF.Options and IMF.Options.Open and IMF.Options.Open() then return end
        IMF.Print("Settings: Options > AddOns > Immersed Forever.")
        IMF.Print("/imf unlock | lock - the layout editor: move the pieces with the touchpad or the pad")
        IMF.Print("/imf reset <" .. Sections() .. " | all>")
        IMF.Print("/imf color <setting> <rrggbb> - any colour you like")
        IMF.Print("/imf components - what's installed, with versions")
        IMF.Print("/imf gamestyle [check | reset] - the game's own prompts in your glyph style (experimental)")
        for _, h in ipairs(IMF.commandHelp) do IMF.Print(h) end
    end
end

---------------------------------------------------------------------------
-- Components: each addon built on this core says who it is (its title on
-- the settings page, its version) and adds its settings, words and login
-- steps. A component's folder is ImmersedForever_<Name>.
---------------------------------------------------------------------------
IMF.components = {}
function IMF.Component(info)
    local version = info.version
    if not version and info.addon then
        local get = C_AddOns and C_AddOns.GetAddOnMetadata or _G.GetAddOnMetadata
        if get then
            local ok, v = pcall(get, info.addon, "Version")
            if ok and type(v) == "string" then version = v end
        end
    end
    info.version = version or "?"
    IMF.components[#IMF.components + 1] = info
    return info
end

-- Steps run at login, before the settings panel is built (moving old
-- settings to new names, warnings)
IMF.loginSteps = {}
function IMF.OnLogin(fn) IMF.loginSteps[#IMF.loginSteps + 1] = fn end

---------------------------------------------------------------------------
-- Login
---------------------------------------------------------------------------
local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function(self, event, name)
    if event == "ADDON_LOADED" and name == IMF.name then
        -- (no saved settings yet: a new install, not an update)
        IMF.newInstall = _G.ImmersedForeverDB == nil
        _G.ImmersedForeverDB = _G.ImmersedForeverDB or {}
        Merge(_G.ImmersedForeverDB, IMF.DEFAULTS)
    elseif event == "PLAYER_LOGIN" then
        -- (the components' settings, in case one was added before the table loaded)
        _G.ImmersedForeverDB = _G.ImmersedForeverDB or {}
        Merge(_G.ImmersedForeverDB, IMF.DEFAULTS)
        -- (this character's profile, before anything reads a setting)
        if IMF.Profiles and IMF.Profiles.OnLogin then
            local ok, err = pcall(IMF.Profiles.OnLogin)
            if not ok then IMF.Print("profiles: " .. tostring(err)) end
        end
        for _, fn in ipairs(IMF.loginSteps) do
            local ok, err = pcall(fn)
            if not ok then IMF.Print("login: " .. tostring(err)) end
        end
        if IMF.Options and IMF.Options.Build then
            local ok, err = pcall(IMF.Options.Build)
            if not ok then IMF.Print("settings panel: " .. tostring(err)) end
        end
        IMF.ApplyAll()
        if #IMF.components == 0 then
            IMF.Print("only the core is installed. Add a component (Immersed Forever: Lens) for something to show.")
        end
        self:UnregisterEvent("PLAYER_LOGIN")
    end
end)
