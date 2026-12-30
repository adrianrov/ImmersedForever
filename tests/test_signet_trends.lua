-- What sells, worked out from one full scan to the next (the core's price
-- book), and what Signet's Sell and Crafting make of it
local T = ...
local IMF, W = T.IMF, T.W
local Prices, SG = IMF.Prices, IMF.Signet
local Trends = SG.Trends
local DAY, HOUR = 86400, 3600

local function Fresh()
    local db = _G.ImmersedForeverDB
    db.priceBook = nil
    db.signet.salesLog, db.signet.salesPosted = {}, {}
    Trends.Dirty()
end
-- (listings: { id, unit, count, seconds left }; filler keeps scans one size)
local function Scan(listings)
    Prices.StartScan()
    local session = W.now
    for i = 1, 20 do Prices.Collect(1, nil, 5000 + i, 1, 50000) end
    for _, l in ipairs(listings) do
        Prices.Record(l[1], nil, l[2], session)
        Prices.Collect(l[1], nil, l[2], l[3], l[4] or 50000)
    end
    Prices.CommitDay(function(left) return left end)
    Prices.MarkFullScan(W.now)
    Trends.Dirty()
end
local function Case(name, fn)
    T.test(name, function()
        local start = W.now
        Fresh()
        local ok, err = pcall(fn)
        W.now = start
        Fresh()
        if not ok then error(err, 0) end
    end)
end

Case("Sold: what's gone from the cheap end, up to the first price with some left", function()
    Scan({ { 7, 100, 10 }, { 7, 110, 10 }, { 7, 120, 10 }, { 7, 130, 10 } })
    T.eq((Prices.Sold(7)), 0, "one scan says nothing")
    W.now = W.now + HOUR
    -- (the 130s went too, past the 120s nobody bought: taken down)
    Scan({ { 7, 110, 4 }, { 7, 120, 10 } })
    local n, unit, watched = Prices.Sold(7)
    T.eq(n, 16, "10 at 100, 6 at 110")
    T.eq(unit, 104, "at about")
    T.eq(watched, HOUR, "watched")
    T.eq((Prices.Listed(7)), 14, "for sale now")
end)

Case("Sold: the last ones going count too", function()
    Scan({ { 7, 100, 3 } })
    W.now = W.now + HOUR
    Scan({})
    T.eq((Prices.Sold(7)), 3, "all gone")
    T.eq((Prices.Listed(7)), 0, "none for sale")
end)

Case("Sold: not what ran out of time, nor what was undercut", function()
    Scan({ { 7, 100, 5, 1800 }, { 8, 100, 5 } })
    W.now = W.now + HOUR
    Scan({ { 8, 95, 5 } })
    T.eq((Prices.Sold(7)), 0, "30 minutes left, an hour gone by")
    T.eq((Prices.Sold(8)), 0, "put up again cheaper")
end)

Case("Sold: nothing from scans a day apart, or one cut short", function()
    Scan({ { 7, 100, 5 } })
    W.now = W.now + 13 * HOUR
    Scan({ })
    T.eq((Prices.Sold(7)), 0, "too far apart")
    Fresh()
    Scan({ { 7, 100, 5 } })
    W.now = W.now + HOUR
    Prices.StartScan()
    Prices.Collect(1, nil, 5000, 1, 50000)
    Prices.CommitDay(function(left) return left end)
    T.eq((Prices.Sold(7)), 0, "most of it missing")
end)

Case("StartScan drops what a scan that was cut short had gathered", function()
    Prices.Collect(7, nil, 100, 50, 50000)
    Scan({ { 7, 100, 5 } })
    T.eq((Prices.Listed(7)), 5, "not 55")
end)

T.test("a full scan's time left: from 0, from 1, or in seconds", function()
    local L = SG.Market.LeftOf
    local info = rawget(C_AuctionHouse, "GetTimeLeftBandInfo")
    rawset(C_AuctionHouse, "GetTimeLeftBandInfo", false)
    T.eq(L(0, 3)(3), 43200, "from 0"); T.eq(L(1, 4)(4), 43200, "from 1")
    T.eq(L(1, 3)(3), 7200, "can't tell: the shorter"); T.eq(L(500, 90000)(500), 500, "seconds")
    T.eq(L(0, 3)(nil), 0, "nothing said")
    rawset(C_AuctionHouse, "GetTimeLeftBandInfo", info)
end)

Case("tags: sells fast, trending, falling, quiet, slow", function()
    T.eq(Trends.Of(7, 100).tag, nil, "nothing known"); T.eq(Trends.Of(7, 100).rank, 2, "nothing known")
    T.ok(Trends.Hint(), "a hint while there's nothing to go by")
    -- 12 days: 7 steady and then up, 8 down, 9 gone after the first
    for day = 1, 12 do
        local late = day > 9
        local l = { { 7, late and 150 or 100, 20 }, { 8, late and 60 or 100, 20 }, { 10, 100, 20 }, { 11, 40, 20 }, { 12, 100, 20 } }
        if day == 1 then l[#l + 1] = { 9, 100, 5 } end
        Scan(l)
        if day < 12 then W.now = W.now + DAY end
    end
    W.now = W.now + 6 * HOUR
    Scan({ { 7, 150, 18 }, { 8, 60, 18 }, { 11, 40, 5 }, { 12, 100, 20 } })
    T.eq(Trends.Hint(), nil, "no hint")
    T.eq(Trends.Of(7, 150).tag, "Trending", "up 50%"); T.eq(Trends.Of(7, 150).rank, 3, "selling")
    T.eq(Trends.Of(8, 60).tag, "Falling", "down 40%"); T.eq(Trends.Of(8, 60).rank, 3, "but selling")
    T.eq(Trends.Of(10, 100).tag, "Sells fast", "all 20 in 6 hours")
    T.eq(Trends.Of(11, 100).rank, 2, "sells, but far under the price here")
    T.eq(Trends.Of(9, 100).tag, "Quiet", "not listed for days"); T.eq(Trends.Of(9, 100).rank, 1, "last")
    T.eq(Trends.Of(12, 100).tag, nil, "only for sale")
    local log = SG.History.Log()
    for _ = 1, 2 do log[#log + 1] = { id = 12, how = "expired", unit = 100, qty = 1, at = W.now } end
    Trends.Dirty()
    T.eq(Trends.Of(12, 100).tag, "Slow", "yours came back twice")
    log[#log + 1] = { id = 9, how = "sold", unit = 100, qty = 1, at = W.now - DAY }
    log[#log + 1] = { id = 7, how = "cancelled", unit = 150, qty = 2, at = W.now }
    Trends.Dirty()
    T.eq(Trends.Of(9, 100).rank, 3, "you sold one yesterday: selling, listed or not")
    T.eq(Trends.Of(7, 150).rank, 2, "the two gone were yours, taken down")
end)

Case("Sell lists what sells first, what isn't trading apart", function()
    Scan({ { 20, 900, 1 }, { 21, 500, 5 }, { 22, 400, 5 }, { 23, 5000, 1 } })
    W.now = W.now + 3 * DAY
    Scan({ { 20, 900, 5 }, { 21, 500, 5 }, { 22, 400, 5 } })
    W.now = W.now + HOUR
    Scan({ { 20, 900, 5 }, { 21, 500, 5 }, { 22, 400, 1 } })
    local use = IMF.Use
    local bags = {}
    for i, id in ipairs({ 23, 21, 22, 20 }) do
        bags[i] = { bag = 0, slot = i, link = "item:" .. id, itemID = id, name = "Item " .. id, count = 1, each = 1, verdict = "auction" }
    end
    IMF.Use = function(what)
        if what == "verdict" then return { Bags = function() return bags end } end
        return use(what)
    end
    SG.Sell.Shown()
    local ok, rows = pcall(SG.Sell.Rows)
    IMF.Use = use
    T.ok(ok, tostring(rows))
    local got = {}
    for _, r in ipairs(rows) do got[#got + 1] = r.kind == "header" and "-" or tostring(r.item.id) end
    T.eq(table.concat(got, " "), "- 22 20 21 - 23", "selling, then by worth, then the quiet one")
    T.ok(rows[2].market.tag and rows[2].market.sign, "tagged, with its sign")
end)

Case("Crafting: selling before a bigger profit nobody pays, losses last", function()
    local C = SG.Crafting
    local recipes, prof, ui = IMF.Data.Recipes.recipes, IMF.Game.Professions, _G.C_TradeSkillUI
    local s = _G.ImmersedForeverDB.signet
    _G.C_TradeSkillUI = {}
    IMF.Data.Recipes.recipes = { [11] = { 197, 31, 1, 0, 30, 1 }, [12] = { 197, 32, 1, 0, 30, 1 },
        [13] = { 197, 33, 1, 0, 30, 1 }, [14] = { 197, 34, 1, 0, 30, 1 } }
    IMF.Game.Professions = function() return { [197] = 150 } end
    s.craftKnown, s.craftWhich, s.craftGroup, s.craftSort = {}, "known", false, "selling"
    for spell = 11, 14 do C.Known()[spell] = 197 end
    Scan({ { 31, 9000, 2 } })
    W.now = W.now + 3 * DAY
    Scan({ { 30, 100, 50 }, { 32, 3000, 5 }, { 33, 500, 5 }, { 34, 50, 9 } })
    W.now = W.now + HOUR
    Scan({ { 30, 100, 50 }, { 32, 3000, 5 }, { 33, 500, 1 }, { 34, 50, 1 } })
    C.Dirty()
    local ok, rows = pcall(C.Rows)
    -- (drawn too: the rows with a tag and the ones without)
    local P = SG.Panel
    rawset(P.frame, "IsShown", function() return true end)
    local drawn, err = pcall(P.Go, C)
    rawset(P.frame, "IsShown", function() return false end)
    T.ok(drawn, tostring(err))
    IMF.Data.Recipes.recipes, IMF.Game.Professions, _G.C_TradeSkillUI = recipes, prof, ui
    s.craftKnown = {}
    C.Dirty()
    T.ok(ok, tostring(rows))
    local got = {}
    for _, r in ipairs(rows) do
        if r.kind == "header" then got[#got + 1] = r.text:match("^%a+") elseif r.entry then got[#got + 1] = tostring(r.entry.spell) end
    end
    T.eq(table.concat(got, " "), "Selling 13 For 12 Not 11 No 14", "groups")
end)

T.test("the old first order gives way to what's selling, once", function()
    T.eq(_G.ImmersedForeverDB.signet.sellingFirst, true, "done at login")
end)
