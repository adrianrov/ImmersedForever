-- Signet's Market: an item's listings read as they are, not as a stale or
-- odd result set says (a bag's auctions "71" each on Forever)
local T = ...
local W, IMF = T.W, T.IMF
local SG = IMF.Signet
local M, P = SG.Market, SG.Panel

local AH = C_AuctionHouse
local listings, commodity = {}, {}
local items = {
    [5762] = { "Red Linen Bag", 1, 250, 1, 133639 },
    [2589] = { "Linen Cloth", 1, 13, 200, 132889 },
}

local function Setup()
    rawset(AH, "IsThrottledMessageSystemReady", function() return true end)
    rawset(AH, "SendSearchQuery", function() end)
    rawset(AH, "GetNumItemSearchResults", function() return #listings end)
    rawset(AH, "GetItemSearchResultInfo", function(_, i) return listings[i] end)
    rawset(AH, "GetNumCommoditySearchResults", function() return #commodity end)
    rawset(AH, "GetCommoditySearchResultInfo", function(_, i) return commodity[i] end)
    rawset(C_Item, "GetItemInfo", function(id)
        local i = items[tonumber(id) or tonumber(tostring(id):match("item:(%d+)"))]
        if not i then return nil end
        return i[1], "|cffffffff|Hitem:" .. id .. "|h[" .. i[1] .. "]|h|r", i[2], 5, 1, "", "", i[4], "", i[5], i[3]
    end)
    W.Fire("AUCTION_HOUSE_SHOW")
    W.timers = {}
    M.Clear()
end

local BAG = "|cffffffff|Hitem:5762|h[Red Linen Bag]|h|r"
local CLOTH = "|cffffffff|Hitem:2589|h[Linen Cloth]|h|r"

T.test("an auction never counts more than a stack: a bag's buyout is its price", function()
    Setup()
    local key = { itemID = 5762, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
    listings = {
        { auctionID = 1, buyoutAmount = 315, quantity = 71, itemLink = BAG, itemKey = key },
        { auctionID = 2, buyoutAmount = 320, quantity = 39, itemLink = BAG, itemKey = key },
    }
    local got
    M.Ask({ kind = "search", key = key, cap = 40 }, function(r) got = r end)
    W.Fire("ITEM_SEARCH_RESULTS_UPDATED", key)
    T.ok(got, "answered")
    T.eq(#got, 2, "both auctions")
    T.eq(got[1].quantity, 1, "one bag, not 71")
    T.eq(got[1].buyout / got[1].quantity, 315, "3s 15c each, not 4c")
end)

T.test("rows of another item, left from another search, are left out", function()
    Setup()
    local key = { itemID = 5762, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
    listings = {
        { auctionID = 3, buyoutAmount = 284, quantity = 71, itemLink = CLOTH },
        { auctionID = 4, buyoutAmount = 345, quantity = 1, itemLink = BAG },
    }
    local got
    M.Ask({ kind = "search", key = key, cap = 40 }, function(r) got = r end)
    W.Fire("ITEM_SEARCH_RESULTS_UPDATED", key)
    T.eq(#got, 1, "only the bag")
    T.eq(got[1].auctionID, 4, "the bag's auction")
end)

T.test("a commodity's rows of another item are left out too", function()
    Setup()
    local key = { itemID = 2589, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
    commodity = {
        { auctionID = 5, unitPrice = 12, quantity = 40, itemID = 2589 },
        { auctionID = 6, unitPrice = 4, quantity = 71, itemID = 5762 },
    }
    local got
    M.Ask({ kind = "search", key = key, commodity = true, cap = 40 }, function(r) got = r end)
    W.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2589)
    T.eq(#got, 1, "only the cloth")
    T.eq(got[1].unit, 12, "12c each")
    T.eq(got[1].quantity, 40, "a commodity's many kept")
end)

T.test("the busy light is cut to its strip at both ends", function()
    local left, w = P.BusyLight(30, 300)
    T.eq(left, 0, "slides in from the left edge")
    T.eq(w, 30, "only what's inside")
    left, w = P.BusyLight(340, 300)
    T.eq(left, 260, "near the right end")
    T.eq(w, 40, "cut at the right edge")
    T.eq(P.BusyLight(380, 300), nil, "gone past the end: nothing drawn")
    left, w = P.BusyLight(150, 300)
    T.eq(w, 80, "whole in the middle")
end)

T.test("the tabs have the whole line: centred, kept inside it", function()
    T.eq(P.TabsStart(400, 1000, 0), -200, "room: centred")
    T.eq(P.TabsStart(900, 1000, 0), -450, "wide: still centred")
    local x = P.TabsStart(600, 1000, 150)
    T.ok(x + 600 <= 500 - 150, "room kept on the right when asked")
    T.eq(P.TabsStart(1200, 1000, 0), -500, "never off the left edge")
end)

T.test("the full scan's reader moves past a listing that breaks, once", function()
    Setup()
    local M2 = SG.Market
    local n = 0
    rawset(AH, "GetReplicateItemInfo", function(i)
        -- name, icon, count, quality, usable, level, levelType, minBid, minIncrement,
        -- buyout (10th), bid, highBidder, bidder, owner, ownerFull, saleStatus, itemID (17th)
        return "x", 0, 1, 1, false, 1, nil, 0, 0, i == 1 and 777 or 100, 0, nil, nil, nil, nil, 0, 2589
    end)
    rawset(AH, "GetReplicateItemLink", function() return nil end)
    local realRecord = IMF.Prices.Record
    IMF.Prices.Record = function(id, suffix, unit, ...)
        if unit == 777 then n = n + 1 error("boom") end
        return realRecord(id, suffix, unit, ...)
    end
    local full = M2.full
    full.state, full.total, full.done = "reading", 3, 0
    local ok, err = pcall(function()
        for _ = 1, 5 do
            if full.state ~= "reading" then break end
            M2.ReadFullStep()
        end
    end)
    IMF.Prices.Record = realRecord
    T.ok(ok, tostring(err))
    T.eq(full.state, "idle", "scan finished")
    T.eq(n, 1, "the bad listing was read once")
end)
