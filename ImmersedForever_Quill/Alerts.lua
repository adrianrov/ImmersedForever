-- Quill's alerts: a whisper, or a line that says your name (or a word you
-- listed), gets a sound, a short buzz of the pad and a banner (Lens's, when
-- Lens is on), and wakes the chat from its fade. Read only: the game's chat
-- events, never its frames; a line that is secret is left alone.
local IMF = ImmersedForever
local Q = IMF.Quill

local A = IMF.Module("QuillAlerts")
Q.Alerts = A

local WHISPERS = { CHAT_MSG_WHISPER = true, CHAT_MSG_BN_WHISPER = true }
local LINES = {
    "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID",
    "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
    "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_CHANNEL",
}
local AGAIN = 10           -- (the same person, said again only after this many seconds)
local PINK = { 1, 0.5, 1 } -- (the game's whisper pink)
local GOLD = { 1, 0.82, 0.45 }

local function Words(v) return type(v) == "string" and not IMF.Secret(v) and v ~= "" and v or nil end

-- "Name-Realm" as "Name"
function A.Short(name)
    name = Words(name)
    if not name then return nil end
    return name:match("^([^%-]+)") or name
end

-- The words to look for: your name and the ones you listed (lower case)
function A.Watched(s)
    local list = {}
    if s.alertName then
        local me = UnitName and UnitName("player")
        if Words(me) then list[#list + 1] = me:lower() end
    end
    for w in (Words(s.alertWords) or ""):gmatch("[^,]+") do
        w = w:gsub("^%s+", ""):gsub("%s+$", "")
        if w ~= "" then list[#list + 1] = w:lower() end
    end
    return list
end

-- Does the line say one of the words, as a word of its own ("Tester," yes, "Testers" no)?
function A.Mentions(msg, words)
    msg = Words(msg)
    if not msg then return nil end
    -- (links' insides don't count: "[Tester's Ring]" is an item)
    local plain = msg:gsub("|H.-|h(.-)|h", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower()
    for _, w in ipairs(words) do
        local s, e = 1, nil
        while true do
            s, e = plain:find(w, s, true)
            if not s then break end
            local before = s > 1 and plain:sub(s - 1, s - 1) or ""
            local after = plain:sub(e + 1, e + 1)
            if not before:match("[%w]") and not after:match("[%w]") then return w end
            s = e + 1
        end
    end
    return nil
end

local said = {}
local function Throttled(key, now)
    if said[key] and now - said[key] < AGAIN then return true end
    said[key] = now
    return false
end

local function Buzz()
    local pad = C_GamePad
    if not (pad and pad.SetVibration) then return end
    pcall(pad.SetVibration, "Low", 0.6)
    C_Timer.After(0.25, function() if pad.StopVibration then pcall(pad.StopVibration) end end)
end

local function Sound(whisper)
    local kit = SOUNDKIT or {}
    local id = whisper and (kit.TELL_MESSAGE or 3081) or (kit.UI_BNET_TOAST or 18019)
    pcall(PlaySound, id, "Master")
end

local function Trim(msg, max)
    local plain = (Words(msg) or ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    if #plain > max then plain = plain:sub(1, max - 3) .. "..." end
    return plain
end

-- What an alert says: { title, sub, whisper }
function A.Describe(event, msg, author, channel)
    local who = A.Short(author) or "Someone"
    if WHISPERS[event] then
        return { title = who .. " whispers", sub = Trim(msg, 80), whisper = true }
    end
    local where = Words(channel) and Q.ShortChannel(channel, "short") or (event:match("CHAT_MSG_(.+)") or ""):lower():gsub("_", " ")
    return { title = who .. " said your name", sub = Trim(msg, 80), where = where }
end

function A.Fire(info)
    local s = IMF.DB("quill")
    Q.Wake()
    if s.alertSound then Sound(info.whisper) end
    if s.alertVibrate then Buzz() end
    local BN = IMF.Banners
    if s.alertBanner and BN and BN.Show then
        pcall(BN.Show, { key = "quill", minor = true, title = info.title, titleColor = info.whisper and PINK or GOLD,
            sub = info.sub, extra = info.where and ("In " .. info.where) or nil,
            icon = "Interface\\ChatFrame\\UI-ChatWhisperIcon", iconRaw = true, hold = 4 })
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("CHAT_MSG_WHISPER")
frame:RegisterEvent("CHAT_MSG_BN_WHISPER")
for _, e in ipairs(LINES) do frame:RegisterEvent(e) end

function A.OnEvent(event, msg, author, _, channel)
    local s = IMF.DB("quill")
    if not (s.alerts and s.enabled) then return end
    local now = GetTime()
    if WHISPERS[event] then
        if not s.alertWhisper then return end
        local key = "w:" .. (A.Short(author) or "?")
        if Throttled(key, now) then return end
        A.Fire(A.Describe(event, msg, author, channel))
        return
    end
    -- (your own lines don't count)
    local me = UnitName and UnitName("player")
    if Words(me) and A.Short(author) == me then return end
    local words = A.Watched(s)
    if #words == 0 or not A.Mentions(msg, words) then return end
    if Throttled("m:" .. (A.Short(author) or "?"), now) then return end
    A.Fire(A.Describe(event, msg, author, channel))
end

local guard = IMF.Guard("Quill alerts")
frame:SetScript("OnEvent", function(_, event, ...) guard(A.OnEvent, event, ...) end)
