-- Signet's Consumables tab: food and drink, potions, elixirs, flasks,
-- bandages, scrolls and the like, for the character's level, by the game's
-- own auction categories (its Consumables and their kinds; read, never
-- changed).
-- Each kind a group (folding like Upgrades' slots). What an item does is
-- read off its tooltip ("Increases Agility by 25", "+12 Stamina and
-- Spirit", "Restores 1200 mana") and weighed with the stats the profile
-- shopped for values (Pawn's scale when one is chosen, as on Upgrades; else
-- the class and talent tree's weights): what suits it first, the strongest
-- of those first; what does nothing for it (Agility for a mage, mana for a
-- warrior) is left out (L3: show it anyway). What gives no stats (health
-- potions, bandages) goes by level, as before.
--   Top pick   what suits you best (the strongest you can use)
--   Best deal  the most of it for the gold among the strong ones
-- Left / right the quantity to buy; A opens the confirm window (a
-- commodity's total asked of the auction house as it opens), A there buys
-- at that total; every purchase ends in a banner: bought, refused (and why)
-- or no answer.
local IMF = ImmersedForever
local SG = IMF.Signet
local M, P = SG.Market, SG.Panel
local T = { name = "Consumables", under = "Buy", keys = { left = true, right = true }, profile = true }
SG.Consumables = T

IMF.RegisterDefaults({ signet = { consumablesAll = false } })

local TAG = "consumables"
local QTY = { 1, 5, 10, 20, 40 }
local scan        -- { kinds = { { name, filters, results, done } }, at, level }
local qtyOf = {}  -- itemID -> quantity to buy
local fold = {}   -- kind name -> "all" | "folded"
local quote       -- { itemID, qty, unit, total } while a commodity's price is asked

---------------------------------------------------------------------------
-- The kinds: the game's Consumables category and its subcategories
---------------------------------------------------------------------------
function T.Blurb() return "Food, potions and elixirs for your level" end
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

-- (whom it shops for: Upgrades' profile, its level; you by default)
local function Profile()
    local ok, pr = pcall(SG.Profile)
    return ok and pr or nil
end
local function Level()
    local pr = Profile()
    local l = pr and pr.profile and pr.profile.level
    if pr and pr.key ~= "me" and IMF.Number(l) then return l end
    return UnitLevel and UnitLevel("player") or 1
end

---------------------------------------------------------------------------
-- What it does: read off the tooltip, cached by item
---------------------------------------------------------------------------
local STATS = {
    strength = "str", agility = "agi", stamina = "sta", intellect = "int", spirit = "spi",
    armor = "armor", ["attack power"] = "ap", ["ranged attack power"] = "rap",
    ["spell power"] = "sp", ["spell damage"] = "sp", ["healing"] = "heal",
    ["critical strike"] = "sec", ["hit"] = "sec", ["haste"] = "sec",
}
local effects = {}
-- { stats = { agi = 25 }, mana = true, health = true } (nil while loading)
local function Effect(itemID)
    if effects[itemID] then return effects[itemID] end
    local lines = IMF.Items.TipLines and IMF.Items.TipLines(itemID)
    if not lines then return nil end
    local e = { stats = {} }
    local function add(word, n)
        word = word:lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("^your ", "")
        word = word:gsub(" rating$", "")
        local key = STATS[word]
        n = tonumber(n)
        if key and n then e.stats[key] = math.max(e.stats[key] or 0, n) end
    end
    for i = 2, #lines do
        local l = lines[i]:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        local low = l:lower()
        -- (requirements, flavour text and the like: not what it does)
        if not low:find("^requires") then
            -- "Increases your Agility by 25", "increases Strength and Stamina by 10"
            for what, n in low:gmatch("increases? ([%a ]-) by (%d+)") do
                local a, b = what:match("^(.-) and (.-)$")
                if a then add(a, n) add(b, n) else add(what, n) end
            end
            -- "+25 Agility", "gain 12 Stamina and Spirit for 15 min"
            for n, what in low:gmatch("(%d+) ([%a ]+)") do
                what = what:gsub(" for .*$", ""):gsub(" until .*$", ""):gsub(" while .*$", ""):gsub(" to .*$", "")
                local a, b = what:match("^(.-) and (.-)$")
                if a then add(a, n) add(b, n) else add(what, n) end
            end
            local mp5 = low:match("(%d+) mana every 5 sec") or low:match("(%d+) mana per 5")
            if mp5 then e.stats.mp5 = tonumber(mp5) end
            if low:find("restores? [%d%s%-to]*mana") or low:find("%d+ mana over") then e.mana = true end
            if low:find("restores? [%d%s%-to]*health") or low:find("%d+ health over") then e.health = true end
        end
    end
    effects[itemID] = e
    return e
end
T.Effect = Effect

-- How much it does for the profile: a number (0: nothing), or nil for
-- what gives no stats (judged by level instead)
local function Fit(e, weights, mana)
    if not e then return nil end
    local total, any = 0, false
    for k, v in pairs(e.stats) do
        any = true
        total = total + v * (weights[k] or 0)
    end
    if any then return total end
    -- (mana alone, for a class without it: nothing)
    if e.mana and not e.health and not mana then return 0 end
    return nil
end
T.Fit = Fit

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

-- A kind's items, what suits the profile first: { itemID, key, name,
-- level, unit, available, commodity, icon, quality, link, fit }; and how
-- many were left out as doing nothing for it
local function Items(kind)
    local out, waiting, skipped = {}, false, 0
    local pr = Profile()
    local who = pr and pr.profile or IMF.Items.Me()
    local weights = IMF.Items.Weights and IMF.Items.Weights(who) or {}
    local mana = not IMF.Items.UsesMana or IMF.Items.UsesMana(who)
    local all = IMF.DB("signet").consumablesAll
    for _, r in ipairs(kind.results or {}) do
        local id = r.key and r.key.itemID
        local d = id and ItemData(id)
        if not d then
            waiting = waiting or id ~= nil
        elseif d.level <= (scan and scan.level or Level()) then
            local fit = Fit(Effect(id), weights, mana)
            if fit == 0 and not all then
                skipped = skipped + 1
            else
                local info = KeyInfo(r.key)
                out[#out + 1] = { itemID = id, key = r.key, name = d.name, level = d.level, unit = r.price,
                    available = r.quantity, commodity = info and info.isCommodity, icon = d.icon, quality = d.quality,
                    link = d.link, stack = d.stack, fit = fit }
            end
        end
    end
    table.sort(out, function(a, b)
        -- (what suits you first, the most first; then by level)
        local fa, fb = a.fit or -1, b.fit or -1
        if (fa > 0) ~= (fb > 0) then return fa > 0 end
        if fa > 0 and math.abs(fa - fb) > 1e-6 then return fa > fb end
        if a.level ~= b.level then return a.level > b.level end
        return (a.unit or 0) < (b.unit or 0)
    end)
    local top = out[1]
    if top then
        top.top = true
        local deal, dealValue
        for _, c in ipairs(out) do
            local strong
            if (top.fit or 0) > 0 then strong = (c.fit or 0) >= top.fit * 0.75
            else strong = (c.fit or 0) <= 0 and c.level >= top.level - 5 end
            if strong and (c.unit or 0) > 0 then
                -- (the most it does for each copper; level stands in for what gives no stats)
                local value = ((top.fit or 0) > 0 and c.fit or 1) / c.unit
                if not dealValue or value > dealValue then deal, dealValue = c, value end
            end
        end
        if deal then deal.deal = true end
    end
    return out, waiting, skipped
end
T.Items = Items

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

-- A kind's header folds it (A): open, its first few shown, a "Show all"
-- row under them for the rest; folded, nothing under it. The header's mark
-- says what A does: minus when it's open, plus when it's folded.
local function MoreRow(group, text)
    return { kind = "item", id = "more:" .. group, more = group, text = "|cffaaaaaa" .. text .. "|r", cols = {} }
end

function T.Rows()
    if not scan then
        return { { kind = "note", text = M.IsOpen() and "Press R3 to search for consumables." or "Open the auction house." } }
    end
    local rows = {}
    local per = IMF.DB("signet").perSlot or 3
    local hidden = 0
    for _, kind in ipairs(scan.kinds) do
        local items, waiting, skipped = Items(kind)
        hidden = hidden + (skipped or 0)
        if #items > 0 or not IMF.DB("signet").hideEmpty then
            local f = fold[kind.name]
            local count = #items == 0 and "" or f == "folded" and ("  |cffaaaaaa(%d, folded)|r"):format(#items)
                or (f == "all" or #items <= per) and ("  |cffaaaaaa(%d)|r"):format(#items)
                or ("  |cffaaaaaa(%d of %d)|r"):format(per, #items)
            rows[#rows + 1] = { kind = "header", text = kind.name .. count, toggle = #items > 0, group = kind.name,
                right = not kind.done and "searching..."
                    or ((skipped or 0) > 0 and ("%d not for you"):format(skipped)) or nil,
                more = f == "folded" }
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
                if deal and not dealShown then
                    rows[#rows + 1] = ItemRow(deal)
                    shown = shown + 1
                end
                if f ~= "all" and #items > shown then
                    rows[#rows + 1] = MoreRow(kind.name, ("Show all %d"):format(#items))
                elseif f == "all" and #items > per then
                    rows[#rows + 1] = MoreRow(kind.name, "Show fewer")
                end
                if #items == 0 and kind.done then
                    rows[#rows + 1] = { kind = "note", text = waiting and "Loading the items..."
                        or (skipped or 0) > 0 and "Nothing here does anything for you (L3: show it anyway)."
                        or "None for your level now.", dim = true }
                end
            end
        end
    end
    if #rows == 0 then rows[1] = { kind = "note", text = "Nothing for your level is listed now." } end
    return rows
end

function T.Summary()
    return ("Level %d · what suits you first   %s Filters"):format(scan and scan.level or Level(),
        IMF.Glyphs.Markup("PADLSTICK", 18))
end

local function Step(list, cur, dir)
    local i = 1
    for n, v in ipairs(list) do if v == cur then i = n end end
    return list[(i - 1 + dir) % #list + 1]
end

function T.ProfileChanged()
    if scan and scan.level ~= Level() then T.Scan() end
end

-- (L3: whom it shops for, its talent tree and Pawn scale: the same as
-- Upgrades', one choice for both tabs)
function T.Filters()
    local s = IMF.DB("signet")
    local pr = Profile() or { key = "me", label = "You", profile = IMF.Items.Me() }
    local list = {
        { text = "Shopping for", value = pr.label or "You",
            Change = function(dir)
                local all = SG.Profiles()
                local i = 1
                for n, p in ipairs(all) do if p.key == s.profile then i = n end end
                s.profile = all[(i - 1 + dir) % #all + 1].key
                T.ProfileChanged()
            end },
        { text = "Show what does nothing for them", value = s.consumablesAll and "Yes" or "No",
            Change = function() s.consumablesAll = not s.consumablesAll end },
    }
    local trees = SG.TREES and SG.TREES[pr.profile.class or ""]
    if trees then
        local tree, chosen = SG.TreeOf(pr)
        local options = { 0 }
        for i = 1, #trees do options[#options + 1] = i end
        list[#list + 1] = { text = "Talent tree",
            value = chosen and trees[tree] or ("Found: " .. (trees[pr.profile.tree or 0] or "none yet")),
            Change = function(dir)
                s.trees = s.trees or {}
                s.trees[pr.key] = Step(options, chosen and tree or 0, dir)
            end }
    end
    local scales = IMF.Items.PawnScales and IMF.Items.PawnScales() or {}
    if #scales > 0 then
        local names, labels = { "" }, {}
        for _, sc in ipairs(scales) do names[#names + 1] = sc.name; labels[sc.name] = sc.label end
        local cur = pr.profile.pawn or ""
        list[#list + 1] = { text = "Weighed by",
            value = cur == "" and "Built-in weights" or ("Pawn: " .. (labels[cur] or cur)),
            Change = function(dir)
                s.pawnScales = s.pawnScales or {}
                s.pawnScales[pr.key] = Step(names, cur, dir)
            end }
    else
        list[#list + 1] = { text = "Weighed by", value = "Built-in weights (install Pawn for its scales)",
            Change = function() end }
    end
    return list
end

---------------------------------------------------------------------------
-- Buying
---------------------------------------------------------------------------
local hold = IMF.Glyphs.Markup("PAD1", 20)

local function Done(c, qty)
    return function(ok, why)
        if ok then
            if SG.List then SG.List.Bought(c.itemID, qty) end
            local text = ("Bought %s%s. It's in your mailbox."):format(qty > 1 and (qty .. " x ") or "", c.name)
            P.Banner("ok", text)
            IMF.Print(text)
            if c.onBought then c.onBought() else T.Scan() end
        elseif ok == false then
            P.Banner("fail", ("Couldn't buy %s: %s."):format(c.name, why or "the auction house said no"))
            if c.onFail then c.onFail() end
        else
            if c.onFail then c.onFail() end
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
        lines = lines(nil), wait = "Asking the auction house for the total...",
        onCancel = function()
            T.HoldCancel()
            if c.onCancel then c.onCancel() end
        end }
    -- (not when it's the list doing the buying)
    if SG.List and not c.listed then SG.List.Offer(o, c, qty) end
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
            if not ok then
                if c.onFail then c.onFail() end
                return P.Banner("fail", "Not bought: the auction house didn't take the order. Try again.")
            end
            P.Banner("info", ("Buying %d x %s for %s..."):format(qty, c.name, SG.Money(q.total)))
            M.Watch({ name = c.name, onDone = Done(c, qty) })
        end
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
            if not ok then
                if c.onFail then c.onFail() end
                return P.Banner("fail", "Not bought: the auction house didn't take the order. Try again.")
            end
            P.Banner("info", ("Buying %s for %s..."):format(c.name, SG.Money(best.buyout)))
            M.Watch({ name = c.name, onDone = Done(c, 1) })
        end
        P.ConfirmUpdate({ ready = true, lines = lines(best.buyout),
            warn = best.buyout > c.unit * 1.1 and ("It was %s when last looked at."):format(SG.Money(c.unit)) or nil })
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
        -- (nothing was bought: an order of several must not count it)
        if c and c.onGone then c.onGone() elseif c and c.onBought then c.onBought() else T.Scan() end
    end
end)

---------------------------------------------------------------------------
-- The pad
---------------------------------------------------------------------------
function T.Act(row, action)
    if action == "R3" then return T.Scan() end
    if row and row.kind == "header" and row.group and action == "A" then
        -- (open: fold it; folded: open it as it was)
        if fold[row.group] == "folded" then fold[row.group] = nil else fold[row.group] = "folded" end
        PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
        return
    end
    if row and row.more and (action == "A" or action == "hold") then
        fold[row.more] = fold[row.more] ~= "all" and "all" or nil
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
    if row and (row.kind == "header" or row.more) then
        local what = row.more and (fold[row.more] == "all" and "Show fewer" or "Show all")
            or (fold[row.group] == "folded" and "Open" or "Fold")
        return { H({ "PAD1" }, what, "A"), H({ "PADLSTICK" }, "Filters", "L3"), H({ "PAD4" }, "Budget", "Y"),
            H({ "PADLTRIGGER" }, "Kind", "groupPrev"), H({ "PADRTRIGGER" }, "Kind", "groupNext"),
            H({ "PADRSTICK" }, "Search", "R3"), H({ "PAD2" }, "Back", "B") }
    end
    return { H({ "PADDLEFT" }, "Amount", "left"), H({ "PADDRIGHT" }, "Amount", "right"), H({ "PAD1" }, "Buy...", "A"),
        H({ "PAD4" }, "Budget", "Y"), H({ "PADLSTICK" }, "Filters", "L3"), H({ "PADLTRIGGER" }, "Kind", "groupPrev"),
        H({ "PADRTRIGGER" }, "Kind", "groupNext"), H({ "PADBACK" }, "Tooltip", "BACK"), H({ "PADRSTICK" }, "Search", "R3"),
        H({ "PAD2" }, "Back", "B") }
end

P.Tab(T)
