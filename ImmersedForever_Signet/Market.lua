-- Signet: talking to the auction house. One request at a time, queued, sent
-- when the server's throttle allows (AUCTION_HOUSE_THROTTLED_SYSTEM_READY):
--   browse   a category query (SendBrowseQuery), paged until it's all in or
--            a cap is reached: each item's lowest price (GetBrowseResults)
--   search   one item's listings (SendSearchQuery): gear auctions with their
--            links and buyouts, or a commodity's unit prices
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

local Next
local function Finish(job, results)
    if current ~= job then return end
    current = nil
    if job.onDone then
        local ok, err = pcall(job.onDone, results or {}, job)
        if not ok then IMF.Print("Signet: " .. tostring(err)) end
    end
    C_Timer.After(0, Next)
end

local function Send(job)
    if not Ready() then job.waiting = true return end
    job.waiting = false
    job.sentAt = GetTime()
    job.token = (job.token or 0) + 1
    local token = job.token
    sending = true
    local ok, err
    Note("sent " .. job.kind)
    if job.kind == "browse" then
        ok, err = pcall(AH.SendBrowseQuery, job.query)
    else
        ok, err = pcall(AH.SendSearchQuery, job.key,
            { { sortOrder = job.commodity and Enum.AuctionHouseSortOrder.Price or Enum.AuctionHouseSortOrder.Buyout,
                reverseSort = false } }, false)
    end
    sending = false
    if not ok then
        IMF.Print("Signet: the auction house refused a search (" .. tostring(err) .. ").")
        return Finish(job, {})
    end
    -- (no answer in time: what came, or nothing)
    C_Timer.After(12, function()
        if current == job and job.token == token then Finish(job, job.results) end
    end)
end

Next = function()
    if current or #queue == 0 or not open then return end
    current = table.remove(queue, 1)
    Send(current)
end

-- Ask the auction house: job = { kind = "browse", query, cap } or
-- { kind = "search", key, commodity, cap }; onDone(results, job)
function M.Ask(job, onDone)
    job.onDone = onDone
    job.cap = job.cap or 500
    queue[#queue + 1] = job
    Next()
    return job
end

-- Forget what's waiting (a new scan, the auction house closed)
function M.Clear(kind)
    for i = #queue, 1, -1 do
        if not kind or queue[i].kind == kind then table.remove(queue, i) end
    end
    if current and (not kind or current.kind == kind) then current = nil end
end

---------------------------------------------------------------------------
-- Reading the answers
---------------------------------------------------------------------------
local function ReadBrowse(job)
    local ok, list = pcall(AH.GetBrowseResults)
    list = ok and type(list) == "table" and list or {}
    local out = {}
    for _, r in ipairs(list) do
        if r.itemKey and IMF.Number(r.minPrice) then
            out[#out + 1] = { key = r.itemKey, price = r.minPrice, quantity = r.totalQuantity }
        end
    end
    job.results = out
    Note(("browse: %d results"):format(#out))
    local full = true
    if AH.HasFullBrowseResults then
        local okF, v = pcall(AH.HasFullBrowseResults)
        full = not okF or v ~= false
    end
    if not full and #out < job.cap and Ready() then
        sending = true
        pcall(AH.RequestMoreBrowseResults)
        sending = false
        return
    end
    Finish(job, out)
end

local function ReadSearch(job)
    local out = {}
    if job.commodity then
        local id = job.key.itemID
        local ok, n = pcall(AH.GetNumCommoditySearchResults, id)
        for i = 1, (ok and type(n) == "number") and math.min(n, job.cap) or 0 do
            local okR, r = pcall(AH.GetCommoditySearchResultInfo, id, i)
            if okR and r and IMF.Number(r.unitPrice) then
                out[#out + 1] = { auctionID = r.auctionID, unit = r.unitPrice, quantity = r.quantity,
                    mine = r.containsOwnerItem }
            end
        end
    else
        local ok, n = pcall(AH.GetNumItemSearchResults, job.key)
        for i = 1, (ok and type(n) == "number") and math.min(n, job.cap) or 0 do
            local okR, r = pcall(AH.GetItemSearchResultInfo, job.key, i)
            if okR and r then
                out[#out + 1] = { auctionID = r.auctionID, buyout = r.buyoutAmount, bid = r.minBid,
                    link = r.itemLink, quantity = r.quantity, mine = r.containsOwnerItem }
            end
        end
    end
    job.results = out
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
    if sending or not current then return end
    current.interrupted = true
end
if AH then
    for _, name in ipairs({ "SendBrowseQuery", "SendSearchQuery", "RequestMoreBrowseResults" }) do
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
    "AUCTION_HOUSE_SHOW_ERROR", "AUCTION_HOUSE_AUCTION_CREATED", "AUCTION_HOUSE_POST_ERROR",
    "AUCTION_HOUSE_POST_WARNING" }) do
    pcall(ev.RegisterEvent, ev, e)
end
local listeners = {}
-- fn(event, ...) for the panel and the tabs
function M.Listen(fn) listeners[#listeners + 1] = fn end

ev:SetScript("OnEvent", function(_, event, arg)
    if event ~= "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        Note(event .. (current and (" (ours: " .. current.kind .. (current.interrupted and ", interrupted" or "") .. ")") or ""))
    end
    if event == "AUCTION_HOUSE_SHOW" then
        open = true
    elseif event == "AUCTION_HOUSE_CLOSED" then
        open = false
        M.Clear()
    elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        if current and current.waiting then Send(current) end
    elseif current then
        local job = current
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
        end
    end
    for _, fn in ipairs(listeners) do pcall(fn, event, arg) end
end)
