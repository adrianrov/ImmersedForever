-- The flight you're on: where to, how long it takes, how long it has flown.
-- Timers.lua draws it. The game never says how long a flight takes, so, best
-- first:
--   * learned: this same way as you last landed it, all the way
--   * route: the path's own length (FlightRoutes.lua) at the 30 yards a
--     second every flight mount flies; a way with stops is the sum of its legs
--   * estimate: put together from legs you've landed, where a leg's length
--     isn't known
--   * none: only the time flown
-- The time left always comes from the clock, never from how near the end you
-- look: a path bends, and near its end that kind of guess stands still.
--
-- The Legacy perk Frequent Flier makes flights 20% faster, so times with and
-- without it are kept apart. A flight cut short (an early landing, a summon)
-- or picked up again after a /reload teaches nothing.
--
-- Times are kept in ImmersedForeverDB.flights, not in the settings: a profile
-- switch, an import or a reset leaves them. The last flights are kept there
-- too, for /imf flight and /imf report.
local IMF = ImmersedForever
local Secret = IMF.Secret

local F = {}
IMF.Flight = F

F.SPEED = 30              -- yards a second along the path
F.FAST = 1.2              -- Frequent Flier
local LEGACY_TREE, FREQUENT_FLIER = 1188, 110300
local BOARD = 15          -- seconds from picking a place to being in the air
local SETTLE = 0.6        -- seconds off the taxi before it's a landing
local SHORTEST = 5
local LOG = 15

F.now = nil               -- the flight in the air, nil on the ground
local pending             -- picked at the flight master, not in the air yet

local function Store()
    local db = _G.ImmersedForeverDB
    if type(db) ~= "table" then return { learned = {}, log = {} } end
    if type(db.flights) ~= "table" then db.flights = {} end
    local s = db.flights
    if type(s.learned) ~= "table" then s.learned = {} end
    if type(s.log) ~= "table" then s.log = {} end
    return s
end
F.Store = Store

-- (what the game answered, or nil when it errors, is missing or says a secret)
local function Ask(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, ...)
    if not ok or Secret(v) then return nil end
    return v
end
local function AskNumber(...)
    local v = Ask(...)
    return type(v) == "number" and v or nil
end
local function AskText(...)
    local v = Ask(...)
    return type(v) == "string" and v ~= "" and v or nil
end

---------------------------------------------------------------------------
-- The way there, as the open flight map has it
---------------------------------------------------------------------------
-- The flight map's slots -> the flight points' ids
local function SlotIds()
    local ids = {}
    local mapID = AskNumber(GetTaxiMapID)
    local nodes = mapID and C_TaxiMap and Ask(C_TaxiMap.GetAllTaxiNodes, mapID)
    if type(nodes) == "table" then
        for _, n in ipairs(nodes) do
            if IMF.Number(n.slotIndex) and IMF.Number(n.nodeID) then ids[n.slotIndex] = n.nodeID end
        end
    end
    return ids
end

-- { names, keys }, start first; a point's key is its id, else its name.
-- nil when even the ends can't be read.
local function ReadWay(slot)
    local slots, stops = {}, 0
    local hops = AskNumber(GetNumRoutes, slot)
    if hops and hops >= 1 then
        for hop = 1, hops do
            local from, to = AskNumber(TaxiGetNodeSlot, slot, hop, true), AskNumber(TaxiGetNodeSlot, slot, hop, false)
            if not (from and to) then slots = nil break end
            if hop == 1 then slots[1] = from end
            slots[#slots + 1] = to
        end
        if slots and slots[#slots] ~= slot then slots = nil end
        stops = hops - 1
    else
        slots = nil
    end
    if not slots then
        -- (only the ends: where you stand and where you're going)
        slots = {}
        for i = 1, AskNumber(NumTaxiNodes) or 0 do
            if Ask(TaxiNodeGetType, i) == "CURRENT" then slots[1] = i break end
        end
        if not slots[1] then return nil end
        slots[2] = slot
    end
    local ids, way = SlotIds(), { names = {}, keys = {} }
    for i, s in ipairs(slots) do
        local name = AskText(TaxiNodeName, s)
        if not name then return nil end
        way.names[i], way.keys[i] = name, ids[s] or name
    end
    -- (stops we can't name: a way of its own, never taken for the direct leg)
    if #slots == 2 and stops > 0 then way.unread = stops end
    return way
end

local function PathKey(way, from, to)
    local t = {}
    for i = from or 1, to or #way.keys do t[#t + 1] = tostring(way.keys[i]) end
    local key = table.concat(t, ">")
    return way.unread and (key .. " (" .. way.unread .. " stops)") or key
end

---------------------------------------------------------------------------
-- How long
---------------------------------------------------------------------------
-- Frequent Flier taken: true or false, nil when the game won't say
function F.FrequentFlier()
    if not C_Traits then return nil end
    local legacy = Constants and Constants.LegacyConsts
    local tree = legacy and legacy.LEGACY_TREE_ADVENTURE_ID
    local config = AskNumber(C_Traits.GetConfigIDByTreeID, IMF.Number(tree) and tree or LEGACY_TREE)
    local node = config and Ask(C_Traits.GetNodeInfo, config, FREQUENT_FLIER)
    if type(node) ~= "table" or not IMF.Number(node.activeRank) then return nil end
    return node.activeRank > 0
end

-- A landed time for this key, in seconds with or without Frequent Flier;
-- true after it when it was landed the same way
local function Learned(key, fast)
    local e = Store().learned[key]
    if type(e) ~= "table" then return nil end
    local same, other = e.base, e.fast
    if fast then same, other = e.fast, e.base end
    if same then return same, true end
    if other then return fast and other / F.FAST or other * F.FAST, false end
end

local function LegYards(way, i)
    local from = IMF.FlightYards[way.keys[i]]
    return from and from[way.keys[i + 1]]
end

-- By the paths' lengths alone, or nil
local function ByLength(way, fast)
    if way.unread then return nil end
    local yards = 0
    for i = 1, #way.keys - 1 do
        local y = LegYards(way, i)
        if not y then return nil end
        yards = yards + y
    end
    return yards / F.SPEED / (fast and F.FAST or 1)
end

-- Seconds and where they're from ("learned", "route", "estimate"), or nil
local function HowLong(way, fast)
    local landed, same = Learned(PathKey(way), fast)
    if same then return landed, "learned" end
    local byLength = ByLength(way, fast)
    if byLength then return byLength, "route" end
    if landed then return landed, "estimate" end
    if way.unread or #way.keys < 3 then return nil end
    local total = 0
    for i = 1, #way.keys - 1 do
        local y = LegYards(way, i)
        local t = y and y / F.SPEED / (fast and F.FAST or 1) or Learned(PathKey(way, i, i + 1), fast)
        if not t then return nil end
        total = total + t
    end
    return total, "estimate"
end

---------------------------------------------------------------------------
-- Learning
---------------------------------------------------------------------------
-- Keeps a landed time. One far off what it should be may be a summon or a
-- hitch: it counts once a second landing says the same. Returns what was
-- done with it, for the log.
local function Learn(f, took)
    if f.early then return "landed early, not kept" end
    if f.resumed then return "after a /reload, not kept" end
    if IMF.Flag(UnitIsDeadOrGhost, "player") then return "died, not kept" end
    if took < SHORTEST then return "too short, not kept" end
    local learned, kind = Store().learned, f.fast and "fast" or "base"
    local e = type(learned[f.key]) == "table" and learned[f.key] or {}
    learned[f.key] = e
    if f.total and (took < f.total * 0.7 or took > f.total * 1.4) then
        local odd = e.odd
        if not (odd and math.abs(took - odd) <= odd * 0.05) then
            e.odd = took
            return "far off, kept only if the next one agrees"
        end
    end
    e.odd = nil
    e[kind] = math.floor(took * 10 + 0.5) / 10
    return "kept"
end

local function Log(f, took, what)
    local log = Store().log
    log[#log + 1] = {
        at = date("%Y-%m-%d %H:%M"), way = table.concat(f.way.names, " > "), key = f.key,
        total = f.total, source = f.source, fast = f.fast, took = took, what = what, blinks = f.blinks,
    }
    while #log > LOG do table.remove(log, 1) end
end

---------------------------------------------------------------------------
-- The flight itself
---------------------------------------------------------------------------
-- (picked at the flight master: read while its map is still open)
function F.Picked(slot)
    if type(slot) ~= "number" or Secret(slot) then return end
    local way = ReadWay(slot)
    pending = way and { way = way, at = GetTime() } or nil
end

function F.EarlyLanding()
    if F.now then F.now.early = true end
end

local function TakeOff()
    local way = pending.way
    pending = nil
    local fast = F.FrequentFlier()
    local total, source = HowLong(way, fast)
    F.now = {
        way = way, key = PathKey(way), dest = way.names[#way.names]:match("^([^,]+)"),
        start = GetTime(), wall = time(), total = total, source = source, fast = fast, blinks = 0,
    }
    Store().current = F.now
end

local function Land(at)
    local f = F.now
    F.now, Store().current = nil, nil
    local took = at - f.start
    Log(f, took, Learn(f, took))
end

-- Is it still in the air (a few times a second)
function F.Tick()
    local on, now, f = IMF.Flag(UnitOnTaxi, "player"), GetTime(), F.now
    if f then
        if on then
            if f.off then f.off, f.blinks = nil, (f.blinks or 0) + 1 end
        else
            f.off = f.off or now
            if now - f.off >= SETTLE then Land(f.off) end
        end
    elseif pending then
        if on then TakeOff()
        elseif now - pending.at > BOARD then pending = nil end
    end
end

-- Entering the world: after a /reload the flight goes on from the server's
-- clock; after a login there's no telling how far it got
function F.Entered(isLogin, isReload)
    if F.now then return end
    local s = Store()
    local f = s.current
    s.current = nil
    if isLogin or not isReload or type(f) ~= "table" or type(f.wall) ~= "number" or type(f.way) ~= "table" then return end
    f.start = GetTime() - math.max(0, time() - f.wall)
    f.off, f.resumed = nil, true
    F.now, s.current = f, f
end

-- What the bar shows: the share left (1 to 0) and the words
local function MinSec(sec)
    sec = math.max(0, math.floor(sec + 0.5))
    return ("%dm %02ds"):format(math.floor(sec / 60), sec % 60)
end
function F.Reading()
    local f = F.now
    if not f then return nil end
    local gone = GetTime() - f.start
    if f.early then return 0, "Landing early" end
    if not f.total then return 1, MinSec(gone) .. " (first trip: timing it)" end
    local left = f.total - gone
    if left < -1 then return 0, "Landing any moment (" .. MinSec(gone) .. " so far)" end
    local about = f.source == "estimate" and "~" or ""
    return math.max(0, left / f.total), ("%s%s left of %s%s"):format(about, MinSec(left), about, MinSec(f.total))
end

if hooksecurefunc then
    if _G.TakeTaxiNode then pcall(hooksecurefunc, "TakeTaxiNode", F.Picked) end
    if _G.TaxiRequestEarlyLanding then pcall(hooksecurefunc, "TaxiRequestEarlyLanding", F.EarlyLanding) end
end

-- (a frame of its own, under nothing: it keeps time while the map or a
-- cinematic hides the HUD)
local clock, since = CreateFrame("Frame"), 0
clock:SetScript("OnUpdate", function(_, elapsed)
    since = since + elapsed
    if since < 0.1 then return end
    since = 0
    F.Tick()
end)
clock:RegisterEvent("PLAYER_ENTERING_WORLD")
clock:SetScript("OnEvent", function(_, _, isLogin, isReload) F.Entered(isLogin, isReload) end)

-- (the times kept with the settings before: some from flights cut short, all
-- without knowing about Frequent Flier)
IMF.OnLogin(function()
    local t = _G.ImmersedForeverDB.timers
    if t then t.flights = nil end
end)

---------------------------------------------------------------------------
-- /imf flight, and a part of /imf report
---------------------------------------------------------------------------
function F.Probe(say)
    say = say or IMF.Print
    local s, n = Store(), 0
    for _ in pairs(s.learned) do n = n + 1 end
    local fast = F.FrequentFlier()
    say(("Frequent Flier: %s. Ways learned: %d."):format(fast == nil and "can't tell" or fast and "yes" or "no", n))
    if F.now then
        local _, text = F.Reading()
        say(("In the air to %s: %s, from %s [%s]"):format(tostring(F.now.dest), text, F.now.source or "nothing yet", F.now.key))
    end
    if #s.log == 0 then say("No flights logged yet.") end
    for _, e in ipairs(s.log) do
        say(("%s %s [%s]: took %s, expected %s (%s)%s; %s%s"):format(e.at, e.way, e.key, MinSec(e.took),
            e.total and MinSec(e.total) or "nothing", e.source or "first trip",
            e.fast == nil and ", Frequent Flier unread" or e.fast and ", Frequent Flier" or "", e.what,
            (e.blinks or 0) > 0 and ("; off the taxi for a blink x" .. e.blinks) or ""))
    end
end
if IMF.ReportPart then IMF.ReportPart("Flights", function(say) F.Probe(say) end) end
IMF.Command({ "flight", "flights" }, function() F.Probe() end, "/imf flight - your last flights: how long they took and what the bar expected")
