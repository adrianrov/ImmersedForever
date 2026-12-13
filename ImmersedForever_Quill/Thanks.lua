-- Quill's thanks: another player casts a buff on you, and Quill thanks them
-- for you, with the /thank emote or a whisper. Off to start (a setting).
--
-- What it reads: the auras the game says were just added to you (UNIT_AURA's
-- added list; without one, a look at your buffs against the last look), and
-- for each the unit that cast it. A value that is secret is left alone.
--
-- What it keeps from turning into spam:
-- * one thanks per player every few minutes (a setting), however many
--   buffs they cast; a buff refreshed or put back on isn't a new one
-- * your group's buffs only when you ask for them (they're routine there)
-- * in a fight it waits: the thanks go out when the fight ends, if they're
--   still fresh, and at most a few at a time
-- * nothing at login or after a loading screen: the buffs you already had
--   aren't new
--
-- What the game lets an addon send: the emote (DoEmote) and a whisper
-- (SendChatMessage to WHISPER) go out from an event; /say and /yell need a
-- button press, so they're not offered. Both are wrapped, so a place where
-- the game refuses chat (some fights, some instances) just sends nothing.
local IMF = ImmersedForever
local Q = IMF.Quill

local T = IMF.Module("QuillThanks")
Q.Thanks = T

IMF.RegisterDefaults({
    quill = {
        thank = false, thankHow = "emote", thankText = "Thanks for the %s!",
        thankCooldown = 300, thankGroup = false, thankMinDuration = 60, thankPrint = true,
    },
})

local FRESH = 60    -- (a thanks held through a fight goes out only if the buff is this recent, in seconds)
local MAX_HELD = 3  -- (at most this many held through a fight)
local GAP = 2       -- (seconds between two thanks sent one after the other)

local Secret = IMF.Secret
local function S() return IMF.DB("quill") end
local function Words(v) return type(v) == "string" and not Secret(v) and v ~= "" and v or nil end
local function Num(v) return IMF.Number(v) and v or nil end

---------------------------------------------------------------------------
-- Who cast it, and is it a buff worth a thanks?
---------------------------------------------------------------------------
-- The caster as { name, full ("Name-Realm" for another realm), unit }, or
-- nil when it's you, not a player, or anything is secret
function T.Caster(unit)
    unit = Words(unit)
    if not unit then return nil end
    if IMF.Flag(UnitIsUnit, unit, "player") then return nil end
    if not IMF.Flag(UnitIsPlayer, unit) then return nil end
    local ok, name, realm = pcall(UnitName, unit)
    if not ok then return nil end
    name, realm = Words(name), Words(realm)
    if not name then return nil end
    return { name = name, full = realm and (name .. "-" .. realm) or name, unit = unit }
end

local function InGroup(unit)
    return IMF.Flag(UnitInParty, unit) or IMF.Flag(UnitInRaid, unit)
        or (unit:match("^party%d") ~= nil) or (unit:match("^raid%d") ~= nil)
end

-- Why an aura gets no thanks (a word), or nil when it does
function T.Skip(aura, s)
    if type(aura) ~= "table" or Secret(aura) then return "unknown" end
    if Secret(aura.isHelpful) or aura.isHelpful ~= true then return "not a buff" end
    if not Words(aura.name) then return "unknown" end
    local caster = T.Caster(aura.sourceUnit)
    if not caster then return "not from another player" end
    if not s.thankGroup and InGroup(caster.unit) then return "your group" end
    local d = Num(aura.duration)
    -- (0 is a buff with no end, such as an aura: those count)
    if d and d > 0 and d < (s.thankMinDuration or 0) then return "too short" end
    return nil, caster
end

---------------------------------------------------------------------------
-- Saying it
---------------------------------------------------------------------------
-- The whisper's words: %s is the buff's name
function T.Text(template, buff)
    template = Words(template) or "Thanks for the %s!"
    local text = template:gsub("%%s", (tostring(buff or "buff"):gsub("%%", "%%%%")), 1)
    return text:sub(1, 255)
end

function T.Say(entry, s)
    s = s or S()
    local sent = false
    if s.thankHow == "whisper" then
        local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or _G.SendChatMessage
        if send then sent = pcall(send, T.Text(s.thankText, entry.buff), "WHISPER", nil, entry.full) end
    else
        local emote = _G.DoEmote
        -- (a name the emote finds near you; one not there gets the emote said to no one, harmlessly)
        if emote then sent = pcall(emote, "THANK", entry.name) end
    end
    if sent and s.thankPrint then
        IMF.Print(("thanked %s for %s."):format(entry.name, entry.buff))
    end
    return sent
end

-- /imf quill thanks <text>: the whisper's words (%s: the buff); no text says them
function T.Command(rest)
    local text = (rest or ""):match("^%s*(.-)%s*$")
    local s = S()
    if text ~= "" then s.thankText = text:sub(1, 200) end
    IMF.Print(("Thanks whisper: %s (for example: %s)"):format(s.thankText, T.Text(s.thankText, "Arcane Intellect")))
end

---------------------------------------------------------------------------
-- The queue: one per player every thankCooldown seconds, held through fights
---------------------------------------------------------------------------
local last = {}    -- player -> when they were last thanked (or queued)
local queue = {}   -- { name, full, buff, at }
local busyUntil = 0
local waiting = false   -- (a timer will flush the rest)

function T.Reset()
    last, queue, busyUntil, waiting = {}, {}, 0, false
end
function T.Queue() return queue end

function T.Offer(caster, buff, now, s)
    s = s or S()
    local key = caster.full
    local cd = s.thankCooldown or 300
    if last[key] and now - last[key] < cd then return false end
    for _, e in ipairs(queue) do if e.full == key then return false end end
    if #queue >= MAX_HELD then return false end
    last[key] = now
    queue[#queue + 1] = { name = caster.name, full = caster.full, buff = buff, at = now }
    return true
end

-- Sends what's waiting, one at a time GAP seconds apart; never in a fight
function T.Flush(now)
    now = now or GetTime()
    if IMF.InCombat() then return end
    if now < busyUntil then
        if queue[1] and not waiting and C_Timer and C_Timer.After then
            waiting = true
            C_Timer.After(busyUntil - now, function() waiting = false T.Flush() end)
        end
        return
    end
    local s = S()
    while queue[1] do
        local e = table.remove(queue, 1)
        if s.thank and now - e.at <= FRESH then
            T.Say(e, s)
            busyUntil = now + GAP
            if queue[1] and not waiting and C_Timer and C_Timer.After then
                waiting = true
                C_Timer.After(GAP, function() waiting = false T.Flush() end)
            end
            return
        end
    end
end

---------------------------------------------------------------------------
-- New auras on you
---------------------------------------------------------------------------
local seen      -- (auraInstanceID -> true: the buffs you had at the last look; nil until a first look)

local function Look(s, now)
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not get then return end
    local now_seen, fresh = {}, {}
    for i = 1, 80 do
        local ok, aura = pcall(get, "player", i, "HELPFUL")
        if not ok or not aura then break end
        if Secret(aura) then return end
        aura.isHelpful = true
        local id = Num(aura.auraInstanceID)
        if not id then return end
        now_seen[id] = true
        if seen and not seen[id] then fresh[#fresh + 1] = aura end
    end
    seen = now_seen
    return fresh
end

function T.Added(added, s, now)
    for _, aura in ipairs(added) do
        local why, caster = T.Skip(aura, s)
        if not why then T.Offer(caster, aura.name, now, s) end
    end
    T.Flush(now)
end

function T.OnAura(info)
    local s = S()
    if not s.thank then seen = nil return end
    local now = GetTime()
    if type(info) == "table" and not Secret(info) then
        if info.isFullUpdate then seen = nil Look(s, now) return end
        local added = info.addedAuras
        if type(added) == "table" and not Secret(added) then
            -- (the game's list: buffs and debuffs, each with its caster)
            return T.Added(added, s, now)
        end
        if added == nil then return end
    end
    -- (no list from the game: a look at your buffs against the last one)
    local fresh = Look(s, now)
    if fresh then T.Added(fresh, s, now) end
end

function T.Apply()
    if not S().thank then T.Reset() seen = nil end
end

local guard = IMF.Guard("Quill thanks")
local events = CreateFrame("Frame")
pcall(events.RegisterUnitEvent, events, "UNIT_AURA", "player")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(_, event, unit, info)
    if event == "UNIT_AURA" then guard(T.OnAura, info)
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- (what you have after a loading screen isn't new)
        seen = nil
        queue = {}
        if S().thank then guard(Look, S(), GetTime()) end
    else
        guard(T.Flush)
    end
end)
