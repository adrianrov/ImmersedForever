-- Signet's Sell tab: what's worth selling at the auction house, from your
-- bags, by the core's verdict source (Satchel's when installed, else the
-- core's simple one):
--   Worth selling here  worth clearly more here than at a vendor (Satchel's
--                       auction check: Auctionator's price, its thresholds)
--   No price yet        what Auctionator hasn't priced (not bound, not junk,
--                       not kept): A looks it up on the auction house now
-- Each row: the price it would ask (Auctionator's, or the lowest listed now,
-- less your undercut; left / right: 5% less / more), what you'd get after
-- the house's 5% cut, the deposit. Held A posts it (a whole stack; a
-- commodity, all you carry); the duration is X.
local IMF = ImmersedForever
local SG = IMF.Signet
local M, P = SG.Market, SG.Panel
local T = { name = "Sell" }
SG.Sell = T

local CUT = 0.95
local DURATIONS = { "12 hours", "24 hours", "48 hours" }
local GREY = { 0.7, 0.7, 0.7 }
local prices = {}     -- itemID -> { unit, from = "auctionator" | "listed" | "vendor" | "yours" }
local confirm         -- { id, args } when the server asks to confirm

local function Location(bag, slot)
    if ItemLocation and ItemLocation.CreateFromBagAndSlot then return ItemLocation:CreateFromBagAndSlot(bag, slot) end
end

local function Commodity(loc)
    if not (loc and C_AuctionHouse.GetItemCommodityStatus) then return false end
    local ok, st = pcall(C_AuctionHouse.GetItemCommodityStatus, loc)
    return ok and st == 2
end

local function Sellable(loc)
    if not (loc and C_AuctionHouse.IsSellItemValid) then return true end
    local ok, v = pcall(C_AuctionHouse.IsSellItemValid, loc, false)
    return not ok or v ~= false
end

-- The bag items, one row per item: { id, name, link, icon, quality, bag,
-- slot, count (the stack), total (all you carry), verdict, each (vendor) }
local function Items()
    local byID, order = {}, {}
    local s = IMF.DB("signet")
    local verdict = IMF.Use("verdict")
    for _, e in ipairs(verdict and verdict.Bags() or {}) do
        local info = C_Container.GetContainerItemInfo(e.bag, e.slot)
        local wanted = e.verdict == "auction"
            or (s.noPrice and e.verdict == "vendor" and not e.ahEach and info and not info.isBound and e.quality >= 1)
        if wanted and e.itemID and not e.locked then
            local it = byID[e.itemID]
            if not it then
                it = { id = e.itemID, name = e.name, link = e.link, icon = e.icon, quality = e.quality, bag = e.bag,
                    slot = e.slot, count = e.count, total = 0, verdict = e.verdict, each = e.each, ahEach = e.ahEach }
                byID[e.itemID] = it
                order[#order + 1] = it
            end
            it.total = it.total + e.count
        end
    end
    return order
end

local function Price(it)
    local p = prices[it.id]
    if p then return p end
    local s = IMF.DB("signet")
    local a, from = SG.AuctionPrice(it.link)
    if not a and it.ahEach then a, from = it.ahEach, "auctionator" end
    if a then
        p = { unit = math.max(1, math.floor(a * (1 - (s.undercut or 1) / 100))), from = from or "auctionator" }
        prices[it.id] = p
        return p
    end
end

local function Quantity(it, loc)
    if Commodity(loc) then return it.total, true end
    return it.count, false
end

local function Deposit(it, loc, qty, commodity)
    local d = IMF.DB("signet").duration or 2
    local ok, v
    if commodity then
        ok, v = pcall(C_AuctionHouse.CalculateCommodityDeposit, it.id, d, qty)
    elseif loc then
        ok, v = pcall(C_AuctionHouse.CalculateItemDeposit, loc, d, qty)
    end
    return ok and IMF.Number(v) and v or nil
end

local FROM = { auctionator = "Auctionator's price", own = "seen in Signet's scans", listed = "lowest listed now", vendor = "nobody lists it: 3x vendor",
    yours = "your price" }

local function QualityColor(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if c then return { c.r, c.g, c.b } end
    return { 1, 1, 1 }
end

local function Row(it)
    local loc = Location(it.bag, it.slot)
    local qty, commodity = Quantity(it, loc)
    local p = Price(it)
    local row = { kind = "item", text = it.name .. (qty > 1 and (" x" .. qty) or ""), icon = it.icon,
        color = QualityColor(it.quality), link = it.link, item = it, hold = p ~= nil }
    if p then
        local total = p.unit * qty
        row.right = SG.Money(p.unit) .. (qty > 1 and " each" or "")
        local dep = Deposit(it, loc, qty, commodity)
        row.sub = FROM[p.from] or ""
        row.subRight = ("you get %s"):format(SG.Money(math.floor(total * CUT))) .. (dep and (" · deposit " .. SG.Money(dep)) or "")
    else
        row.right = "?"
        row.sub = "vendor " .. SG.Money(it.each or 0) .. " each"
        row.subRight = "A: look it up"
        row.color = GREY
    end
    return row
end

function T.Rows()
    local items = Items()
    local here, unknown = {}, {}
    for _, it in ipairs(items) do
        if it.verdict == "auction" or prices[it.id] then here[#here + 1] = it else unknown[#unknown + 1] = it end
    end
    local rows = {}
    if #here > 0 then
        rows[#rows + 1] = { kind = "header", text = "Worth selling here" }
        for _, it in ipairs(here) do rows[#rows + 1] = Row(it) end
    end
    if #unknown > 0 then
        rows[#rows + 1] = { kind = "header", text = "No price yet" }
        for _, it in ipairs(unknown) do rows[#rows + 1] = Row(it) end
    end
    if #rows == 0 then
        rows[1] = { kind = "note", text = "Nothing in your bags is worth more here than at a vendor." }
    end
    return rows
end

---------------------------------------------------------------------------
-- Looking up a price now
---------------------------------------------------------------------------
local function Look(it)
    local loc = Location(it.bag, it.slot)
    local key
    if loc and C_AuctionHouse.GetItemKeyFromItem then
        local ok, k = pcall(C_AuctionHouse.GetItemKeyFromItem, loc)
        if ok then key = k end
    end
    if not key and C_AuctionHouse.MakeItemKey then
        local ok, k = pcall(C_AuctionHouse.MakeItemKey, it.id)
        if ok then key = k end
    end
    if not key then return P.Message("The auction house can't look that up.") end
    local commodity = Commodity(loc)
    P.Message("Looking up " .. it.name .. "...")
    M.Ask({ kind = "search", key = key, commodity = commodity, cap = 20 }, function(results)
        local low
        for _, r in ipairs(results) do
            local unit = commodity and r.unit or (IMF.Number(r.buyout) and r.buyout / math.max(1, r.quantity or 1))
            if unit and unit > 0 and not r.mine and (not low or unit < low) then low = unit end
        end
        local s = IMF.DB("signet")
        if low then
            prices[it.id] = { unit = math.max(1, math.floor(low * (1 - (s.undercut or 1) / 100))), from = "listed" }
            P.Message(("Lowest listed now: %s each."):format(SG.Money(math.floor(low))))
        else
            prices[it.id] = { unit = math.max(1, (it.each or 1) * 3), from = "vendor" }
            P.Message("Nobody lists it now: priced at 3 times the vendor's. Left / right to change.")
        end
        P.Render()
    end)
end

---------------------------------------------------------------------------
-- Posting
---------------------------------------------------------------------------
local function Post(it)
    local p = Price(it)
    if not p then return Look(it) end
    local loc = Location(it.bag, it.slot)
    if not (loc and Sellable(loc)) then return P.Message("That can't be sold here.") end
    local info = C_Container.GetContainerItemInfo(it.bag, it.slot)
    if not info or info.hyperlink ~= it.link then return P.Message("It moved: try again.") end
    local qty, commodity = Quantity(it, loc)
    local d = IMF.DB("signet").duration or 2
    local ok, needs
    if confirm and confirm.id == it.id then
        if commodity then
            ok = pcall(C_AuctionHouse.ConfirmPostCommodity, loc, d, qty, p.unit)
        else
            ok = pcall(C_AuctionHouse.ConfirmPostItem, loc, d, qty, nil, p.unit * qty)
        end
        confirm = nil
    elseif commodity then
        ok, needs = pcall(C_AuctionHouse.PostCommodity, loc, d, qty, p.unit)
    else
        ok, needs = pcall(C_AuctionHouse.PostItem, loc, d, qty, nil, p.unit * qty)
    end
    if not ok then return P.Message("The auction house didn't take it. Try again.") end
    if needs then
        confirm = { id = it.id }
        return P.Message(("The price looks unusual to the auction house. Hold %s again to post anyway."):format(
            IMF.Glyphs.Markup("PAD1", 20)))
    end
    T.posting = it
    P.Message("Posting " .. it.name .. "...")
end

M.Listen(function(event)
    if event == "AUCTION_HOUSE_AUCTION_CREATED" and T.posting then
        local it = T.posting
        T.posting = nil
        PlaySound(SOUNDKIT and SOUNDKIT.AUCTION_WINDOW_OPEN or 5274)
        P.Message("Posted " .. it.name .. ".")
        C_Timer.After(0.5, function() if P.Current() == T then P.Render() end end)
    elseif (event == "AUCTION_HOUSE_POST_ERROR" or event == "AUCTION_HOUSE_SHOW_ERROR") and T.posting then
        T.posting = nil
        P.Message("The auction house didn't post it.")
    end
end)

---------------------------------------------------------------------------
-- The tab
---------------------------------------------------------------------------
function T.Act(row, action)
    local s = IMF.DB("signet")
    if action == "X" then
        s.duration = (s.duration or 2) % 3 + 1
        return P.Message("Auctions last " .. DURATIONS[s.duration] .. ".")
    elseif action == "R3" then
        -- (every listing's price, into our own book: no Auctionator needed)
        local ok, why = SG.Market.FullScan(function(n)
            wipe(prices)
            P.Message(("Prices read: %d listings."):format(n))
        end)
        wipe(prices)
        return P.Message(ok and "Reading every listing's price..." or why)
    end
    local it = row and row.item
    if not it then return end
    if action == "A" then
        Look(it)
    elseif action == "hold" then
        Post(it)
    elseif action == "left" or action == "right" then
        local p = Price(it)
        if not p then return Look(it) end
        local f = action == "left" and 0.95 or 1.05
        p.unit = math.max(1, math.floor(p.unit * f + (action == "right" and 0.5 or 0)))
        p.from = "yours"
        confirm = nil
    end
end

local function Ago(sec)
    if sec < 3600 then return math.max(1, math.floor(sec / 60)) .. " min" end
    if sec < 86400 then return math.floor(sec / 3600) .. " h" end
    return math.floor(sec / 86400) .. " days"
end

function T.Status()
    local s = IMF.DB("signet")
    local known, last = IMF.Prices.Count()
    local full = SG.Market.full
    local prices
    if full and full.state == "reading" then
        prices = ("reading prices %d / %d"):format(full.done, full.total)
    elseif full and full.state == "asking" then
        prices = "asking for every listing..."
    else
        local wait = SG.Market.FullScanWait()
        prices = ("%d prices known%s"):format(known, last and (" · full scan " .. Ago(time() - last) .. " ago") or "")
            .. (wait > 0 and (" · next in " .. math.ceil(wait / 60) .. " min") or " · R3: scan all prices")
    end
    return ("Auctions last %s · undercut %d%% · %s"):format(DURATIONS[s.duration or 2], s.undercut or 1, prices)
end

function T.Legend()
    local G = function(k) return IMF.Glyphs.Markup(k, 24) end
    return ("%s Look up   %s%s Price   %s held: Post   %s Duration   %s Scan all prices   %s Close"):format(
        G("PAD1"), G("PADDLEFT"), G("PADDRIGHT"), G("PAD1"), G("PAD3"), G("PADRSTICK"), G("PAD2"))
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:SetScript("OnEvent", function() if P.Current() == T and P.frame:IsShown() then P.Render() end end)

P.Tab(T)
