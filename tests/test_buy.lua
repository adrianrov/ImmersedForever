-- Signet's Buy tab, with a pretend auction house: a search, its results,
-- an item's listings, a buyout, a bid, a commodity's many, and B back out
local T = ...
local W, IMF = T.W, T.IMF
local SG = IMF.Signet
local Buy, P = SG.Buy, SG.Panel

local AH = C_AuctionHouse
local sent, bids = {}, {}
local browse, listings, commodity = {}, {}, {}
local items = {
    [2589] = { "Linen Cloth", 1, 0, 20, 132889 },
    [6125] = { "Brawler's Harness", 2, 10, 1, 132760 },
}

local function Setup()
    rawset(AH, "IsThrottledMessageSystemReady", function() return true end)
    rawset(AH, "SendBrowseQuery", function(q) sent[#sent + 1] = q end)
    rawset(AH, "SendSearchQuery", function(key) sent[#sent + 1] = { search = key } end)
    rawset(AH, "GetBrowseResults", function() return browse end)
    rawset(AH, "HasFullBrowseResults", function() return true end)
    rawset(AH, "GetItemKeyInfo", function(key)
        local i = items[key.itemID]
        return i and { itemName = i[1], quality = i[2], iconFileID = i[5], isCommodity = i[4] > 1 }
    end)
    rawset(AH, "GetNumItemSearchResults", function() return #listings end)
    rawset(AH, "GetItemSearchResultInfo", function(_, i) return listings[i] end)
    rawset(AH, "GetNumCommoditySearchResults", function() return #commodity end)
    rawset(AH, "GetCommoditySearchResultInfo", function(_, i) return commodity[i] end)
    rawset(AH, "PlaceBid", function(id, amount) bids[#bids + 1] = { id = id, amount = amount } end)
    rawset(AH, "IsFavoriteItem", function() return false end)
    rawset(C_Item, "GetItemInfo", function(id)
        local i = items[id]
        if not i then return nil end
        return i[1], "|cffffffff|Hitem:" .. id .. "|h[" .. i[1] .. "]|h|r", i[2], 10, i[3], "", "", i[4], "", i[5]
    end)
    _G.GetMoney = function() return 50 * 10000 end
    _G.ImmersedForeverDB.signet.budget = "carry"
    _G.ImmersedForeverDB.signet.reserve = 0
    W.Fire("AUCTION_HOUSE_SHOW")
    W.timers = {}
    SG.Market.Clear()
    P.anchor = nil
    rawset(P.frame, "IsShown", function() return true end)
    rawset(P.frame, "IsVisible", function() return true end)
    for i = 1, P.TabCount() do
        P.SetTab(i)
        if P.Current() == Buy then break end
    end
end

-- (the banners shown, latest last)
local banners = {}
local banner = P.Banner
P.Banner = function(kind, text, ...)
    banners[#banners + 1] = text
    return banner(kind, text, ...)
end
local function Said(word)
    local last = banners[#banners]
    return last and last:find(word, 1, true) and true or false
end

local function Teardown()
    rawset(P.frame, "IsShown", function() return false end)
    rawset(P.frame, "IsVisible", function() return false end)
end

-- (run what's waiting on the clock: the queue's next step)
local function Flush()
    local list = W.timers
    W.timers = {}
    for _, fn in ipairs(list) do pcall(fn) end
end

local function FocusOn(test)
    for i, r in ipairs(P.state.rows) do
        if test(r) then P.Focus(i, true) return r end
    end
end

local function Logged()
    local log = _G.ImmersedForeverDB.report and _G.ImmersedForeverDB.report.log or {}
    return #log, log[1] and log[1].text
end

T.test("Buy: the Search step draws, with the categories", function()
    _G.ImmersedForeverDB.report = nil
    Setup()
    P.Render()
    local found = false
    for _, r in ipairs(P.state.rows) do if r.text == "Search by name" then found = true end end
    T.ok(found, "the name row")
    local n, text = Logged()
    T.eq(n, 0, "errors logged (" .. tostring(text) .. ")")
    Teardown()
end)

T.test("Buy: a name search sends the query, remembers it, and lists the results", function()
    Setup()
    sent = {}
    browse = {
        { itemKey = { itemID = 6125, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }, minPrice = 25000, totalQuantity = 2 },
        { itemKey = { itemID = 2589, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }, minPrice = 40, totalQuantity = 300 },
    }
    Buy.Search("  harness ")
    T.eq(sent[1] and sent[1].searchString, "harness", "the name, trimmed")
    T.eq(_G.ImmersedForeverDB.signet.buyRecent[1].text, "harness", "remembered")
    W.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    Flush()
    P.Render()
    local names = {}
    for _, r in ipairs(P.state.rows) do if r.kind == "item" then names[#names + 1] = r.text end end
    T.eq(#names, 2, "results")
    T.eq(names[1], "Linen Cloth", "the cheapest first")
    Teardown()
end)

T.test("Buy: the filters go into the query", function()
    Setup()
    sent = {}
    local s = _G.ImmersedForeverDB.signet
    s.buyMinLevel, s.buyMaxLevel = 10, 20
    Buy.Search("sword")
    T.eq(sent[1].minLevel, 10, "level from")
    T.eq(sent[1].maxLevel, 20, "level up to")
    s.buyMinLevel, s.buyMaxLevel = 0, 0
    Flush()
    Teardown()
end)

T.test("Buy: an item's listings, a buyout and a bid, each confirmed first", function()
    Setup()
    browse = { { itemKey = { itemID = 6125, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }, minPrice = 25000, totalQuantity = 2 } }
    Buy.Search("harness")
    W.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    Flush()
    P.Render()
    T.ok(FocusOn(function(r) return r.cand end), "a result to open")
    P.Act("A")
    local key = { itemID = 6125, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
    listings = {
        { auctionID = 11, buyoutAmount = 25000, minBid = 18000, quantity = 1, timeLeft = 2,
          itemLink = "|cff1eff00|Hitem:6125|h[Brawler's Harness]|h|r" },
        { auctionID = 12, buyoutAmount = 0, minBid = 15000, quantity = 1, timeLeft = 3,
          itemLink = "|cff1eff00|Hitem:6125|h[Brawler's Harness]|h|r" },
    }
    W.Fire("ITEM_SEARCH_RESULTS_UPDATED", key)
    Flush()
    P.Render()
    local count = 0
    for _, r in ipairs(P.state.rows) do if r.listing then count = count + 1 end end
    T.eq(count, 2, "both auctions listed")
    -- (a buyout: the confirm window, then A)
    bids = {}
    FocusOn(function(r) return r.listing and r.listing.auctionID == 11 end)
    P.Act("A")
    T.ok(P.Confirming(), "the confirm window opens")
    T.eq(P.Confirming().ready, true, "the listing is still there: ready")
    P.Click("A")
    T.eq(#bids, 1, "one order")
    T.eq(bids[1].amount, 25000, "at the buyout")
    W.Fire("AUCTION_HOUSE_PURCHASE_COMPLETED")
    T.ok(Said("Bought"), "the bought banner")
    -- (bought: looked up again, the one bought gone)
    table.remove(listings, 1)
    W.Fire("ITEM_SEARCH_RESULTS_UPDATED", key)
    Flush()
    -- (a bid: X, the money editor, A sets it, the confirm, A bids)
    bids = {}
    P.Render()
    FocusOn(function(r) return r.listing and r.listing.auctionID == 12 end)
    P.Click("X")
    T.ok(P.editing(), "the bid editor is up")
    P.Click("A")
    T.ok(P.Confirming(), "the confirm window opens")
    P.Click("A")
    T.eq(#bids, 1, "one bid")
    T.eq(bids[1].id, 12, "on that auction")
    T.eq(bids[1].amount, 15000, "at the least bid")
    W.Fire("AUCTION_HOUSE_BID_PLACED")
    Flush()
    T.ok(Said("Bid placed"), "the bid banner")
    -- (B: back to the results, then the Search step)
    P.Click("B")
    T.ok(P.Focused() and P.Focused().cand, "back on the results")
    P.Click("B")
    T.ok(P.Current() == Buy, "still on Buy")
    T.eq(P.state.rows[2] and P.state.rows[2].text, "Shopping list", "back on the first page")
    local n, text = Logged()
    T.eq(n, 0, "errors logged (" .. tostring(text) .. ")")
    Teardown()
end)

T.test("Buy: a commodity: how many, and what that many costs", function()
    Setup()
    browse = { { itemKey = { itemID = 2589, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }, minPrice = 40, totalQuantity = 30 } }
    Buy.Search("linen")
    W.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    Flush()
    P.Render()
    FocusOn(function(r) return r.cand end)
    P.Act("A")
    commodity = { { auctionID = 1, unitPrice = 40, quantity = 2 }, { auctionID = 2, unitPrice = 55, quantity = 10 } }
    W.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2589)
    Flush()
    P.Render()
    local row = FocusOn(function(r) return r.act == "buy" end)
    T.ok(row, "the quantity row")
    P.Click("right")
    P.Click("right")
    row = FocusOn(function(r) return r.act == "buy" end)
    T.ok(row.text:find("3"), "three now: " .. row.text)
    T.ok(row.right:find(SG.Money(2 * 40 + 55), 1, true), "two at 40, one at 55: " .. row.right)
    P.Click("B")
    P.Click("B")
    Teardown()
end)

T.test("Buy: the d-pad's quantity change takes the focus to the How many row", function()
    Setup()
    browse = { { itemKey = { itemID = 2589, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }, minPrice = 40, totalQuantity = 30 } }
    Buy.Search("linen")
    W.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    Flush()
    P.Render()
    FocusOn(function(r) return r.cand end)
    P.Act("A")
    commodity = { { auctionID = 1, unitPrice = 40, quantity = 2 }, { auctionID = 2, unitPrice = 55, quantity = 10 } }
    W.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2589)
    Flush()
    P.Render()
    -- (on a listing further down, not the quantity row)
    local listing = FocusOn(function(r) return r.listing and r.listing.auctionID == 2 end)
    T.ok(listing, "a listing row")
    P.Click("right")
    T.eq(P.Focused() and P.Focused().id, "qty", "the How many row has the focus")
    T.ok(P.Focused().text:find("2"), "and two now: " .. P.Focused().text)
    T.ok(P.state.top <= P.state.focus, "in sight")
    P.Click("B")
    P.Click("B")
    Teardown()
end)

T.test("Buy: bag results get a Slots column, gear an Upgrade column", function()
    Setup()
    items[4245] = { "Small Silk Pack", 1, 0, 1, 133634 }
    local get = C_Item.GetItemInfo
    rawset(C_Item, "GetItemInfo", function(id)
        if id == 4245 then
            return "Small Silk Pack", "|cffffffff|Hitem:4245|h[Small Silk Pack]|h|r", 1, 25, 0, "Container", "Bag", 1,
                "INVTYPE_BAG", 133634, 0, 1, 0
        end
        return get(id)
    end)
    local tipInfo = rawget(_G, "C_TooltipInfo")
    _G.C_TooltipInfo = { GetItemByID = function(id)
        if id == 4245 then return { lines = { { leftText = "Small Silk Pack" }, { leftText = "10 Slot Bag" } } } end
    end }
    local sv = _G.ImmersedForeverDB.signet
    sv.buyIn, sv.buyRarity, sv.buyUsable, sv.buyExact = 0, 0, false, false
    browse = { { itemKey = { itemID = 4245, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }, minPrice = 500, totalQuantity = 3 } }
    Buy.Search("pack")
    W.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    Flush()
    P.Render()
    T.eq(Buy.ResultKind(), "bags", "mostly bags")
    local keys = {}
    for _, c in ipairs(Buy.Columns()) do keys[#keys + 1] = c.key end
    T.ok(table.concat(keys, ","):find("slots", 1, true), "a Slots column: " .. table.concat(keys, ","))
    local row = FocusOn(function(r) return r.cand end)
    T.eq(row.cols.slots, "10", "its slots")
    _G.C_TooltipInfo = tipInfo
    rawset(C_Item, "GetItemInfo", get)
    P.Click("B")
    Teardown()
end)

-- (a result opened, its answers up to the test)
local HARNESS = { itemID = 6125, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
local function OpenHarness()
    Setup()
    local sv = _G.ImmersedForeverDB.signet
    sv.buyIn, sv.buyRarity, sv.buyUsable, sv.buyExact = 0, 0, false, false
    listings, commodity = {}, {}
    browse = { { itemKey = HARNESS, minPrice = 25000, totalQuantity = 2 } }
    Buy.Search("harness")
    W.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    Flush()
    P.Render()
    FocusOn(function(r) return r.cand end)
    sent = {}
    P.Act("A")
end
local ONE = { auctionID = 21, buyoutAmount = 25000, minBid = 18000, quantity = 1, timeLeft = 2 }
local function Shows(test)
    P.Render()
    for _, r in ipairs(P.state.rows) do if test(r) then return true end end
    return false
end
local function Listing(r) return r.listing ~= nil end
local function Says(words) return function(r) return r.kind == "note" and r.text:find(words, 1, true) ~= nil end end
local function Leave() P.Click("B") P.Click("B") SG.Market.full.state = "idle" Teardown() end

T.test("Buy: listings that aren't answered are asked for again, then said to be unanswered", function()
    OpenHarness()
    T.eq(#sent, 1, "asked")
    for _ = 1, 12 do Flush() end
    T.eq(#sent, 3, "asked three times in all")
    T.ok(Shows(Says("didn't answer")), "no answer, not \"none for sale\"")
    Leave()
end)

T.test("Buy: a dropped search goes out again and its answer is shown", function()
    OpenHarness()
    W.timers = {}
    W.Fire("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
    Flush()
    T.eq(#sent, 2, "asked again")
    listings = { ONE }
    W.Fire("ITEM_SEARCH_RESULTS_UPDATED", HARNESS)
    T.ok(Shows(Listing), "the auction")
    Leave()
end)

T.test("Buy: an empty answer for something that's for sale is asked again", function()
    OpenHarness()
    W.timers = {}
    W.Fire("ITEM_SEARCH_RESULTS_UPDATED", HARNESS)
    T.ok(not Shows(Says("None for sale")), "not believed the first time")
    Flush()
    T.eq(#sent, 2, "asked again")
    listings = { ONE }
    W.Fire("ITEM_SEARCH_RESULTS_UPDATED", HARNESS)
    T.ok(Shows(Listing), "the auction")
    Leave()
end)

T.test("Buy: during a full scan it keeps asking, and an empty list fills once the scan is in", function()
    OpenHarness()
    local full = SG.Market.full
    full.state, full.at = "asking", GetTime()
    for _ = 1, 10 do Flush() end
    T.ok(#sent > 3, "still asking")
    T.ok(not Shows(Says("didn't answer")), "still looking")
    -- (given up on, then the scan's last listing is read)
    full.state = "idle"
    for _ = 1, 12 do Flush() end
    T.ok(Shows(Says("didn't answer")), "given up on")
    sent = {}
    full.state, full.total, full.done, full.low, full.high = "reading", 0, 0, 0, 0
    SG.Market.ReadFullStep()
    T.eq(#sent, 1, "asked again by itself")
    listings = { ONE }
    W.Fire("ITEM_SEARCH_RESULTS_UPDATED", HARNESS)
    T.ok(Shows(Listing), "the auction")
    Leave()
end)

T.test("Buy: an item that turns out to be a commodity shows its listings", function()
    local linen = items[2589]
    items[2589] = nil   -- (not loaded yet: taken for a single item)
    Setup()
    local key = { itemID = 2589, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
    browse = { { itemKey = key, minPrice = 40, totalQuantity = 30 } }
    listings, commodity = {}, { { auctionID = 1, unitPrice = 40, quantity = 30 } }
    Buy.Search("linen")
    W.Fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    Flush()
    P.Render()
    FocusOn(function(r) return r.cand end)
    P.Act("A")
    W.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2589)
    T.ok(Shows(function(r) return r.act == "buy" end), "how many")
    T.ok(Shows(Listing), "what's for sale")
    items[2589] = linen
    Leave()
end)
