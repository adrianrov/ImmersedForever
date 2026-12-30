-- Signet's sales history, with a pretend auction house: what sold, for how
-- much and how long it took, what came back, Sell pricing from it, and the
-- Auctions tab's history view (Y)
local T = ...
local W, IMF = T.W, T.IMF
local SG = IMF.Signet
local A, P, HI = SG.Auctions, SG.Panel, SG.History

local AH = C_AuctionHouse
local mineList, commodity, listings, cancels = {}, {}, {}, {}
local LINEN = { itemID = 2589, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
local HARNESS = { itemID = 6125, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
local HARNESS_LINK = "|cff1eff00|Hitem:6125|h[Brawler's Harness]|h|r"
local items = {
    [2589] = { "Linen Cloth", 1, 0, 20, 132889 },
    [6125] = { "Brawler's Harness", 2, 10, 1, 132760 },
}

local function Setup()
    rawset(AH, "IsThrottledMessageSystemReady", function() return true end)
    rawset(AH, "QueryOwnedAuctions", function() end)
    rawset(AH, "GetNumOwnedAuctions", function() return #mineList end)
    rawset(AH, "GetOwnedAuctionInfo", function(i) return mineList[i] end)
    rawset(AH, "SendSearchQuery", function() end)
    rawset(AH, "GetItemKeyInfo", function(key)
        local i = items[key.itemID]
        return i and { itemName = i[1], quality = i[2], iconFileID = i[5], isCommodity = i[4] > 1 }
    end)
    rawset(AH, "GetNumItemSearchResults", function() return #listings end)
    rawset(AH, "GetItemSearchResultInfo", function(_, i) return listings[i] end)
    rawset(AH, "GetNumCommoditySearchResults", function() return #commodity end)
    rawset(AH, "GetCommoditySearchResultInfo", function(_, i) return commodity[i] end)
    rawset(AH, "CanCancelAuction", function() return true end)
    rawset(AH, "GetCancelCost", function() return 0 end)
    rawset(AH, "CancelAuction", function(id) cancels[#cancels + 1] = id end)
    rawset(C_Item, "GetItemInfo", function(id)
        if type(id) == "string" then id = tonumber(id:match("item:(%d+)")) end
        local i = items[id]
        if not i then return nil end
        return i[1], "|cffffffff|Hitem:" .. id .. "|h[" .. i[1] .. "]|h|r", i[2], 10, i[3], "", "", i[4], "", i[5]
    end)
    _G.GetMoney = function() return 50 * 10000 end
    local s = _G.ImmersedForeverDB.signet
    s.auctionsSeen, s.auctionsBack, s.auctionsCheck = {}, {}, false
    s.salesLog, s.salesPosted, s.auctionsMail = {}, {}, {}
    W.Fire("AUCTION_HOUSE_SHOW")
    W.timers = {}
    SG.Market.Clear()
    rawset(P.frame, "IsShown", function() return true end)
    rawset(P.frame, "IsVisible", function() return true end)
    for i = 1, P.TabCount() do
        P.SetTab(i)
        if P.Current() == A then break end
    end
    W.timers = {}
    SG.Market.Clear()
end

local function Teardown()
    rawset(P.frame, "IsShown", function() return false end)
    rawset(P.frame, "IsVisible", function() return false end)
    W.bags = {}
    SG.Market.Clear()
    W.timers = {}
end

local function Flush()
    local list = W.timers
    W.timers = {}
    for _, fn in ipairs(list) do pcall(fn) end
end

local banners = {}
local banner = P.Banner
P.Banner = function(kind, text, ...)
    banners[#banners + 1] = text
    return banner(kind, text, ...)
end
local function Said(word)
    for i = #banners, math.max(1, #banners - 2), -1 do
        if banners[i]:find(word, 1, true) then return true end
    end
    return false
end

local function FocusOn(test)
    for i, r in ipairs(P.state.rows) do
        if test(r) then P.Focus(i, true) return r end
    end
end

-- (the owned list comes in, then each item's market; the clock's waiting
-- timers run only once each answer is in, or the 12 seconds' "no answer"
-- would end the search first)
local function Answer()
    W.Fire("OWNED_AUCTIONS_UPDATED")
    W.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2589)
    Flush()
    W.Fire("ITEM_SEARCH_RESULTS_UPDATED", HARNESS)
    Flush()
    P.Render()
end

local function Headers()
    local out = {}
    for _, r in ipairs(P.state.rows) do
        if r.kind == "header" then out[#out + 1] = r.text:gsub("%s+|c.*$", "") end
    end
    return table.concat(out, ",")
end


local LINEN_LINK = "|cffffffff|Hitem:2589|h[Linen Cloth]|h|r"
local function Look()
    A.Look(true)
    W.Fire("OWNED_AUCTIONS_UPDATED")
    Flush()
    P.Render()
end
local function Log() return HI.Log() end

T.test("History: a post, the game's word of the sale, then gone: sold, with the time it took", function()
    Setup()
    HI.Posted(2589, 900, 20)
    W.now = W.now + 60
    mineList = { { auctionID = 21, itemKey = LINEN, status = 0, quantity = 20, buyoutAmount = 900, timeLeft = 3, timeLeftSeconds = 80000 } }
    Look()
    T.eq(#Log(), 0, "nothing yet")
    -- (two hours after the post, the game says it sold; the next look doesn't list it)
    W.now = W.now + 7140
    W.Fire("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 4, "Linen Cloth", 21)
    W.now = W.now + 5 * 3600
    mineList = {}
    Look()
    local log = Log()
    T.eq(#log, 1, "one sale")
    T.eq(log[1].how, "sold", "sold")
    T.eq(log[1].unit, 900, "at 9s each")
    T.eq(log[1].took, 7200, "two hours from the post")
    local st = HI.Stats(2589)
    T.eq(st.sold, 1, "stats: sold")
    T.eq(HI.Sentence(st), "sells in about 2 h at " .. SG.Money(900), "the sentence")
    Teardown()
end)

T.test("History: shown sold by the list, between looks under an hour apart", function()
    Setup()
    mineList = { { auctionID = 22, itemKey = HARNESS, itemLink = HARNESS_LINK, status = 0, quantity = 1, buyoutAmount = 25000,
        timeLeft = 3, timeLeftSeconds = 80000 } }
    Look()
    W.now = W.now + 1800
    mineList[1].status = 1
    Look()
    local log = Log()
    T.eq(#log, 1, "logged as it shows sold")
    T.eq(log[1].took, 900, "from the first look (no post seen) to halfway between the looks")
    -- (gone later: not twice)
    mineList = {}
    W.now = W.now + 600
    Look()
    T.eq(#Log(), 1, "once")
    Teardown()
end)

T.test("History: sold while you were away: the price counts, the time doesn't", function()
    Setup()
    mineList = { { auctionID = 23, itemKey = HARNESS, itemLink = HARNESS_LINK, status = 0, quantity = 1, buyoutAmount = 25000,
        timeLeft = 3, timeLeftSeconds = 80000 } }
    Look()
    W.now = W.now + 6 * 3600
    mineList[1].status = 1
    Look()
    T.eq(Log()[1].took, nil, "no time to sell")
    T.eq(HI.Stats(6125).unit, 25000, "the price")
    Teardown()
end)

T.test("History: what came back counts against it; gone with no word isn't counted", function()
    Setup()
    mineList = {
        { auctionID = 24, itemKey = HARNESS, itemLink = HARNESS_LINK, status = 0, quantity = 1, buyoutAmount = 40000,
            timeLeft = 0, timeLeftSeconds = 600 },
        { auctionID = 25, itemKey = LINEN, status = 0, quantity = 20, buyoutAmount = 900, timeLeft = 3, timeLeftSeconds = 80000 },
    }
    Look()
    W.now = W.now + 3600
    W.Fire("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 5, "Brawler's Harness", 24)
    mineList = {}
    Look()
    local log = Log()
    T.eq(#log, 1, "only the harness")
    T.eq(log[1].how, "expired", "came back")
    local st = HI.Stats(6125)
    T.eq(st.back, 1, "one back")
    T.eq(st.lastBack, 40000, "at what")
    T.eq(HI.Sentence(st), "came back unsold once", "the sentence")
    T.eq(HI.Price(6125), nil, "nothing to price from")
    Teardown()
end)

T.test("History: part of a commodity auction sold keeps the post's time", function()
    Setup()
    HI.Posted(2589, 900, 20)
    mineList = { { auctionID = 26, itemKey = LINEN, status = 0, quantity = 20, buyoutAmount = 900, timeLeft = 3, timeLeftSeconds = 80000 } }
    Look()
    W.now = W.now + 2400
    W.Fire("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 4, "Linen Cloth", 26)
    mineList = {
        { auctionID = 26, itemKey = LINEN, status = 0, quantity = 15, buyoutAmount = 900, timeLeft = 3, timeLeftSeconds = 77600 },
        { auctionID = 27, itemKey = LINEN, status = 1, quantity = 5, buyoutAmount = 900 },
    }
    W.now = W.now + 600
    Look()
    local log = Log()
    T.eq(#log, 1, "the part that sold")
    T.eq(log[1].qty, 5, "five")
    T.eq(log[1].took, 2400, "40 min from the post")
    Teardown()
end)

T.test("History: the price is the middle of the last sales; Sell prices from it", function()
    Setup()
    local log = Log()
    for i, u in ipairs({ 800, 1000, 900, 5000, 850 }) do
        log[#log + 1] = { id = 2589, name = "Linen Cloth", qty = 20, unit = u, how = "sold", at = W.now - i * 3600, took = 3600 * i }
    end
    T.eq(HI.Price(2589), 900, "the middle one")
    T.eq(HI.Stats(2589).took, 3 * 3600, "the middle time")
    local price, from = SG.Sell.Known({ id = 2589, link = LINEN_LINK })
    T.eq(price, 900, "Sell knows it")
    T.eq(from, "sales", "from your sales")
    -- (older than 30 days: not priced from)
    for _, r in ipairs(log) do r.at = W.now - 40 * 86400 end
    T.eq(HI.Price(2589), nil, "too old to price")
    T.eq(#HI.Items(), 1, "still in the history")
    Teardown()
end)

T.test("History: Y in Auctions shows it; X forgets; B goes back", function()
    Setup()
    local log = Log()
    log[1] = { id = 2589, name = "Linen Cloth", qty = 20, unit = 900, how = "sold", at = W.now - 3600, took = 7200 }
    log[2] = { id = 6125, name = "Brawler's Harness", link = HARNESS_LINK, qty = 1, unit = 40000, how = "expired", at = W.now - 60 }
    mineList = {}
    Look()
    local by = {}
    for _, h in ipairs(A.Legend()) do by[h.action] = h.label end
    T.eq(by.Y, "History", "Y in the legend")
    P.Act("Y")
    T.eq(A.View(), "history", "switched")
    T.eq(Headers(), "Sells,Keeps coming back", "groups")
    local row = FocusOn(function(r) return r.history and r.history.id == 2589 end)
    T.ok(row.sub:find("Sells in about 2 h", 1, true), "the line: " .. row.sub)
    T.eq(row.cols.took, "about 2 h", "took")
    by = {}
    for _, h in ipairs(A.Legend()) do by[h.action] = h.label end
    T.eq(by.X, "Forget", "X")
    T.eq(by.Y, "Your auctions", "Y back")
    T.eq(by.A, nil, "nothing to sell: none in the bags")
    FocusOn(function(r) return r.history and r.history.id == 6125 end)
    P.Act("X")
    P.Render()
    T.eq(Headers(), "Sells", "forgotten")
    P.Click("B")
    T.eq(A.View(), "auctions", "B back to your auctions")
    T.ok(P.Current() == A, "still on the tab")
    Teardown()
end)

T.test("History: a post claimed by its auction only once", function()
    Setup()
    HI.Posted(2589, 900, 20)
    local at = W.now
    W.now = W.now + 100
    T.eq((HI.Claim(2589, 900, 20)), at, "the post's time")
    T.eq((HI.Claim(2589, 900, 20)), W.now, "none left: now")
    Teardown()
end)
