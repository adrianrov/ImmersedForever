-- Immersed Forever: Quill. The game's own chat, made for the Steam Deck:
-- the chat window placed and sized with the layout editor (bottom left to
-- start), bigger text, a background you pick, fading out when nothing is
-- said, shorter channel names, alerts for whispers and your name
-- (Alerts.lua), quick replies and scrolling from the pad (Reply.lua).
--
-- Like Sextant, it moves the game's chat frame rather than drawing a chat:
-- every channel, link, tab and other addon keeps working. What it takes is
-- remembered, and turning it off gives every piece back. It never types for
-- you: typing stays with the Steam keyboard (Steam + X) or a keyboard addon
-- (FlickChat, Improved Forever's chat).
--
-- Forever rules kept here:
-- * Chat text can be secret in some fights: read only when it isn't.
-- * No game function is replaced and no AddMessage wrapped: channel names
--   change through the game's own message filters, the rest through its
--   own chat functions (FCF_*), post-hooks only.
-- * The side buttons are drawn at alpha 0 (IMF.Fade), never hidden.
local IMF = ImmersedForever

local Q = IMF.Component({ key = "quill", title = "Quill", addon = "ImmersedForever_Quill",
    icon = 132914, about = "The chat: size, fading, alerts, quick replies.",   -- (INV_Feather_01)
    notes = "The chat for the Deck: bigger, placed, fading when quiet, short channel names, alerts and quick replies." })
IMF.Quill = Q

IMF.RegisterDefaults({
    quill = {
        enabled = true, x = 0, y = 0, placed = false, scale = 1.0,
        place = true, width = 400, height = 150,
        fontSize = 15, bgAlpha = 0.35, hideButtons = true,
        fade = true, fadeDelay = 15, fadeAlpha = 0.2, fadeCombat = false,
        channelNames = "short", classColors = true,
        backToBottom = 30,
        alerts = true, alertWhisper = true, alertName = true, alertSound = true, alertVibrate = true,
        alertBanner = true, alertWords = "",
        phrases = "ty\nomw\ninv pls\nbrb\ngg\nOne sec, typing on a Steam Deck",
        replyChannel = "auto", imNotice = true,
    },
})

local M = IMF.Module("QuillChat")

local TAB_H = 26        -- the tabs over the chat
local EDIT_H = 30       -- the typing line under it
local MARGIN = 8        -- from the screen's edges, where it starts

local function Num(v, default)
    if IMF.Number(v) then return v end
    return default
end
local function Words(v) return type(v) == "string" and not IMF.Secret(v) and v or nil end
local function S() return IMF.DB("quill") end

---------------------------------------------------------------------------
-- Another chat addon: Quill's window and names step aside rather than fight
-- it (alerts and quick replies still work)
---------------------------------------------------------------------------
local RIVALS = { "Prat-3.0", "Chatter", "Glass", "Chattynator", "BasicChatMods" }

function Q.Rival()
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded
    if not loaded then return nil end
    for _, name in ipairs(RIVALS) do
        if loaded(name) then return name end
    end
    if loaded("ElvUI") then
        local E = _G.ElvUI and _G.ElvUI[1]
        local chat = E and E.private and E.private.chat
        if not (chat and chat.enable == false) then return "ElvUI" end
    end
end

---------------------------------------------------------------------------
-- Channel names: "[2. Trade - City]" as "[2. Trade]" or "[2]"
---------------------------------------------------------------------------
function Q.ShortChannel(name, mode)
    if type(name) ~= "string" or IMF.Secret(name) or mode == "full" then return name end
    local num, rest = name:match("^(%d+)%.%s*(.*)$")
    if mode == "number" and num then return num end
    rest = rest or name
    -- (the zone the channel belongs to, after " - ")
    local base = rest:match("^(.-)%s+%-%s+.+$") or rest
    if base == "" then return name end
    return num and (num .. ". " .. base) or base
end

-- The game's own message filter: hands the line back with a shorter
-- channel name (its 4th value); everything else as it came
local function ChannelFilter(_, _, ...)
    local s = S()
    local n = select("#", ...)
    local args = { ... }
    if s.enabled and s.channelNames ~= "full" and not Q.rivalNow then
        args[4] = Q.ShortChannel(args[4], s.channelNames)
    end
    return false, unpack(args, 1, n)
end
Q.ChannelFilter = ChannelFilter

local filtered = false
local function AddFilters()
    if filtered or not ChatFrame_AddMessageEventFilter then return end
    filtered = true
    ChatFrame_AddMessageEventFilter("CHAT_MSG_CHANNEL", ChannelFilter)
end

-- Class-coloured names: the game's own setting, turned on for each kind of line
local CLASS_TYPES = { "SAY", "YELL", "EMOTE", "WHISPER", "WHISPER_INFORM", "PARTY", "PARTY_LEADER", "RAID",
    "RAID_LEADER", "RAID_WARNING", "GUILD", "OFFICER", "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER" }
local function ClassColors()
    if not S().classColors then return end
    local set = _G.SetChatColorNameByClass
    if set then
        for _, t in ipairs(CLASS_TYPES) do pcall(set, t, true) end
        for i = 1, 20 do pcall(set, "CHANNEL" .. i, true) end
    end
    if C_CVar and C_CVar.GetCVar and C_CVar.GetCVar("chatClassColorOverride") == "1" then
        pcall(C_CVar.SetCVar, "chatClassColorOverride", "0")
    end
end

---------------------------------------------------------------------------
-- The chat frames
---------------------------------------------------------------------------
function Q.Frames()
    local list = {}
    for i = 1, Num(_G.NUM_CHAT_WINDOWS, 10) do
        local f = _G["ChatFrame" .. i]
        if type(f) == "table" and f.AddMessage then list[#list + 1] = f end
    end
    return list
end

-- The chat on screen: the tab picked, else the first
function Q.Current()
    local f = _G.SELECTED_CHAT_FRAME
    if type(f) == "table" and f.ScrollUp then return f end
    return _G.ChatFrame1
end

-- The pieces drawn at alpha 0 when the side buttons are put away
local BUTTONS = {
    "ChatFrameMenuButton", "ChatFrameChannelButton", "ChatFrameToggleVoiceDeafenButton",
    "ChatFrameToggleVoiceMuteButton", "QuickJoinToastButton", "FriendsMicroButton", "ChatFrame1ButtonFrame",
}
Q.BUTTONS = BUTTONS

---------------------------------------------------------------------------
-- Our holder: what the layout editor moves. The chat frame fills it, the
-- tabs over it and the typing line under it inside its box.
---------------------------------------------------------------------------
local holder = CreateFrame("Frame", "ImmersedForeverQuill", UIParent)
holder:SetFrameStrata("BACKGROUND")
holder:SetSize(400, 150)
holder:Hide()
Q.holder = holder

function Q.Size(s)
    s = s or S()
    local w = math.max(240, math.min(900, s.width or 400))
    local h = math.max(80, math.min(600, s.height or 150))
    return w, h + TAB_H + EDIT_H
end

-- Where it starts: the bottom-left corner
function Q.DefaultPlace(s)
    s = s or S()
    local w, h = Q.Size(s)
    local scale = s.scale or 1
    local uw, uh = Num(UIParent:GetWidth(), 1280), Num(UIParent:GetHeight(), 800)
    s.x = math.floor(-uw / 2 + w * scale / 2 + MARGIN)
    s.y = math.floor(-uh / 2 + h * scale / 2 + MARGIN)
    s.placed = true
end

---------------------------------------------------------------------------
-- Taking the chat frame's place, and giving it back
---------------------------------------------------------------------------
local saved          -- how the game had ChatFrame1: { points, w, h }
local placing = false
local taken = false

local function Backup()
    local db = IMF.DB()
    if type(db.quillBackup) ~= "table" then db.quillBackup = {} end
    return db.quillBackup
end

local function SaveChat(f)
    if saved then return end
    saved = { points = {} }
    local w, h = f:GetSize()
    saved.w, saved.h = Num(w, 0), Num(h, 0)
    for i = 1, Num(f:GetNumPoints(), 0) do saved.points[i] = { f:GetPoint(i) } end
end

local Relayout
local guarded = false
local function Guard(f)
    if guarded or not f.SetPoint then return end
    guarded = true
    -- (the game puts it back where it saved it, at a login or a resize: ours again)
    hooksecurefunc(f, "SetPoint", function()
        if placing or not taken then return end
        C_Timer.After(0, function() if Relayout then Relayout() end end)
    end)
end

-- The game's own resize grabber: ours sits over it while Quill places the chat
local function GameGrip()
    local f = _G.ChatFrame1
    return _G.ChatFrame1ResizeButton or (f and f.ResizeButton)
end

local function Take()
    local f = _G.ChatFrame1
    if taken or not f then return end
    taken = true
    if type(GameGrip()) == "table" then IMF.FadeFor(GameGrip(), "quill-grip", true) end
    SaveChat(f)
    Guard(f)
end

local function Give()
    if not taken then return end
    taken = false
    if type(GameGrip()) == "table" then IMF.FadeFor(GameGrip(), "quill-grip", false) end
    local f = _G.ChatFrame1
    if f and saved then
        placing = true
        f:ClearAllPoints()
        for _, p in ipairs(saved.points) do f:SetPoint(unpack(p)) end
        if saved.w > 0 and saved.h > 0 then f:SetSize(saved.w, saved.h) end
        placing = false
        if _G.FCF_SavePositionAndDimensions then pcall(_G.FCF_SavePositionAndDimensions, f) end
    end
    saved = nil
    holder:Hide()
end
Q.Give = Give

function Relayout()
    local f = _G.ChatFrame1
    if not (taken and f) then return end
    local s = S()
    local w, h = Q.Size(s)
    holder:SetSize(w, h)
    IMF.Place(holder, "quill")
    placing = true
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -TAB_H)
    f:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 0, EDIT_H)
    placing = false
    holder:Show()
end
Q.Relayout = function() if Relayout then Relayout() end end

---------------------------------------------------------------------------
-- Resize: a corner to drag, as the game's own chat has, over the chat's
-- bottom-right corner (the game's grabber under it). The top-left corner
-- stays put while you drag; the size is Quill's width and height.
---------------------------------------------------------------------------
local GRIP = 18
local grip = CreateFrame("Button", nil, holder)
grip:SetSize(GRIP, GRIP)
grip:SetFrameStrata("DIALOG")
grip:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 0, EDIT_H)
grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
grip:SetAlpha(0)
Q.grip = grip

local function Cursor()
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    return (x or 0) / scale, (y or 0) / scale
end

-- The new width, height and centre for a drag of (dx, dy) screen pixels from
-- where it started (start = { w, h, x, y }); the top-left corner stays
function Q.Resized(start, dx, dy, scale)
    scale = scale or 1
    local w = math.max(240, math.min(900, start.w + dx / scale))
    local h = math.max(80, math.min(600, start.h - dy / scale))
    w, h = math.floor(w + 0.5), math.floor(h + 0.5)
    local x = start.x + (w - start.w) * scale / 2
    local y = start.y - (h - start.h) * scale / 2
    return w, h, math.floor(x + 0.5), math.floor(y + 0.5)
end

local drag
grip:SetScript("OnMouseDown", function()
    local s = S()
    local cx, cy = Cursor()
    drag = { w = s.width or 400, h = s.height or 150, x = s.x or 0, y = s.y or 0, cx = cx, cy = cy }
    Q.Wake()
end)
local function StopDrag()
    if not drag then return end
    drag = nil
    Q.Relayout()
end
grip:SetScript("OnMouseUp", StopDrag)
grip:SetScript("OnHide", StopDrag)
grip:SetScript("OnUpdate", function()
    -- (shown while the mouse is on the chat, as the game's grabber is)
    local near = drag or IMF.unlocked or (MouseIsOver and MouseIsOver(holder))
    grip:SetAlpha(near and 1 or 0)
    if not drag then return end
    if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then return StopDrag() end
    local s = S()
    local cx, cy = Cursor()
    s.width, s.height, s.x, s.y = Q.Resized(drag, cx - drag.cx, cy - drag.cy, s.scale or 1)
    Q.Relayout()
end)

---------------------------------------------------------------------------
-- Text size and background: the game's own calls, what it had kept to give back
---------------------------------------------------------------------------
local function WindowInfo(i)
    if not _G.GetChatWindowInfo then return nil end
    local ok, _, size, _, _, _, alpha = pcall(_G.GetChatWindowInfo, i)
    if not ok then return nil end
    return Num(size), Num(alpha)
end

local styled = false
local function Style(on)
    local b = Backup()
    b.font, b.alpha = b.font or {}, b.alpha or {}
    local s = S()
    for i, f in ipairs(Q.Frames()) do
        local size, alpha = WindowInfo(i)
        if on then
            if not styled then
                if b.font[i] == nil then b.font[i] = size end
                if b.alpha[i] == nil then b.alpha[i] = alpha end
            end
            if _G.FCF_SetChatWindowFontSize and size ~= s.fontSize then
                pcall(_G.FCF_SetChatWindowFontSize, nil, f, s.fontSize)
            end
            if _G.FCF_SetWindowAlpha and math.abs((alpha or -1) - (s.bgAlpha or 0)) > 0.005 then
                pcall(_G.FCF_SetWindowAlpha, f, s.bgAlpha)
            end
        elseif styled then
            if b.font[i] and _G.FCF_SetChatWindowFontSize then pcall(_G.FCF_SetChatWindowFontSize, nil, f, b.font[i]) end
            if b.alpha[i] and _G.FCF_SetWindowAlpha then pcall(_G.FCF_SetWindowAlpha, f, b.alpha[i]) end
        end
    end
    if not on and styled then b.font, b.alpha = nil, nil end
    styled = on
    for _, name in ipairs(BUTTONS) do
        local btn = _G[name]
        if type(btn) == "table" then IMF.FadeFor(btn, "quill", on and s.hideButtons) end
    end
end

---------------------------------------------------------------------------
-- Idle fade: after a while with no new line the chat dims to an alpha you
-- pick, drawn by animations of ours (the game's frames keep their own alpha)
---------------------------------------------------------------------------
local fader = CreateFrame("Frame")
local dims = {}            -- region -> its animation group
local lastLine = 0         -- (a new line, the pad or the mouse on the chat)
Q.alpha = 1

local function Dim(region, alpha)
    if type(region) ~= "table" or not region.GetObjectType then return end
    local g = dims[region]
    if alpha >= 0.999 then
        if g and g:IsPlaying() then g:Stop() end
        return
    end
    if not g then
        local ok
        ok, g = pcall(function()
            local group = fader:CreateAnimationGroup()
            local a = group:CreateAnimation("Alpha")
            a:SetTarget(region)
            a:SetDuration(3600)
            group:SetLooping("REPEAT")
            return group
        end)
        if not ok or not g then return end
        dims[region] = g
    end
    local a = g:GetAnimations()
    g:Stop()
    a:SetFromAlpha(alpha)
    a:SetToAlpha(alpha)
    g:Play()
end

local function DimRegions()
    local list = {}
    for i, f in ipairs(Q.Frames()) do
        list[#list + 1] = f
        list[#list + 1] = _G["ChatFrame" .. i .. "Tab"]
    end
    list[#list + 1] = _G.GeneralDockManager
    return list
end

function Q.Wake()
    lastLine = GetTime()
end

-- Is someone at the chat: the typing line focused, the mouse over it, the editor up?
local function Busy()
    local box = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if box and box.chatFrame then return true end
    if IMF.unlocked then return true end
    local f = _G.ChatFrame1
    if f and MouseIsOver and holder:IsShown() and MouseIsOver(holder) then return true end
    if Q.Reply and Q.Reply.IsOpen and Q.Reply.IsOpen() then return true end
    return false
end

-- The alpha the chat goes to now (eased: down slowly, up quickly)
function Q.FadeAlpha(s, now, elapsed, busy)
    local goal = 1
    if s.enabled and s.fade then
        if busy then lastLine = now end
        if now - lastLine >= (s.fadeDelay or 15) then
            goal = math.max(0, math.min(1, s.fadeAlpha or 0.2))
        end
    end
    -- (a calmer screen asked for, while fishing: a whisper still wakes it)
    local hush = IMF.HushAlpha and IMF.HushAlpha()
    if hush and s.enabled and not busy and now - lastLine >= 3 then goal = math.min(goal, hush) end
    local a = Q.alpha
    if goal < a then a = math.max(goal, a - (elapsed or 0) * (1 - goal) / 1.5)
    elseif goal > a then a = math.min(goal, a + (elapsed or 0) / 0.2) end
    Q.alpha = a
    return a
end

-- (a new line in a chat that's on screen wakes it)
local hookedLines = {}
local function HookLines()
    for _, f in ipairs(Q.Frames()) do
        if not hookedLines[f] then
            hookedLines[f] = true
            hooksecurefunc(f, "AddMessage", function(self)
                if self:IsVisible() then lastLine = GetTime() end
            end)
            -- (a scroll by the wheel or the touch: the auto return waits again)
            if f.ScrollUp then hooksecurefunc(f, "ScrollUp", function() Q.scrolledAt = GetTime() end) end
        end
    end
end

---------------------------------------------------------------------------
-- Scrolling (the bindings) and the way back to the newest line
---------------------------------------------------------------------------
Q.scrolledAt = 0

function Q.Scroll(dir)
    local f = Q.Current()
    if not f then return end
    Q.Wake()
    Q.scrolledAt = GetTime()
    if dir == "bottom" then
        if f.ScrollToBottom then f:ScrollToBottom() end
    elseif dir > 0 then
        f:ScrollUp()
    else
        f:ScrollDown()
    end
end

-- Seconds before it goes back to the newest line, nil when it shouldn't
function Q.BottomDue(now)
    local wait = S().backToBottom or 0
    local f = Q.Current()
    if wait <= 0 or not (f and f.AtBottom) or f:AtBottom() then return nil end
    return Q.scrolledAt + wait - now
end

---------------------------------------------------------------------------
-- The watch: the fade and the way back, a few times a second
---------------------------------------------------------------------------
local guard = IMF.Guard("Quill")
local since, lastAlpha = 0, 1
fader:SetScript("OnUpdate", function(_, elapsed)
    since = since + elapsed
    if since < 0.05 then return end
    local step = since
    since = 0
    guard(function()
        local s = S()
        local on = s.enabled and (s.fade or IMF.HushAlpha()) and not Q.rivalNow
        local now = GetTime()
        if s.fadeCombat and IMF.InCombat() then lastLine = now end
        local a = on and Q.FadeAlpha(s, now, step, Busy()) or 1
        if not on then Q.alpha = 1 end
        local low = math.max(0, math.min(1, s.fadeAlpha or 0.2))
        if a ~= lastAlpha and (math.abs(a - lastAlpha) > 0.02 or a >= 0.999 or a <= low) then
            lastAlpha = a
            for _, r in ipairs(DimRegions()) do Dim(r, a) end
        end
        if s.enabled then
            local due = Q.BottomDue(now)
            if due and due <= 0 then
                local f = Q.Current()
                if f and f.ScrollToBottom then f:ScrollToBottom() end
            end
        end
    end)
end)

---------------------------------------------------------------------------
-- Forever on the pad shows the chat's typing line only with the IM chat style
---------------------------------------------------------------------------
function Q.ChatStyle()
    local get = C_CVar and C_CVar.GetCVar or _G.GetCVar
    local ok, v = pcall(get, "chatStyle")
    return ok and Words(v) or nil
end

function Q.UseIM()
    if InCombatLockdown() then return false end
    local set = C_CVar and C_CVar.SetCVar or _G.SetCVar
    pcall(set, "chatStyle", "im")
    if Q.ChatStyle() == "im" then
        IMF.Print("Quill: the chat style is IM now.")
        return true
    end
    IMF.Print("Quill: the game kept its chat style. Pick IM in Options > Social > Chat Style.")
    return false
end

local noticed = false
local function IMNotice()
    local s = S()
    if noticed or not s.imNotice or not IMF.OnController() then return end
    local style = Q.ChatStyle()
    if style and style ~= "im" then
        noticed = true
        IMF.Print("Quill: on the controller, Forever shows the chat's typing line only with the IM chat style "
            .. "(Options > Social > Chat Style). Quill's settings have a button for it.")
    end
end

---------------------------------------------------------------------------
-- Apply: on, off, or another chat addon in charge
---------------------------------------------------------------------------
local pending = false
local warned = false

function M.Apply()
    local s = S()
    if InCombatLockdown() then pending = true return end
    AddFilters()
    HookLines()
    local rival = Q.Rival()
    Q.rivalNow = rival
    if rival and s.enabled and not warned then
        warned = true
        IMF.Print(("Quill leaves the chat window to %s. Its alerts and quick replies still work."):format(rival))
    end
    if not s.enabled or rival then
        Give()
        Style(false)
        return
    end
    Style(true)
    ClassColors()
    if s.place then
        if not s.placed or (s.x == 0 and s.y == 0) then Q.DefaultPlace(s) end
        Take()
        Relayout()
    else
        Give()
    end
    lastLine = GetTime()
    IMNotice()
end

function Q.Taken() return taken end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("UPDATE_CHAT_WINDOWS")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
local applying = false
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        if pending then pending = false M.Apply() end
        return
    end
    -- (the game lays its chat windows out again: ours on top; never from
    -- inside our own Apply, whose font and alpha calls can say it too)
    if applying or not _G.ImmersedForeverDB then return end
    applying = true
    pcall(M.Apply)
    applying = false
end)

IMF.Movable(holder, "quill", "Chat")

---------------------------------------------------------------------------
-- /imf quill [probe | reset | phrase ...]
---------------------------------------------------------------------------
local PROBE_NAMES = {
    "ChatFrame1", "ChatFrame2", "ChatFrame1Tab", "ChatFrame1EditBox", "GeneralDockManager", "ChatFrame1ButtonFrame",
    "ChatFrameMenuButton", "ChatFrameChannelButton", "QuickJoinToastButton", "FriendsMicroButton",
    "ChatFrameToggleVoiceDeafenButton", "ChatFrameToggleVoiceMuteButton", "ChatAlertFrame",
}
local PROBE_API = {
    "ChatFrame_AddMessageEventFilter", "ChatFrame_OpenChat", "FCF_SetChatWindowFontSize", "FCF_SetWindowAlpha",
    "FCF_SavePositionAndDimensions", "GetChatWindowInfo", "SetChatColorNameByClass", "SendChatMessage",
    "C_ChatInfo.SendChatMessage", "ChatEdit_GetLastTellTarget", "C_GamePad.SetVibration", "GetCurrentKeyBoardFocus",
}

local function Lookup(path)
    local v = _G
    for part in path:gmatch("[^%.]+") do
        if type(v) ~= "table" then return nil end
        v = v[part]
    end
    return v
end

function Q.Probe(say)
    say = say or IMF.Print
    local have, missing = {}, {}
    for _, name in ipairs(PROBE_NAMES) do
        local f = _G[name]
        if type(f) == "table" then
            local parent = f.GetParent and f:GetParent()
            local pname = parent and parent.GetName and parent:GetName() or "-"
            have[#have + 1] = name .. " (in " .. tostring(pname) .. ")"
        else
            missing[#missing + 1] = name
        end
    end
    local api, noApi = {}, {}
    for _, name in ipairs(PROBE_API) do
        if type(Lookup(name)) == "function" then api[#api + 1] = name else noApi[#noApi + 1] = name end
    end
    say("Quill probe. Frames: " .. table.concat(have, ", "))
    say("Not there: " .. table.concat(missing, ", "))
    say("API: " .. table.concat(api, ", "))
    say("No API: " .. table.concat(noApi, ", "))
    local f = _G.ChatFrame1
    local managed = f and (f.isManagedFrame or f.system) and "yes" or "no"
    say(("Chat style %s, on the pad %s, Edit Mode owns the chat %s, windows %d, placed by Quill %s")
        :format(tostring(Q.ChatStyle()), tostring(IMF.OnController()), managed, #Q.Frames(), tostring(taken)))
    if Q.rivalNow then say("Another chat addon: " .. Q.rivalNow) end
    return have, missing, api, noApi
end

-- The probe in /imf report too
if IMF.ReportPart then IMF.ReportPart("Quill probe", function(say) Q.Probe(say) end) end

IMF.Command("quill", function(rest)
    local word, more = (rest or ""):match("^(%S*)%s*(.-)$")
    if word == "probe" then Q.Probe()
    elseif word == "reset" then
        S().placed = false
        M.Apply()
    elseif word == "phrase" or word == "phrases" then
        if Q.Reply then Q.Reply.Command(more) end
    elseif word == "im" then Q.UseIM()
    elseif word == "thanks" or word == "thank" then
        if Q.Thanks then Q.Thanks.Command(more) end
    else
        if Q.Reply then Q.Reply.Toggle() end
    end
end, "/imf quill [probe | reset | im | phrase add <text> | phrase remove <n> | phrase list | thanks <text>] - quick replies; probe: what the game's chat has; reset: back to the corner; im: the IM chat style; thanks: the whisper sent for a buff")

BINDING_HEADER_IMMERSEDFOREVER_QUILL = "Immersed Forever: Quill"
BINDING_NAME_IMMERSEDFOREVER_QUILL_REPLY = "Quick replies"
BINDING_NAME_IMMERSEDFOREVER_QUILL_SCROLLUP = "Scroll the chat up"
BINDING_NAME_IMMERSEDFOREVER_QUILL_SCROLLDOWN = "Scroll the chat down"
BINDING_NAME_IMMERSEDFOREVER_QUILL_BOTTOM = "Chat: back to the newest line"
