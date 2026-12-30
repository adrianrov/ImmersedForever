-- Signet's Buy tab: the game's own Buy tab (search by name or category,
-- filters, every listing, buyout or bid, favourites) made for the pad.
-- Three steps, B going back one:
--   Search     a name (X: the box takes the keyboard; on the Deck, Steam + X
--              brings up its keyboard), your favourites, your recent
--              searches, and the game's categories (right / left open and
--              close one; A searches it)
--   Results    what's for sale, each item's lowest price; A opens one
--   Listings   that item's auctions: A buys one out, X bids (the bid set
--              with the pad); a commodity: left / right how many, A buys
--              that many at the cheapest prices
-- L3 the filters (rarity, levels, usable only, exact name, the order),
-- R3 searches again, Y the budget (as on Upgrades and Consumables), View
-- the item's tooltip. Every purchase asks first (the confirm window) and
-- ends in a banner: bought, refused (and why), or no answer.
local IMF = ImmersedForever
local SG = IMF.Signet
local M, P = SG.Market, SG.Panel
local T = { name = "Buy", tipKey = "buyTooltip", keys = { left = true, right = true } }
SG.Buy = T

IMF.RegisterDefaults({
    signet = {
        buyRecent = {}, buyRarity = 0, buyMinLevel = 0, buyMaxLevel = 0, buyUsable = false, buyExact = false,
        buySort = "price", buyIn = 0,
    },
})

local AH = C_AuctionHouse
local TAG = "buy"
local RECENT = 8
local GREY = { 0.7, 0.7, 0.7 }
local GOLD = { 1, 0.82, 0.2 }
local function S() return IMF.DB("signet") end
local function Glyph(key, text) return IMF.Glyphs.Markup(key, text or 15) end
local function Tick() PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115) end

local view = "search"   -- "search" | "results" | "listings"
local search            -- { text, cat = { name, path }, favorites, results, done, at, stale }
local item              -- { key, name, icon, quality, link, commodity, results, done, at }
local open = {}         -- category path string -> true: opened on the Search step
local qtyOf = {}        -- itemID -> how many of a commodity
local backFocus         -- the result to come back to from its listings

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------
local function KeyInfo(key)
    if not (AH and AH.GetItemKeyInfo) then return nil end
    local ok, info = pcall(AH.GetItemKeyInfo, key)
    return ok and type(info) == "table" and info or nil
end

local function ItemData(itemID)
    local get = C_Item and C_Item.GetItemInfo or _G.GetItemInfo
    if not get then return nil end
    local ok, name, link, quality, ilvl, minLevel, _, subType, stack, equipLoc, icon, _, classID, subclassID = pcall(get, itemID)
    if not ok or not name then return nil end
    return { name = name, link = link, quality = quality, level = minLevel or 0, stack = stack or 1, icon = icon,
        subType = subType, equipLoc = equipLoc, classID = classID, subclassID = subclassID,
        ilvl = IMF.Number(ilvl) and ilvl or nil }
end

-- A bag's slots, from its tooltip ("16 Slot Bag"), by item: nil if unknown
local slotsOf = {}
local function Slots(itemID)
    if slotsOf[itemID] ~= nil then return slotsOf[itemID] or nil end
    -- (the game's tooltip data, else a hidden tooltip read: Forever may lack the first)
    local lines = IMF.Items.TipLines and IMF.Items.TipLines(itemID)
    if not lines then return nil end
    local pattern = type(_G.CONTAINER_SLOTS) == "string" and _G.CONTAINER_SLOTS:gsub("%%d", "(%%d+)"):gsub("%%s", ".+")
        or "(%d+) Slot"
    for _, l in ipairs(lines) do
        local n = l:match(pattern) or l:match("(%d+) Slot")
        if n then slotsOf[itemID] = tonumber(n) return slotsOf[itemID] end
    end
    -- (the tooltip may still be loading: asked again next time while it is)
    if #lines > 1 then slotsOf[itemID] = false end
    return nil
end
T.Slots = Slots

-- What kind of item it is, in a few words: "16-slot Herb Bag", "Leather
-- Chest", "One-Handed Swords", "Cloth"
local function Kind(d)
    if not d then return nil end
    local sub = type(d.subType) == "string" and d.subType ~= "" and d.subType or nil
    if d.classID == 1 then
        local n = d.itemID and Slots(d.itemID)
        if n then return n .. "-slot " .. (sub or "bag") end
        return sub
    end
    if d.classID == 4 and type(d.equipLoc) == "string" and d.equipLoc ~= "" then
        local where = _G[d.equipLoc]
        if type(where) == "string" and where ~= "" then
            -- (cloth, leather...: with the slot; else the slot alone)
            if sub and d.subclassID and d.subclassID >= 1 and d.subclassID <= 4 then return sub .. " " .. where end
            return where
        end
    end
    return sub
end
T.Kind = Kind

local function QualityColor(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if c then return { c.r, c.g, c.b } end
    return { 1, 1, 1 }
end

-- What's known of a browse result: { key, itemID, name, icon, quality,
-- level, link, commodity, price, available }
local function Describe(r)
    local id = r.key and r.key.itemID
    local info = r.key and KeyInfo(r.key)
    local d = id and ItemData(id)
    local link = d and d.link
    if r.key and (r.key.itemSuffix or 0) ~= 0 then link = M.KeyLink(r.key) end
    local commodity = info and info.isCommodity
    if commodity == nil and d then commodity = (d.stack or 1) > 1 end
    if d then d.itemID = id end
    local c = { key = r.key, itemID = id, name = (info and info.itemName) or (d and d.name),
        icon = (info and info.iconFileID) or (d and d.icon), quality = (info and info.quality) or (d and d.quality),
        level = d and d.level or 0, link = link, commodity = commodity and true or false,
        price = r.price, available = r.quantity, kind = Kind(d),
        classID = d and d.classID, subType = d and d.subType, ilvl = d and d.ilvl }
    if d and d.classID == 1 then c.slots = Slots(id) end
    if d and (d.classID == 2 or d.classID == 4) then
        local where = type(d.equipLoc) == "string" and d.equipLoc ~= "" and _G[d.equipLoc]
        c.where = type(where) == "string" and where or nil
        if d.classID == 2 and link then
            local get = C_Item and C_Item.GetItemStats or _G.GetItemStats
            local ok, stats = false, nil
            if get then ok, stats = pcall(get, link) end
            local dps = ok and type(stats) == "table" and stats.ITEM_MOD_DAMAGE_PER_SECOND_SHORT
            c.dps = IMF.Number(dps) and dps or nil
        end
    end
    return c
end

-- (gear: how much better than what the profile wears, Upgrades' way;
-- nil when it can't wear it, false while it loads)
local function Upgrade(c)
    if not (c.link and (c.classID == 2 or c.classID == 4) and IMF.Items.Gain) then return nil end
    local ok, pr = pcall(SG.Profile)
    local p = ok and pr and pr.profile or nil
    local okG, gain = pcall(IMF.Items.Gain, c.link, p)
    if not okG then return nil end
    return gain
end
T.Upgrade = Upgrade

---------------------------------------------------------------------------
-- The categories: the game's (its AuctionCategories, read, never changed),
-- else the item classes
---------------------------------------------------------------------------
local function Categories()
    local cats = _G.AuctionCategories
    if type(cats) == "table" and #cats > 0 then return cats end
    local out = {}
    for _, id in ipairs({ 2, 4, 1, 0, 7, 9, 3, 15, 12 }) do
        local name = C_Item and C_Item.GetItemClassInfo and C_Item.GetItemClassInfo(id)
        if type(name) == "string" then out[#out + 1] = { name = name, filters = { { classID = id } } } end
    end
    return out
end

-- A category's subcategories: the game's, else (a whole item class, as
-- Containers is here) one for each of its subclasses: bags for herbs,
-- for enchanting... Made by us, kept beside the game's (never added to it).
local made = setmetatable({}, { __mode = "k" })
local function Subs(cat)
    if type(cat.subCategories) == "table" and #cat.subCategories > 0 then return cat.subCategories end
    if made[cat] ~= nil then return made[cat] or nil end
    local f = type(cat.filters) == "table" and #cat.filters == 1 and cat.filters[1]
    local info = C_Item and C_Item.GetItemSubClassInfo or _G.GetItemSubClassInfo
    local out = {}
    if type(f) == "table" and type(f.classID) == "number" and f.subClassID == nil and f.inventoryType == nil and info then
        for sub = 0, 31 do
            local ok, name = pcall(info, f.classID, sub)
            if ok and type(name) == "string" and name ~= "" then
                out[#out + 1] = { name = name, filters = { { classID = f.classID, subClassID = sub } } }
            end
        end
    end
    made[cat] = #out > 1 and out or false
    return made[cat] or nil
end
T.Subs = Subs

-- (a category from its path of indexes: { name, filters })
local function CategoryAt(path)
    local list, cat, names = Categories(), nil, {}
    for _, i in ipairs(path or {}) do
        cat = list and list[i]
        if type(cat) ~= "table" then return nil end
        names[#names + 1] = cat.name
        list = Subs(cat)
    end
    if not cat then return nil end
    return { name = table.concat(names, " > "), filters = cat.filters, path = path }
end

local function PathKey(path) return table.concat(path, ".") end

---------------------------------------------------------------------------
-- Searching
---------------------------------------------------------------------------
local RARITY = { [0] = "Any", "Common", "Uncommon", "Rare", "Epic" }
local QUALITY_FILTERS = { "PoorQuality", "CommonQuality", "UncommonQuality", "RareQuality", "EpicQuality",
    "LegendaryQuality", "ArtifactQuality" }

local function Query(text, cat)
    local s = S()
    local F = Enum and Enum.AuctionHouseFilter or {}
    local filters = {}
    for i, name in ipairs(QUALITY_FILTERS) do
        if i - 1 >= (s.buyRarity or 0) and F[name] then filters[#filters + 1] = F[name] end
    end
    if s.buyUsable and F.UsableOnly then filters[#filters + 1] = F.UsableOnly end
    if s.buyExact and F.ExactMatch then filters[#filters + 1] = F.ExactMatch end
    return {
        searchString = text or "",
        sorts = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } },
        minLevel = s.buyMinLevel or 0, maxLevel = s.buyMaxLevel or 0,
        itemClassFilters = cat and cat.filters or nil, filters = filters,
    }
end

local function Remember(text, cat)
    local s = S()
    s.buyRecent = s.buyRecent or {}
    local key = (text or "") .. "|" .. (cat and PathKey(cat.path) or "")
    for i = #s.buyRecent, 1, -1 do
        local r = s.buyRecent[i]
        if (r.text or "") .. "|" .. (r.path and PathKey(r.path) or "") == key then table.remove(s.buyRecent, i) end
    end
    table.insert(s.buyRecent, 1, { text = text, path = cat and cat.path or nil })
    while #s.buyRecent > RECENT do table.remove(s.buyRecent) end
end

local function GoTo(v)
    view = v
    P.state.focus, P.state.top, P.state.focusId = 1, 1, nil
end

-- A search: a name, a category (by its path), or the favourites
function T.Search(text, path, favorites)
    if not M.IsOpen() then return P.Banner("warn", "Open the auction house first.") end
    text = text and text:gsub("^%s+", ""):gsub("%s+$", "") or ""
    -- (a name alone: in the category the filters keep it to, if any)
    if not path and text ~= "" and (S().buyIn or 0) > 0 then path = { S().buyIn } end
    local cat = path and CategoryAt(path) or nil
    if text == "" and not cat and not favorites then
        return P.Banner("warn", ("Type a name (%s) or pick a category first."):format(Glyph("PAD3")))
    end
    M.Clear("browse", TAG)
    search = { text = text, cat = cat, favorites = favorites, results = {}, done = false, at = GetTime() }
    if not favorites then Remember(text, cat) end
    local mine = search
    local job = { kind = "browse", tag = TAG, urgent = true, cap = 500 }
    if favorites then job.favorites = true else job.query = Query(text, cat) end
    M.Ask(job, function(results, asked)
        if search ~= mine then return end
        mine.results, mine.done, mine.failed = results or {}, true, asked.failed
        P.Render()
    end)
    GoTo("results")
    P.Render()
end

local function SearchAgain()
    if not search then return P.Banner("info", "Search for something first.") end
    T.Search(search.text, search.cat and search.cat.path, search.favorites)
end

-- An item's listings (expect: some should be for sale, so an empty answer is
-- asked again)
local function Listings(c, expect)
    item = { key = c.key, itemID = c.itemID, name = c.name, icon = c.icon, quality = c.quality, link = c.link,
        commodity = c.commodity, results = {}, done = false, at = GetTime(), level = c.level }
    local mine = item
    M.Clear("search", TAG)
    M.Ask({ kind = "search", tag = TAG, key = c.key, commodity = c.commodity, cap = 200, urgent = true,
        expect = expect, either = true }, function(results, job)
        if item ~= mine then return end
        mine.results, mine.done, mine.at, mine.failed = results or {}, true, GetTime(), job.failed
        mine.commodity = job.commodity
        P.Render()
    end)
end
T.Listings = Listings

local function OpenItem(c)
    if not c.key then return end
    backFocus = P.state.focusId
    Listings(c, (c.available or 0) > 0)
    GoTo("listings")
    Tick()
end

-- What came up empty is asked for again, once the full scan that was in its
-- way is done, or when you come back to the tab
local function Revive(scanned)
    if P.Current() ~= T or not M.IsOpen() then return end
    if view == "listings" and item and item.done and #item.results == 0 and (scanned or item.failed) then
        Listings(item, true)
        P.Render()
    elseif view == "results" and search and search.done and search.failed and #search.results == 0 then
        T.Search(search.text, search.cat and search.cat.path, search.favorites)
    end
end

---------------------------------------------------------------------------
-- The rows
---------------------------------------------------------------------------
local SORTS = { "price", "name", "level", "available", "slots", "upgrade" }
local SORT_NAMES = { price = "Lowest price", name = "Name", level = "Level", available = "Most for sale",
    slots = "Most bag slots", upgrade = "Biggest upgrade" }

local function Sorted(list)
    local by = S().buySort or "price"
    table.sort(list, function(a, b)
        if by == "name" and (a.name or "") ~= (b.name or "") then return (a.name or "~") < (b.name or "~") end
        if by == "level" and a.level ~= b.level then return a.level > b.level end
        if by == "available" and (a.available or 0) ~= (b.available or 0) then return (a.available or 0) > (b.available or 0) end
        if by == "slots" and (a.slots or 0) ~= (b.slots or 0) then return (a.slots or 0) > (b.slots or 0) end
        if by == "upgrade" and (a.gain or -99) ~= (b.gain or -99) then return (a.gain or -99) > (b.gain or -99) end
        if a.price ~= b.price then return (a.price or 0) < (b.price or 0) end
        return (a.name or "~") < (b.name or "~")
    end)
    return list
end

local function Over(price)
    local budget = SG.Budget()
    return price and ((budget and price > budget) or price > (GetMoney() or 0)) or false
end

local function SearchRows()
    local s = S()
    -- (the other ways to shop first, each a page of this tab)
    local rows = { { kind = "header", text = "Shop" } }
    for _, r in ipairs(P.PageRows(T)) do rows[#rows + 1] = r end
    rows[#rows + 1] = { kind = "header", text = "Search" }
    rows[#rows + 1] = { kind = "option", id = "name", text = "Search by name",
        right = ("%s Type a name"):format(Glyph("PAD3", 14)), act = "type" }
    if AH and AH.SearchForFavorites and (not AH.FavoritesAreAvailable or AH.FavoritesAreAvailable() ~= false) then
        rows[#rows + 1] = { kind = "option", id = "fav", text = "Your favorites", right = "Search", act = "favorites" }
    end
    if #(s.buyRecent or {}) > 0 then
        rows[#rows + 1] = { kind = "header", text = "Recent searches" }
        for i, r in ipairs(s.buyRecent) do
            local cat = r.path and CategoryAt(r.path)
            local words = (r.text and r.text ~= "") and ('"' .. r.text .. '"') or ""
            if cat then words = words .. (words ~= "" and " in " or "") .. cat.name end
            rows[#rows + 1] = { kind = "option", id = "recent" .. i, text = words ~= "" and words or "Everything",
                right = "Search", act = "recent", recent = r }
        end
    end
    rows[#rows + 1] = { kind = "header", text = "Categories" }
    local function Add(list, path, depth)
        for i, cat in ipairs(list or {}) do
            if type(cat) == "table" and cat.name then
                local p = {}
                for n, v in ipairs(path) do p[n] = v end
                p[#p + 1] = i
                local children = Subs(cat)
                local subs = children ~= nil
                local opened = subs and open[PathKey(p)]
                rows[#rows + 1] = { kind = "option", id = "cat" .. PathKey(p),
                    text = string.rep("      ", depth) .. (subs and (opened and "- " or "+ ") or "") .. cat.name,
                    right = "Search", act = "category", path = p, subs = subs, opened = opened }
                if opened then Add(children, p, depth + 1) end
            end
        end
    end
    Add(Categories(), {}, 0)
    return rows
end

-- What the results mostly are, for their columns: "bags", "armor",
-- "weapons", or nil (anything else: the kind column)
local KIND_OF_CLASS = { [1] = "bags", [2] = "weapons", [4] = "armor" }
local function ResultKind()
    if not search then return nil end
    local f = search.cat and search.cat.filters
    local cls = type(f) == "table" and type(f[1]) == "table" and f[1].classID or nil
    if cls ~= nil then return KIND_OF_CLASS[cls] end
    local count, n = {}, 0
    for _, r in ipairs(search.results or {}) do
        local d = r.key and r.key.itemID and ItemData(r.key.itemID)
        if d and d.classID then
            count[d.classID] = (count[d.classID] or 0) + 1
            n = n + 1
        end
    end
    for c, k in pairs(KIND_OF_CLASS) do
        if n > 0 and (count[c] or 0) >= n * 0.6 then return k end
    end
end
T.ResultKind = ResultKind

local GREEN = { 0.4, 1, 0.5 }
local NO_ANSWER = "The auction house didn't answer. R3 asks again."
local function GainText(g)
    if g == nil then return "can't use", { 0.85, 0.4, 0.35 } end
    if g == false then return "", GREY end
    local pct = math.floor(g * 100 + 0.5)
    if pct > 0 then return "+" .. pct .. "%", GREEN end
    if pct == 0 then return "same", GREY end
    return pct .. "%", GREY
end

local function ResultRows()
    local words = search.favorites and "Your favorites"
        or ((search.text ~= "" and ('"' .. search.text .. '"') or "") ..
        (search.cat and ((search.text ~= "" and " in " or "") .. search.cat.name) or ""))
    local list = {}
    local gear = ResultKind()
    gear = gear == "armor" or gear == "weapons"
    for _, r in ipairs(search.results or {}) do
        local c = Describe(r)
        if gear then
            c.gain = Upgrade(c)
        end
        list[#list + 1] = c
    end
    Sorted(list)
    local rows = { { kind = "header", text = words,
        right = search.done and ("%d %s"):format(#list, #list == 1 and "item" or "items") or "searching..." } }
    for _, c in ipairs(list) do
        local over = Over(c.price)
        rows[#rows + 1] = {
            kind = "item", id = "r" .. M.KeyString(c.key), text = c.name or ("Loading item " .. tostring(c.itemID) .. "..."),
            color = QualityColor(c.quality), icon = c.icon, link = c.link, cand = c, dim = over,
            cols = { level = (c.level or 0) > 0 and tostring(c.level) or "-", available = tostring(c.available or "?"),
                price = SG.Money(c.price), kind = c.kind or "",
                slots = c.slots and tostring(c.slots) or (c.classID == 1 and "?" or ""),
                type = c.subType or "", where = c.where or "",
                ilvl = c.ilvl and c.ilvl > 0 and tostring(c.ilvl) or "",
                dps = c.dps and ("%.1f"):format(c.dps) or "",
                gain = (GainText(c.gain)) },
            colColors = { price = over and { 1, 0.45, 0.4 } or { 0.9, 0.9, 0.9 }, kind = GREY, type = GREY,
                where = GREY, gain = select(2, GainText(c.gain)) },
            right = SG.Money(c.price), sub = c.commodity and "commodity" or nil,
        }
    end
    if #list == 0 and search.done then
        rows[#rows + 1] = { kind = "note", text = search.failed and NO_ANSWER
            or "Nothing found. Try fewer words, or other filters (L3).", dim = true }
    end
    return rows
end

local TIME_LEFT = { [0] = "< 30 min", "30 min - 2 h", "2 - 12 h", "12 - 48 h" }

-- (a commodity: how many, and what that many costs at the cheapest prices)
function T.Available(it)
    local n = 0
    for _, r in ipairs(it.results or {}) do if not r.mine then n = n + (r.quantity or 0) end end
    return n
end
function T.Cost(it, qty)
    local left, total = qty, 0
    local list = {}
    for _, r in ipairs(it.results or {}) do if not r.mine and r.unit then list[#list + 1] = r end end
    table.sort(list, function(a, b) return a.unit < b.unit end)
    for _, r in ipairs(list) do
        local take = math.min(left, r.quantity or 0)
        total = total + take * r.unit
        left = left - take
        if left <= 0 then break end
    end
    if left > 0 then return nil end
    return total
end
local Available, Cost = T.Available, T.Cost
local function Qty(it)
    local have = Available(it)
    return math.max(1, math.min(qtyOf[it.itemID] or 1, math.max(1, have)))
end

local function ListingRows()
    local it = item
    local rows = { { kind = "header", text = it.name or "Item", color = QualityColor(it.quality),
        right = it.done and (it.commodity and "the cheapest first" or ("%d %s"):format(#it.results, #it.results == 1 and "auction" or "auctions"))
            or "searching..." } }
    if AH and AH.SetFavoriteItem and AH.IsFavoriteItem and it.key then
        local ok, fav = pcall(AH.IsFavoriteItem, it.key)
        rows[#rows + 1] = { kind = "option", id = "fav", text = (ok and fav) and "In your favorites" or "Not in your favorites",
            right = (ok and fav) and "Remove" or "Add", act = "favorite", fav = ok and fav }
    end
    if it.commodity then
        local qty = Qty(it)
        local cost = Cost(it, qty)
        rows[#rows + 1] = { kind = "option", id = "qty", text = ("How many:  |cffaaaaaa<|r %d |cffaaaaaa>|r   of %d"):format(qty, Available(it)),
            right = cost and ("%s  (%s each)"):format(SG.Money(cost), SG.Money(math.ceil(cost / qty))) or "not that many",
            act = "buy", commodity = true }
        if #it.results > 0 then rows[#rows + 1] = { kind = "header", text = "For sale" } end
        for i, r in ipairs(it.results) do
            rows[#rows + 1] = { kind = "item", id = "l" .. tostring(r.auctionID or i), text = it.name or "", icon = it.icon,
                color = QualityColor(it.quality), link = it.link, listing = r, commodity = true, dim = r.mine,
                cols = { qty = tostring(r.quantity or "?"), each = SG.Money(r.unit), mine = r.mine and "yours" or "" } }
        end
    else
        for i, r in ipairs(it.results) do
            local over = r.buyout and r.buyout > 0 and Over(r.buyout)
            local bid = r.bidAmount and r.bidAmount > 0 and r.bidAmount or r.bid
            local name
            if r.link then name = r.link:match("%[(.-)%]") end
            rows[#rows + 1] = { kind = "item", id = "l" .. tostring(r.auctionID or i), text = name or it.name or "",
                icon = it.icon, color = QualityColor(it.quality), link = r.link or it.link, listing = r, dim = r.mine or over,
                cols = { qty = tostring(r.quantity or 1), time = TIME_LEFT[r.timeLeft or -1] or "",
                    bid = bid and bid > 0 and SG.Money(bid) or "-",
                    buyout = (r.buyout and r.buyout > 0) and SG.Money(r.buyout) or "no buyout",
                    mine = r.mine and "yours" or "" },
                colColors = { buyout = over and { 1, 0.45, 0.4 } or { 0.9, 0.9, 0.9 } } }
        end
    end
    if it.done and #it.results == 0 then
        rows[#rows + 1] = { kind = "note", text = it.failed and NO_ANSWER
            or "None for sale now: someone bought the last, or it expired.", dim = true }
    end
    return rows
end

function T.Rows()
    if not M.IsOpen() and view == "search" then return { { kind = "note", text = "Open the auction house." } } end
    if view == "listings" and item then return ListingRows() end
    if view == "results" and search then return ResultRows() end
    return SearchRows()
end

function T.Columns()
    if view == "results" then
        local k = ResultKind()
        if k == "bags" then
            return {
                { key = "name", title = "Item" },
                { key = "type", title = "Kind", width = 130, narrow = 96, justify = "LEFT" },
                { key = "slots", title = "Slots", width = 50 },
                { key = "level", title = "Level", width = 46, wide = true },
                { key = "available", title = "For sale", shortTitle = "Qty", width = 70, narrow = 44 },
                { key = "price", title = "Lowest price", shortTitle = "Price", width = 110, narrow = 96 },
            }
        elseif k == "armor" or k == "weapons" then
            local cols = {
                { key = "name", title = "Item" },
                { key = k == "armor" and "where" or "type", title = k == "armor" and "Slot" or "Type", width = 100,
                    narrow = 84, justify = "LEFT" },
                { key = k == "armor" and "type" or "where", title = k == "armor" and "Type" or "Hand", width = 80,
                    justify = "LEFT", wide = true },
                { key = "ilvl", title = "iLvl", width = 40, wide = true },
                { key = "level", title = "Level", width = 46 },
            }
            if k == "weapons" then cols[#cols + 1] = { key = "dps", title = "DPS", width = 50 } end
            cols[#cols + 1] = { key = "gain", title = "Upgrade", shortTitle = "Gain", width = 70, narrow = 56 }
            cols[#cols + 1] = { key = "price", title = "Lowest price", shortTitle = "Price", width = 110, narrow = 96 }
            return cols
        end
        return {
            { key = "name", title = "Item" },
            { key = "kind", title = "Kind", width = 150, narrow = 110, justify = "LEFT" },
            { key = "level", title = "Level", width = 46 },
            { key = "available", title = "For sale", shortTitle = "Qty", width = 70, narrow = 44 },
            { key = "price", title = "Lowest price", shortTitle = "Price", width = 110, narrow = 96 },
        }
    elseif view == "listings" and item then
        if item.commodity then
            return {
                { key = "name", title = "Item" },
                { key = "mine", title = "", width = 46, wide = true },
                { key = "qty", title = "For sale", shortTitle = "Qty", width = 70, narrow = 44 },
                { key = "each", title = "Each", width = 110, narrow = 96 },
            }
        end
        return {
            { key = "name", title = "Item" },
            { key = "mine", title = "", width = 46, wide = true },
            { key = "qty", title = "Qty", width = 40 },
            { key = "time", title = "Time left", width = 96, wide = true },
            { key = "bid", title = "Bid", width = 100, narrow = 90 },
            { key = "buyout", title = "Buyout", width = 110, narrow = 96 },
        }
    end
end

function T.Summary()
    local s = S()
    local parts = {}
    if (s.buyRarity or 0) > 0 then parts[#parts + 1] = RARITY[s.buyRarity] .. " and better" end
    local lo, hi = s.buyMinLevel or 0, s.buyMaxLevel or 0
    if lo > 0 or hi > 0 then
        parts[#parts + 1] = hi > 0 and ("levels %d-%d"):format(lo, hi) or ("level %d and up"):format(lo)
    end
    if s.buyUsable then parts[#parts + 1] = "usable only" end
    if s.buyExact then parts[#parts + 1] = "exact name" end
    if (s.buyIn or 0) > 0 then
        local cat = CategoryAt({ s.buyIn })
        if cat then parts[#parts + 1] = "names in " .. cat.name end
    end
    local filters = #parts > 0 and table.concat(parts, " · ") or "No filters"
    if view == "listings" and item then
        return item.commodity and "Bought at the cheapest prices first · into your mailbox"
            or "Buy one out, or bid · won auctions come by mail"
    end
    if search and search.stale and view == "results" then return filters .. " · changed: R3 searches again" end
    local k = view == "results" and ResultKind()
    if k == "armor" or k == "weapons" then
        local ok, pr = pcall(SG.Profile)
        if ok and pr then filters = filters .. " · upgrade for " .. (pr.label or "you") end
    end
    return filters .. "   " .. Glyph("PADLSTICK", 13) .. " Filters"
end

---------------------------------------------------------------------------
-- The chips line: the search box, or the bid on an item's listings
---------------------------------------------------------------------------
local line, box, bidLine, bidBoxes
local function BuildLine()
    if line then return end
    line = CreateFrame("Frame", nil, P.chips)
    line:SetPoint("LEFT", P.chips, "TOPLEFT", 2, P.CHIP_Y[2])
    line:SetPoint("RIGHT", P.chips, "TOPRIGHT", -2, P.CHIP_Y[2])
    line:SetHeight(26)
    local label = line:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", 0, 0)
    label:SetText("Name")
    label:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    local edge = line:CreateTexture(nil, "BACKGROUND")
    edge:SetColorTexture(0.45, 0.4, 0.3, 1)
    edge:SetPoint("LEFT", label, "RIGHT", 10, 0)
    edge:SetSize(220, 24)
    local fill = line:CreateTexture(nil, "BORDER")
    fill:SetColorTexture(0.02, 0.02, 0.02, 1)
    fill:SetPoint("TOPLEFT", edge, "TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", edge, "BOTTOMRIGHT", -1, 1)
    box = CreateFrame("EditBox", nil, line)
    box:SetAllPoints(edge)
    box:SetAutoFocus(false)
    if box.SetMaxLetters then box:SetMaxLetters(60) end
    if box.SetFontObject then box:SetFontObject("GameFontHighlight") end
    if box.SetTextInsets then box:SetTextInsets(6, 6, 0, 0) end
    box.edge = edge
    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        T.Search(self:GetText(), nil, false)
    end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEditFocusGained", function()
        edge:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
        P.Render()
    end)
    box:SetScript("OnEditFocusLost", function()
        edge:SetColorTexture(0.45, 0.4, 0.3, 1)
        P.Render()
    end)
    local hint = line:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    hint:SetPoint("LEFT", edge, "RIGHT", 8, 0)
    hint:SetPoint("RIGHT", line, "RIGHT", 0, 0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(false)
    hint:SetTextColor(GREY[1], GREY[2], GREY[3])
    line.hint = hint
    -- (the bid, on an item's listings: X sets it with the pad)
    bidLine = CreateFrame("Frame", nil, P.chips)
    bidLine:SetAllPoints(line)
    local bl = bidLine:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    bl:SetPoint("LEFT", 0, 0)
    bl:SetText("Your bid")
    bl:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    bidBoxes = P.MoneyBoxes(bidLine)
    bidBoxes:SetPoint("LEFT", bl, "RIGHT", 10, 0)
    bidLine.hint = bidLine:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    bidLine.hint:SetPoint("LEFT", bidBoxes, "RIGHT", 6, 0)
    bidLine.hint:SetPoint("RIGHT", bidLine, "RIGHT", 0, 0)
    bidLine.hint:SetJustifyH("LEFT")
    bidLine.hint:SetWordWrap(false)
    bidLine.hint:SetTextColor(GREY[1], GREY[2], GREY[3])
    bidLine:Hide()
end

function T.Typing() return box ~= nil and box:HasFocus() == true end

function T.DrawChips(on)
    if not on and not line then return end
    BuildLine()
    local bidding = on and view == "listings" and item and not item.commodity
    line:SetShown(on and not bidding)
    bidLine:SetShown(bidding and true or false)
    if not on then
        if T.Typing() then box:ClearFocus() end
        return
    end
    if bidding then
        local editing = P.editing() and P.editing().boxes == bidBoxes
        if not editing then
            local row = P.Focused()
            local l = row and row.listing
            bidBoxes:Set(l and l.bid or 0)
            bidBoxes:Dim(not (l and l.bid and l.bid > 0))
        end
        bidLine.hint:SetText(editing and "Setting your bid" or (Glyph("PAD3", bidLine.hint) .. " Bid"))
        return
    end
    if T.Typing() then
        line.hint:SetText(Glyph("PAD1", line.hint) .. " Search  " .. Glyph("PAD2", line.hint) .. " Done")
    else
        line.hint:SetText(Glyph("PAD3", line.hint) .. " Type a name")
    end
end

local function Type()
    BuildLine()
    if not line:IsShown() then return end
    box:SetFocus()
    if box.HighlightText then box:HighlightText() end
    P.Banner("info", "Type a name, then Enter. On the Steam Deck: Steam + X for its keyboard.", 8)
end

---------------------------------------------------------------------------
-- Buying: a buyout, a bid, or a commodity's many
---------------------------------------------------------------------------
local function Refresh()
    if item then Listings(item) end
    if search then search.stale = true end
end

local function Watched(name, what)
    return function(ok, why)
        if ok then
            local text = what == "bid" and ("Bid placed on %s. If you win, it comes by mail."):format(name)
                or ("Bought %s. It's in your mailbox."):format(name)
            P.Banner("ok", text)
            IMF.Print(text)
            Refresh()
        elseif ok == false then
            P.Banner("fail", ("Couldn't %s %s: %s."):format(what == "bid" and "bid on" or "buy", name, why or "the auction house said no"))
            Refresh()
        else
            P.Banner("fail", what == "bid"
                and ("No answer to your bid on %s: look in the game's Auctions tab (Bids) before trying again."):format(name)
                or ("No answer buying %s: it most likely didn't go through. Check your mail before trying again."):format(name))
        end
        P.Render()
    end
end

-- (can we pay this? nil when yes, else why not)
local function CantPay(amount)
    if amount > (GetMoney() or 0) then return "You don't have enough money." end
    local budget = SG.Budget()
    if budget and amount > budget then return "That's above your budget (Y changes it)." end
end

-- (the listing, still in the latest search? else looked up again)
local function Fresh(l, onFresh, onGone)
    local r = M.Listing(item.key, l.auctionID)
    if r then return onFresh(r) end
    local it = item
    M.Ask({ kind = "search", tag = TAG, key = it.key, cap = 200, urgent = true }, function(results, job)
        if item ~= it then return end
        -- (no answer: the list stays as it was)
        if job.failed then return onGone(true) end
        it.results, it.done, it.at, it.failed = results or {}, true, GetTime(), nil
        for _, x in ipairs(results or {}) do
            if x.auctionID == l.auctionID then
                return onFresh({ buyoutAmount = x.buyout, minBid = x.bid, bidAmount = x.bidAmount, timeLeft = x.timeLeft })
            end
        end
        onGone()
    end)
end

local function Buyout(l)
    if M.Watching() then return P.Banner("info", "Still waiting on the last purchase...") end
    if l.mine then return P.Banner("warn", "That's your own auction.") end
    if not (l.buyout and l.buyout > 0) then
        return P.Banner("warn", ("No buyout on this one: bid on it instead (%s)."):format(Glyph("PAD3")))
    end
    local it = item
    local name = l.link and l.link:match("%[(.-)%]") or it.name or "it"
    local function lines(price)
        return {
            { "Buyout", price and SG.Money(price) or "checking...", { 1, 1, 1 } },
            { "Quantity", tostring(l.quantity or 1) },
            { "Time left", TIME_LEFT[l.timeLeft or -1] or "?" },
            { "You have", SG.Money(GetMoney() or 0), GREY },
        }
    end
    local o = { icon = it.icon, name = name, color = QualityColor(it.quality), okText = "Buy", ready = false,
        lines = lines(nil), wait = "Checking it's still for sale..." }
    if SG.List then SG.List.Offer(o, it, 1) end
    local why = CantPay(l.buyout)
    if why then
        o.okText, o.wait = false, why
        return P.Confirm(o)
    end
    P.Confirm(o)
    Fresh(l, function(r)
        if P.Confirming() ~= o then return end
        local price = r.buyoutAmount or l.buyout
        local changed = price ~= l.buyout
        local cant = CantPay(price)
        o.onOK = function()
            local ok = pcall(AH.PlaceBid, l.auctionID, price)
            if not ok then return P.Banner("fail", "Not bought: the auction house didn't take the order. Try again.") end
            P.Banner("info", ("Buying %s for %s..."):format(name, SG.Money(price)))
            local watched = Watched(name, "buy")
            M.Watch({ name = name, onDone = function(bought, no)
                if bought and SG.List then SG.List.Bought(it.itemID, l.quantity or 1) end
                watched(bought, no)
            end })
        end
        P.ConfirmUpdate({ ready = cant == nil, okText = cant == nil and "Buy" or false, lines = lines(price), wait = cant,
            warn = changed and ("The buyout changed since the search: %s, now %s."):format(SG.Money(l.buyout), SG.Money(price)) or nil })
    end, function(unanswered)
        if P.Confirming() ~= o then return end
        P.ConfirmUpdate({ ready = false, okText = false, wait = unanswered and "The auction house didn't answer. Try again."
            or "It's gone: someone bought it, or it expired." })
    end)
end

local function Bid(l, amount)
    if M.Watching() then return P.Banner("info", "Still waiting on the last purchase...") end
    local it = item
    local name = l.link and l.link:match("%[(.-)%]") or it.name or "it"
    if amount < (l.bid or 0) then
        return P.Banner("fail", ("Not bid: the least you can bid is %s."):format(SG.Money(l.bid)))
    end
    local buys = l.buyout and l.buyout > 0 and amount >= l.buyout
    if buys then amount = l.buyout end
    local lines = {
        { buys and "Buyout" or "Your bid", SG.Money(amount), { 1, 1, 1 } },
        { "Least bid", SG.Money(l.bid or 0), GREY },
        { "Buyout", (l.buyout and l.buyout > 0) and SG.Money(l.buyout) or "none", GREY },
        { "Time left", TIME_LEFT[l.timeLeft or -1] or "?" },
        { "You have", SG.Money(GetMoney() or 0), GREY },
    }
    local o = { icon = it.icon, name = name, color = QualityColor(it.quality), okText = buys and "Buy" or "Bid",
        ready = true, lines = lines,
        warn = buys and "That's the buyout: it buys it now." or "Outbid? Your gold comes back by mail." }
    local why = CantPay(amount)
    if why then
        o.okText, o.ready, o.wait = false, false, why
        return P.Confirm(o)
    end
    o.onOK = function()
        local ok = pcall(AH.PlaceBid, l.auctionID, amount)
        if not ok then return P.Banner("fail", "The auction house didn't take the bid. Try again.") end
        P.Banner("info", ("%s %s for %s..."):format(buys and "Buying" or "Bidding on", name, SG.Money(amount)))
        M.Watch({ name = name, bid = not buys, onDone = Watched(name, buys and "buy" or "bid") })
    end
    P.Confirm(o)
end

local function StartBid(l)
    if l.mine then return P.Banner("warn", "That's your own auction.") end
    if not (l.bid and l.bid > 0) then
        return P.Banner("warn", "No bidding on this one: buy it out (A).")
    end
    BuildLine()
    P.EditMoney(bidBoxes, l.bid, { done = function(v) Bid(l, v) end })
end

local function BuyMany()
    local it = item
    if not (it and it.commodity and it.done) then return P.Banner("info", "Still looking it up...") end
    local qty = Qty(it)
    local cost = Cost(it, qty)
    if not cost then return P.Banner("warn", "Not that many for sale now.") end
    SG.Consumables.OpenBuy({ itemID = it.itemID, key = it.key, name = it.name, icon = it.icon, quality = it.quality,
        link = it.link, commodity = true, unit = math.ceil(cost / qty), available = Available(it), qty = qty,
        qtyHint = "left / right on the list", onBought = Refresh })
end

---------------------------------------------------------------------------
-- The pad
---------------------------------------------------------------------------
function T.Back()
    if T.Typing() then box:ClearFocus() return true end
    if view == "listings" then
        GoTo(search and "results" or "search")
        P.state.focusId = backFocus
        item = nil
        M.Clear("search", TAG)
        return true
    end
    if view == "results" then
        GoTo("search")
        return true
    end
    return false
end

local function Step(list, cur, dir)
    local i = 1
    for n, v in ipairs(list) do if v == cur then i = n end end
    return list[math.max(1, math.min(#list, i + dir))]
end

function T.Filters()
    local s = S()
    local function changed() if search then search.stale = true end end
    local levels = { 0 }
    for l = 5, 80, 5 do levels[#levels + 1] = l end
    local rarities = { 0, 1, 2, 3, 4 }
    local list = {
        { text = "Rarity", value = (s.buyRarity or 0) == 0 and "Any" or (RARITY[s.buyRarity] .. " and better"),
            Change = function(dir) s.buyRarity = Step(rarities, s.buyRarity or 0, dir); changed() end },
        { text = "Level from", value = (s.buyMinLevel or 0) == 0 and "Any" or tostring(s.buyMinLevel),
            Change = function(dir) s.buyMinLevel = Step(levels, s.buyMinLevel or 0, dir); changed() end },
        { text = "Level up to", value = (s.buyMaxLevel or 0) == 0 and "Any" or tostring(s.buyMaxLevel),
            Change = function(dir) s.buyMaxLevel = Step(levels, s.buyMaxLevel or 0, dir); changed() end },
        { text = "Only what I can use", value = s.buyUsable and "Yes" or "No",
            Change = function() s.buyUsable = not s.buyUsable; changed() end },
        { text = "Exact name", value = s.buyExact and "Yes" or "No",
            Change = function() s.buyExact = not s.buyExact; changed() end },
        { text = "Names searched in", value = (s.buyIn or 0) > 0 and (CategoryAt({ s.buyIn }) or { name = "?" }).name or "Every category",
            Change = function(dir)
                local n = #Categories()
                s.buyIn = ((s.buyIn or 0) + dir) % (n + 1)
                changed()
            end },
        { text = "Order results by", value = SORT_NAMES[s.buySort or "price"],
            Change = function(dir)
                local i = 1
                for n, v in ipairs(SORTS) do if v == s.buySort then i = n end end
                s.buySort = SORTS[(i - 1 + dir) % #SORTS + 1]
            end },
        { text = "Level range: my level", value = ("%d"):format(UnitLevel("player") or 1),
            Change = function()
                local lvl = UnitLevel("player") or 1
                s.buyMinLevel, s.buyMaxLevel = lvl, lvl
                changed()
            end },
        { text = "Clear the filters", value = "",
            Change = function()
                s.buyRarity, s.buyMinLevel, s.buyMaxLevel, s.buyUsable, s.buyExact, s.buyIn = 0, 0, 0, false, false, 0
                changed()
            end },
    }
    return list
end

function T.Act(row, action, repeats)
    if T.Typing() then
        if action == "A" then
            local text = box:GetText()
            box:ClearFocus()
            T.Search(text, nil, false)
        elseif action == "B" then
            box:ClearFocus()
        end
        return
    end
    if action == "BACK" then return P.ToggleTip() end
    if action == "R3" then
        if view == "listings" and item then
            Listings(item, true)
            return P.Message("Looking again...")
        end
        return SearchAgain()
    end
    if action == "X" then
        if view == "listings" and row and row.listing and not row.commodity then return StartBid(row.listing) end
        if view ~= "listings" then return Type() end
        return
    end
    if action == "left" or action == "right" then
        local dir = action == "right" and 1 or -1
        if view == "search" and row and row.act == "category" and row.subs then
            open[PathKey(row.path)] = dir > 0 or nil
            return Tick()
        end
        if view == "listings" and item and item.commodity then
            local mult = (repeats or 0) > 20 and 20 or (repeats or 0) > 8 and 5 or 1
            local have = math.max(1, Available(item))
            qtyOf[item.itemID] = math.max(1, math.min(have, Qty(item) + dir * mult))
            -- (the "How many" row takes the focus, scrolled to: what A buys is in sight)
            if not (row and row.id == "qty") then
                for i, r in ipairs(P.state.rows or {}) do
                    if r.id == "qty" then
                        P.state.focus, P.state.focusId = i, "qty"
                        break
                    end
                end
            end
            return Tick()
        end
        return
    end
    if action ~= "A" and action ~= "hold" then return end
    if not row then return end
    if row.act == "type" then return Type()
    elseif row.act == "favorites" then return T.Search("", nil, true)
    elseif row.act == "recent" then
        if box then box:SetText(row.recent.text or "") end
        return T.Search(row.recent.text, row.recent.path, false)
    elseif row.act == "category" then
        -- (a category: everything in it, as the game's list does with no name)
        return T.Search("", row.path, false)
    elseif row.act == "favorite" then
        pcall(AH.SetFavoriteItem, item.key, not row.fav)
        P.Banner("info", row.fav and "Taken out of your favorites." or "Added to your favorites.", 4)
        return Tick()
    elseif row.act == "buy" then
        return BuyMany()
    elseif row.cand then
        return OpenItem(row.cand)
    elseif row.listing then
        if row.commodity then return BuyMany() end
        return Buyout(row.listing)
    end
end

function T.Shown()
    if not M.IsOpen() then GoTo("search") end
    Revive()
end
function T.BudgetChanged() end

function T.Busy()
    if view == "results" and search and not search.done then return "Searching the auction house..." end
    if view == "listings" and item and not item.done then
        return M.Scanning() and "Looking it up: slower while the scan runs..." or "Looking up every auction of it..."
    end
end

function T.Status()
    if view == "listings" and item and item.done and not item.failed then
        return "Looked up " .. (GetTime() - item.at < 60 and "just now" or (math.floor((GetTime() - item.at) / 60) .. " min ago"))
    end
    if view == "results" and search and search.done and not search.failed then
        return "Searched " .. (GetTime() - search.at < 60 and "just now" or (math.floor((GetTime() - search.at) / 60) .. " min ago"))
    end
    return ""
end

function T.Legend()
    local H = P.Hint
    local row = P.Focused()
    if T.Typing() then
        return { H({ "PAD1" }, "Search", "A"), H({ "PAD2" }, "Done typing", "B") }
    end
    if view == "listings" then
        local list = {}
        if item and item.commodity then
            list = { H({ "PADDLEFT" }, "Amount", "left"), H({ "PADDRIGHT" }, "Amount", "right"), H({ "PAD1" }, "Buy...", "A") }
        elseif row and row.act == "favorite" then
            list = { H({ "PAD1" }, row.fav and "Unfavorite" or "Favorite", "A") }
        else
            list = { H({ "PAD1" }, "Buy...", "A"), H({ "PAD3" }, "Bid...", "X") }
        end
        list[#list + 1] = H({ "PAD4" }, "Budget", "Y")
        list[#list + 1] = H({ "PADBACK" }, "Tooltip", "BACK")
        list[#list + 1] = H({ "PADRSTICK" }, "Look again", "R3")
        list[#list + 1] = H({ "PAD2" }, "Back", "B")
        return list
    end
    if view == "results" then
        return { H({ "PAD1" }, "Open", "A"), H({ "PAD3" }, "Type a name", "X"), H({ "PADLSTICK" }, "Filters", "L3"),
            H({ "PAD4" }, "Budget", "Y"), H({ "PADLTRIGGER" }, "Page", "groupPrev"), H({ "PADRTRIGGER" }, "Page", "groupNext"),
            H({ "PADBACK" }, "Tooltip", "BACK"), H({ "PADRSTICK" }, "Search again", "R3"), H({ "PAD2" }, "Back", "B") }
    end
    local list = { H({ "PAD1" }, row and (row.page and "Open" or row.act == "type" and "Type") or "Search", "A") }
    if row and row.act == "category" and row.subs then
        list[#list + 1] = row.opened and H({ "PADDLEFT" }, "Close", "left") or H({ "PADDRIGHT" }, "Open", "right")
    end
    list[#list + 1] = H({ "PAD3" }, "Type a name", "X")
    list[#list + 1] = H({ "PADLSTICK" }, "Filters", "L3")
    list[#list + 1] = H({ "PAD4" }, "Budget", "Y")
    list[#list + 1] = H({ "PADLTRIGGER" }, "Group", "groupPrev")
    list[#list + 1] = H({ "PADRTRIGGER" }, "Group", "groupNext")
    list[#list + 1] = H({ "PAD2" }, "Back", "B")
    return list
end

-- (names and icons come in after the search: drawn again, a little later)
local pending
local ev = CreateFrame("Frame")
for _, e in ipairs({ "GET_ITEM_INFO_RECEIVED", "ITEM_KEY_ITEM_INFO_RECEIVED", "AUCTION_HOUSE_FAVORITES_UPDATED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function()
    if pending or P.Current() ~= T or not P.frame:IsShown() then return end
    pending = true
    C_Timer.After(0.2, function()
        pending = nil
        if P.Current() == T then P.Render() end
    end)
end)
M.Listen(function(event)
    if event == "AUCTION_HOUSE_CLOSED" then
        search, item = nil, nil
        GoTo("search")
    elseif event == "SIGNET_SCAN_READ" then
        Revive(true)
    end
end)

P.Tab(T)
