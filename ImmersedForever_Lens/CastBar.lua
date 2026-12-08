-- Your cast bar, in Immersion's look: a long thin line that fills from the
-- middle out to both ends (a channel drains in from the ends), the spell's
-- icon in a diamond at its middle, its name over it, the time left under it.
-- Grey while it can't be interrupted, red with "Interrupted" when it's cut.
-- Placed higher than Immersion's by default, clear of the gamepad buttons,
-- and movable anywhere.
-- The cast's times can be secret in a fight: they're handed to the two halves
-- (status bars) as their min and max, the clock as their value, and the line
-- ends on the cast's end events, never by comparing them.
local IMF = ImmersedForever
local Try, Secret = IMF.Try, IMF.Secret

local CB = IMF.Module("CastBar")

local LINE_H = 3
local HUB = 32
local INTERRUPTED_HOLD = 0.6
local FADE_OUT = 0.35
local RED = { 0.9, 0.15, 0.15 }
local GREY = { 0.6, 0.6, 0.6 }

local frame = CreateFrame("Frame", "ImmersedForeverCastBar", UIParent)
frame:SetSize(IMF.DEFAULTS.cast.width, HUB + 30)
frame:SetFrameStrata("MEDIUM")
frame:EnableMouse(false)
frame:SetAlpha(0)

local line = CreateFrame("Frame", nil, frame)
line:SetPoint("LEFT")
line:SetPoint("RIGHT")
line:SetHeight(LINE_H)

local track = line:CreateTexture(nil, "BACKGROUND")
track:SetAllPoints()
track:SetColorTexture(0, 0, 0, 0.6)
local glow = line:CreateTexture(nil, "BACKGROUND", nil, 1)
glow:SetPoint("LEFT", line, "LEFT", 0, 0)
glow:SetPoint("RIGHT", line, "RIGHT", 0, 0)
glow:SetHeight(LINE_H * 4)
glow:SetTexture(IMF.WHITE)
glow:SetBlendMode("ADD")

local function Half(reverse)
    local b = CreateFrame("StatusBar", nil, line)
    b:SetStatusBarTexture(IMF.WHITE)
    b:SetMinMaxValues(0, 1)
    b:SetValue(0)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(0, 0, 0, 0)
    return b
end
local left, right = Half(), Half()
left:SetPoint("TOPLEFT", line, "TOPLEFT")
left:SetPoint("BOTTOMRIGHT", line, "BOTTOM")
right:SetPoint("TOPLEFT", line, "TOP")
right:SetPoint("BOTTOMRIGHT", line, "BOTTOMRIGHT")
-- (grey over the line while it can't be interrupted; its alpha set from the
-- game's yes / no, which can be secret)
local shield = line:CreateTexture(nil, "OVERLAY")
shield:SetAllPoints()
shield:SetColorTexture(GREY[1], GREY[2], GREY[3], 1)
shield:SetAlpha(0)

-- (the hub: the spell's icon in a diamond)
local hub = CreateFrame("Frame", nil, frame)
hub:SetSize(HUB, HUB)
hub:SetPoint("CENTER", line, "CENTER")
hub:SetFrameLevel(line:GetFrameLevel() + 3)
local rim = hub:CreateTexture(nil, "BACKGROUND")
rim:SetTexture(IMF.WHITE)
rim:SetSize(HUB * 0.78, HUB * 0.78)
rim:SetPoint("CENTER")
rim:SetRotation(math.rad(45))
local inner = hub:CreateTexture(nil, "BORDER")
inner:SetTexture(IMF.WHITE)
inner:SetSize(HUB * 0.68, HUB * 0.68)
inner:SetPoint("CENTER")
inner:SetRotation(math.rad(45))
inner:SetVertexColor(0.05, 0.05, 0.05, 1)
local icon = hub:CreateTexture(nil, "ARTWORK")
icon:SetSize(HUB * 0.6, HUB * 0.6)
icon:SetPoint("CENTER")
pcall(function()
    local mask = hub:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
end)

local name = IMF.Text(frame, IMF.FONT, 15)
name:SetPoint("BOTTOM", hub, "TOP", 0, 2)
name:SetWidth(400)
local timer = IMF.Text(frame, IMF.FONT_PLAIN, 11, "OUTLINE")
timer:SetPoint("TOP", hub, "BOTTOM", 0, -1)

IMF.Movable(frame, "cast", "Cast bar")

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
local state = { kind = nil, hold = nil, fade = nil, endMs = nil, demo = nil }

local function Casting()
    local d = state.demo
    if d then
        local now = GetTime() * 1000
        if now < d.endMs then return d.kind, d.text, d.icon, d.startMs, d.endMs, d.shield end
        state.demo = nil
        return nil
    end
    local cname, text, texture, startMs, endMs, _, _, notInterruptible = UnitCastingInfo("player")
    if Secret(cname) or cname ~= nil then return "cast", text, texture, startMs, endMs, notInterruptible end
    local chname, ctext, ctexture, cstart, cend, _, cnot = UnitChannelInfo("player")
    if Secret(chname) or chname ~= nil then return "channel", ctext, ctexture, cstart, cend, cnot end
end

local function Colors(kind)
    local s = IMF.DB("cast")
    if kind == "channel" then return IMF.Color(s.channelColor, "green") end
    return IMF.Color(s.castColor, "gold")
end

local function Paint(r, g, b, channel)
    if channel then
        -- (the time gone dark, growing in from the ends over the channel's colour)
        for _, h in ipairs({ left, right }) do
            h:SetStatusBarColor(0, 0, 0, 0.85)
            h.bg:SetColorTexture(r, g, b, 1)
        end
    else
        for _, h in ipairs({ left, right }) do
            h:SetStatusBarColor(r, g, b, 1)
            h.bg:SetColorTexture(0, 0, 0, 0)
        end
    end
    glow:SetVertexColor(r, g, b, 0.18)
    rim:SetVertexColor(r, g, b, 1)
end

local function Start()
    local kind, text, texture, startMs, endMs, notInterruptible = Casting()
    if not kind then return false end
    local channel = kind == "channel"
    -- (a cast fills outward from the middle: the left half reversed; a channel's
    -- dark grows inward from the ends: the right half reversed)
    left:SetReverseFill(not channel)
    right:SetReverseFill(channel)
    for _, h in ipairs({ left, right }) do
        if not Try(h.SetMinMaxValues, h, startMs, endMs) then return false end
        h:SetValue(GetTime() * 1000)
    end
    local r, g, b = Colors(kind)
    Paint(r, g, b, channel)
    if not Try(shield.SetAlphaFromBoolean, shield, notInterruptible, 0.6, 0) then shield:SetAlpha(0) end
    local s = IMF.DB("cast")
    if not (s.showName and Try(name.SetText, name, text)) then name:SetText("") end
    if not Try(icon.SetTexture, icon, texture) then icon:SetTexture(nil) end
    state.kind, state.hold, state.fade = kind, nil, nil
    state.endMs = (not Secret(endMs) and type(endMs) == "number") and endMs or nil
    frame:SetAlpha(1)
    return true
end

local function Stop(interrupted)
    if interrupted then
        state.kind, state.hold, state.fade = nil, GetTime() + INTERRUPTED_HOLD, nil
        for _, h in ipairs({ left, right }) do
            h:SetMinMaxValues(0, 1)
            h:SetValue(1)
            h:SetStatusBarColor(RED[1], RED[2], RED[3], 1)
            h.bg:SetColorTexture(0, 0, 0, 0)
        end
        rim:SetVertexColor(RED[1], RED[2], RED[3], 1)
        glow:SetVertexColor(RED[1], RED[2], RED[3], 0.2)
        shield:SetAlpha(0)
        name:SetText(INTERRUPTED or "Interrupted")
        timer:SetText("")
    else
        -- (done: full, then fading)
        if state.kind == "cast" then
            for _, h in ipairs({ left, right }) do
                h:SetMinMaxValues(0, 1)
                h:SetValue(1)
            end
        end
        state.kind, state.hold, state.fade = nil, nil, FADE_OUT
        timer:SetText("")
    end
end

local guard = IMF.Guard("The cast bar")

local function Tick(elapsed)
    if state.kind then
        local now = GetTime() * 1000
        left:SetValue(now)
        right:SetValue(now)
        local s = IMF.DB("cast")
        if s.showTimer and state.endMs then
            timer:SetFormattedText("%.1f", math.max(0, (state.endMs - now) / 1000))
            local r, g, b = IMF.Color(s.textColor, "gold")
            timer:SetTextColor(r, g, b)
        else
            timer:SetText("")
        end
        if state.demo and not Casting() then Stop(false) end
    elseif state.hold then
        if GetTime() > state.hold then
            state.hold, state.fade = nil, FADE_OUT
        end
    elseif state.fade then
        state.fade = state.fade - elapsed
        frame:SetAlpha(math.max(0, state.fade / FADE_OUT))
        if state.fade <= 0 then
            state.fade = nil
            frame:SetAlpha(0)
        end
    elseif IMF.unlocked then
        frame:SetAlpha(1)
    end
end

frame:SetScript("OnUpdate", function(_, elapsed) guard(Tick, elapsed) end)

local events = CreateFrame("Frame")
local function OnEvent(_, event)
    if not IMF.DB("cast").enabled or IMF.CastInFrame() then return end
    if event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED" then
        -- (only a cast of ours that's now gone turns red: a failed press while idle doesn't)
        if state.kind and not Casting() then Stop(true) end
    elseif event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        if not Start() and state.kind then Stop(false) end
    else
        Start()
    end
end
for _, e in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTIBLE",
    "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" }) do
    pcall(events.RegisterUnitEvent, events, e, "player")
end
events:SetScript("OnEvent", function(...) guard(OnEvent, ...) end)

local function GameBar()
    return _G.PlayerCastingBarFrame or _G.CastingBarFrame
end

function CB.Apply()
    local s = IMF.DB("cast")
    local w = s.matchTarget and IMF.DB("target").width or s.width
    frame:SetWidth(math.max(200, math.min(1200, w or 340)))
    IMF.Place(frame, "cast")
    local r, g, b = IMF.Color(s.textColor, "gold")
    name:SetTextColor(r, g, b)
    -- (your casts drawn on your player frame: this bar steps aside, and the
    -- game's stays hidden either way)
    local inFrame = IMF.CastInFrame()
    frame:SetShown(s.enabled and not inFrame and true or false)
    IMF.Fade(GameBar(), ((s.enabled and s.hideGame) or inFrame) and true or false)
    if s.enabled and not state.kind then
        if not Start() then frame:SetAlpha(IMF.unlocked and 1 or 0) end
    end
end

-- /imf test: a made-up 2.5 second cast
function CB.Demo()
    if IMF.CastInFrame() then return end
    local now = GetTime() * 1000
    state.demo = { kind = "cast", text = "Aimed Shot", icon = 135130, startMs = now, endMs = now + 2500, shield = false }
    Start()
end
