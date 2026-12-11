-- Signet's Consumables tab: food and drink, potions, elixirs, flasks,
-- bandages, scrolls and the like, for the character's level, by the game's
-- own auction categories (its Consumables and their kinds; read, never
-- changed).
-- Each kind a group (folding like Upgrades' slots): the strongest you can
-- use first (the highest level it needs, up to yours), then the cheaper.
--   Top pick   the strongest you can use (the cheapest of those)
--   Best deal  the cheapest a unit among the strong ones (needing at most
--              5 levels under the Top pick's)
-- Left / right the quantity to buy; A opens the confirm window (a
-- commodity's total asked of the auction house as it opens), A there buys
-- at that total; every purchase ends in a banner: bought, refused (and why)
-- or no answer.
local IMF = ImmersedForever
local SG = IMF.Signet
local M, P = SG.Market, SG.Panel
local T = { name = "Consumables", keys = { left = true, right = true } }
SG.Consumables = T

local TAG = "consumables"
local QTY = { 1, 5, 10, 20, 40 }
local scan        -- { kinds = { { name, filters, results, done } }, at, level }
local qtyOf = {}  -- itemID -> quantity to buy
local fold = {}   -- kind name -> "all" | "folded"
local quote       -- { itemID, qty, unit, total } while a commodity's price is asked

---------------------------------------------------------------------------
-- The kinds: the game's Consumables category and its subcategories
---------------------------------------------------------------------------
local function Kinds()
    local want = (_G.AUCTION_CATEGORY_CONSUMABLES or "Consumables"):lower()
    for _, cat in ipairs(_G.AuctionCategories or {}) do
        if type(cat) == "table" and type(cat.name) == "string" and cat.name:lower() == want then
            local out = {}
            for _, sub in ipairs(cat.subCategories or {}) do
                if sub.name and sub.filters then out[#out + 1] = { name = sub.name, filters = sub.filters } end
            end
            if #out > 0 then return out end
            if cat.filters then return { { name = cat.name, filters = cat.filters } } end
        end
    end
    -- (no categories in this client: the consumable class and its usual kinds)
    local class = Enum and Enum.ItemClass and Enum.ItemClass.Consumable or 0
    local out = {}
    for _, sub in ipairs({ { 5, "Food & Drink" }, { 1, "Potions" }, { 2, "Elixirs" }, { 3, "Flasks" }, { 7, "Bandages" },
        { 4, "Scrolls" } }) do
        local name = C_Item and C_Item.GetItemSubClassInfo and C_Item.GetItemSubClassInfo(class, sub[1]) or sub[2]
        out[#out + 1] = { name = name or sub[2], filters = { { classID = class, subClassID = sub[1] } } }
    end
    return out
end

local function Level()
    return UnitLevel and UnitLevel("player") or 1
end

---------------------------------------------------------------------------
-- Searching: one browse a kind, queued
---------------------------------------------------------------------------
local function KeyInfo(key)
    if not C_AuctionHouse.GetItemKeyInfo then return nil end
    local ok, info = pcall(C_AuctionHouse.GetItemKeyInfo, key)
    return ok and info or nil
end

local function ItemData(itemID)
    local get = C_Item and C_Item.GetItemInfo or _G.GetItemInfo
    if not get then return nil end
    local ok, name, link, quality, _, minLevel, _, _, stack, _, icon = pcall(get, itemID)
    if not ok or not name then return nil end
    return { name = name, link = link, quality = quality, level = minLevel or 0, stack = stack or 1, icon = icon }
end

function T.Scan()
    if not M.IsOpen() then return end
    M.Clear("browse", TAG)
    local level = Level()
    scan = { kinds = Kinds(), at = GetTime(), level = level }
    local F = Enum.AuctionHouseFilter or {}
    local filters = {}
    for _, q in ipairs({ "CommonQuality", "UncommonQuality", "RareQuality", "EpicQuality" }) do
        if F[q] then filters[#filters + 1] = F[q] end
    end
    if F.UsableOnly then filters[#filters + 1] = F.UsableOnly end
    for _, kind in ipairs(scan.kinds) do
        local query = {
            searchString = "", sorts = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } },
            minLevel = 0, maxLevel = level, itemClassFilters = kind.filters, filters = filters,
        }
        local mine = scan
        M.Ask({ kind = "browse", tag = TAG, query = query, cap = 300 }, function(results)
            if scan ~= mine then return end
            kind.results, kind.done = results or {}, true
            P.Render()
        end)
    end
    if P.Current() == T then P.Message("Searching for consumables...") end
end

---------------------------------------------------------------------------
-- The rows
---------------------------------------------------------------------------
local function QualityColor(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if c then return { c.r, c.g, c.b } end
    return { 1, 1, 1 }
end

-- A kind's items, the strongest first: { itemID, key, name, level, unit,
-- available, commodity, icon, quality, link }
local function Items(kind)
    local out, waiting = {}, false
    for _, r in ipairs(kind.results or {}) do
        local id = r.key and r.key.itemID
        local d = id and ItemData(id)
        if not d then
            waiting = waiting or id ~= nil
        elseif d.level <= (scan and scan.level or Level()) then
            local info = KeyInfo(r.key)
            out[#out + 1] = { itemID = id, key = r.key, name = d.name, level = d.level, unit = r.price,
                available = r.quantity, commodity = info and info.isCommodity, icon = d.icon, quality = d.quality,
                link = d.link, stack = d.stack }
        end
    end
    table.sort(out, function(a, b)
        if a.level ~= b.level then return a.level > b.level end
        return a.unit < b.unit
    end)
    local top = out[1]
    if top then
        top.top = true
        local deal
        for _, c in ipairs(out) do
            if c.level >= top.level - 5 and (not deal or c.unit < deal.unit) then deal = c end
        end
        if deal then deal.deal = true end
    end
    return out, waiting
end

-- (c.qty: a quantity the caller chose, Buy's)
local function Qty(c) return c.qty or qtyOf[c.itemID] or (c.commodity and 5 or 1) end

local function ItemRow(c)
    local qty = math.min(Qty(c), c.available or 1)
    local budget = SG.Budget()
    local total = c.unit * qty
    local over = (budget and total > budget) or total > (GetMoney() or 0)
    return {
        kind = "item", text = c.name, color = QualityColor(c.quality), icon = c.icon, link = c.link,
        top = c.top, deal = c.deal, cand = c, dim = over, id = "c" .. c.itemID,
        cols = { level = c.level > 0 and tostring(c.level) or "-", price = SG.Money(c.unit),
            qty = ("%s %d %s"):format("|cffaaaaaa<|r", qty, "|cffaaaaaa>|r"), total = SG.Money(total) },
        colColors = { total = over and { 1, 0.45, 0.4 } or { 0.9, 0.9, 0.9 } },
        right = SG.Money(c.unit), sub = "level " .. c.level,
    }
end

function T.Columns()
    return {
        { key = "name", title = "Item" },
        { key = "pick", title = "Pick", width = 180, narrow = 50, justify = "LEFT", shortTitle = "" },
        { key = "level", title = "Level", width = 46, wide = true },
        { key = "price", title = "Each", width = 92, narrow = 84 },
        { key = "qty", title = "Buy", width = 56, justify = "CENTER" },
        { key = "total", title = "Total", width = 100, wide = true },
    }
end

function T.Rows()
    if not scan then
        return { { kind = "note", text = M.IsOpen() and "Press R3 to search for consumables." or "Open the auction house." } }
    end
    local rows = {}
    local per = IMF.DB("signet").perSlot or 3
    for _, kind in ipairs(scan.kinds) do
        local items, waiting = Items(kind)
        if #items > 0 or not IMF.DB("signet").hideEmpty then
            local f = fold[kind.name]
            if f == "all" and #items <= per then f = nil; fold[kind.name] = nil end
            local count = #items == 0 and "" or f == "folded" and ("  |cffaaaaaa(%d, folded)|r"):format(#items)
                or (f == "all" or #items <= per) and ("  |cffaaaaaa(%d)|r"):format(#items)
                or ("  |cffaaaaaa(%d of %d)|r"):format(per, #items)
            rows[#rows + 1] = { kind = "header", text = kind.name .. count, toggle = #items > 0, group = kind.name,
                right = not kind.done and "searching..." or nil,
                more = f == "folded" or (f == nil and #items > per) }
            if f ~= "folded" then
                local shown, dealShown = 0, false
                local deal
                for _, c in ipairs(items) do
                    if c.deal then deal = c end
                    if f == "all" or shown < per then
                        rows[#rows + 1] = ItemRow(c)
                        shown = shown + 1
                        if c.deal then dealShown = true end
                    end
                end
                if deal and not dealShown then rows[#rows + 1] = ItemRow(deal) end
                if #items == 0 and kind.done then
                    rows[#rows + 1] = { kind = "note", text = waiting and "Loading the items..." or "None for your level now.", dim = true }
                end
            end
        end
    end
    if #rows == 0 then rows[1] = { kind = "note", text = "Nothing for your level is listed now." } end
    return rows
end

function T.Summary()
    return ("For level %d · what you can use now · the strongest first"):format(scan and scan.level or Level())
end

---------------------------------------------------------------------------
-- Buying
---------------------------------------------------------------------------
local hold = IMF.Glyphs.Markup("PAD1", 20)

local function Done(c, qty)
    return function(ok, why)
        if ok then
            local text = ("Bought %s%s. It's in your mailbox."):format(qty > 1 and (qty .. " x ") or "", c.name)
            P.Banner("ok", text)
            IMF.Print(text)
            if c.onBought then c.onBought() else T.Scan() end
        elseif ok == false then
            P.Banner("fail", ("Couldn't buy %s: %s."):format(c.name, why or "the auction house said no"))
        else
            P.Banner("fail", ("No answer buying %s: it most likely didn't go through. Check your mail before trying again."):format(c.name))
        end
        P.Render()
    end
end

-- (the hold begins: a commodity's price asked, for the release to confirm)
function T.HoldStart(row)
    local c = row and row.cand
    if not (c and c.commodity) or M.Watching() then return end
    local qty = math.min(Qty(c), c.available or 1)
    if c.unit * qty > (GetMoney() or 0) then return end
    quote = { itemID = c.itemID, qty = qty, asked = GetTime() }
    pcall(C_AuctionHouse.StartCommoditiesPurchase, c.itemID, qty, c.unit)
end

function T.HoldCancel()
    if quote and not quote.buying then
        if C_AuctionHouse.CancelCommoditiesPurchase then pcall(C_AuctionHouse.CancelCommoditiesPurchase) end
        quote = nil
    end
end

local function Buy(c)
    if M.Watching() then return P.Banner("info", "Still waiting on the last purchase...") end
    local qty = math.min(Qty(c), c.available or 1)
    local budget = SG.Budget()
    if c.unit * qty > (GetMoney() or 0) then return P.Banner("fail", "Not bought: you don't have enough money for that many.") end
    if budget and c.unit * qty > budget then return P.Banner("fail", "Not bought: that's above your budget.") end
    if c.commodity then
        local q = quote
        if not (q and q.itemID == c.itemID and q.total) then
            -- (no price asked yet, a click: ask it now, the next press buys)
            if not q then
                T.HoldStart({ cand = c })
                return P.Banner("warn", ("Asking the price of %d. Not bought yet: hold %s or click Buy again."):format(qty, hold), 15)
            end
            T.HoldCancel()
            return P.Banner("warn", ("The auction house hasn't given the price yet. Not bought: hold %s again."):format(hold))
        end
        if q.total > c.unit * qty * 1.1 then
            T.HoldCancel()
            return P.Banner("warn", ("The price went up: %s for %d now. Not bought: hold %s again to buy at that."):format(
                SG.Money(q.total), qty, hold), 15)
        end
        q.buying = true
        local ok = pcall(C_AuctionHouse.ConfirmCommoditiesPurchase, c.itemID, qty)
        quote = nil
        if not ok then return P.Banner("fail", "Not bought: the auction house didn't take the order. Try again.") end
        P.Banner("info", ("Buying %d x %s for %s..."):format(qty, c.name, SG.Money(q.total)))
        M.Watch({ name = c.name, onDone = Done(c, qty) })
        return
    end
    -- (not a commodity: the cheapest listing, looked up and bought)
    P.Banner("info", "Checking " .. c.name .. "'s price before buying...")
    M.Ask({ kind = "search", key = c.key, cap = 20, urgent = true }, function(results)
        local best
        for _, r in ipairs(results or {}) do
            if IMF.Number(r.buyout) and r.buyout > 0 and not r.mine and (not best or r.buyout < best.buyout) then best = r end
        end
        if not best then return P.Banner("fail", c.name .. ": no one sells it for a buyout now.") end
        c.listing = { auctionID = best.auctionID, buyout = best.buyout, at = GetTime() }
        P.Banner("warn", ("Price checked: %s. Not bought yet: hold %s again to buy."):format(SG.Money(best.buyout), hold), 15)
    end)
end

local function BuyListing(c)
    local l = c.listing
    if not l or GetTime() - l.at > 60 then
        c.listing = nil
        return Buy(c)
    end
    c.listing = nil
    local ok = pcall(C_AuctionHouse.PlaceBid, l.auctionID, l.buyout)
    if not ok then return P.Banner("fail", "Not bought: the auction house didn't take the order. Try again.") end
    P.Banner("info", ("Buying %s for %s..."):format(c.name, SG.Money(l.buyout)))
    M.Watch({ name = c.name, onDone = Done(c, 1) })
end

-- The confirm window: how many, each, the total the auction house quotes
-- (asked as it opens; Buy waits for it); Buy confirms at that total
local function OpenBuy(c)
    if M.Watching() then return P.Banner("info", "Still waiting on the last purchase...") end
    local qty = math.min(Qty(c), c.available or 1)
    local budget = SG.Budget()
    local function lines(total)
        return {
            { "How many", tostring(qty) .. "   |cffaaaaaa(" .. (c.qtyHint or "left / right on the list") .. ")|r" },
            { "Each", SG.Money(total and math.floor(total / qty) or c.unit) },
            { "Total", total and SG.Money(total) or "asking the auction house...", { 1, 1, 1 } },
            { "You have", SG.Money(GetMoney() or 0), { 0.7, 0.7, 0.7 } },
        }
    end
    local o = { icon = c.icon, name = c.name, color = QualityColor(c.quality), okText = "Buy", ready = false,
        lines = lines(nil), wait = "Asking the auction house for the total..." }
    if c.unit * qty > (GetMoney() or 0) then
        o.okText, o.wait = false, "You don't have enough money for that many."
        return P.Confirm(o)
    end
    if budget and c.unit * qty > budget then
        o.okText, o.wait = false, "That's above your budget (Y changes it)."
        return P.Confirm(o)
    end
    if c.commodity then
        quote = { itemID = c.itemID, qty = qty, asked = GetTime(), modal = o, c = c }
        o.onOK = function()
            local q = quote
            if not (q and q.total) then return end
            q.buying = true
            quote = nil
            local ok = pcall(C_AuctionHouse.ConfirmCommoditiesPurchase, c.itemID, qty)
            if not ok then return P.Banner("fail", "Not bought: the auction house didn't take the order. Try again.") end
            P.Banner("info", ("Buying %d x %s for %s..."):format(qty, c.name, SG.Money(q.total)))
            M.Watch({ name = c.name, onDone = Done(c, qty) })
        end
        o.onCancel = function() T.HoldCancel() end
        o.update = function(total)
            local up = total > c.unit * qty * 1.1
            P.ConfirmUpdate({ ready = true, lines = lines(total),
                warn = up and ("More than listed when searched (%s): some sold since."):format(SG.Money(c.unit * qty)) or nil })
        end
        P.Confirm(o)
        pcall(C_AuctionHouse.StartCommoditiesPurchase, c.itemID, qty, c.unit)
        return
    end
    -- (not a commodity: its cheapest listing looked up, then bought)
    o.wait = "Checking the price now..."
    P.Confirm(o)
    M.Ask({ kind = "search", key = c.key, cap = 20, urgent = true }, function(results)
        if P.Confirming() ~= o then return end
        local best
        for _, r in ipairs(results or {}) do
            if IMF.Number(r.buyout) and r.buyout > 0 and not r.mine and (not best or r.buyout < best.buyout) then best = r end
        end
        if not best then return P.ConfirmUpdate({ okText = false, wait = "No one sells it for a buyout now." }) end
        qty = 1
        o.onOK = function()
            local ok = pcall(C_AuctionHouse.PlaceBid, best.auctionID, best.buyout)
            if not ok then return P.Banner("fail", "Not bought: the auction house didn't take the order. Try again.") end
            P.Banner("info", ("Buying %s for %s..."):format(c.name, SG.Money(best.buyout)))
            M.Watch({ name = c.name, onDone = Done(c, 1) })
        end
        P.ConfirmUpdate({ ready = true, lines = lines(best.buyout) })
    end)
end

-- (Buy's commodities go through the same window: c.qty, c.onBought)
T.OpenBuy = OpenBuy

local qev = CreateFrame("Frame")
pcall(qev.RegisterEvent, qev, "COMMODITY_PRICE_UPDATED")
pcall(qev.RegisterEvent, qev, "COMMODITY_PRICE_UNAVAILABLE")
qev:SetScript("OnEvent", function(_, event, a1, a2)
    if event == "COMMODITY_PRICE_UPDATED" and quote and not quote.buying then
        quote.unit, quote.total = a1, a2
        if quote.modal and quote.modal.update and P.Confirming() == quote.modal and IMF.Number(a2) then quote.modal.update(a2) end
    elseif event == "COMMODITY_PRICE_UNAVAILABLE" and quote then
        local o, c = quote.modal, quote.c
        quote = nil
        if o and P.Confirming() == o then
            P.ConfirmUpdate({ ready = false, okText = false, wait = "That many aren't for sale any more. Searching again." })
        else
            P.Banner("fail", "Not bought: that many aren't for sale at that price any more. Searching again.")
        end
        if c and c.onBought then c.onBought() else T.Scan() end
    end
end)

---------------------------------------------------------------------------
-- The pad
---------------------------------------------------------------------------
function T.Act(row, action)
    if action == "R3" then return T.Scan() end
    if row and row.kind == "header" and row.group and action == "A" then
        local f = fold[row.group]
        local per = IMF.DB("signet").perSlot or 3
        local more = row.more and f == nil
        if f == nil then fold[row.group] = more and "all" or "folded"
        elseif f == "all" then fold[row.group] = "folded"
        else fold[row.group] = nil end
        PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
        return
    end
    local c = row and row.cand
    if not c then return end
    if action == "left" or action == "right" then
        local cur = Qty(c)
        local list = {}
        for _, q in ipairs(QTY) do if q <= (c.available or 1) then list[#list + 1] = q end end
        if #list == 0 then list = { 1 } end
        local at = 1
        for i, q in ipairs(list) do if q <= cur then at = i end end
        at = math.max(1, math.min(#list, at + (action == "right" and 1 or -1)))
        qtyOf[c.itemID] = list[at]
        PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
    elseif action == "hold" or action == "A" then
        OpenBuy(c)
    end
end

function T.Shown()
    if not scan or GetTime() - scan.at > 300 or scan.level ~= Level() then T.Scan() end
end

function T.BudgetChanged() end

function T.Status()
    if not scan then return "" end
    local done = 0
    for _, k in ipairs(scan.kinds) do if k.done then done = done + 1 end end
    if done < #scan.kinds then return ("Searching: %d of %d kinds"):format(done, #scan.kinds) end
    return "Searched " .. (GetTime() - scan.at < 60 and "just now" or (math.floor((GetTime() - scan.at) / 60) .. " min ago"))
end

function T.Busy()
    if not scan then return nil end
    local done = 0
    for _, k in ipairs(scan.kinds) do if k.done then done = done + 1 end end
    if done < #scan.kinds then return ("Searching: %d of %d kinds in. The list may still change."):format(done, #scan.kinds) end
end

function T.Legend()
    local H = P.Hint
    local row = P.Focused()
    if row and row.kind == "header" then
        return { H({ "PAD1" }, "More / fold", "A"), H({ "PAD4" }, "Budget", "Y"),
            H({ "PADLTRIGGER" }, "Kind", "groupPrev"), H({ "PADRTRIGGER" }, "Kind", "groupNext"),
            H({ "PADRSTICK" }, "Search", "R3"), H({ "PAD2" }, "Back", "B") }
    end
    return { H({ "PADDLEFT" }, "Fewer", "left"), H({ "PADDRIGHT" }, "More", "right"), H({ "PAD1" }, "Buy...", "A"),
        H({ "PAD4" }, "Budget", "Y"), H({ "PADLTRIGGER" }, "Kind", "groupPrev"), H({ "PADRTRIGGER" }, "Kind", "groupNext"),
        H({ "PADBACK" }, "Tooltip", "BACK"), H({ "PADRSTICK" }, "Search", "R3"), H({ "PAD2" }, "Back", "B") }
end

P.Tab(T)
