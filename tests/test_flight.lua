-- Lens: the flight bar's time (Flight.lua)
local T = ...
local IMF, W = T.IMF, T.W
local F = IMF.Flight

local NAMES = { "GetTaxiMapID", "C_TaxiMap", "NumTaxiNodes", "TaxiNodeName", "TaxiNodeGetType", "GetNumRoutes",
    "TaxiGetNodeSlot", "UnitOnTaxi", "UnitIsDeadOrGhost", "C_Traits", "Constants" }
-- slot -> id, name: Ironforge (where you stand), Stormwind, Sentinel Hill, a place with no known path
local POINTS = { { 6, "Ironforge, Dun Morogh" }, { 2, "Stormwind, Elwynn" }, { 4, "Sentinel Hill, Westfall" },
    { 9999, "Newtown, Nowhere" } }
local WAYS = { [2] = { 1, 2 }, [3] = { 1, 2, 3 }, [4] = { 1, 4 } }
local on, rank

local function With(fn)
    local saved, now, flights = {}, W.now, _G.ImmersedForeverDB.flights
    for _, k in ipairs(NAMES) do saved[k] = rawget(_G, k) end
    on, rank = false, 0
    _G.ImmersedForeverDB.flights = nil
    _G.GetTaxiMapID = function() return 1415 end
    _G.C_TaxiMap = { GetAllTaxiNodes = function()
        local t = {}
        for i, p in ipairs(POINTS) do t[i] = { slotIndex = i, nodeID = p[1] } end
        return t
    end }
    _G.NumTaxiNodes = function() return #POINTS end
    _G.TaxiNodeName = function(i) return POINTS[i][2] end
    _G.TaxiNodeGetType = function(i) return i == 1 and "CURRENT" or "REACHABLE" end
    _G.GetNumRoutes = function(i) return #WAYS[i] - 1 end
    _G.TaxiGetNodeSlot = function(i, hop, from) return WAYS[i][from and hop or hop + 1] end
    _G.UnitOnTaxi = function() return on end
    _G.UnitIsDeadOrGhost = function() return false end
    _G.Constants = {}
    _G.C_Traits = { GetConfigIDByTreeID = function() return 1 end, GetNodeInfo = function() return { activeRank = rank } end }
    local ok, err = pcall(fn)
    F.now = nil
    for _, k in ipairs(NAMES) do rawset(_G, k, saved[k]) end
    W.now, _G.ImmersedForeverDB.flights = now, flights
    if not ok then error(err, 0) end
end

local function Pass(sec) W.now = W.now + sec; F.Tick() end
local function TakeOff(slot) F.Picked(slot); on = true; F.Tick() end
local function LandNow() on = false; F.Tick(); Pass(1) end
local function Fly(slot, sec) TakeOff(slot); Pass(sec); LandNow() end
local function LastLog() local l = F.Store().log return l[#l] end
local function Total(slot)
    TakeOff(slot)
    local total, source = F.now.total, F.now.source
    F.now, on = nil, false
    return total, source
end

T.test("a route never flown is timed by its length", function() With(function()
    local total, source = Total(2)
    T.near(total, 6310 / 30, 0.01, "Ironforge to Stormwind")
    T.eq(source, "route", "source")
    T.near(Total(3), (6310 + 2329) / 30, 0.01, "two legs")
end) end)

T.test("the time left follows the clock to the end, then says landing", function() With(function()
    TakeOff(2)
    Pass(200)
    local share, text = F.Reading()
    T.eq(text, "0m 10s left of 3m 30s", "ten seconds left")
    Pass(6)
    share, text = F.Reading()
    T.eq(text, "0m 04s left of 3m 30s", "still counting")
    Pass(20)
    share, text = F.Reading()
    T.eq(share, 0, "share")
    T.ok(text:find("^Landing any moment"), "overtime")
end) end)

T.test("your landing replaces the route's time", function() With(function()
    Fly(2, 214)
    local total, source = Total(2)
    T.eq(total, 214, "learned")
    T.eq(source, "learned", "source")
    T.eq(LastLog().what, "kept", "log")
end) end)

T.test("Frequent Flier: faster, and kept apart", function() With(function()
    Fly(2, 214)
    rank = 1
    T.near(Total(2), 6310 / 30 / 1.2, 0.01, "with the perk")
    Fly(2, 177)
    T.eq(Total(2), 177, "learned with it")
    rank = 0
    T.eq(Total(2), 214, "without it")
end) end)

T.test("a flight cut short teaches nothing", function() With(function()
    TakeOff(2); Pass(150); F.EarlyLanding(); LandNow()
    T.near(Total(2), 6310 / 30, 0.01, "early landing")
    Fly(2, 60)
    T.near(Total(2), 6310 / 30, 0.01, "a summon")
    Fly(2, 61)
    T.eq(Total(2), 61, "the same twice is the way it is")
end) end)

T.test("off the taxi for a blink isn't a landing", function() With(function()
    TakeOff(2); Pass(50)
    on = false; F.Tick(); Pass(0.3); on = true; Pass(0.1)
    T.ok(F.now, "still flying")
    Pass(160); LandNow()
    T.near(LastLog().took, 210.4, 0.01, "whole flight")
    T.eq(LastLog().blinks, 1, "blink logged")
end) end)

T.test("an unknown path counts up, then is known", function() With(function()
    TakeOff(4); Pass(30)
    local _, text = F.Reading()
    T.eq(text, "0m 30s (first trip: timing it)", "counting up")
    Pass(60); LandNow()
    T.eq(Total(4), 90, "learned")
end) end)

T.test("a /reload in the air carries on, a login doesn't", function() With(function()
    TakeOff(2); Pass(100)
    F.now, W.now = nil, W.now + 5
    F.Entered(false, true)
    local _, text = F.Reading()
    T.eq(text, "1m 45s left of 3m 30s", "after the reload")
    LandNow()
    T.eq(F.Store().learned["6>2"], nil, "not learned")
    TakeOff(2)
    F.now = nil
    F.Entered(true, false)
    T.eq(F.now, nil, "after a login")
end) end)

T.test("a place picked but not flown to is forgotten", function() With(function()
    F.Picked(2); Pass(60)
    on = true; F.Tick()
    T.eq(F.now, nil, "no flight")
end) end)

T.test("the report lists the flights", function() With(function()
    Fly(2, 214)
    local lines = {}
    F.Probe(function(l) lines[#lines + 1] = l end)
    T.ok(table.concat(lines, "\n"):find("took 3m 34s, expected 3m 30s (route); kept", 1, true), "line")
end) end)
