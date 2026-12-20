-- The core's price book: links, records, the day's history and the usual price
local T = ...
local IMF, W = T.IMF, T.W
local P = IMF.Prices
local DAY = 86400

local function Fresh()
    _G.ImmersedForeverDB.priceBook = nil
end

T.test("Parse reads the id and the random suffix", function()
    local id, suffix = P.Parse("|cff1eff00|Hitem:15210:0:0:0:0:0:1017:0:30|h[Raider Shortsword of the Tiger]|h|r")
    T.eq(id, 15210, "id"); T.eq(suffix, 1017, "suffix")
    id, suffix = P.Parse("item:2589:0:0:0:0:0:0:0")
    T.eq(id, 2589, "plain id"); T.eq(suffix, nil, "no suffix")
    T.eq(P.Parse(2589), 2589, "a number is an id")
    T.eq(P.Parse("not a link"), nil, "not a link")
    T.eq(P.Parse(nil), nil, "nil")
end)

T.test("Record keeps the newest session, and its lowest", function()
    Fresh()
    P.Record(2589, nil, 500, W.now)
    P.Record(2589, nil, 400, W.now)   -- same session, cheaper: kept
    P.Record(2589, nil, 450, W.now)   -- same session, dearer: not
    T.eq((P.Get(2589)), 400, "lowest of the session")
    P.Record(2589, nil, 900, W.now + 1)   -- a newer session wins even when dearer
    T.eq((P.Get(2589)), 900, "newest session")
    P.Record(2589, nil, 100, W.now - 1)    -- an older one doesn't
    T.eq((P.Get(2589)), 900, "older session ignored")
end)

T.test("Record ignores what isn't a price", function()
    Fresh()
    P.Record(2589, nil, 0)
    P.Record(2589, nil, -5)
    P.Record(nil, nil, W.now)
    T.eq(P.Get(2589), nil, "nothing recorded")
end)

T.test("a suffixed item also prices the plain one", function()
    Fresh()
    P.Record(15210, 1017, 2500, W.now)
    T.eq((P.Get("item:15210:0:0:0:0:0:1017")), 2500, "the variant")
    T.eq((P.Get(15210)), 2500, "the plain item")
end)

T.test("prices older than two weeks are forgotten", function()
    Fresh()
    P.Record(2589, nil, 500, W.now - 15 * DAY)
    T.eq(P.Get(2589), nil, "stale price")
end)

T.test("CommitDay's market price is the cheapest quarter's average", function()
    Fresh()
    -- 8 listed: the cheapest quarter is 2 of them (100 and 300)
    P.Collect(2589, nil, 100, 1)
    P.Collect(2589, nil, 300, 1)
    P.Collect(2589, nil, 1000, 6)
    P.CommitDay()
    local h = P.History(2589, 1)
    T.eq(h[1].low, 100, "lowest")
    T.eq(h[1].market, 200, "market")
end)

T.test("Usual is the middle of the last 14 days", function()
    Fresh()
    local start = W.now
    local prices = { 100, 120, 5000, 110, 90 }   -- one silly day
    for i, p in ipairs(prices) do
        W.now = start + (i - 1) * DAY
        P.Collect(2589, nil, p, 1)
        P.CommitDay()
    end
    local usual, days = P.Usual(2589)
    W.now = start
    T.eq(usual, 110, "usual"); T.eq(days, 5, "days")
end)

T.test("Usual of an even count averages the middle two", function()
    Fresh()
    local start = W.now
    for i, p in ipairs({ 100, 200, 300, 400 }) do
        W.now = start + (i - 1) * DAY
        P.Collect(2589, nil, p, 1)
        P.CommitDay()
    end
    local usual = P.Usual(2589)
    W.now = start
    T.eq(usual, 250, "usual")
end)

T.test("History leaves gaps for days with no price", function()
    Fresh()
    local start = W.now
    P.Record(2589, nil, 70, start)
    W.now = start + 2 * DAY
    P.Record(2589, nil, 80, W.now)
    local h = P.History(2589, 3)
    W.now = start
    T.eq(#h, 3, "days")
    T.eq(h[1].low, 70, "first day"); T.eq(h[2], false, "the gap"); T.eq(h[3].low, 80, "last day")
end)

T.test("Money writes coins when the game can't", function()
    local saved = _G.C_CurrencyInfo
    _G.C_CurrencyInfo = {}
    rawset(_G, "GetCoinTextureString", false)
    T.eq(IMF.Money(123456), "12g 34s 56c", "money")
    T.eq(IMF.Money(nil), "?", "not money")
    _G.C_CurrencyInfo = saved
end)

-- Forever's Lua formats "%d" in 32 bits: anything past 2,147,483,647 is an
-- error there ("integer overflow attempting to store"). Lua 5.1 here doesn't
-- mind, so the test makes "%d" as strict while it runs.
local function Strict32(fn)
    -- luacheck: push ignore 122
    local real = string.format
    string.format = function(fmt, ...)
        local args = { ... }
        local i = 0
        for spec in tostring(fmt):gmatch("%%[%-%+ #0]*%d*%.?%d*(%a)") do
            i = i + 1
            if spec == "d" and type(args[i]) == "number" and math.abs(args[i]) > 2147483647 then
                error("integer overflow attempting to store " .. real("%.0f", args[i]), 2)
            end
        end
        return real(fmt, ...)
    end
    local ok, err = pcall(fn)
    string.format = real
    -- luacheck: pop
    if not ok then error(err, 0) end
end

T.test("a joke listing at 9,999,999g is recorded, not an error", function()
    Fresh()
    Strict32(function()
        P.Record(2589, nil, 99999999999, W.now)
        P.Collect(2589, nil, 99999999999, 3)
        P.CommitDay()
    end)
    T.eq((P.Get(2589)), 99999999999, "price")
    local h = P.History(2589, 1)
    T.eq(h[1].low, 99999999999, "lowest")
    T.eq(h[1].market, 99999999999, "market")
end)
