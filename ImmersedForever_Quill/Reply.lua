-- Quill's quick replies: your saved lines, sent from the pad without a
-- keyboard. The "Quick replies" binding (or /imf quill) opens the list over
-- the chat: up / down pick a line, LT / RT the channel, A sends it, Y opens
-- the chat on that channel to type your own line, B closes. Out of a fight
-- only (the pad is lent with override bindings, which a fight forbids).
-- The pad's presses reach us as clicks on buttons of ours, so a line goes
-- out from the press itself, as the game asks of Say and Yell.
local IMF = ImmersedForever
local Q = IMF.Quill

local R = {}
Q.Reply = R

local MAX_ROWS = 10
local ROW_H = 26
local WIDTH = 340
local GOLD = { 1, 0.82, 0.45 }
local LIT = { 0.55, 0.82, 1 }

local function Words(v) return type(v) == "string" and not IMF.Secret(v) and v ~= "" and v or nil end
local function S() return IMF.DB("quill") end

---------------------------------------------------------------------------
-- The lines: one setting, a line each (so a profile carries them whole)
---------------------------------------------------------------------------
function R.Phrases(s)
    local list = {}
    for line in ((s or S()).phrases or ""):gmatch("[^\n]+") do
        line = line:gsub("^%s+", ""):gsub("%s+$", "")
        if line ~= "" then list[#list + 1] = line end
    end
    return list
end

function R.SetPhrases(list, s)
    (s or S()).phrases = table.concat(list, "\n")
end

-- /imf quill phrase add <text> | remove <n> | list
function R.Command(rest)
    local word, text = (rest or ""):match("^(%S*)%s*(.-)%s*$")
    local list = R.Phrases()
    if word == "add" and text ~= "" then
        if #list >= MAX_ROWS then return IMF.Print(("Quill keeps %d quick replies: remove one first."):format(MAX_ROWS)) end
        list[#list + 1] = text:sub(1, 255)
        R.SetPhrases(list)
        IMF.Print(("Quick reply %d: %s"):format(#list, text))
    elseif word == "remove" and tonumber(text) and list[tonumber(text)] then
        local gone = table.remove(list, tonumber(text))
        R.SetPhrases(list)
        IMF.Print("Removed: " .. gone)
    else
        for i, p in ipairs(list) do IMF.Print(("%d. %s"):format(i, p)) end
        IMF.Print("/imf quill phrase add <text> | phrase remove <n>")
    end
end

---------------------------------------------------------------------------
-- The channels there are to send to now
---------------------------------------------------------------------------
local function Flag(fn, ...) return IMF.Flag(fn, ...) end

function R.LastTell()
    local get = _G.ChatEdit_GetLastTellTarget
    if not get then return nil end
    local ok, who = pcall(get)
    return ok and Words(who) or nil
end

-- { type, label, target, slash }; "auto" picks the group you're in
function R.Channels()
    local list = {}
    local instance = _G.LE_PARTY_CATEGORY_INSTANCE
    local inInstanceGroup = instance and Flag(IsInGroup, instance)
    local raid, party = Flag(IsInRaid), Flag(IsInGroup)
    local auto = inInstanceGroup and "INSTANCE_CHAT" or raid and "RAID" or party and "PARTY" or "SAY"
    list[#list + 1] = { type = auto, key = "auto", label = "Auto", slash = nil }
    list[#list + 1] = { type = "SAY", key = "SAY", label = _G.SAY or "Say", slash = "/s " }
    if party then list[#list + 1] = { type = "PARTY", key = "PARTY", label = _G.PARTY or "Party", slash = "/p " } end
    if raid then list[#list + 1] = { type = "RAID", key = "RAID", label = _G.RAID or "Raid", slash = "/ra " } end
    if inInstanceGroup then
        list[#list + 1] = { type = "INSTANCE_CHAT", key = "INSTANCE_CHAT", label = _G.INSTANCE_CHAT or "Instance", slash = "/i " }
    end
    if Flag(IsInGuild) then list[#list + 1] = { type = "GUILD", key = "GUILD", label = _G.GUILD or "Guild", slash = "/g " } end
    local who = R.LastTell()
    if who then
        list[#list + 1] = { type = "WHISPER", key = "WHISPER", label = (_G.WHISPER or "Whisper") .. ": " .. who,
            target = who, slash = "/w " .. who .. " " }
    end
    -- (auto's slash and name: the channel it stands for)
    local SLASH = { SAY = "/s ", PARTY = "/p ", RAID = "/ra ", INSTANCE_CHAT = "/i " }
    list[1].slash = SLASH[auto]
    list[1].label = "Auto (" .. (_G[auto] or auto) .. ")"
    return list
end

local function Colour(kind)
    local info = _G.ChatTypeInfo and _G.ChatTypeInfo[kind]
    if info and IMF.Number(info.r) then return info.r, info.g, info.b end
    return 1, 1, 1
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local frame = CreateFrame("Frame", "ImmersedForeverQuillReply", UIParent)
frame:SetFrameStrata("DIALOG")
frame:SetSize(WIDTH, 80)
frame:Hide()
R.frame = frame

local band = IMF.Band(frame)
band:SetAllPoints()

local title = IMF.Text(frame, IMF.FONT, 17, "OUTLINE")
title:SetPoint("TOPLEFT", 14, -10)
title:SetText("Quick reply")
title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])

local channel = IMF.Text(frame, IMF.FONT_PLAIN, 15, "OUTLINE")
channel:SetPoint("TOPRIGHT", -14, -12)

local legend = IMF.Text(frame, IMF.FONT_PLAIN, 12, "OUTLINE")
legend:SetPoint("BOTTOMLEFT", 14, 8)
legend:SetPoint("BOTTOMRIGHT", -14, 8)
legend:SetJustifyH("LEFT")

local rows = {}
for i = 1, MAX_ROWS do
    local b = CreateFrame("Button", nil, frame)
    b:SetSize(WIDTH - 20, ROW_H)
    b:SetPoint("TOPLEFT", 10, -36 - (i - 1) * ROW_H)
    b.lit = b:CreateTexture(nil, "BACKGROUND")
    b.lit:SetAllPoints()
    b.lit:SetTexture(IMF.WHITE)
    b.lit:SetVertexColor(LIT[1], LIT[2], LIT[3], 0.18)
    b.text = IMF.Text(b, IMF.FONT_PLAIN, 15, "OUTLINE")
    b.text:SetPoint("LEFT", 8, 0)
    b.text:SetPoint("RIGHT", -8, 0)
    b.text:SetJustifyH("LEFT")
    b:RegisterForClicks("AnyUp")
    b:SetScript("OnClick", function() R.Pick(i) R.Send() end)
    b:Hide()
    rows[i] = b
end

local state = { row = 1, chan = 1, phrases = {}, channels = {} }

local function G(key) return IMF.Glyphs and IMF.Glyphs.Markup(key, 14) or key end

function R.Render()
    local list, chans = state.phrases, state.channels
    for i, b in ipairs(rows) do
        local p = list[i]
        b:SetShown(p ~= nil)
        if p then
            b.text:SetText(p)
            local on = i == state.row
            b.lit:SetShown(on)
            if on then b.text:SetTextColor(LIT[1], LIT[2], LIT[3]) else b.text:SetTextColor(1, 1, 1) end
        end
    end
    local c = chans[state.chan]
    if c then
        channel:SetText((#chans > 1 and "< " or "") .. c.label .. (#chans > 1 and " >" or ""))
        channel:SetTextColor(Colour(c.type))
    end
    legend:SetText(("%s Send   %s Type my own   %s %s Channel   %s Close"):format(G("PAD1"), G("PAD4"), G("PADLTRIGGER"),
        G("PADRTRIGGER"), G("PAD2")))
    frame:SetHeight(36 + math.max(1, #list) * ROW_H + 30)
end

function R.Pick(i)
    if state.phrases[i] then state.row = i end
end

-- Where it opens: over the chat when Quill holds it, else low on the left
local function Place()
    frame:ClearAllPoints()
    local h = Q.holder
    if h and h:IsShown() then
        frame:SetPoint("BOTTOMLEFT", h, "TOPLEFT", 0, 6)
    else
        frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 20, 220)
    end
end

---------------------------------------------------------------------------
-- Sending
---------------------------------------------------------------------------
local function Say(text, c)
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or _G.SendChatMessage
    if not send then return false end
    local ok = pcall(send, text, c.type, nil, c.target)
    return ok
end

function R.Send()
    local text = state.phrases[state.row]
    local c = state.channels[state.chan]
    if not (text and c) then return end
    S().replyChannel = c.key
    Say(text, c)
    PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
    R.Close()
end

-- Y: the chat opened on that channel, for the Steam keyboard (or yours)
function R.TypeOwn()
    local c = state.channels[state.chan]
    R.Close()
    if _G.ChatFrame_OpenChat then pcall(_G.ChatFrame_OpenChat, c and c.slash or "") end
end

---------------------------------------------------------------------------
-- The pad, lent while it's open: each button a click on a button of ours
---------------------------------------------------------------------------
local NAV = {
    PADDUP = "up", PADDDOWN = "down", PADDLEFT = "left", PADDRIGHT = "right",
    PAD1 = "A", PAD2 = "B", PAD4 = "Y", PADLTRIGGER = "prev", PADRTRIGGER = "next",
    PADLSHOULDER = "prev", PADRSHOULDER = "next",
    UP = "up", DOWN = "down", LEFT = "prev", RIGHT = "next", ENTER = "A", ESCAPE = "B",
}
local PREFIXES = { "", "SHIFT-", "CTRL-", "ALT-" }

function R.Act(action)
    local n = #state.phrases
    if action == "up" and n > 0 then state.row = (state.row - 2) % n + 1
    elseif action == "down" and n > 0 then state.row = state.row % n + 1
    elseif (action == "prev" or action == "left") and #state.channels > 1 then
        state.chan = (state.chan - 2) % #state.channels + 1
    elseif (action == "next" or action == "right") and #state.channels > 1 then
        state.chan = state.chan % #state.channels + 1
    elseif action == "A" then return R.Send()
    elseif action == "Y" then return R.TypeOwn()
    elseif action == "B" then return R.Close()
    end
    R.Render()
end

local keys = {}
for key, action in pairs(NAV) do
    local b = CreateFrame("Button", "ImmersedForeverQuillKey" .. key, UIParent)
    b:SetSize(1, 1)
    b:RegisterForClicks("AnyDown")
    b:SetScript("OnClick", function() R.Act(action) end)
    keys[key] = b
end

local function Lend(on)
    -- (giving back is always tried: at a fight's start the game still allows it)
    if not on then return pcall(ClearOverrideBindings, frame) end
    if InCombatLockdown() then return false end
    ClearOverrideBindings(frame)
    for key, b in pairs(keys) do
        if key:find("^PAD") then
            for _, p in ipairs(PREFIXES) do SetOverrideBindingClick(frame, true, p .. key, b:GetName()) end
        else
            SetOverrideBindingClick(frame, true, key, b:GetName())
        end
    end
    return true
end

function R.IsOpen() return frame:IsShown() end

function R.Open()
    if frame:IsShown() then return end
    if InCombatLockdown() then return IMF.Print("Quick replies wait until the fight is over.") end
    state.phrases = R.Phrases()
    state.channels = R.Channels()
    state.row, state.chan = 1, 1
    local want = S().replyChannel
    for i, c in ipairs(state.channels) do
        if c.key == want then state.chan = i break end
    end
    if #state.phrases == 0 then
        return IMF.Print("No quick replies yet: /imf quill phrase add <text>.")
    end
    if not Lend(true) then return end
    Place()
    R.Render()
    frame:Show()
    Q.Wake()
end

function R.Close()
    if not frame:IsShown() then return end
    frame:Hide()
    Lend(false)
end

function R.Toggle()
    if frame:IsShown() then R.Close() else R.Open() end
end

-- (a fight: closed at once, the pad given back while the game still lets us)
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:SetScript("OnEvent", function() R.Close() end)

-- A row in the core's quick menu (L3 + R3): opens once the menu has given the pad back
if IMF.QuickAction then
    IMF.QuickAction({ key = "quickreply", order = 35, label = "Quick replies", close = true,
        run = function() C_Timer.After(0, R.Open) end })
end
