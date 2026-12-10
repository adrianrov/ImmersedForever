-- Signet's Upgrades tab: gear on the auction house that beats what the
-- profile wears (you by default; an alt; a character you describe), within
-- the budget, scored by the core (IMF.Items: its Gear scoring page).
--   One search: the profile's armour type, cloaks, jewellery and held items,
--   its shields and relic, the weapons its class learns; from a few levels
--   below it (levelsBelow) up to its level.
--   In each slot: the Top pick (the biggest gain within the budget), the
--   Best deal (the most gain for each gold), and, dimmed, the strongest
--   beyond the budget (what to save for).
--   By slot (the default) or all together, sorted by gain, gain a gold or
--   price (X).
--   A on a row: its cheapest listing, looked up; A held: bought (the price
--   checked again first, never above your money or your limit).
local IMF = ImmersedForever
local SG = IMF.Signet
local U = IMF.Items
local M, P = SG.Market, SG.Panel
local T = { name = "Upgrades", profile = true }
SG.Upgrades = T

local GOLD = 10000
local SLOT_ORDER = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 13, 16, 17, 18 }
local SLOT_NAMES = { [1] = "Head", [2] = "Neck", [3] = "Shoulders", [15] = "Back", [5] = "Chest", [9] = "Wrists",
    [10] = "Hands", [6] = "Waist", [7] = "Legs", [8] = "Feet", [11] = "Rings", [13] = "Trinkets",
    [16] = "Main hand", [17] = "Off hand", [18] = "Ranged" }
local GROUP = { [12] = 11, [14] = 13 }
local GREY, RED = { 0.7, 0.7, 0.7 }, { 1, 0.4, 0.3 }
T.SLOT_NAMES = SLOT_NAMES

local scans = {}      -- profile key -> { results = {...}, at = time, done, count }
local bought = {}     -- profile key -> { [group] = name }
local listing = {}    -- key string -> { auctionID, buyout, link, at }

local function Pct(x) return ("%d%%"):format(math.floor(x * 100 + 0.5)) end

---------------------------------------------------------------------------
-- The search
---------------------------------------------------------------------------
local function Filters(p)
    local f = {}
    local function add(classID, sub, inv) f[#f + 1] = { classID = classID, subClassID = sub, inventoryType = inv } end
    local main = U.MainArmor(p.level, p)
    if main then add(4, main) end
    if main ~= 1 then add(4, 1, 16) end         -- (cloaks: cloth for everyone)
    add(4, 0)                                    -- (necks, rings, trinkets, held items)
    if U.Shields(p.class) then add(4, 6) end
    local relic = U.Relic(p.class)
    if relic then add(4, relic) end
    local weapons = U.Weapons(p.class)
    if weapons then
        for sub in pairs(weapons) do add(2, sub) end
    else
        add(2)
    end
    return f
end

local function ItemData(link)
    local get = C_Item and C_Item.GetItemInfo or _G.GetItemInfo
    local ok, name, _, quality, _, _, _, _, _, _, icon = pcall(get, link)
    if ok and name then return name, quality, icon end
end

local pending = false
local function Rescore(key)
    local sc = scans[key]
    if not sc then return end
    local p
    for _, pr in ipairs(SG.Profiles()) do if pr.profile.key == key then p = pr.profile end end
    if not p then return end
    local margin = (IMF.DB("items").margin or 0) / 100
    local out, waiting = {}, false
    for _, r in ipairs(sc.raw or {}) do
        local link = r.link
        local gain, at, empty, a, b = U.Gain(link, p)
        if gain == nil and IMF.ItemInfo(link) == nil then
            waiting = true
            if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, r.key.itemID) end
        elseif gain and a and b and (empty or (a - b > 0 and gain > margin)) then
            local name, quality, icon = ItemData(link)
            out[#out + 1] = { key = r.key, ks = M.KeyString(r.key), link = link, price = r.price, gain = gain,
                at = GROUP[at] or at, empty = empty, a = a, b = b, points = a - b,
                name = name or ("item " .. r.key.itemID), quality = quality, icon = icon }
        end
    end
    sc.results = out
    sc.waiting = waiting
end

function T.Scan()
    if not M.IsOpen() then return end
    local pr = SG.Profile()
    local p = pr.profile
    local key = p.key
    M.Clear("browse")
    scans[key] = { raw = {}, results = {}, at = GetTime(), done = false }
    local s = IMF.DB("signet")
    local query = {
        searchString = "", sorts = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } },
        minLevel = math.max(0, (p.level or 1) - (s.levelsBelow or 15)), maxLevel = p.level or 0,
        itemClassFilters = Filters(p), filters = {},
    }
    -- (the qualities to include: the game's window always sends these, and
    -- without them the server matches nothing)
    local F = Enum.AuctionHouseFilter or {}
    for _, q in ipairs({ "PoorQuality", "CommonQuality", "UncommonQuality", "RareQuality", "EpicQuality", "LegendaryQuality" }) do
        if F[q] then query.filters[#query.filters + 1] = F[q] end
    end
    if p.me and F.UsableOnly then query.filters[#query.filters + 1] = F.UsableOnly end
    T.lastQuery = query
    P.Message("Searching the auction house...")
    M.Ask({ kind = "browse", query = query, cap = 2000 }, function(results)
        local sc = scans[key]
        if not sc then return end
        for _, r in ipairs(results) do
            r.link = M.KeyLink(r.key)
            sc.raw[#sc.raw + 1] = r
        end
        sc.done, sc.count, sc.at = true, #results, GetTime()
        Rescore(key)
        P.Message(#results == 0 and "The auction house found nothing for this character's search." or nil)
        P.Render()
    end)
end

-- (the game has an item's data now: scored again, once things settle)
local loader = CreateFrame("Frame")
loader:RegisterEvent("GET_ITEM_INFO_RECEIVED")
loader:SetScript("OnEvent", function()
    if pending then return end
    local key = SG.Profile().profile.key
    local sc = scans[key]
    if not (sc and sc.waiting) then return end
    pending = true
    C_Timer.After(0.5, function()
        pending = false
        Rescore(key)
        if P.Current() == T then P.Render() end
    end)
end)

---------------------------------------------------------------------------
-- The picks
---------------------------------------------------------------------------
local function Groups(results, budget)
    local groups = {}
    for _, c in ipairs(results) do
        local g = groups[c.at]
        if not g then g = { within = {}, beyond = {} }; groups[c.at] = g end
        c.top, c.deal = nil, nil
        if not budget or c.price <= budget then g.within[#g.within + 1] = c else g.beyond[#g.beyond + 1] = c end
    end
    for _, g in pairs(groups) do
        table.sort(g.within, function(x, y)
            if x.a ~= y.a then return x.a > y.a end
            return x.price < y.price
        end)
        local top = g.within[1]
        if top then top.top = true end
        local deal, best
        for _, c in ipairs(g.within) do
            local per = c.points / math.max(1, c.price / GOLD)
            if not best or per > best then deal, best = c, per end
        end
        if deal then deal.deal = true end
        g.dealC = deal
        local stronger
        for _, c in ipairs(g.beyond) do
            if (not top or c.a > top.a) and (not stronger or c.a > stronger.a) then stronger = c end
        end
        g.stronger = stronger
    end
    return groups
end

local function Worn(p, slot)
    local names = {}
    for _, s in ipairs(slot == 11 and { 11, 12 } or slot == 13 and { 13, 14 } or { slot }) do
        local link = U.Gear(p, s)
        local name = link and ItemData(link)
        if name then names[#names + 1] = name end
    end
    if #names == 0 then return p.me and "nothing worn" or (p.gear and next(p.gear) and "nothing worn" or "gear unknown") end
    return "wearing " .. table.concat(names, ", ")
end

local function QualityColor(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if c then return { c.r, c.g, c.b } end
    return { 1, 1, 1 }
end

local function ItemRow(c, slotName)
    local per = (not c.empty and c.price > 0) and (c.gain * 100) / (c.price / GOLD) or nil
    return {
        kind = "item", text = c.name, color = QualityColor(c.quality), icon = c.icon, link = c.link,
        right = c.empty and "New" or ("+" .. Pct(c.gain)),
        sub = slotName, top = c.top, deal = c.deal,
        subRight = SG.Money(c.price) .. (per and (" · " .. ("%.1f%% a gold"):format(per)) or ""),
        hold = true, cand = c,
    }
end

function T.Rows()
    local pr = SG.Profile()
    local key = pr.profile.key
    local sc = scans[key]
    local s = IMF.DB("signet")
    if not sc then
        return { { kind = "note", text = M.IsOpen() and "Press R3 to search the auction house." or "Open the auction house." } }
    end
    local budget = SG.Budget()
    local groups = Groups(sc.results, budget)
    local rows = {}
    local done = bought[key] or {}
    if s.view == "all" then
        local all = {}
        for _, g in pairs(groups) do for _, c in ipairs(g.within) do all[#all + 1] = c end end
        local by = s.sort
        table.sort(all, function(x, y)
            if by == "price" then return x.price < y.price end
            local vx = by == "pergold" and x.points / math.max(1, x.price / GOLD) or (x.empty and 99 or x.gain)
            local vy = by == "pergold" and y.points / math.max(1, y.price / GOLD) or (y.empty and 99 or y.gain)
            if vx ~= vy then return vx > vy end
            return x.price < y.price
        end)
        for _, c in ipairs(all) do rows[#rows + 1] = ItemRow(c, SLOT_NAMES[c.at]) end
        if #all == 0 then rows[1] = { kind = "note", text = sc.done and "Nothing better within your budget." or "" } end
        return rows
    end
    for _, slot in ipairs(SLOT_ORDER) do
        local g = groups[slot]
        local any = g and (#g.within > 0 or g.stronger)
        if any or not s.hideEmpty then
            rows[#rows + 1] = { kind = "header", text = SLOT_NAMES[slot], right = "", sub = Worn(pr.profile, slot) }
            if done[slot] then
                rows[#rows + 1] = { kind = "note", text = "Bought " .. done[slot] .. ": it's in your mailbox.", dim = true }
            end
            local shown = 0
            local dealShown = false
            for _, c in ipairs(g and g.within or {}) do
                if shown < (s.perSlot or 3) then
                    rows[#rows + 1] = ItemRow(c)
                    shown = shown + 1
                    if c.deal then dealShown = true end
                end
            end
            if g and g.dealC and not dealShown then rows[#rows + 1] = ItemRow(g.dealC) end
            if not (g and #g.within > 0) then
                rows[#rows + 1] = { kind = "note", text = sc.done and "Nothing better within your budget." or "...", dim = true }
            end
            if s.beyond and g and g.stronger then
                local c = g.stronger
                rows[#rows + 1] = { kind = "item", text = "Beyond your budget: " .. c.name, color = GREY, icon = c.icon,
                    link = c.link, right = c.empty and "New" or ("+" .. Pct(c.gain)), subRight = SG.Money(c.price),
                    dim = true, cand = c }
            end
        end
    end
    return rows
end

---------------------------------------------------------------------------
-- A listing, and buying it
---------------------------------------------------------------------------
local function Look(c, after)
    P.Message("Looking up the cheapest listing...")
    M.Ask({ kind = "search", key = c.key, cap = 20 }, function(results)
        local best
        for _, r in ipairs(results) do
            if IMF.Number(r.buyout) and r.buyout > 0 and not r.mine and (not best or r.buyout < best.buyout) then best = r end
        end
        if not best then
            listing[c.ks] = nil
            P.Message("No one sells it for a buyout now.")
            return
        end
        listing[c.ks] = { auctionID = best.auctionID, buyout = best.buyout, link = best.link, at = GetTime() }
        if best.link then c.link = best.link end
        c.price = best.buyout
        P.Message(("Cheapest: %s. Hold %s to buy."):format(SG.Money(best.buyout), IMF.Glyphs.Markup("PAD1", 16)))
        if after then after() end
    end)
end

local function Buy(c)
    local l = listing[c.ks]
    if not l or GetTime() - l.at > 60 then
        return Look(c)
    end
    -- (still the listing the server last told us of, at that price)
    local r = M.Listing(c.key, l.auctionID)
    if not r or r.buyoutAmount ~= l.buyout then
        listing[c.ks] = nil
        return Look(c)
    end
    local budget = SG.Budget()
    if l.buyout > (GetMoney() or 0) then return P.Message("You don't have enough money for it.") end
    if budget and l.buyout > budget then return P.Message("It's above your budget.") end
    local ok = pcall(C_AuctionHouse.PlaceBid, l.auctionID, l.buyout)
    if not ok then return P.Message("The auction house didn't take it. Try again.") end
    T.buying = { c = c, auctionID = l.auctionID, key = SG.Profile().profile.key }
    P.Message("Buying...")
end

M.Listen(function(event, arg)
    if event == "AUCTION_HOUSE_PURCHASE_COMPLETED" and T.buying then
        local b = T.buying
        T.buying = nil
        listing[b.c.ks] = nil
        local sc = scans[b.key]
        if sc then
            for i = #sc.results, 1, -1 do if sc.results[i] == b.c then table.remove(sc.results, i) end end
        end
        bought[b.key] = bought[b.key] or {}
        bought[b.key][b.c.at] = b.c.name
        PlaySound(SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND or 120)
        IMF.Print(("Bought %s for %s. It's in your mailbox."):format(b.c.link or b.c.name, SG.Money(b.c.price)))
        P.Message("Bought " .. b.c.name .. ".")
    elseif event == "AUCTION_HOUSE_SHOW_ERROR" and T.buying then
        T.buying = nil
        P.Message("The auction house said no (it may be gone). Searching again helps.")
    end
end)

---------------------------------------------------------------------------
-- The tab
---------------------------------------------------------------------------
local VIEWS = { { "slots", "gain" }, { "all", "gain" }, { "all", "pergold" }, { "all", "price" } }
local VIEW_NAMES = { slots = "By slot", gain = "All: biggest gain", pergold = "All: gain a gold", price = "All: price" }

function T.Act(row, action)
    local s = IMF.DB("signet")
    if action == "X" then
        local i = 1
        for n, v in ipairs(VIEWS) do if v[1] == s.view and (v[1] == "slots" or v[2] == s.sort) then i = n end end
        local v = VIEWS[i % #VIEWS + 1]
        s.view, s.sort = v[1], v[2]
        P.Message(v[1] == "slots" and VIEW_NAMES.slots or VIEW_NAMES[v[2]])
    elseif action == "R3" then
        T.Scan()
    elseif row and row.cand and action == "A" then
        Look(row.cand)
    elseif row and row.cand and action == "hold" then
        if row.dim then return P.Message("It's beyond your budget.") end
        Buy(row.cand)
    end
end

function T.Shown()
    local key = SG.Profile().profile.key
    local sc = scans[key]
    if IMF.DB("signet").autoScan and M.IsOpen() and (not sc or GetTime() - sc.at > 600) then T.Scan() end
end
T.ProfileChanged = T.Shown
function T.BudgetChanged() end

function T.Status()
    local sc = scans[SG.Profile().profile.key]
    if not sc then return "" end
    if not sc.done then return "Searching..." end
    local mins = math.floor((GetTime() - sc.at) / 60)
    return ("%d upgrades among %d items · searched %s"):format(#sc.results, sc.count or 0,
        mins < 1 and "just now" or (mins .. " min ago")) .. (sc.waiting and " · loading item data..." or "")
end

function T.Legend()
    local G = function(k) return IMF.Glyphs.Markup(k, 18) end
    local s = IMF.DB("signet")
    return ("%s Cheapest listing   %s held: Buy   %s %s   %s%s Slot   %s Search again   %s Close"):format(
        G("PAD1"), G("PAD1"), G("PAD3"), s.view == "slots" and "All together" or "View", G("PADLTRIGGER"),
        G("PADRTRIGGER"), G("PADRSTICK"), G("PAD2"))
end

P.Tab(T)
