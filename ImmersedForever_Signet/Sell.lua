-- Signet's Sell tab, laid out like a seller's desk: on the left what you can
-- sell from your bags (one line an item, stacks together), on the right the
-- sale of the one you're on:
--   what's listed now (looked up as you land on an item: the lowest asks,
--   how many, their item level, yours marked), the quantity, the price each
--   (gold, silver and copper boxes), the duration (the game's three), the
--   deposit and what you get after the house's cut, and a warning when the
--   price looks off.
-- The price starts from a preset (Y steps through them): undercut the lowest,
-- match the lowest, what you sold it for (the middle of your last sales of
-- it: History.lua), the usual price (Auctionator's, or the lowest Signet's
-- scans have seen), your last price for the item, or three times what a
-- vendor pays when nothing's known; never under what a vendor pays (after
-- the cut), a setting. Nothing posts before the live prices are in.
-- The pad (Signet's one layout): up / down the item, LT / RT a page, left /
-- right the price (held: faster), X the price in the boxes, Y the preset, A
-- Post... (the confirm window: left / right the quantity, LT / RT the
-- duration, A posts), View the tooltip, R3 a full scan of every price (one
-- each 15 minutes), B back to the game's tabs.
-- (ideas from Improved Forever's sell window, MIT: presets, your last price,
-- the vendor floor, the search on landing; our own code)
local IMF = ImmersedForever
local SG = IMF.Signet
local M, P = SG.Market, SG.Panel
local T = { name = "Sell", chips = false, budget = false, paneWidth = 380,
    tipKey = "sellTooltip", tipDefault = false, noCompare = true,
    keys = { left = true, right = true } }
SG.Sell = T

local CUT = 0.95
local GOLD = { 1, 0.82, 0 }
local GREY = { 0.7, 0.7, 0.7 }
local AMBER = { 1, 0.75, 0.2 }
local RED = { 1, 0.4, 0.35 }
local FRESH = 120              -- seconds a lookup stays current

-- The game's three durations, by its own names (this client: 2 / 8 / 24 hours)
local function Durations()
    return {
        _G.AUCTION_DURATION_ONE or "2 Hours",
        _G.AUCTION_DURATION_TWO or "8 Hours",
        _G.AUCTION_DURATION_THREE or "24 Hours",
    }
end
T.Durations = Durations

local function Glyph(k, text) return IMF.Glyphs.Markup(k, text or 15) end
local function S() return IMF.DB("signet") end

-- What it goes for: what you sold it for lately (your own sales), else its
-- usual price, else the price source's. -> price, "sales" | "history" | "source"
local function Known(it)
    local mine = SG.History and SG.History.Price(it.id)
    if mine then return mine, "sales" end
    local usual = IMF.Prices.Usual(it.link)
    if usual then return usual, "history" end
    local src = SG.AuctionPrice(it.link)
    if src then return src, "source" end
end
T.Known = Known

---------------------------------------------------------------------------
-- What you can sell
---------------------------------------------------------------------------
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

local function QualityColor(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if c then return { c.r, c.g, c.b } end
    return { 1, 1, 1 }
end

-- What tells one unstackable item from another: its link without what isn't
-- part of the item (who made it, the level and talents of whoever looks at
-- it, its serial number), so two bags sewn by different tailors are one line
-- and post together, while gear with other stats or enchants stays apart.
--   item:id:enchant:gem x4:suffix:serial:level:spec:mask:context:
--   bonuses, each:modifiers, each a type and a value:...:maker
local function ItemMark(link)
    local str = type(link) == "string" and link:match("item:([%-%d:]+)")
    if not str then return link end
    local f = {}
    for v in (str .. ":"):gmatch("([^:]*):") do f[#f + 1] = v end
    local out = {}
    for i = 1, 7 do out[i] = f[i] or "" end
    -- (a negative suffix's stats are worked out from the serial number)
    if (tonumber(f[7]) or 0) < 0 then out[#out + 1] = f[8] or "" end
    local at = 13
    for _, each in ipairs({ 1, 2 }) do
        local n = (tonumber(f[at]) or 0) * each
        for i = at, at + n do out[#out + 1] = f[i] or "" end
        at = at + n + 1
    end
    return "item:" .. table.concat(out, ":")
end
T.ItemMark = ItemMark

-- The bag items, one per item: { id, key (id, or ItemMark for gear), name,
-- link, icon, quality, bag, slot (the first stack), count (that stack),
-- total (all you carry), stack (the most a stack holds), section, each
-- (what a vendor pays one) }
local SECTIONS = { "Worth selling here", "No price yet", "Everything else you can sell" }
local WorthHere   -- (below, with the deposit)
-- (skipped, when given, gets what's left out and why: /imf signet bags)
local function Items(skipped)
    local byKey, order = {}, {}
    local s = S()
    local verdict = IMF.Use("verdict")
    local function Skip(e, why)
        if skipped then skipped[#skipped + 1] = { link = e.link, bag = e.bag, slot = e.slot, why = why } end
    end
    for _, e in ipairs(verdict and verdict.Bags() or {}) do
        local info = C_Container.GetContainerItemInfo(e.bag, e.slot)
        -- (anything the auction house takes: not bound, and the game says so)
        local free = info and not info.isBound and Sellable(Location(e.bag, e.slot))
        local section
        if e.verdict == "auction" then section = 1
        elseif free and s.noPrice and not e.ahEach and not SG.AuctionPrice(e.link) and e.verdict ~= "junk" then section = 2
        elseif free and s.sellOthers ~= false then section = 3 end
        if not section then
            Skip(e, not info and "no bag info" or info.isBound and "soulbound"
                or not free and "the auction house won't take it" or "\"List everything else\" is off")
        elseif not e.itemID then Skip(e, "no item id")
        elseif e.locked then Skip(e, "locked (in a trade, the mail or being moved)") end
        if section and e.itemID and not e.locked then
            local it = IMF.ItemInfo(e.link)
            -- (gear and bags: the same piece together; the rest: by item)
            local stackable = it and IMF.Number(it.stack) and it.stack > 1
            local key = stackable and tostring(e.itemID) or ItemMark(e.link)
            local row = byKey[key]
            if not row then
                row = { id = e.itemID, key = key, name = e.name, link = e.link, icon = e.icon, quality = e.quality,
                    bag = e.bag, slot = e.slot, count = e.count, total = 0, section = section, each = e.each,
                    ahEach = e.ahEach, stack = stackable and it.stack or 1, verdict = e.verdict, keptBy = e.keptBy, mark = e.mark, why = e.why }
                byKey[key] = row
                order[#order + 1] = row
            end
            row.total = row.total + e.count
        end
    end
    -- (worth selling here by Sell's own measure, not only the bags' verdict:
    -- that one asks for 2x a vendor's and 20 silver more before it calls
    -- gear "auction", so it's never sold as junk; to post it, beating what
    -- a vendor pays is enough)
    for _, row in ipairs(order) do
        if row.section == 3 and WorthHere(row) then row.section = 1 end
    end
    return order
end

-- What you carry that's worth selling here: { [itemID] = true } (Satchel's
-- mail: what to send the character who sells)
function T.WorthSelling()
    local out = {}
    for _, row in ipairs(Items()) do if row.section == 1 then out[row.id] = true end end
    return out
end

---------------------------------------------------------------------------
-- A sale: one an item, kept while the panel's up
---------------------------------------------------------------------------
local sales = {}   -- key -> { qty, unit, preset, touched, listings, searchedAt, searching, confirm }
local function RealmKey()
    return (GetRealmName and GetRealmName() or "?") .. "-" .. tostring(UnitFactionGroup and UnitFactionGroup("player") or "?")
end
local function LastPrice(id)
    local all = S().lastPrices or {}
    return (all[RealmKey()] or {})[id]
end
local function SetLastPrice(id, unit)
    local s = S()
    s.lastPrices = s.lastPrices or {}
    local mine = s.lastPrices[RealmKey()] or {}
    s.lastPrices[RealmKey()] = mine
    mine[id] = unit
end

-- (whole silver where the auction house takes no copper)
local function Round(copper)
    copper = math.max(1, math.floor(copper + 0.5))
    local AH = C_AuctionHouse
    if AH and AH.SupportsCopperValues then
        local ok, yes = pcall(AH.SupportsCopperValues)
        if ok and yes == false then return math.max(100, math.floor(copper / 100 + 0.5) * 100) end
    end
    return copper
end

local function Undercut(price)
    local how = tostring(S().undercutBy or "1%")
    if how == "0" then return price end
    local pct = how:match("^(%d+)%%$")
    local cut
    if pct then cut = math.max(1, math.floor(price * tonumber(pct) / 100))
    elseif how:match("s$") then cut = (tonumber(how:match("^(%d+)")) or 1) * 100
    else cut = tonumber(how:match("^(%d+)")) or 1 end
    return math.max(1, price - cut)
end

-- The least worth asking, a unit: what a vendor pays plus the deposit's
-- share, after the house's 5% cut; below it, a vendor pays you more
local Deposit
local function MinEach(it, qty)
    qty = math.max(1, qty or 1)
    local dep = Deposit and Deposit(it, qty) or 0
    return math.ceil(((it.each or 0) + (dep or 0) / qty) / CUT)
end
T.MinEach = MinEach
-- Worth selling here: what it usually goes for (its usual price, else the
-- price source's), after the cut and the deposit, beats what a vendor pays
-- by "sellMinGain" copper or more. Not what you kept or marked as junk.
--   T.Worth(price, each, deposit, minGain) -> true / false, what you'd make more
function T.Worth(price, each, deposit, minGain)
    if not (IMF.Number(price) and price > 0) then return false, 0 end
    local more = price * CUT - (deposit or 0) - (each or 0)
    return more >= math.max(1, minGain or 0), more
end
-- (kept only by its kind, a reagent or a key say, still sells here; kept
-- for a quest, a profession or by you doesn't. The gain is for all you
-- carry: six paws 40 copper better each beat a vendor by 2 silver.)
local function Kept(it)
    return it.verdict == "keep" and it.keptBy ~= "kind"
end
WorthHere = function(it)
    if Kept(it) or it.mark == "junk" then return false end
    local price = Known(it) or it.ahEach
    if not (IMF.Number(price) and price > 0) then return false end
    local n = math.max(1, it.total or it.count or 1)
    local dep = Deposit and (Deposit(it, n) or (Deposit(it, 1) or 0) * n) or 0
    return (T.Worth(price * n, (it.each or 0) * n, dep, S().sellMinGain or 100))
end
T.WorthHere = function(it) return WorthHere(it) end
-- (why an item is in its section, in words, for the pane)
local function WhyHere(it)
    if it.section == 2 then return "No price known for it yet." end
    if it.section == 1 then
        local t = it.market
        if t and t.why then
            return (t.rank == 1 and "Worth more here, but " .. t.why:sub(1, 1):lower() .. t.why:sub(2) or t.why) .. "."
        end
        if it.verdict == "auction" then return "Worth selling here: " .. (it.why or "worth more than at a vendor") .. "." end
        if select(2, Known(it)) == "sales" then return "Worth selling here: you sold it for more than a vendor pays." end
        return "Worth selling here: it usually goes for more than a vendor pays."
    end
    if Kept(it) then return "Under everything else: " .. (it.why or "kept") .. "." end
    if it.mark == "junk" then return "Under everything else: marked as junk by you." end
    local price = Known(it) or it.ahEach
    if not price then return "Under everything else: no price known for it." end
    return "Under everything else: all you carry usually goes for about what a vendor pays."
end
local function Floor(it, qty)
    if S().vendorFloor == false or not it.each or it.each <= 0 then return 0 end
    return MinEach(it, qty)
end

-- The lowest listed now: by anyone else, and of all (ours may be lower)
local function Lowest(sale)
    local others, all
    for _, l in ipairs(sale.listings or {}) do
        if not all or l.unit < all then all = l.unit end
        if not l.mine and (not others or l.unit < others) then others = l.unit end
    end
    return others, all
end

local PRESETS = {
    { key = "undercut", label = "Undercut the lowest" },
    { key = "match", label = "Match the lowest" },
    { key = "sold", label = "What you sold it for" },
    { key = "usual", label = "Usual price" },
    { key = "last", label = "Your last price" },
    { key = "vendor", label = "3x the vendor's" },
}
local function PresetPrices(it, sale)
    local others, all = Lowest(sale)
    -- (the usual price: the last 14 days' middle one, else the price source's)
    local usual, from = IMF.Prices.Usual(it.link)
    if usual then from = "history" else usual, from = SG.AuctionPrice(it.link) end
    local out = {}
    if others then
        -- (the lowest is yours: matched, never undercut)
        out.undercut = (all and all < others) and all or Undercut(others)
        out.match = all
    end
    if usual then out.usual = usual end
    out.sold = SG.History and SG.History.Price(it.id) or nil
    out.last = LastPrice(it.id)
    out.vendor = (it.each or 0) > 0 and it.each * 3 or nil
    return out, from
end

local function ApplyPreset(it, sale, key)
    local prices = PresetPrices(it, sale)
    local floor = Floor(it, sale.qty)
    local function set(k)
        sale.preset = k
        sale.floored = prices[k] < floor
        sale.unit = Round(math.max(prices[k], floor))
    end
    if key and prices[key] then return set(key) end
    -- (the setting's, else the first there is; your last price when the
    -- live ones aren't in)
    local want = S().pricing or "undercut"
    if prices[want] then return set(want) end
    for _, p in ipairs(PRESETS) do
        if prices[p.key] then return set(p.key) end
    end
    sale.preset, sale.unit = nil, nil
end

-- The most one post takes: all you carry; for what doesn't stack, as many of
-- them as the auction house says it takes at once (the game's own sell window
-- asks the same), each its own auction
local function Most(it)
    if it.stack > 1 then return it.total end
    local loc = Location(it.bag, it.slot)
    if not loc or Commodity(loc) or not C_AuctionHouse.GetAvailablePostCount then return it.total end
    local ok, n = pcall(C_AuctionHouse.GetAvailablePostCount, loc)
    if not (ok and IMF.Number(n)) then return it.total end
    return math.max(1, math.min(n, it.total))
end

local function Qty(it, sale)
    local most = Most(it)
    return math.max(1, math.min(sale.qty or most, most))
end

local function Sale(it)
    local sale = sales[it.key]
    if not sale then
        local want = S().sellQty or "all"
        sale = { qty = want == "one" and 1 or want == "stack" and math.min(it.stack, it.total) or it.total }
        sales[it.key] = sale
        ApplyPreset(it, sale)
    end
    return sale
end

---------------------------------------------------------------------------
-- Looking up what's listed now (on landing on an item, after a short rest)
---------------------------------------------------------------------------
local function ItemKey(it)
    local loc = Location(it.bag, it.slot)
    if loc and C_AuctionHouse.GetItemKeyFromItem then
        local ok, k = pcall(C_AuctionHouse.GetItemKeyFromItem, loc)
        if ok and k then return k, loc end
    end
    if C_AuctionHouse.MakeItemKey then
        local ok, k = pcall(C_AuctionHouse.MakeItemKey, it.id)
        if ok then return k, loc end
    end
    return nil, loc
end

local function ItemLevel(link)
    if not link then return nil end
    local ok, l = pcall(C_Item.GetDetailedItemLevelInfo, link)
    return ok and IMF.Number(l) and l or nil
end

local function Search(it, again)
    local sale = Sale(it)
    -- (a lookup that never came back, dropped somewhere: not waited on forever)
    if sale.searching and GetTime() - (sale.searchStart or 0) < 20 then return end
    local key, loc = ItemKey(it)
    if not key then
        sale.failed, sale.searchedAt = true, GetTime()
        return
    end
    local commodity = Commodity(loc)
    sale.searching, sale.searchStart = true, GetTime()
    M.Ask({ kind = "search", key = key, commodity = commodity, cap = 40, urgent = true }, function(results)
        sale.searching = false
        if not results and not again then return Search(it, true) end
        local list = {}
        for _, r in ipairs(results or {}) do
            local unit = commodity and r.unit or (IMF.Number(r.buyout) and r.buyout > 0 and
                math.floor(r.buyout / math.max(1, r.quantity or 1))) or nil
            if unit then
                list[#list + 1] = { unit = unit, count = r.quantity or 1, mine = r.mine and true or false,
                    ilvl = not commodity and ItemLevel(r.link) or nil }
            end
        end
        table.sort(list, function(a, b) return a.unit < b.unit end)
        sale.listings, sale.searchedAt, sale.failed = list, GetTime(), results == nil
        -- (the price moves with the news: back to the setting's preset, now
        -- that the live prices are in; unless you picked one, or set it)
        if not sale.touched then ApplyPreset(it, sale, sale.chosen) end
        if sale.waiting then local fn = sale.waiting; sale.waiting = nil; pcall(fn) end
        P.Render()
    end)
end

local pending
local function LookSoon(it)
    if not it then return end
    local sale = Sale(it)
    if (sale.searching and GetTime() - (sale.searchStart or 0) < 20)
        or (sale.searchedAt and GetTime() - sale.searchedAt < FRESH) then return end
    local token = {}
    pending = token
    C_Timer.After(0.4, function()
        if pending == token and P.Focused() and P.Focused().item == it then Search(it) end
    end)
end

---------------------------------------------------------------------------
-- Deposit, what you get, the warning
---------------------------------------------------------------------------
local function Duration()
    local d = S().duration or 3
    return math.max(1, math.min(3, d))
end

Deposit = function(it, qty)
    local loc = Location(it.bag, it.slot)
    local d = Duration()
    local ok, v
    if Commodity(loc) then
        ok, v = pcall(C_AuctionHouse.CalculateCommodityDeposit, it.id, d, qty)
    elseif loc then
        ok, v = pcall(C_AuctionHouse.CalculateItemDeposit, loc, d, qty)
    end
    return ok and IMF.Number(v) and v or nil
end

local function Warning(it, sale)
    local others = Lowest(sale)
    local usual, from = Known(it)
    local st = SG.History and SG.History.Stats(it.id)
    if sale.searching or not sale.searchedAt then return "Checking what's listed now...", GREY end
    if sale.failed then return "No answer from the auction house: priced from what's known.", AMBER end
    local least = MinEach(it, Qty(it, sale))
    if sale.unit and least > 1 and sale.unit < least then
        return ("Below the least worth it, %s each (a vendor's price plus the deposit and the 5%% cut): a vendor pays more."):format(
            SG.Money(least)), RED
    end
    if sale.floored then return ("Raised to the least worth it, %s each: a vendor's price plus the deposit and the cut."):format(
        SG.Money(least)), AMBER end
    -- (what keeps coming back: asked too much before)
    if st and st.sold == 0 and st.back >= 2 and st.lastBack and sale.unit and sale.unit >= st.lastBack then
        return ("Came back unsold %d times, last at %s: ask less than that."):format(st.back, SG.Money(st.lastBack)), AMBER
    end
    if others and sale.unit and sale.unit > others * 1.5 then
        return ("Well above the lowest listed (%s): it may not sell."):format(SG.Money(others)), AMBER
    end
    if others and usual and others < usual * 0.7 then
        return ("The lowest is %d%% under %s."):format(math.floor((1 - others / usual) * 100 + 0.5),
            from == "sales" and "what you sold it for" or "its usual price"), AMBER
    end
    if not others then
        if from == "sales" then return "Nobody lists it now: priced from what you sold it for.", AMBER end
        return usual and "Nobody lists it now: priced from its usual price." or
            "Nobody lists it now, and no price is known.", AMBER
    end
end

---------------------------------------------------------------------------
-- The list
---------------------------------------------------------------------------
local current = {}   -- (the items last listed)
-- What each is doing on the market and what all you carry goes for, read
-- once as Sell opens and again after a full scan: landing on an item looks
-- its price up, and the list shouldn't reorder itself under you for that.
local places, placesAt = {}, nil
local function Place(it)
    local _, scan = IMF.Prices.Count()
    if placesAt ~= (scan or 0) then places, placesAt = {}, scan or 0 end
    local p = places[it.key]
    if not p then
        local price = Known(it) or it.ahEach
        p = { market = SG.Trends.Of(it.id, price), each = IMF.Number(price) and price or 0 }
        places[it.key] = p
    end
    it.market, it.worth = p.market, p.each * it.total
end
-- (what sells first, then what earns most)
local function Before(a, b)
    if a.market.rank ~= b.market.rank then return a.market.rank > b.market.rank end
    if a.worth ~= b.worth then return a.worth > b.worth end
    if a.name ~= b.name then return (a.name or "") < (b.name or "") end
    return a.key < b.key
end
function T.Rows()
    local items = Items()
    current = items
    local by = { {}, {}, {} }
    local quiet = {}
    for _, it in ipairs(items) do
        Place(it)
        table.insert(it.section == 1 and it.market.rank == 1 and quiet or by[it.section], it)
    end
    local groups = { { 1, by[1], SECTIONS[1], SG.Trends.Hint() }, { 1, quiet, "Worth more here, but not trading lately" },
        { 2, by[2], SECTIONS[2] }, { 3, by[3], SECTIONS[3] } }
    local rows = {}
    for _, g in ipairs(groups) do
        local n, group = g[1], g[2]
        if #group > 0 then
            table.sort(group, Before)
            rows[#rows + 1] = { kind = "header", text = g[3] .. ("  |cffaaaaaa(%d)|r"):format(#group), right = g[4] }
            for _, it in ipairs(group) do
                local sale = sales[it.key]
                local unit = sale and sale.unit
                local listed = sale and sale.searchedAt and (Lowest(sale) and ("lowest " .. SG.Money((Lowest(sale)))) or "none listed")
                    or (n == 2 and "no price yet" or nil)
                if not unit then
                    unit = SG.History and SG.History.Price(it.id) or SG.AuctionPrice(it.link)
                end
                rows[#rows + 1] = {
                    kind = "item", item = it, id = "sell" .. it.key, icon = it.icon, link = it.link, color = QualityColor(it.quality),
                    text = it.name .. (it.total > 1 and (" |cffaaaaaax" .. it.total .. "|r") or ""),
                    right = unit and ((unit < MinEach(it, sale and Qty(it, sale) or it.total) and "|cffff6650" or "")
                        .. SG.Money(unit) .. "|r") or "?",
                    sub = listed, market = it.market,
                }
            end
        end
    end
    if #rows == 0 then
        rows[1] = { kind = "note", text = "Nothing in your bags to sell here. (Sell's settings can list more.)" }
    end
    return rows
end

---------------------------------------------------------------------------
-- The pane
---------------------------------------------------------------------------
local W = {}
local function Label(parent, size, color)
    local t = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    local font, _, flags = t:GetFont()
    if font then t:SetFont(font, size or 14, flags) end
    if color then t:SetTextColor(color[1], color[2], color[3]) end
    t:SetJustifyH("LEFT")
    return t
end

local LIST_ROWS = 5
function T.BuildPane(root)
    local bg = root:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.45)
    W.icon = root:CreateTexture(nil, "ARTWORK")
    W.icon:SetSize(36, 36)
    W.icon:SetPoint("TOPLEFT", 10, -10)
    W.name = Label(root, 16)
    W.name:SetPoint("TOPLEFT", W.icon, "TOPRIGHT", 8, -1)
    W.name:SetPoint("RIGHT", root, "RIGHT", -10, 0)
    W.name:SetWordWrap(false)
    W.have = Label(root, 12, GREY)
    W.have:SetPoint("TOPLEFT", W.name, "BOTTOMLEFT", 0, -4)
    W.have:SetPoint("RIGHT", root, "RIGHT", -10, 0)
    W.have:SetWordWrap(true)
    W.have:SetSpacing(2)

    local y = -84
    local function Line(label)
        local l = Label(root, 13, GREY)
        l:SetPoint("TOPLEFT", 10, y - 5)
        l:SetText(label)
        y = y - 32
        return l
    end
    W.qtyLabel = Line("Quantity")
    W.qty = Label(root, 15)
    W.qty:SetPoint("LEFT", W.qtyLabel, "LEFT", 90, 0)
    W.priceLabel = Line("Price each")
    W.price = P.MoneyBoxes(root)
    W.price:SetPoint("LEFT", W.priceLabel, "LEFT", 90, 0)
    W.preset = Label(root, 12, GOLD)
    W.preset:SetPoint("TOPLEFT", W.priceLabel, "BOTTOMLEFT", 90, -10)
    W.preset:SetPoint("RIGHT", root, "RIGHT", -10, 0)
    W.preset:SetWordWrap(false)
    y = y - 14
    W.durLabel = Line("Duration")
    W.durs = {}
    for i = 1, 3 do
        local chip = CreateFrame("Frame", nil, root)
        chip:SetSize(82, 22)
        chip:SetPoint("LEFT", W.durLabel, "LEFT", 90 + (i - 1) * 88, 0)
        chip.bg = chip:CreateTexture(nil, "BACKGROUND")
        chip.bg:SetAllPoints()
        chip.text = Label(chip, 12)
        chip.text:SetPoint("CENTER")
        W.durs[i] = chip
    end
    W.depLabel = Line("Deposit")
    W.dep = Label(root, 14)
    W.dep:SetPoint("LEFT", W.depLabel, "LEFT", 90, 0)
    W.getLabel = Line("You get")
    W.get = Label(root, 14, { 0.4, 1, 0.5 })
    W.get:SetPoint("LEFT", W.getLabel, "LEFT", 90, 0)
    -- (the usual price and 14 days of lowest prices, as bars)
    W.usualLabel = Line("Usually")
    W.usual = Label(root, 14)
    W.usual:SetPoint("LEFT", W.usualLabel, "LEFT", 90, 0)
    -- (your own sales of it: "sells in about 2 h at 9s, came back 1 of 4")
    W.soldLabel = Line("You sold")
    W.sold = Label(root, 13)
    W.sold:SetPoint("LEFT", W.soldLabel, "LEFT", 90, 0)
    W.sold:SetPoint("RIGHT", root, "RIGHT", -10, 0)
    W.sold:SetWordWrap(false)
    W.bars = {}
    for i = 1, 14 do
        local b = root:CreateTexture(nil, "ARTWORK")
        b:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.85)
        b:SetWidth(7)
        b:SetPoint("BOTTOMRIGHT", W.usualLabel, "BOTTOMLEFT", 90 + 230 + (i - 14) * 9, -4)
        W.bars[i] = b
    end
    W.warn = Label(root, 12, AMBER)
    W.warn:SetPoint("TOPLEFT", 10, y - 2)
    W.warn:SetPoint("RIGHT", root, "RIGHT", -10, 0)
    W.warn:SetWordWrap(true)
    y = y - 34

    -- what's listed now
    W.listHead = CreateFrame("Frame", nil, root)
    W.listHead:SetPoint("TOPLEFT", 6, y)
    W.listHead:SetPoint("TOPRIGHT", -6, y)
    W.listHead:SetHeight(18)
    local hbg = W.listHead:CreateTexture(nil, "BACKGROUND")
    hbg:SetAllPoints()
    hbg:SetColorTexture(0.42, 0.29, 0.10, 0.55)
    local cols = { { "Price each", 4, "LEFT" }, { "Available", 150, "RIGHT" }, { "Item level", 240, "RIGHT" }, { "Yours", 330, "RIGHT" } }
    W.cols = cols
    for _, c in ipairs(cols) do
        local t = Label(W.listHead, 12, GREY)
        t:SetPoint("LEFT", c[2], 0)
        if c[3] == "RIGHT" then t:SetWidth(80); t:SetJustifyH("RIGHT"); t:ClearAllPoints(); t:SetPoint("RIGHT", W.listHead, "LEFT", c[2], 0) end
        t:SetText(c[1])
    end
    W.rows = {}
    for i = 1, LIST_ROWS do
        local r = CreateFrame("Frame", nil, root)
        r:SetPoint("TOPLEFT", W.listHead, "BOTTOMLEFT", 0, -(i - 1) * 20)
        r:SetPoint("TOPRIGHT", W.listHead, "BOTTOMRIGHT", 0, -(i - 1) * 20)
        r:SetHeight(20)
        r.bg = r:CreateTexture(nil, "BACKGROUND")
        r.bg:SetAllPoints()
        r.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.06 or 0.02)
        r.cells = {}
        for n, c in ipairs(cols) do
            local t = Label(r, 13)
            if c[3] == "RIGHT" then
                t:SetWidth(80)
                t:SetJustifyH("RIGHT")
                t:SetPoint("RIGHT", r, "LEFT", c[2], 0)
            else
                t:SetPoint("LEFT", c[2], 0)
            end
            r.cells[n] = t
        end
        W.rows[i] = r
    end
    W.empty = Label(root, 13, GREY)
    W.empty:SetPoint("TOPLEFT", W.listHead, "BOTTOMLEFT", 6, -6)
end

function T.DrawPane(row)
    local it = row and row.item
    local root = T.paneRoot
    if not it then
        W.icon:Hide()
        W.name:SetText("Pick something to sell.")
        W.have:SetText("")
        for _, k in ipairs({ "qty", "preset", "dep", "get", "warn", "empty", "sold" }) do W[k]:SetText("") end
        W.price:Hide()
        for _, c in ipairs(W.durs) do c:Hide() end
        for _, r in ipairs(W.rows) do r:Hide() end
        return
    end
    local sale = Sale(it)
    local qty = Qty(it, sale)
    W.icon:Show()
    W.icon:SetTexture(it.icon)
    local c = QualityColor(it.quality)
    W.name:SetText(it.name)
    W.name:SetTextColor(c[1], c[2], c[3])
    W.have:SetText(("You have %d · a vendor pays %s each\nLeast worth asking: %s each\n%s"):format(it.total,
        SG.Money(it.each or 0), SG.Money(MinEach(it, qty)), WhyHere(it)))
    -- quantity
    W.qty:SetText(("%d   |cffaaaaaa%s|r"):format(qty,
        it.total > 1 and ((it.stack > 1 and "one / a stack / all in " or "one to all in ") .. Glyph("PAD1", 15) .. " Post") or ""))
    -- price
    W.price:Show()
    if not (P.editing() and P.editing().boxes == W.price) then W.price:Set(sale.unit or 0) end
    local presetName = "No price yet"
    for _, p in ipairs(PRESETS) do if p.key == sale.preset then presetName = p.label end end
    if sale.touched then presetName = "Your price" end
    -- (the presses that change the price are in the action bar: here, only
    -- where the price came from and Y, which steps through them)
    W.preset:SetText(("%s  %s"):format(presetName, Glyph("PAD4", 12)))
    -- duration
    local names, d = Durations(), Duration()
    for i, chip in ipairs(W.durs) do
        chip:Show()
        chip.text:SetText(names[i])
        if i == d then
            chip.bg:SetColorTexture(GOLD[1] * 0.45, GOLD[2] * 0.45, 0.05, 1)
            chip.text:SetTextColor(1, 0.95, 0.7)
        else
            chip.bg:SetColorTexture(1, 1, 1, 0.07)
            chip.text:SetTextColor(0.75, 0.75, 0.75)
        end
    end
    -- deposit, what you get
    local dep = Deposit(it, qty)
    W.dep:SetText(dep and SG.Money(dep) or "?")
    if sale.unit then
        local total = sale.unit * qty
        W.get:SetText(("%s |cffaaaaaa(%d x %s, less 5%%)|r"):format(SG.Money(math.floor(total * CUT)), qty, SG.Money(sale.unit)))
    else
        W.get:SetText("?")
    end
    local usual, days = IMF.Prices.Usual(it.link)
    W.usual:SetText(usual and (SG.Money(usual) .. ("  |cffaaaaaa%d %s|r"):format(days, days == 1 and "day" or "days")) or "|cffaaaaaanot known yet|r")
    local mine = SG.History and SG.History.Stats(it.id)
    local said = mine and SG.History.Sentence(mine)
    W.sold:SetText(said and said ~= "" and (said:sub(1, 1):upper() .. said:sub(2)) or "|cffaaaaaanot yet (Auctions, Y: your history)|r")
    local hist = IMF.Prices.History(it.link, 14)
    local top = 0
    for _, h in ipairs(hist) do if h and h.low > top then top = h.low end end
    for i, b in ipairs(W.bars) do
        local h = hist[i]
        if h and top > 0 then
            b:SetHeight(math.max(2, 18 * h.low / top))
            b:Show()
        else
            b:Hide()
        end
    end
    local warn, color = Warning(it, sale)
    W.warn:SetText(warn or "")
    if color then W.warn:SetTextColor(color[1], color[2], color[3]) end
    -- what's listed
    local list = sale.listings or {}
    local fit = #W.rows
    local headBottom, rootBottom = W.listHead:GetBottom(), root:GetBottom()
    if IMF.Number(headBottom) and IMF.Number(rootBottom) then
        fit = math.max(1, math.min(fit, math.floor((headBottom - rootBottom - 4) / 20)))
    end
    for i, r in ipairs(W.rows) do
        local l = i <= fit and list[i]
        if l then
            r:Show()
            r.cells[1]:SetText(SG.Money(l.unit))
            r.cells[2]:SetText(tostring(l.count))
            r.cells[3]:SetText(l.ilvl and tostring(l.ilvl) or "")
            r.cells[4]:SetText(l.mine and "|cff59ff73yours|r" or "")
        else
            r:Hide()
        end
    end
    W.empty:SetText(#list == 0 and (sale.searching and "Looking..." or sale.searchedAt and "Nobody lists it now." or "") or "")
    LookSoon(it)
end

---------------------------------------------------------------------------
-- Posting (A, then A in the confirm window: a press, as the game wants)
---------------------------------------------------------------------------
-- { it, qty, unit, d, and for several unstackable ones, which the auction
-- house puts up one after another: batch, done (how many are up), beat }
local posting
local BATCH_QUIET = 10   -- seconds without news before a batch counts as over
local WatchBatch         -- (below, with what the auction house answers)
local Post
Post = function(it)
    if posting and posting.batch then
        return P.Banner("warn", ("Still posting %s: %d of %d are up."):format(posting.it.name, posting.done, posting.qty))
    end
    local sale = Sale(it)
    if not sale.searchedAt and not sale.touched then
        Search(it)
        return P.Banner("warn", "Checking what's listed now first. Press " .. Glyph("PAD1", 15) .. " again once it's in.")
    end
    if not sale.unit then return P.Banner("fail", "Not posted: it has no price yet. Set one first.") end
    local loc = Location(it.bag, it.slot)
    if not (loc and Sellable(loc)) then return P.Banner("fail", "Not posted: that can't be sold here.") end
    local info = C_Container.GetContainerItemInfo(it.bag, it.slot)
    if not info or info.hyperlink ~= it.link then return P.Banner("fail", "Not posted: it moved in your bags. Try again.") end
    local qty = Qty(it, sale)
    local commodity = Commodity(loc)
    -- (a stack of something that isn't a commodity: only the one it's in;
    -- several unstackable ones: the auction house takes the rest from your
    -- other slots by itself)
    if not commodity and it.stack > 1 then qty = math.min(qty, info.stackCount or 1) end
    if not commodity then
        M.Note(("post item %d: %d of %d carried, takes %s"):format(it.id, qty, it.total, tostring(Most(it))))
    end
    -- (the price is for each, as in the game's own sell window)
    local d = Duration()
    local ok, needs
    if sale.confirm then
        if commodity then ok = pcall(C_AuctionHouse.ConfirmPostCommodity, loc, d, qty, sale.unit)
        else ok = pcall(C_AuctionHouse.ConfirmPostItem, loc, d, qty, nil, sale.unit) end
        sale.confirm = nil
    elseif commodity then
        ok, needs = pcall(C_AuctionHouse.PostCommodity, loc, d, qty, sale.unit)
    else
        ok, needs = pcall(C_AuctionHouse.PostItem, loc, d, qty, nil, sale.unit)
    end
    if not ok then return P.Banner("fail", "Not posted: the auction house didn't take it. Try again.") end
    if needs then
        sale.confirm = true
        return P.Confirm({ icon = it.icon, name = it.name, color = QualityColor(it.quality), okText = "Post anyway", ready = true,
            lines = { { "Price each", SG.Money(sale.unit) } },
            warn = "The auction house finds this an unusual price for it.", warnColor = { 1, 0.4, 0.35 },
            onOK = function() Post(it) end, onCancel = function() sale.confirm = nil end })
    end
    posting = { it = it, qty = qty, unit = sale.unit, d = d }
    if not commodity and it.stack == 1 and qty > 1 then
        posting.batch, posting.done, posting.created, posting.beat = true, 0, 0, 0
        WatchBatch(posting)
    end
    P.Banner("info", ("Posting %s%s..."):format(qty > 1 and (qty .. " x ") or "", it.name))
end

-- The confirm window for a post: what goes up, at what, for how long, and
-- what you get; waits for the live listings when they aren't in yet
local function PostLines(it, sale)
    local qty = Qty(it, sale)
    local dep = Deposit(it, qty)
    local lines = {
        { "Quantity", qty == Most(it) and qty < it.total and ("%d of %d (the most at once)"):format(qty, it.total) or tostring(qty) },
        { "Price each", sale.unit and SG.Money(sale.unit) or "?" },
        { "Duration", Durations()[Duration()] },
        { "Deposit", dep and SG.Money(dep) or "?" },
        { "You get", sale.unit and SG.Money(math.floor(sale.unit * qty * CUT)) or "?", { 0.4, 1, 0.5 } },
    }
    local others = Lowest(sale)
    if others then table.insert(lines, 3, { "Lowest listed", SG.Money(others), { 0.75, 0.75, 0.75 } }) end
    return lines
end
-- (the quantity's steps: one, a stack, all; one at a time for what doesn't
-- stack)
local function QtyStep(it, sale, dir)
    if it.stack == 1 then
        sale.qty = math.max(1, math.min(Most(it), Qty(it, sale) + dir))
        return
    end
    local steps = { 1 }
    for _, n in ipairs({ math.min(it.stack, it.total), it.total }) do
        if n > steps[#steps] then steps[#steps + 1] = n end
    end
    local at = 1
    for i, n in ipairs(steps) do if n <= Qty(it, sale) then at = i end end
    sale.qty = steps[math.max(1, math.min(#steps, at + dir))]
end

local function OpenPost(it)
    local sale = Sale(it)
    local function show(o)
        local warn, color = Warning(it, sale)
        o.lines, o.warn, o.warnColor = PostLines(it, sale), warn, color
        o.ready = sale.unit ~= nil and (sale.searchedAt ~= nil or sale.touched)
        return o
    end
    local o
    -- (the window's own keys: left / right the quantity, LT / RT the duration)
    local function changed() sale.confirm = nil; P.ConfirmUpdate(show(o)); P.Render() end
    local keys = {
        left = function() QtyStep(it, sale, -1); changed() end,
        right = function() QtyStep(it, sale, 1); changed() end,
        groupPrev = function() S().duration = math.max(1, Duration() - 1); changed() end,
        groupNext = function() S().duration = math.min(3, Duration() + 1); changed() end,
    }
    o = show({ icon = it.icon, name = it.name, color = QualityColor(it.quality), okText = "Post",
        wait = "Checking what's listed now...", onOK = function() Post(it) end, keys = keys,
        hint = ("%s%s quantity   %s%s duration"):format(Glyph("PADDLEFT", 12), Glyph("PADDRIGHT", 12),
            Glyph("PADLTRIGGER", 12), Glyph("PADRTRIGGER", 12)) })
    P.Confirm(o)
    if not sale.searchedAt and not sale.touched then
        sale.waiting = function() if P.Confirming() == o then P.ConfirmUpdate(show(o)) end end
        Search(it)
    end
end

-- Post an item from your bags (the Auctions tab's relist): the Post window
-- for it, priced fresh from what's listed now. The same piece of gear by
-- its link, else any stack of the item; false when it isn't in your bags.
function T.PostFromBags(id, link)
    local found
    for _, it in ipairs(Items()) do
        if link and (it.link == link or it.key == ItemMark(link)) then found = it break end
        if it.id == id and not found then found = it end
    end
    if not found then return false end
    sales[found.key] = nil
    OpenPost(found)
    return true
end

-- (a post's end, for the other tabs: fn(itemID, ok))
local onPosted = {}
function T.OnPosted(fn) onPosted[#onPosted + 1] = fn end

-- (n went up: all of it, or part of a batch that stopped)
local function Posted(p, n)
    posting = nil
    SetLastPrice(p.it.id, p.unit)
    if SG.History then SG.History.Posted(p.it.id, p.unit, n) end
    sales[p.it.key] = nil
    local count = n < p.qty and ("%d of %d x "):format(n, p.qty) or n > 1 and (n .. " x ") or ""
    local text = ("Posted %s%s at %s each, for %s."):format(count, p.it.name, SG.Money(p.unit), Durations()[p.d])
    if n < p.qty then text = text .. " The auction house stopped there: post the rest again." end
    P.Banner(n < p.qty and "warn" or "ok", text)
    IMF.Print(text)
    for _, fn in ipairs(onPosted) do pcall(fn, p.it.id, true) end
    C_Timer.After(0.5, function() if P.Current() == T then P.Render() end end)
end

-- (a batch the auction house goes quiet on doesn't hold up the next post)
WatchBatch = function(p)
    p.beat = p.beat + 1
    local beat = p.beat
    C_Timer.After(BATCH_QUIET, function()
        if posting ~= p or p.beat ~= beat then return end
        M.Note(("post: quiet at %d of %d"):format(p.done, p.qty))
        if p.done > 0 then return Posted(p, p.done) end
        posting = nil
        P.Banner("warn", ("No answer about %s: look in Auctions before posting again."):format(p.it.name))
    end)
end

-- Several unstackable ones: the auction house says so for each that's up
-- (AUCTION_HOUSE_AUCTION_CREATED) and counts them (AUCTION_MULTISELL_UPDATE:
-- how many, of how many). Whichever is further is right.
local function BatchNews(p, event, count, total)
    if event == "AUCTION_HOUSE_AUCTION_CREATED" then p.created = p.created + 1
    elseif event == "AUCTION_MULTISELL_UPDATE" then
        M.Note(("post: %s of %s up"):format(tostring(count), tostring(total)))
        if IMF.Number(count) then p.done = math.max(p.done, count) end
    elseif event == "AUCTION_MULTISELL_FAILURE" or event == "AUCTION_HOUSE_POST_ERROR" or event == "AUCTION_HOUSE_SHOW_ERROR" then
        if p.done > 0 then return Posted(p, p.done) end
        posting = nil
        return P.Banner("fail", ("Not posted: the auction house refused %s."):format(p.it.name))
    else return end
    p.done = math.min(p.qty, math.max(p.done, p.created))
    if p.done >= p.qty then return Posted(p, p.qty) end
    WatchBatch(p)
    if p.done > 0 then P.Banner("info", ("Posting %s: %d of %d..."):format(p.it.name, p.done, p.qty)) end
end

M.Listen(function(event, ...)
    if not posting then return end
    if posting.batch then return BatchNews(posting, event, ...) end
    if event == "AUCTION_HOUSE_AUCTION_CREATED" then
        Posted(posting, posting.qty)
    elseif event == "AUCTION_HOUSE_POST_ERROR" or event == "AUCTION_HOUSE_SHOW_ERROR" then
        local p = posting
        posting = nil
        P.Banner("fail", ("Not posted: the auction house refused %s."):format(p.it.name))
    end
end)

---------------------------------------------------------------------------
-- The pad
---------------------------------------------------------------------------
-- (a price's step: about 1-10% of it, in a round coin)
local function Step(price)
    local step = 1
    while step * 100 <= price do step = step * 10 end
    return step
end

function T.Act(row, action, repeats)
    local s = S()
    if action == "R3" then
        local ok, why = SG.Market.FullScan(function(n)
            P.Banner("ok", ("Prices read: %d listings."):format(n))
        end)
        return P.Banner(ok and "info" or "warn", ok and "Reading every listing's price..." or why)
    end
    local it = row and row.item
    if not it then return end
    local sale = Sale(it)
    if action == "X" then
        -- (the price in the boxes, with the pad or the keyboard)
        P.EditMoney(W.price, sale.unit or 0, {
            done = function(v) sale.unit, sale.touched, sale.confirm = math.max(1, v), true, nil end,
        })
    elseif action == "A" or action == "hold" then
        OpenPost(it)
    elseif action == "left" or action == "right" then
        if not sale.unit then return end
        local mult = (repeats or 0) > 20 and 10 or (repeats or 0) > 8 and 5 or 1
        local step = Step(sale.unit) * mult
        sale.unit = Round(math.max(1, sale.unit + (action == "right" and step or -step)))
        sale.touched, sale.confirm = true, nil
    elseif action == "Y" then
        local prices = PresetPrices(it, sale)
        local have = {}
        for _, p in ipairs(PRESETS) do if prices[p.key] then have[#have + 1] = p.key end end
        if #have == 0 then return P.Message("No price known for it yet.") end
        local at = 0
        for i, k in ipairs(have) do if k == sale.preset then at = i end end
        sale.touched = false
        sale.chosen = have[at % #have + 1]
        ApplyPreset(it, sale, sale.chosen)
        sale.confirm = nil
    end
end

function T.Shown()
    wipe(sales)
    placesAt = nil
end

local function Ago(sec)
    if sec < 3600 then return math.max(1, math.floor(sec / 60)) .. " min" end
    if sec < 86400 then return math.floor(sec / 3600) .. " h" end
    return math.floor(sec / 86400) .. " days"
end

function T.Status()
    local known, last = IMF.Prices.Count()
    local full = SG.Market.full
    if full and full.state == "reading" then return ("Reading prices: %d / %d"):format(full.done, full.total) end
    if full and full.state == "asking" then return "Asking for every listing..." end
    local wait = SG.Market.FullScanWait()
    return ("%d prices known%s%s"):format(known, last and (" · full scan " .. Ago(time() - last) .. " ago") or "",
        wait > 0 and (" · next full scan in " .. math.ceil(wait / 60) .. " min") or "")
end

function T.Legend()
    local H = P.Hint
    return { H({ "PAD1" }, "Post...", "A"), H({ "PAD3" }, "Set price", "X"), H({ "PAD4" }, "Preset", "Y"),
        H({ "PADDLEFT" }, "Price", "left"), H({ "PADDRIGHT" }, "Price", "right"),
        H({ "PADLTRIGGER" }, "Page", "groupPrev"), H({ "PADRTRIGGER" }, "Page", "groupNext"),
        H({ "PADBACK" }, "Tooltip", "BACK"), H({ "PADRSTICK" }, "Scan", "R3"), H({ "PAD2" }, "Back", "B") }
end

-- What's in your bags and not on the list, and why (and what the game
-- hasn't told us about yet): for /imf signet bags
function T.Missing()
    local skipped = {}
    Items(skipped)
    local verdict = IMF.Use("verdict")
    local judged = {}
    for _, e in ipairs(verdict and verdict.Bags() or {}) do judged[e.bag .. ":" .. e.slot] = true end
    for _, bag in ipairs(IMF.BagIDs()) do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.hyperlink and not judged[bag .. ":" .. slot] then
                skipped[#skipped + 1] = { link = info.hyperlink, bag = bag, slot = slot,
                    why = IMF.InCombat() and "in a fight" or "item info still loading" }
            end
        end
    end
    return skipped
end

-- (a list drawn before the game knew an item: again once it does)
local infoWait = false
local ev = CreateFrame("Frame")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
ev:SetScript("OnEvent", function(_, event)
    if not (P.Current() == T and P.frame:IsShown()) then return end
    if event ~= "GET_ITEM_INFO_RECEIVED" then return P.Render() end
    if infoWait then return end
    infoWait = true
    C_Timer.After(0.3, function()
        infoWait = false
        if P.Current() == T and P.frame:IsShown() then P.Render() end
    end)
end)

P.Tab(T)
