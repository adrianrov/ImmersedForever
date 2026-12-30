-- Signet: talking to the auction house. One request at a time, queued, sent
-- when the server's throttle allows (AUCTION_HOUSE_THROTTLED_SYSTEM_READY):
--   browse   a category query (SendBrowseQuery), paged until it's all in or
--            a cap is reached: each item's lowest price (GetBrowseResults)
--   search   one item's listings (SendSearchQuery): gear auctions with their
--            links and buyouts, or a commodity's unit prices
--   owned    your own auctions (QueryOwnedAuctions): what's listed, what sold
-- The game keeps one browse and one search result set, shared by every
-- addon and the game's own window: when another query goes out in the
-- middle of ours (Auctionator's, a click in the game's window), ours is
-- sent again once that's answered. Buying and posting check again just
-- before (Upgrades.lua, Sell.lua).
local IMF = ImmersedForever
local SG = IMF.Signet
local M = {}
SG.Market = M

local AH = C_AuctionHouse
local queue, current = {}, nil
-- (what was asked and heard lately: /imf signet debug)
local recent = {}
local function Note(text)
    recent[#recent + 1] = ("%.1f %s"):format(GetTime() % 1000, text)
    while #recent > 12 do table.remove(recent, 1) end
end
M.Note = Note
function M.Recent() return recent end

local sending = false   -- (our own query going out: the hook below ignores it)
local open = false

function M.IsOpen() return open end
function M.Busy() return current ~= nil or #queue > 0 end
function M.Debug() return current, #queue end

local function KeyString(k)
    if type(k) ~= "table" then return tostring(k) end
    return ("%s:%s:%s:%s"):format(k.itemID or 0, k.itemLevel or 0, k.itemSuffix or 0, k.battlePetSpeciesID or 0)
end
M.KeyString = KeyString

local function SameKey(a, b) return KeyString(a) == KeyString(b) end

-- A link to score an item from its key (its suffix, "of the Bear", kept)
function M.KeyLink(k)
    if (k.itemSuffix or 0) ~= 0 then return ("item:%d::::::%d"):format(k.itemID, k.itemSuffix) end
    return "item:" .. k.itemID
end

local function Ready()
    if not (AH and open) then return false end
    if AH.IsThrottledMessageSystemReady then
        local ok, ready = pcall(AH.IsThrottledMessageSystemReady)
        if ok and ready == false then return false end
    end
    return true
end

-- (a full scan under way: the auction house is slow to answer anything else,
-- or drops it. One that never answers isn't waited on for more than 3 minutes)
local full = { state = "idle" }
M.full = full
local function Scanning() return full.state ~= "idle" and GetTime() - (full.at or 0) < 180 end
M.Scanning = Scanning

-- (results nil: no answer. job.failed says so to onDone, which gets an empty
-- list: "no answer" isn't "none for sale")
local Next
local function Finish(job, results)
    if current ~= job then return end
    current = nil
    job.failed = results == nil
    if job.onDone then
        local ok, err = pcall(job.onDone, results or {}, job)
        if not ok then IMF.Print("Signet: " .. tostring(err)) end
    end
    C_Timer.After(0, Next)
end

-- Ask once more, a little later: false when it's been asked enough (3 times;
-- as long as it takes while a full scan runs)
local Send
local RETRIES = 2
local function Again(job, delay)
    if not Scanning() then
        if (job.again or 0) >= RETRIES then return false end
        job.again = (job.again or 0) + 1
    end
    job.token = (job.token or 0) + 1
    local token = job.token
    C_Timer.After(delay, function()
        if current == job and job.token == token then Send(job) end
    end)
    return true
end

-- (what the game holds for a search, whether or not it said so)
local function Held(job)
    local ok, n
    if job.commodity then ok, n = pcall(AH.GetNumCommoditySearchResults, job.key.itemID)
    else ok, n = pcall(AH.GetNumItemSearchResults, job.key) end
    return ok and type(n) == "number" and n > 0
end

local ReadSearch
-- No answer in time: what you're waiting on is asked again, then what came
-- is taken, or nothing
local function Unanswered(job)
    Note("no answer: " .. job.kind)
    if job.urgent and not job.results and Again(job, 0) then return end
    if job.kind == "search" and not job.results and Held(job) then return ReadSearch(job) end
    Finish(job, job.results)
end

Send = function(job)
    job.token = (job.token or 0) + 1
    local token = job.token
    if not Ready() then
        job.waiting = true
        -- (the game says when it's ready; looked at too, should that be missed)
        C_Timer.After(2, function()
            if current == job and job.token == token then Send(job) end
        end)
        return
    end
    job.waiting = false
    job.sentAt = GetTime()
    sending = true
    local ok, err
    Note("sent " .. job.kind .. (job.key and (" " .. KeyString(job.key)) or ""))
    if job.kind == "browse" and job.favorites then
        -- (the favourites: the game's own list, answered as a browse)
        ok, err = pcall(AH.SearchForFavorites, { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } })
    elseif job.kind == "browse" then
        ok, err = pcall(AH.SendBrowseQuery, job.query)
    elseif job.kind == "owned" then
        ok, err = pcall(AH.QueryOwnedAuctions, { { sortOrder = Enum.AuctionHouseSortOrder.Name, reverseSort = false } })
    else
        ok, err = pcall(AH.SendSearchQuery, job.key,
            { { sortOrder = job.commodity and Enum.AuctionHouseSortOrder.Price or Enum.AuctionHouseSortOrder.Buyout,
                reverseSort = false } }, false)
    end
    sending = false
    if not ok then
        IMF.Print("Signet: the auction house refused a search (" .. tostring(err) .. ").")
        -- (your own auctions: refused isn't "you have none")
        return Finish(job, job.kind ~= "owned" and {} or nil)
    end
    C_Timer.After(job.kind == "search" and job.urgent and 5 or 12, function()
        if current == job and job.token == token then Unanswered(job) end
    end)
end

Next = function()
    if current or #queue == 0 or not open then return end
    current = table.remove(queue, 1)
    Send(current)
end

-- Ask the auction house: job = { kind = "browse", query, cap } (favorites =
-- true: the game's favourites instead of a query) or
-- { kind = "search", key, commodity, cap }; onDone(results, job)
-- (job.urgent: something you asked for with a press, a price check or a
-- buy: ahead of everything waiting, the background lookups above all; and
-- asked again when it isn't answered)
-- (job.expect: some are known to be for sale, so an empty answer is asked
-- again; job.either: the answer may show it's a commodity after all, or not
-- one: job.commodity then says which, and the results are that kind's)
function M.Ask(job, onDone)
    job.onDone = onDone
    job.cap = job.cap or 500
    if job.urgent then table.insert(queue, 1, job) else queue[#queue + 1] = job end
    Next()
    return job
end
function M.Waiting() return #queue end

-- Forget what's waiting (a new scan, the auction house closed)
-- (kind given: only those, and only those of the tag given: Consumables'
-- searches are tagged, so a new Upgrades search leaves them be)
function M.Clear(kind, tag)
    local function hit(job) return not kind or (job.kind == kind and job.tag == tag) end
    for i = #queue, 1, -1 do
        if hit(queue[i]) then table.remove(queue, i) end
    end
    if current and hit(current) then current = nil end
end

---------------------------------------------------------------------------
-- Reading the answers
---------------------------------------------------------------------------
local function ReadBrowse(job)
    local ok, list = pcall(AH.GetBrowseResults)
    list = ok and type(list) == "table" and list or {}
    local out = {}
    job.session = job.session or IMF.Prices.Session()
    for _, r in ipairs(list) do
        if r.itemKey and IMF.Number(r.minPrice) then
            out[#out + 1] = { key = r.itemKey, price = r.minPrice, quantity = r.totalQuantity }
            -- (every look at the market fills our own price book)
            IMF.Prices.Record(r.itemKey.itemID, r.itemKey.itemSuffix, r.minPrice, job.session)
        end
    end
    job.results = out
    Note(("browse: %d results"):format(#out))
    local full = true
    if AH.HasFullBrowseResults then
        local okF, v = pcall(AH.HasFullBrowseResults)
        full = not okF or v ~= false
    end
    -- (more pages: asked for now, or once the throttle lets us; finishing
    -- here when it wasn't ready kept only the first 500 cheapest)
    if not full and #out < job.cap then
        if Ready() then
            sending = true
            pcall(AH.RequestMoreBrowseResults)
            sending = false
        else
            job.wantMore = true
        end
        job.token = (job.token or 0) + 1
        local token = job.token
        C_Timer.After(12, function()
            if current == job and job.token == token then Finish(job, job.results) end
        end)
        return
    end
    Finish(job, out)
end

-- (a listing's item: from its key, else its link; nil when it says neither)
local function ListingItem(r)
    if type(r.itemKey) == "table" and IMF.Number(r.itemKey.itemID) then return r.itemKey.itemID end
    if IMF.Number(r.itemID) then return r.itemID end
    if type(r.itemLink) == "string" then return tonumber(r.itemLink:match("item:(%d+)")) end
end
M.ListingItem = ListingItem

-- (the most one auction of it can hold: a bag, a sword, one; nil when the
-- game doesn't say yet)
local function MaxStack(id)
    local info = IMF.ItemInfo and IMF.ItemInfo(id)
    local n = info and info.stack
    return IMF.Number(n) and n >= 1 and n or nil
end
M.MaxStack = MaxStack

ReadSearch = function(job)
    local out = {}
    local id = job.key.itemID
    -- (the game keeps one result set: a row of some other item, left from
    -- another search, isn't this one's; and an auction never holds more than
    -- a stack, so a bigger count isn't how many: seen on Forever, a bag's
    -- auctions "71" each, their 3 silver read as 4 copper apiece)
    local other, clamped = 0, 0
    if job.commodity then
        local ok, n = pcall(AH.GetNumCommoditySearchResults, id)
        for i = 1, (ok and type(n) == "number") and math.min(n, job.cap) or 0 do
            local okR, r = pcall(AH.GetCommoditySearchResultInfo, id, i)
            if okR and r and IMF.Number(r.unitPrice) then
                local of = ListingItem(r)
                if of and of ~= id then
                    other = other + 1
                else
                    out[#out + 1] = { auctionID = r.auctionID, unit = r.unitPrice, quantity = r.quantity,
                        mine = r.containsOwnerItem }
                end
            end
        end
    else
        local max = MaxStack(id)
        local ok, n = pcall(AH.GetNumItemSearchResults, job.key)
        for i = 1, (ok and type(n) == "number") and math.min(n, job.cap) or 0 do
            local okR, r = pcall(AH.GetItemSearchResultInfo, job.key, i)
            if okR and r then
                local of = ListingItem(r)
                if of and of ~= id then
                    other = other + 1
                else
                    local qty = IMF.Number(r.quantity) and r.quantity or 1
                    if max and qty > max then qty, clamped = max, clamped + 1 end
                    out[#out + 1] = { auctionID = r.auctionID, buyout = r.buyoutAmount, bid = r.minBid,
                        link = r.itemLink, quantity = qty, rawQuantity = r.quantity, mine = r.containsOwnerItem,
                        timeLeft = r.timeLeft, bidAmount = r.bidAmount, bidder = r.bidder }
                end
            end
        end
    end
    if other > 0 or clamped > 0 then
        Note(("search %d: %d of another item left out, %d counts over a stack"):format(id or 0, other, clamped))
    end
    -- (the cheapest of these, for our price book)
    local session = IMF.Prices.Session()
    for _, r in ipairs(out) do
        local unit = r.unit or (IMF.Number(r.buyout) and r.buyout > 0 and r.buyout / math.max(1, r.quantity or 1))
        if unit then IMF.Prices.Record(job.key.itemID, job.key.itemSuffix, math.floor(unit), session) end
    end
    if #out == 0 and job.expect and Again(job, 1) then return Note("search: empty, asked again") end
    job.results = out
    Finish(job, out)
end

-- (your own auctions: { auctionID, key, link, status (0 listed, 1 sold),
-- quantity, buyout, bid, bidder, timeLeft, seconds })
local function ReadOwned(job)
    local out = {}
    local list = {}
    if AH.GetNumOwnedAuctions and AH.GetOwnedAuctionInfo then
        local ok, n = pcall(AH.GetNumOwnedAuctions)
        for i = 1, (ok and type(n) == "number") and n or 0 do
            local okR, r = pcall(AH.GetOwnedAuctionInfo, i)
            if okR and type(r) == "table" then list[#list + 1] = r end
        end
    elseif AH.GetOwnedAuctions then
        local ok, all = pcall(AH.GetOwnedAuctions)
        if ok and type(all) == "table" then list = all end
    end
    for _, r in ipairs(list) do
        if r.auctionID then
            out[#out + 1] = { auctionID = r.auctionID, key = r.itemKey, link = r.itemLink, status = r.status or 0,
                quantity = r.quantity or 1, buyout = r.buyoutAmount, bid = r.bidAmount, bidder = r.bidder,
                timeLeft = r.timeLeft, seconds = r.timeLeftSeconds }
        end
    end
    job.results = out
    -- (not the whole list yet: what's missing from it isn't gone)
    if AH.HasFullOwnedAuctionResults then
        local ok, all = pcall(AH.HasFullOwnedAuctionResults)
        job.partial = ok and all == false
    end
    Note(("owned: %d auctions%s"):format(#out, job.partial and ", not all" or ""))
    Finish(job, out)
end

-- (the latest item search, read again: still the listing we're about to buy?)
function M.Listing(key, auctionID)
    local ok, n = pcall(AH.GetNumItemSearchResults, key)
    for i = 1, (ok and type(n) == "number") and n or 0 do
        local okR, r = pcall(AH.GetItemSearchResultInfo, key, i)
        if okR and r and r.auctionID == auctionID then return r end
    end
end

-- (someone else's query in the middle of ours: ours goes out again after)
local function Others()
    -- (your own auctions are a list of their own: a search doesn't touch it)
    if sending or not current or current.kind == "owned" then return end
    current.interrupted = true
end
if AH then
    for _, name in ipairs({ "SendBrowseQuery", "SendSearchQuery", "RequestMoreBrowseResults", "SearchForFavorites" }) do
        if AH[name] then hooksecurefunc(AH, name, Others) end
    end
end

local function Retry(job)
    job.interrupted = false
    job.retries = (job.retries or 0) + 1
    if job.retries > 3 then return Finish(job, job.results) end
    C_Timer.After(1, function() if current == job then Send(job) end end)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
    "AUCTION_HOUSE_BROWSE_RESULTS_ADDED", "AUCTION_HOUSE_BROWSE_FAILURE", "ITEM_SEARCH_RESULTS_UPDATED",
    "COMMODITY_SEARCH_RESULTS_UPDATED", "AUCTION_HOUSE_THROTTLED_SYSTEM_READY", "AUCTION_HOUSE_PURCHASE_COMPLETED",
    "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", "AUCTION_HOUSE_SHOW_ERROR", "AUCTION_HOUSE_AUCTION_CREATED", "AUCTION_HOUSE_POST_ERROR",
    "AUCTION_HOUSE_POST_WARNING", "OWNED_AUCTIONS_UPDATED", "AUCTION_CANCELED",
    "AUCTION_MULTISELL_START", "AUCTION_MULTISELL_UPDATE", "AUCTION_MULTISELL_FAILURE" }) do
    pcall(ev.RegisterEvent, ev, e)
end
local listeners = {}
-- fn(event, ...) for the panel and the tabs (the game's events, and our
-- SIGNET_SCAN_READ when a full scan is all in)
function M.Listen(fn) listeners[#listeners + 1] = fn end
function M.Tell(...)
    for _, fn in ipairs(listeners) do pcall(fn, ...) end
end

---------------------------------------------------------------------------
-- A purchase, watched to its end: M.Watch({ name, link, price, commodity,
-- onDone = function(ok, why) }) after PlaceBid / ConfirmCommoditiesPurchase
-- (a bid, not a buyout, ends when the auction house says it's placed).
-- It ends bought (the purchase completed), refused (the auction house's
-- error, or the game's red error text meanwhile) or unanswered (8 seconds of
-- nothing: it most likely didn't go through).
---------------------------------------------------------------------------
local ERRORS = {
    NotEnoughMoney = "you don't have enough money",
    HigherBid = "someone bid more", BidIncrement = "the bid is too low", BidOwn = "it's your own auction",
    ItemNotFound = "it's gone: someone bought it first, or it expired",
    IsBusy = "the auction house is busy: try again in a moment",
    Unavailable = "the auction house is unavailable right now",
    ItemHasQuote = "the price changed: look it up again",
    DatabaseError = "the auction house had an error: try again",
    MinBid = "the bid is under the minimum", NotEnoughItems = "not that many are left",
    DoubleBid = "you already bid on it", HasRestriction = "your account can't buy here",
    RestrictedAccountTrial = "trial accounts can't buy here",
}
local function ErrorText(code)
    if Enum and Enum.AuctionHouseError then
        for name, v in pairs(Enum.AuctionHouseError) do
            if v == code then return ERRORS[name] or ("the auction house said no (" .. name .. ")") end
        end
    end
    return "the auction house said no"
end

local watching
local function EndWatch(ok, why)
    local w = watching
    if not w then return end
    watching = nil
    if w.timer then w.timer:Cancel() end
    if w.onDone then pcall(w.onDone, ok, why) end
end

function M.Watch(w)
    if watching then EndWatch(false, "replaced by a new purchase") end
    watching = w
    if C_Timer and C_Timer.NewTimer then
        w.timer = C_Timer.NewTimer(8, function()
            if watching == w then EndWatch(nil, "no answer from the auction house") end
        end)
    end
end
function M.Watching() return watching end

local buyEv = CreateFrame("Frame")
for _, e in ipairs({ "AUCTION_HOUSE_PURCHASE_COMPLETED", "AUCTION_HOUSE_BID_PLACED", "COMMODITY_PURCHASE_SUCCEEDED",
    "COMMODITY_PURCHASE_FAILED",
    "AUCTION_HOUSE_SHOW_ERROR", "UI_ERROR_MESSAGE", "AUCTION_HOUSE_CLOSED" }) do
    pcall(buyEv.RegisterEvent, buyEv, e)
end
buyEv:SetScript("OnEvent", function(_, event, a1, a2)
    if not watching then return end
    if event == "AUCTION_HOUSE_PURCHASE_COMPLETED" or event == "COMMODITY_PURCHASE_SUCCEEDED"
        or event == "AUCTION_HOUSE_BID_PLACED" then
        EndWatch(true)
    elseif event == "COMMODITY_PURCHASE_FAILED" then
        EndWatch(false, "the purchase failed: prices may have changed")
    elseif event == "AUCTION_HOUSE_SHOW_ERROR" then
        EndWatch(false, ErrorText(a1))
    elseif event == "UI_ERROR_MESSAGE" and type(a2) == "string" then
        EndWatch(false, a2)
    elseif event == "AUCTION_HOUSE_CLOSED" then
        EndWatch(nil, "the auction house closed before it answered")
    end
end)

---------------------------------------------------------------------------
-- A full scan: every listing at once (the game allows one every 15
-- minutes), read a chunk a frame so the game never stutters; the lowest
-- buyout of each item goes into the price book
---------------------------------------------------------------------------
local FULL_WAIT = 15 * 60
local reader = CreateFrame("Frame")
reader:Hide()

function M.FullScanWait()
    local _, last = IMF.Prices.Count()
    local own = IMF.DB("signet").lastFullScan
    last = math.max(last or 0, own or 0)
    local left = last + FULL_WAIT - time()
    return left > 0 and left or 0
end

function M.FullScan(onDone)
    if not open then return false, "Open the auction house first." end
    if not AH.ReplicateItems then return false, "This game's auction house has no full scan." end
    if full.state ~= "idle" then return false, "Already scanning." end
    local wait = M.FullScanWait()
    if wait > 0 then return false, ("The game allows one every 15 minutes: %d:%02d to go."):format(math.floor(wait / 60), math.floor(wait % 60)) end
    full.state, full.onDone, full.done, full.total, full.at = "asking", onDone, 0, 0, GetTime()
    local ok = pcall(AH.ReplicateItems)
    if not ok then full.state = "idle" return false, "The auction house said no." end
    IMF.DB("signet").lastFullScan = time()
    Note("full scan asked")
    return true
end

-- How long a listing has left, at the least, from what the scan says of it:
-- a band (30 minutes, 2 hours, 12 hours and more). This game doesn't write
-- down whether they count from 0 or from 1: a 0 or a 4 in the scan settles
-- it, and with neither it's from 1, the shorter time.
local BANDS = { [0] = 0, 1800, 7200, 43200 }
local function LeftOf(low, high)
    return function(left)
        if not IMF.Number(left) then return 0 end
        if high > 4 then return left end   -- (seconds, then)
        local band = low == 0 and left or left - 1
        if AH.GetTimeLeftBandInfo then
            local ok, least = pcall(AH.GetTimeLeftBandInfo, band)
            if ok and IMF.Number(least) then return least end
        end
        return BANDS[band] or 0
    end
end
M.LeftOf = LeftOf

local function ReadFullStep()
    if full.state ~= "reading" then reader:Hide() return end
    local stop = math.min(full.total, full.done + 800)
    local from = full.done
    -- (moved on first: a listing that breaks something is skipped, not read
    -- again every frame for as long as the auction house is open)
    full.done = stop
    for i = from, stop - 1 do
        local ok, _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID = pcall(AH.GetReplicateItemInfo, i)
        if ok and IMF.Number(buyout) and buyout > 0 and IMF.Number(itemID) then
            local suffix
            if AH.GetReplicateItemLink then
                local okL, link = pcall(AH.GetReplicateItemLink, i)
                if okL and link then
                    local _, sfx = IMF.Prices.Parse(link)
                    suffix = sfx
                end
            end
            local left
            if AH.GetReplicateItemTimeLeft then
                local okT, v = pcall(AH.GetReplicateItemTimeLeft, i)
                if okT and IMF.Number(v) then
                    left = v
                    full.low, full.high = math.min(full.low, v), math.max(full.high, v)
                end
            end
            local n = math.max(1, IMF.Number(count) and count or 1)
            local okR, err = pcall(IMF.Prices.Record, itemID, suffix, math.floor(buyout / n), full.session)
            if okR then pcall(IMF.Prices.Collect, itemID, suffix, math.floor(buyout / n), n, left)
            elseif not full.noted then
                full.noted = true
                Note("full scan: a listing failed (" .. tostring(err) .. ")")
            end
        end
    end
    local panel = SG.Panel
    if panel and panel.frame and panel.frame:IsShown() then pcall(panel.Render) end
    if full.done >= full.total then
        full.state = "idle"
        reader:Hide()
        IMF.Prices.CommitDay(LeftOf(full.low, full.high))
        IMF.Prices.MarkFullScan(time())
        Note(("full scan read: %d listings, time left %s to %s"):format(full.total, tostring(full.low), tostring(full.high)))
        if full.onDone then pcall(full.onDone, full.total) end
        M.Tell("SIGNET_SCAN_READ")
    end
end
M.ReadFullStep = ReadFullStep
reader:SetScript("OnUpdate", ReadFullStep)

local fullEv = CreateFrame("Frame")
fullEv:RegisterEvent("REPLICATE_ITEM_LIST_UPDATE")
fullEv:RegisterEvent("AUCTION_HOUSE_CLOSED")
fullEv:SetScript("OnEvent", function(_, event)
    if event == "AUCTION_HOUSE_CLOSED" then
        if full.state ~= "idle" then full.state = "idle" end
        return
    end
    if full.state ~= "asking" then return end
    local ok, n = pcall(AH.GetNumReplicateItems)
    full.total = ok and IMF.Number(n) and n or 0
    full.done, full.session, full.noted = 0, IMF.Prices.Session(), nil
    full.low, full.high = math.huge, 0
    IMF.Prices.StartScan()
    full.state = "reading"
    reader:Show()
end)

ev:SetScript("OnEvent", function(_, event, arg, arg2)
    if event ~= "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        Note(event .. (current and (" (ours: " .. current.kind .. (current.interrupted and ", interrupted" or "") .. ")") or ""))
    end
    if event == "AUCTION_HOUSE_SHOW" then
        open = true
    elseif event == "AUCTION_HOUSE_CLOSED" then
        open = false
        M.Clear()
    elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        if current and current.waiting then Send(current)
        elseif current and current.wantMore then
            current.wantMore = nil
            sending = true
            pcall(AH.RequestMoreBrowseResults)
            sending = false
        end
    elseif event == "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" then
        -- (ours, most likely: it won't be answered)
        if current and not current.waiting and not current.results then Again(current, 1) end
    elseif current then
        local job = current
        -- (it's the other kind: answered as what it is)
        if job.either and not job.interrupted and job.kind == "search" then
            if event == "COMMODITY_SEARCH_RESULTS_UPDATED" and arg == job.key.itemID then job.commodity = true
            elseif event == "ITEM_SEARCH_RESULTS_UPDATED" and SameKey(arg, job.key) then job.commodity = false end
        end
        if job.interrupted then
            -- (an answer to someone else's query: ask ours again)
            if event:find("BROWSE") and job.kind == "browse" or event:find("SEARCH") and job.kind == "search" then
                Retry(job)
            end
        elseif job.kind == "browse" and (event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED"
            or event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED") then
            ReadBrowse(job)
        elseif job.kind == "browse" and event == "AUCTION_HOUSE_BROWSE_FAILURE" then
            Finish(job, job.results)
        elseif job.kind == "search" and event == "ITEM_SEARCH_RESULTS_UPDATED" and not job.commodity
            and SameKey(arg, job.key) then
            ReadSearch(job)
        elseif job.kind == "search" and event == "COMMODITY_SEARCH_RESULTS_UPDATED" and job.commodity
            and arg == job.key.itemID then
            ReadSearch(job)
        elseif job.kind == "owned" and event == "OWNED_AUCTIONS_UPDATED" then
            ReadOwned(job)
        end
    end
    M.Tell(event, arg, arg2)
end)
