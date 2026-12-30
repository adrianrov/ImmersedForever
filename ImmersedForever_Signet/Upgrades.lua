-- Signet's Upgrades tab: gear on the auction house that beats what the
-- profile wears (you by default; an alt; a character you describe), within
-- the budget, scored by the core (IMF.Items: its Gear scoring page).
--   One search: the profile's armour type, cloaks, jewellery and held items,
--   its shields and relic, the weapons its class learns; from a few levels
--   below it (levelsBelow) up to its level.
--   In each slot: the Top pick (the biggest gain within the budget), the
--   Best deal (the most gain for each gold, among those giving at least a
--   third of the Top pick's gain), and, dimmed, the strongest beyond the
--   budget (what to save for). A slot folds: the first few, all, folded (A
--   on its header).
--   A table: the item, its pick, its gain, its buyout, and what it costs
--   you (the buyout less what a vendor pays for the piece it replaces).
--   By slot (the default), the best mix within the budget (the most gain
--   it buys, one item a slot), or all together by gain, gain a gold or
--   price (X).
--   A on a row: its cheapest listing, looked up; A held: bought (the price
--   checked again first, never above your money or your limit).
local IMF = ImmersedForever
local SG = IMF.Signet
local U = IMF.Items
local M, P = SG.Market, SG.Panel
local T = { name = "Upgrades", under = "Buy", profile = true }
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
local MAX_DETAIL = 120   -- random-stats items looked up after a search, at most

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

-- Items with random stats ("of the Boar", "of Healing"): their variants
-- can't be told apart by the item alone (a link made from the auction
-- house's item key loses the suffix here, so every variant looked like
-- the plain item, with the same score), so each is looked up and scored
-- from its real listings' links
local function SameItem(a, b)
    local ia, sa = IMF.Prices.Parse(a)
    local ib, sb = IMF.Prices.Parse(b)
    return ia ~= nil and ia == ib and (sa or 0) == (sb or 0)
end
local function LinkName(link) return type(link) == "string" and link:match("%[(.-)%]") or nil end
local function RandomStats(link, key)
    if key and (key.itemSuffix or 0) ~= 0 then return true end
    if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return false end
    local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return false end
    local mark = _G.ITEM_RANDOM_ENCHANT
    for _, l in ipairs(data.lines) do
        local t = l.leftText
        if type(t) == "string" and ((mark and t == mark) or t:find("Random enchant", 1, true)) then return true end
    end
    return false
end
T.SameItem, T.RandomStats = SameItem, RandomStats

-- What it costs you: the buyout, less what a vendor pays for the piece it
-- replaces (sold once the new one's on)
local function CostsYou(c, p)
    local worn = c.slot and U.Gear(p, c.slot)
    local it = worn and IMF.ItemInfo(worn)
    local back = it and IMF.Number(it.sell) and it.sell or 0
    if c.slot == 16 then
        local oh = U.Gear(p, 17)
        local ci = IMF.ItemInfo(c.link)
        if oh and ci and ci.equipLoc == "INVTYPE_2HWEAPON" then
            local oi = IMF.ItemInfo(oh)
            back = back + (oi and IMF.Number(oi.sell) and oi.sell or 0)
        end
    end
    return math.max(0, c.price - back), back
end

local pending = false
local function Rescore(key)
    local sc = scans[key]
    if not sc then return end
    local p
    local cur = SG.Profile()
    if cur.profile.key == key then p = cur.profile end
    if not p then
        for _, pr in ipairs(SG.Profiles()) do if pr.profile.key == key then p = pr.profile end end
    end
    if not p then return end
    local margin = math.max(IMF.DB("items").margin or 0, IMF.DB("signet").minGain or 0) / 100
    local out, waiting, seen = {}, false, {}
    -- (each row to score: the item, or each variant of a random-stats item,
    -- once its listings are in; until then it waits)
    local list = {}
    for _, r in ipairs(sc.raw or {}) do
        local ks = M.KeyString(r.key)
        local variants = sc.detail and sc.detail[ks]
        if variants then
            for _, v in ipairs(variants) do
                list[#list + 1] = { key = r.key, link = v.link, price = v.price, auctionID = v.auctionID,
                    listedAt = v.at, variant = true }
            end
        elseif not r.random then
            list[#list + 1] = r
        end
    end
    for _, r in ipairs(list) do
        local link = r.link
        local gain, at, empty, a, b = U.Gain(link, p)
        if gain == nil and IMF.ItemInfo(link) == nil then
            waiting = true
            if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, r.key.itemID) end
        elseif gain and a and b and (empty or (a - b > 0 and gain > margin)) and U.HasStats(link) then
            local name, quality, icon = ItemData(link)
            -- (a variant's own name, from its link: "Curved Dagger of the Boar")
            if name and r.variant then name = LinkName(link) or name end
            -- (grey items: never an upgrade worth buying)
            if quality == 0 then name = nil end
            local ks = M.KeyString(r.key)
            local _, suffix = IMF.Prices.Parse(link)
            local c = name and { key = r.key, ks = ks, lk = ks .. "|" .. tostring(suffix or 0), link = link,
                price = r.price, gain = gain, at = GROUP[at] or at, slot = at, empty = empty, a = a, b = b,
                points = a - b, name = name, quality = quality, icon = icon, variant = r.variant }
            -- (a variant comes with its cheapest listing: buyable straight away)
            if c and r.auctionID and not listing[c.lk] then
                listing[c.lk] = { auctionID = r.auctionID, buyout = r.price, link = link, at = r.listedAt or GetTime() }
            end
            if c then c.cost, c.back = CostsYou(c, p) end
            -- (the same item and score listed under more than one key:
            -- only the cheapest)
            local same = c and (c.name .. ":" .. math.floor(c.a * 10 + 0.5) .. ":" .. c.at)
            local was = c and seen[same]
            if not c then
                -- (left out)
            elseif not was then
                seen[same] = c
                out[#out + 1] = c
            elseif c.price < was.price then
                for k, v in pairs(c) do was[k] = v end
            end
        end
    end
    sc.results = out
    sc.waiting = waiting
    sc.scale = p.pawn or ""
    sc.tree = p.tree or 0
end

function T.Scan()
    if not M.IsOpen() then return end
    local pr = SG.Profile()
    local p = pr.profile
    local key = p.key
    M.Clear("browse")
    M.Clear("search", "detail")
    scans[key] = { raw = {}, results = {}, at = GetTime(), done = false, detail = {}, detailTotal = 0, detailDone = 0 }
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
        -- (random-stats items that could fit, within reach: their listings
        -- looked up, the cheapest first, each variant scored on its own)
        -- (only those that could beat what's worn: an item level near it or
        -- better, or a slot with nothing in it; the most promising first,
        -- and no more than MAX_DETAIL; the rest, never shown as the plain item)
        local budget = SG.Budget()
        local reach = (not budget or s.beyond) and math.huge or budget
        local todo = {}
        for _, r in ipairs(sc.raw) do
            if r.price <= reach and RandomStats(r.link, r.key) then
                r.random = true
                local gain, at = U.Gain(r.link, p)
                local fits = gain ~= nil or IMF.ItemInfo(r.link) == nil
                local lvl = r.key.itemLevel or 0
                local worn = at and U.Gear(p, at)
                local wornLvl = 0
                if worn then
                    local okL, l = pcall(C_Item.GetDetailedItemLevelInfo, worn)
                    wornLvl = okL and IMF.Number(l) and l or 0
                end
                if fits and (not worn or lvl == 0 or lvl >= wornLvl - 5) then
                    r.promise = lvl - wornLvl
                    todo[#todo + 1] = r
                end
            end
        end
        table.sort(todo, function(x, y)
            if x.promise ~= y.promise then return x.promise > y.promise end
            return x.price < y.price
        end)
        for i = #todo, MAX_DETAIL + 1, -1 do todo[i] = nil end
        sc.detailTotal = #todo
        for _, r in ipairs(todo) do
            local ks = M.KeyString(r.key)
            M.Ask({ kind = "search", tag = "detail", key = r.key, cap = 60 }, function(found)
                local now = scans[key]
                if now ~= sc then return end
                local best = {}
                for _, l in ipairs(found or {}) do
                    if l.link and IMF.Number(l.buyout) and l.buyout > 0 and not l.mine then
                        local id, suffix = IMF.Prices.Parse(l.link)
                        local k = tostring(id) .. ":" .. tostring(suffix or 0)
                        if not best[k] or l.buyout < best[k].price then
                            best[k] = { link = l.link, price = l.buyout, auctionID = l.auctionID, at = GetTime() }
                        end
                    end
                end
                local variants = {}
                for _, v in pairs(best) do variants[#variants + 1] = v end
                sc.detail[ks] = variants
                sc.detailDone = sc.detailDone + 1
                Rescore(key)
                if P.Current() == T then P.Render() end
            end)
        end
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
-- Gain for each gold spent (a price under a gold counts as what it is, not
-- as a whole gold: a 50 silver upgrade gives twice its gain per gold)
-- (by the buyout, or by what it costs you, a setting)
local function PerGold(c)
    local spend = IMF.DB("signet").valueBy == "cost" and (c.cost or c.price) or c.price
    return c.points / math.max(spend, 1) * GOLD
end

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
        -- (the Best deal: the most gain a gold among those giving at least a
        -- third of the Top pick's gain, so a crumb of a gain never wins it)
        local deal, best
        local floor = top and top.points / 3 or 0
        for _, c in ipairs(g.within) do
            if c.points >= floor then
                local per = PerGold(c)
                if not best or per > best then deal, best = c, per end
            end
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

-- The most gain the budget buys, one item a slot at most: a knapsack over
-- the slots (the money in steps, a few hundred of them)
local function BestMix(groups, budget)
    local slots = {}
    for _, slot in ipairs(SLOT_ORDER) do
        local g = groups[slot]
        if g and #g.within > 0 then slots[#slots + 1] = g.within end
    end
    if not budget then
        local out, total = {}, 0
        for _, list in ipairs(slots) do out[#out + 1] = list[1]; total = total + list[1].price end
        return out, total
    end
    local STEPS = 300
    local unit = math.max(1, budget / STEPS)
    local best = { [0] = { points = 0, picks = {} } }
    for _, list in ipairs(slots) do
        local nextBest = {}
        for spent, st in pairs(best) do
            if not nextBest[spent] or nextBest[spent].points < st.points then nextBest[spent] = st end
            for _, c in ipairs(list) do
                local cost = math.ceil(c.price / unit)
                local to = spent + cost
                if to <= STEPS then
                    local pts = st.points + c.points
                    if not nextBest[to] or nextBest[to].points < pts then
                        local picks = { (unpack or table.unpack)(st.picks) }
                        picks[#picks + 1] = c
                        nextBest[to] = { points = pts, picks = picks }
                    end
                end
            end
        end
        best = nextBest
    end
    local top
    for _, st in pairs(best) do if not top or st.points > top.points then top = st end end
    local total = 0
    for _, c in ipairs(top and top.picks or {}) do total = total + c.price end
    return top and top.picks or {}, total
end

T.BestMix = BestMix   -- (for the tests)

local function WornLinks(p, slot)
    local links = {}
    for _, s in ipairs(slot == 11 and { 11, 12 } or slot == 13 and { 13, 14 } or { slot }) do
        local link = U.Gear(p, s)
        if link then links[#links + 1] = link end
    end
    return links
end

local function Worn(p, slot)
    local names = {}
    for _, link in ipairs(WornLinks(p, slot)) do
        local name = ItemData(link)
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

-- (the stats it changes against what's worn, as a line under the list)
local function Detail(c, p)
    return function()
        local diff, olds = U.Diff(c.link, p, c.slot)
        if not diff then return "Loading the item..." end
        local wornName = olds and olds[1] and ItemData(olds[1])
        local parts = {}
        for _, d in ipairs(diff) do
            if #parts >= 6 then break end
            local v = math.floor(math.abs(d.delta) * 10 + 0.5) / 10
            local txt = (d.delta > 0 and "+" or "-") .. (v == math.floor(v) and ("%d"):format(v) or ("%.1f"):format(v))
            local color = d.delta > 0 and "|cff59ff73" or "|cffff6650"
            if d.weight <= 0 then color = "|cffaaaaaa" end
            parts[#parts + 1] = color .. txt .. " " .. d.name .. "|r"
        end
        local against = wornName and ("vs " .. wornName .. ": ") or (c.empty and "Fills an empty slot: " or "")
        if #parts == 0 then return against .. "no stat changes (a level gain)" end
        return against .. table.concat(parts, "   ")
    end
end

local function ItemRow(c, p, prefix)
    local cost = c.cost or c.price
    local gain = c.empty and "New" or ("+" .. Pct(c.gain))
    return {
        kind = "item", text = (prefix and ("|cffaaaaaa" .. prefix .. ":|r ") or "") .. c.name,
        color = QualityColor(c.quality), icon = c.icon, link = c.link,
        top = c.top, deal = c.deal, cand = c, id = c.lk,
        cols = { gain = gain, price = SG.Money(c.price), cost = SG.Money(cost) },
        colColors = { gain = { 0.35, 1, 0.45 }, cost = (c.back or 0) > 0 and { 0.9, 0.9, 0.9 } or { 0.6, 0.6, 0.6 } },
        -- (two-line fallback)
        right = gain, sub = prefix, subRight = SG.Money(c.price),
        detail = Detail(c, p),
    }
end

local fold = {}   -- slot -> "all" | "folded" (nil: the first few)

function T.Columns()
    if IMF.DB("signet").view == "overview" then return nil end
    return {
        { key = "name", title = "Item" },
        { key = "pick", title = "Pick", width = 180, narrow = 50, justify = "LEFT", shortTitle = "" },
        { key = "gain", title = "Gain", width = 62, narrow = 54 },
        { key = "price", title = "Buyout", width = 104, narrow = 92 },
        { key = "cost", title = "Costs you", width = 104, wide = true },
    }
end

local function ScaleLabel(p)
    if not p.pawn then return nil end
    for _, sc in ipairs(U.PawnScales()) do if sc.name == p.pawn then return sc.label end end
    return p.pawn
end

function T.Summary()
    local p = SG.Profile().profile
    local s = IMF.DB("signet")
    local margin = math.max(IMF.DB("items").margin or 0, s.minGain or 0)
    local parts = {
        s.beyond and "with what's beyond your budget" or "only what you can afford",
        s.view == "slots" and ("top " .. (s.perSlot or 3) .. " a slot") or s.view == "mix" and "best mix" or "all together",
        ("levels %d-%d"):format(math.max(1, (p.level or 1) - (s.levelsBelow or 15)), p.level or 1),
    }
    if margin > 0 then parts[#parts + 1] = "from +" .. margin .. "%" end
    if s.valueBy == "cost" then parts[#parts + 1] = "value by what it costs you" end
    local text = table.concat(parts, " · ")
    return text:sub(1, 1):upper() .. text:sub(2) .. "   " .. IMF.Glyphs.Markup("PADLSTICK", 13)
end

-- The filters (L3): { text, value, Change(dir) }
local MIN_GAINS = { 0, 5, 10, 20, 30, 50 }
local PER_SLOT = { 1, 2, 3, 5, 8 }
local LEVELS = { 5, 10, 15, 25, 60 }
local function Step(list, cur, dir)
    local i = 1
    for n, v in ipairs(list) do if v == cur then i = n end end
    return list[(i - 1 + dir) % #list + 1]
end
function T.Filters()
    local s = IMF.DB("signet")
    local pr = SG.Profile()
    local function changed()
        local key = pr.profile.key
        if scans[key] then Rescore(key) end
    end
    local list = {
        -- (whom it shops for: you, another of yours, the one you describe)
        { text = "Shopping for", value = (pr.label or "You"),
            Change = function(dir)
                local all = SG.Profiles()
                local i = 1
                for n, p in ipairs(all) do if p.key == s.profile then i = n end end
                s.profile = all[(i - 1 + dir) % #all + 1].key
                if T.ProfileChanged then T.ProfileChanged() end
            end },
        { text = "Only what I can afford", value = s.beyond and "No" or "Yes",
            Change = function() s.beyond = not s.beyond end },
        { text = "Hide slots with nothing better", value = s.hideEmpty and "Yes" or "No",
            Change = function() s.hideEmpty = not s.hideEmpty end },
        { text = "Items a slot", value = tostring(s.perSlot or 3),
            Change = function(dir) s.perSlot = Step(PER_SLOT, s.perSlot or 3, dir) end },
        { text = "Upgrade at least", value = "+" .. (s.minGain or 0) .. "%",
            Change = function(dir) s.minGain = Step(MIN_GAINS, s.minGain or 0, dir); changed() end },
        { text = "Best deal counts", value = s.valueBy == "cost" and "What it costs you" or "The buyout",
            Change = function() s.valueBy = s.valueBy == "cost" and "price" or "cost" end },
        { text = "Levels below the character's", value = tostring(s.levelsBelow or 15) .. " (search again)",
            Change = function(dir) s.levelsBelow = Step(LEVELS, s.levelsBelow or 15, dir) end },
    }
    -- (the talent tree: found, or chosen; Pawn's pick follows it)
    local trees = SG.TREES[pr.profile.class or ""]
    if trees then
        local tree, chosen = SG.TreeOf(pr)
        local found = pr.profile.tree
        local options = { 0 }
        for i = 1, #trees do options[#options + 1] = i end
        local cur = chosen and tree or 0
        list[#list + 1] = { text = "Talent tree (" .. (pr.label or "this character"):gsub(" %(.*$", "") .. ")",
            value = chosen and trees[tree] or ("Found: " .. (trees[found or 0] or "none yet")),
            Change = function(dir)
                s.trees = s.trees or {}
                s.trees[pr.key] = Step(options, cur, dir)
                local key = pr.profile.key
                if scans[key] then Rescore(key) end
            end }
    end
    local scales = U.PawnScales()
    if #scales > 0 then
        local names = { "" }
        for _, sc in ipairs(scales) do names[#names + 1] = sc.name end
        -- (what scores it now: chosen, or Pawn's own pick for its spec)
        local chosen = (s.pawnScales or {})[pr.key]
        local cur = pr.profile.pawn or ""
        list[#list + 1] = { text = "Scored by (" .. (pr.label or "this character") .. ")",
            value = cur == "" and "Built-in weights" or ("Pawn: " .. (ScaleLabel(pr.profile) or cur)
                .. (chosen == nil and " (picked for the spec)" or "")),
            Change = function(dir)
                s.pawnScales = s.pawnScales or {}
                s.pawnScales[pr.key] = Step(names, cur, dir)
                local key = pr.profile.key
                if scans[key] then Rescore(key) end
            end }
    else
        list[#list + 1] = { text = "Scored by", value = "Built-in weights (install Pawn for its scales)", Change = function() end }
    end
    return list
end

function T.Rows()
    local pr = SG.Profile()
    local p = pr.profile
    local key = p.key
    local sc = scans[key]
    local s = IMF.DB("signet")
    if not sc then
        return { { kind = "note", text = M.IsOpen() and "Press R3 to search the auction house." or "Open the auction house." } }
    end
    -- (scored with another scale than now: Pawn's pick changed, Pawn came
    -- or went)
    if sc.scale ~= nil and (sc.scale ~= (p.pawn or "") or sc.tree ~= (p.tree or 0)) then Rescore(key) end
    local budget = SG.Budget()
    local groups = Groups(sc.results, budget)
    local rows = {}
    local done = bought[key] or {}
    if s.view == "overview" then
        -- one row a slot: its best within the budget (or what's beyond it)
        local total, count = 0, 0
        T.overview = {}
        for _, slot in ipairs(SLOT_ORDER) do
            local g = groups[slot]
            local best = g and g.within[1]
            local options = {}
            for i, c in ipairs(g and g.within or {}) do if i <= 8 then options[#options + 1] = c end end
            T.overview[slot] = { options = options, stronger = g and g.stronger }
            if best then
                total, count = total + best.price, count + 1
                rows[#rows + 1] = { kind = "item", id = "ov" .. slot, slot = slot, icon = best.icon, link = best.link,
                    text = best.name, color = QualityColor(best.quality), cand = best,
                    right = best.empty and "New" or ("+" .. Pct(best.gain)),
                    sub = SLOT_NAMES[slot] .. " · " .. SG.Money(best.price) .. (#options > 1 and ("  |cffaaaaaa+" .. (#options - 1) .. " more|r") or "") }
            elseif not s.hideEmpty then
                local beyond = g and g.stronger
                rows[#rows + 1] = { kind = "item", id = "ov" .. slot, slot = slot, dim = true,
                    icon = beyond and beyond.icon or "Interface\\PaperDoll\\UI-Backpack-EmptySlot",
                    text = SLOT_NAMES[slot], color = { 0.7, 0.7, 0.7 },
                    sub = beyond and ("|cffffd100from " .. SG.Money(beyond.price) .. "|r, beyond your budget") or
                        (sc.done and "nothing better listed" or "searching...") }
            end
        end
        T.overviewTotal = { total = total, count = count }
        return rows
    end
    if s.view == "mix" then
        local picks, total = BestMix(groups, budget)
        local gain = 0
        for _, c in ipairs(picks) do gain = gain + c.points end
        rows[1] = { kind = "header", text = budget and ("The most your " .. SG.Money(budget) .. " buys") or "The Top pick in every slot",
            right = #picks > 0 and (#picks .. " items · " .. SG.Money(total)) or "" }
        for _, c in ipairs(picks) do rows[#rows + 1] = ItemRow(c, p, SLOT_NAMES[c.at]) end
        if #picks == 0 then rows[2] = { kind = "note", text = sc.done and "Nothing better within your budget." or "...", dim = true } end
        return rows
    end
    if s.view == "all" then
        local all = {}
        for _, g in pairs(groups) do for _, c in ipairs(g.within) do all[#all + 1] = c end end
        local by = s.sort
        table.sort(all, function(x, y)
            if by == "price" then return x.price < y.price end
            local vx = by == "pergold" and PerGold(x) or (x.empty and 99 or x.gain)
            local vy = by == "pergold" and PerGold(y) or (y.empty and 99 or y.gain)
            if vx ~= vy then return vx > vy end
            return x.price < y.price
        end)
        for _, c in ipairs(all) do rows[#rows + 1] = ItemRow(c, p, SLOT_NAMES[c.at]) end
        if #all == 0 then rows[1] = { kind = "note", text = sc.done and "Nothing better within your budget." or "" } end
        return rows
    end
    local per = s.perSlot or 3
    for _, slot in ipairs(SLOT_ORDER) do
        local g = groups[slot]
        local within = g and g.within or {}
        local any = #within > 0 or (g and g.stronger)
        if any or not s.hideEmpty then
            local f = fold[slot]
            if f == "all" and #within <= per then f = nil; fold[slot] = nil end
            local count
            if #within == 0 then count = ""
            elseif f == "folded" then count = ("  |cffaaaaaa(%d, folded)|r"):format(#within)
            elseif f == "all" or #within <= per then count = ("  |cffaaaaaa(%d)|r"):format(#within)
            else count = ("  |cffaaaaaa(%d of %d)|r"):format(per, #within) end
            rows[#rows + 1] = { kind = "header", id = "slot" .. slot, text = SLOT_NAMES[slot] .. count, right = Worn(p, slot),
                toggle = #within > 0, slot = slot,
                -- (a plus: there's more to show; a minus: A folds it)
                more = f == "folded" or (f == nil and #within > per) }
            if done[slot] then
                rows[#rows + 1] = { kind = "note", text = "Bought " .. done[slot] .. ": it's in your mailbox.", dim = true }
            end
            if f ~= "folded" then
                local shown, dealShown = 0, false
                for _, c in ipairs(within) do
                    if f == "all" or shown < per then
                        rows[#rows + 1] = ItemRow(c, p)
                        shown = shown + 1
                        if c.deal then dealShown = true end
                    end
                end
                if g and g.dealC and not dealShown then rows[#rows + 1] = ItemRow(g.dealC, p) end
                if #within == 0 then
                    rows[#rows + 1] = { kind = "note", text = sc.done and "Nothing better within your budget." or "...", dim = true }
                end
                if s.beyond and g and g.stronger then
                    local row = ItemRow(g.stronger, p, "Beyond budget")
                    row.top, row.deal, row.dim, row.hold = nil, nil, true, nil
                    rows[#rows + 1] = row
                end
            end
        end
    end
    return rows
end

---------------------------------------------------------------------------
-- A listing, and buying it
---------------------------------------------------------------------------
local function Look(c, after, none)
    if not after then P.Banner("info", "Checking " .. c.name .. "'s price...") end
    M.Ask({ kind = "search", key = c.key, cap = 60, urgent = true }, function(results)
        local best
        for _, r in ipairs(results) do
            -- (a random-stats item: only listings of this very variant)
            local same = not c.variant or SameItem(c.link, r.link)
            if same and IMF.Number(r.buyout) and r.buyout > 0 and not r.mine and (not best or r.buyout < best.buyout) then best = r end
        end
        if not best then
            listing[c.lk] = nil
            if none then return none() end
            P.Banner("fail", c.name .. ": no one sells it for a buyout now.")
            return
        end
        listing[c.lk] = { auctionID = best.auctionID, buyout = best.buyout, link = best.link, at = GetTime() }
        if best.link then c.link = best.link end
        c.price = best.buyout
        if after then after(best)
        else P.Banner("ok", ("%s: %s, the cheapest. Press %s to buy it."):format(c.name, SG.Money(best.buyout),
            IMF.Glyphs.Markup("PAD1", 15)), 15) end
        P.Render()
    end)
end

local function Bought(b)
    listing[b.c.lk] = nil
    local sc = scans[b.key]
    if sc then
        for i = #sc.results, 1, -1 do if sc.results[i] == b.c then table.remove(sc.results, i) end end
    end
    bought[b.key] = bought[b.key] or {}
    bought[b.key][b.c.at] = b.c.name
    IMF.Print(("Bought %s for %s. It's in your mailbox."):format(b.link or b.c.link or b.c.name, SG.Money(b.price)))
    P.Banner("ok", ("Bought %s for %s. It's in your mailbox."):format(b.c.name, SG.Money(b.price)))
end

-- A buy, in two steps: the confirm window, with the live price (looked up
-- when the last check is over a minute old or the listing changed, ahead of
-- everything waiting), then, on your confirm, the purchase, always ending
-- in a banner: bought, refused (and why), or no answer
local function Purchase(c, l)
    if M.Watching() then return P.Banner("info", "Still waiting on the last purchase...") end
    local budget = SG.Budget()
    if l.buyout > (GetMoney() or 0) then return P.Banner("fail", "Not bought: you don't have enough money for it.") end
    if budget and l.buyout > budget then return P.Banner("fail", "Not bought: it's above your budget.") end
    local ok = pcall(C_AuctionHouse.PlaceBid, l.auctionID, l.buyout)
    if not ok then return P.Banner("fail", "Not bought: the auction house didn't take the order. Try again.") end
    local b = { c = c, auctionID = l.auctionID, key = SG.Profile().profile.key, price = l.buyout, link = l.link }
    P.Banner("info", ("Buying %s for %s..."):format(c.name, SG.Money(l.buyout)))
    M.Watch({ name = c.name, onDone = function(done, why)
        if done then
            Bought(b)
        elseif done == false then
            listing[c.lk] = nil
            P.Banner("fail", ("Couldn't buy %s: %s."):format(c.name, why or "the auction house said no"))
            IMF.Print(("Couldn't buy %s: %s."):format(c.link or c.name, why or "the auction house said no"))
        else
            P.Banner("fail", ("No answer buying %s: it most likely didn't go through. Check your mail before trying again."):format(c.name))
        end
        P.Render()
    end })
end

local function Lines(c, price, was)
    local back = c.back or 0
    local lines = {
        { "Upgrade", c.empty and "New slot" or ("+" .. Pct(c.gain)), { 0.35, 1, 0.45 } },
        { "Buyout", price and SG.Money(price) or "checking..." },
        { "Costs you", price and SG.Money(math.max(0, price - back)) or "", { 0.85, 0.85, 0.85 } },
    }
    if back > 0 then lines[#lines + 1] = { "A vendor pays for yours", SG.Money(back), { 0.7, 0.7, 0.7 } } end
    if was and price and was ~= price then lines[#lines + 1] = { "Was", SG.Money(was), { 0.7, 0.7, 0.7 } } end
    return lines
end

local pick = {}      -- (the overview: slot -> index of the option picked)
local Options        -- (below, with the overview's pane)
local function OpenBuy(c)
    if M.Watching() then return P.Banner("info", "Still waiting on the last purchase...") end
    local l = listing[c.lk]
    local fresh = l and GetTime() - l.at <= 60
    if fresh then
        local r = M.Listing(c.key, l.auctionID)
        if not r or r.buyoutAmount ~= l.buyout then fresh = false end
    end
    local was = (l and l.buyout) or c.price
    local o = { icon = c.icon, name = c.name, color = QualityColor(c.quality), okText = "Buy",
        ready = fresh and true or false, lines = Lines(c, fresh and l.buyout or nil),
        wait = "Checking the price now...", onOK = function() Purchase(c, listing[c.lk]) end }
    if SG.List then SG.List.Offer(o, { itemID = c.key and c.key.itemID, key = c.key, name = c.name }, 1) end
    P.Confirm(o)
    if fresh then return end
    listing[c.lk] = nil
    Look(c, function(best)
        if P.Confirming() ~= o then return end
        local changed = was and best.buyout ~= was
        P.ConfirmUpdate({ ready = true, lines = Lines(c, best.buyout, was),
            warn = changed and ("The price changed since the search: %s, now %s."):format(SG.Money(was), SG.Money(best.buyout)) or nil })
    end, function()
        if P.Confirming() ~= o then return end
        P.ConfirmUpdate({ ready = false, wait = "No one sells it for a buyout now.", okText = false })
    end)
end

---------------------------------------------------------------------------
-- The tab
---------------------------------------------------------------------------
local VIEWS = { { "slots", "gain" }, { "overview", "gain" }, { "mix", "gain" }, { "all", "gain" }, { "all", "pergold" }, { "all", "price" } }
local VIEW_NAMES = { slots = "By slot", overview = "Overview: the best in each slot", mix = "Best mix within budget", gain = "All: biggest gain",
    pergold = "All: gain a gold", price = "All: price" }

function T.Act(row, action)
    local s = IMF.DB("signet")
    if action == "X" then
        local i = 1
        for n, v in ipairs(VIEWS) do if v[1] == s.view and (v[1] ~= "all" or v[2] == s.sort) then i = n end end
        local v = VIEWS[i % #VIEWS + 1]
        s.view, s.sort = v[1], v[2]
        P.state.focus, P.state.top, P.state.focusId = 1, 1, nil
        P.Message("Sorted: " .. (v[1] == "all" and VIEW_NAMES[v[2]] or VIEW_NAMES[v[1]]))
    elseif action == "R3" then
        T.Scan()
    elseif (action == "right" or action == "left") and s.view == "overview" then
        -- (the overview: the option picked for this slot)
        if row and row.slot then
            local options = Options(row)
            if #options > 0 then
                pick[row.slot] = math.max(1, math.min(#options, (pick[row.slot] or 1) + (action == "right" and 1 or -1)))
                PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
            end
        end
    elseif row and row.kind == "header" and row.slot and action == "A" then
        -- (a slot: the first few, then all, then folded away)
        local f = fold[row.slot]
        local g = Groups((scans[SG.Profile().profile.key] or {}).results or {}, SG.Budget())[row.slot]
        local more = g and #g.within > (s.perSlot or 3)
        if f == nil then fold[row.slot] = more and "all" or "folded"
        elseif f == "all" then fold[row.slot] = "folded"
        else fold[row.slot] = nil end
        PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
    elseif row and row.slot and s.view == "overview" and (action == "A" or action == "hold") then
        local options = Options(row)
        local c = options[math.min(pick[row.slot] or 1, #options)]
        if c then OpenBuy(c) else P.Banner("warn", "Nothing within your budget in this slot.") end
    elseif row and row.cand and (action == "A" or action == "hold") then
        if row.dim then return P.Banner("warn", "It's beyond your budget: raise the budget (Y) to buy it.") end
        OpenBuy(row.cand)
    end
end

function T.Shown()
    local key = SG.Profile().profile.key
    local sc = scans[key]
    if IMF.DB("signet").autoScan and M.IsOpen() and (not sc or GetTime() - sc.at > 600) then T.Scan() end
end
T.ProfileChanged = T.Shown
function T.BudgetChanged() end
function T.Blurb() return "Better gear within your budget" end

local function OverviewTotal()
    local t = T.overviewTotal
    if not t or t.count == 0 then return nil end
    return ("The best in every slot: %d %s for %s"):format(t.count, t.count == 1 and "item" or "items", SG.Money(t.total))
end
function T.Status()
    if IMF.DB("signet").view == "overview" then
        local total = OverviewTotal()
        if total then return total end
    end
    local sc = scans[SG.Profile().profile.key]
    if not sc then return "" end
    if not sc.done then return "Searching..." end
    local mins = math.floor((GetTime() - sc.at) / 60)
    local detail = ""
    if (sc.detailTotal or 0) > 0 and sc.detailDone < sc.detailTotal then
        detail = (" · checking items with random stats: %d of %d"):format(sc.detailDone, sc.detailTotal)
    end
    return ("%d upgrades among %d items · searched %s"):format(#sc.results, sc.count or 0,
        mins < 1 and "just now" or (mins .. " min ago")) .. detail .. (sc.waiting and " · loading item data..." or "")
end

---------------------------------------------------------------------------
-- The overview's pane: the focused slot's other options (left / right picks
-- one, A buys the one picked; a click picks it too)
---------------------------------------------------------------------------
local OW = {}
function T.PaneWidth() return IMF.DB("signet").view == "overview" and 360 or nil end
function T.BuildPane(root)
    local bg = root:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.45)
    OW.title = root:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    OW.title:SetPoint("TOPLEFT", 10, -10)
    OW.title:SetText("Other options")
    OW.rows = {}
    for i = 1, 9 do
        local r = CreateFrame("Button", nil, root)
        r:SetHeight(34)
        r:SetPoint("TOPLEFT", 6, -32 - (i - 1) * 36)
        r:SetPoint("TOPRIGHT", -6, -32 - (i - 1) * 36)
        r:RegisterForClicks("LeftButtonUp")
        r.bg = r:CreateTexture(nil, "BACKGROUND")
        r.bg:SetAllPoints()
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(28, 28)
        r.icon:SetPoint("LEFT", 4, 0)
        r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 0)
        r.name:SetPoint("RIGHT", r, "RIGHT", -60, 0)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.sub:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, 0)
        r.sub:SetTextColor(0.75, 0.75, 0.75)
        r.gain = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.gain:SetPoint("RIGHT", -6, 0)
        r.gain:SetTextColor(0.35, 1, 0.45)
        r:SetScript("OnClick", function(self)
            local row = P.Focused()
            if row and row.slot then pick[row.slot] = self.index; P.Render() end
        end)
        OW.rows[i] = r
    end
    OW.hint = root:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    OW.hint:SetPoint("BOTTOMLEFT", 10, 10)
    OW.hint:SetPoint("BOTTOMRIGHT", -10, 10)
    OW.hint:SetJustifyH("LEFT")
    OW.hint:SetTextColor(0.7, 0.7, 0.7)
end
Options = function(row)
    local ov = row and row.slot and T.overview and T.overview[row.slot]
    return ov and ov.options or {}, ov and ov.stronger
end
function T.DrawPane(row)
    local options, stronger = Options(row)
    local slot = row and row.slot
    local at = slot and math.min(pick[slot] or 1, math.max(1, #options)) or 1
    OW.title:SetText(slot and ("Other options: " .. (SLOT_NAMES[slot] or "")) or "Other options")
    for i, r in ipairs(OW.rows) do
        local c = options[i]
        local beyondRow = not c and i == #options + 1 and stronger
        c = c or (beyondRow and stronger)
        if c then
            r.index = i
            r.icon:SetTexture(c.icon)
            local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[c.quality or 1]
            r.name:SetText(c.name)
            if q then r.name:SetTextColor(q.r, q.g, q.b) end
            r.sub:SetText(SG.Money(c.price) .. (beyondRow and "  |cffffd100beyond your budget|r" or "")
                .. (c.top and "  |cffffd100Top pick|r" or "") .. (c.deal and "  |cff59ff73Best deal|r" or ""))
            r.gain:SetText(c.empty and "New" or ("+" .. Pct(c.gain)))
            r:SetAlpha(beyondRow and 0.55 or 1)
            if i == at and not beyondRow then r.bg:SetColorTexture(1, 0.82, 0, 0.25)
            else r.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.05 or 0.02) end
            r:Show()
        else
            r:Hide()
        end
    end
    OW.hint:SetText(#options > 0 and ("%s%s pick an option   %s buy it"):format(IMF.Glyphs.Markup("PADDLEFT", OW.hint),
        IMF.Glyphs.Markup("PADDRIGHT", OW.hint), IMF.Glyphs.Markup("PAD1", OW.hint)) or "Nothing within your budget here.")
end

-- (still coming in: the search, or the random-stats items' own listings)
function T.Busy()
    local sc = scans[SG.Profile().profile.key]
    if not sc then return nil end
    if not sc.done then return "Searching the auction house... the list fills in as results come." end
    if (sc.detailTotal or 0) > 0 and sc.detailDone < sc.detailTotal then
        return ("Updating: items with random stats, %d of %d. The list may still change."):format(sc.detailDone, sc.detailTotal)
    end
end

function T.Legend()
    local H = P.Hint
    local row = P.Focused()
    if row and row.kind == "header" then
        return { H({ "PAD1" }, "More / fold", "A"), H({ "PAD3" }, "Sort", "X"), H({ "PADLSTICK" }, "Filters", "L3"),
            H({ "PADLTRIGGER" }, "Slot", "groupPrev"), H({ "PADRTRIGGER" }, "Slot", "groupNext"),
            H({ "PADRSTICK" }, "Search", "R3"), H({ "PAD2" }, "Back", "B") }
    end
    local list = {}
    if IMF.DB("signet").view == "overview" then
        list[#list + 1] = H({ "PADDLEFT" }, "Option", "left")
        list[#list + 1] = H({ "PADDRIGHT" }, "Option", "right")
    end
    for _, h in ipairs({ H({ "PAD1" }, "Buy...", "A"), H({ "PAD3" }, "Sort", "X"), H({ "PAD4" }, "Budget", "Y"),
        H({ "PADLSTICK" }, "Filters", "L3"),
        H({ "PADLTRIGGER" }, "Slot", "groupPrev"), H({ "PADRTRIGGER" }, "Slot", "groupNext"),
        H({ "PADBACK" }, "Tooltip", "BACK"), H({ "PADRSTICK" }, "Search", "R3"), H({ "PAD2" }, "Back", "B") }) do
        list[#list + 1] = h
    end
    return list
end

P.Tab(T)
