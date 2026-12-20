-- Signet's Auctions tab: your own auctions, on the pad. Four groups:
--   Undercut   still listed, and someone asks less for the same item
--   Listed     still listed, yours the cheapest (or not checked yet)
--   Sold       the gold is on its way by mail
--   Came back  expired or cancelled: back by mail; once it's in your bags,
--              A relists it at a fresh price (Sell's Post window)
-- Each listed item is looked up as the tab opens (one search an item, after
-- the list itself), so the undercut check is the live market's. A on a
-- listed auction: Cancel... (the confirm window; A cancels, the deposit
-- isn't returned). R3 looks again, L3 the filters, View the tooltip, B
-- back to the game's tabs. A banner says how many were undercut, once a look.
-- What expired is worked out from what was listed before: an auction gone
-- from the list after its time ran out, never seen sold, expired; one the
-- list still shows after its time ran out (Forever keeps some) is taken
-- off it as expired too. "Came back" clears itself: what you relisted,
-- what reached your bags and then left them (sold, used), and anything
-- older than the days the filters keep (3 by default). X drops one by
-- hand; L3 clears them all. What sold stays a few hours, while its gold is
-- on the way. Per realm and faction.
-- Y switches to the sales history (History.lua): one line an item, what it
-- sold for, how long it took, and what keeps coming back unsold. A there
-- opens Sell's Post window for it (when it's in your bags), X forgets it,
-- Y or B back to your auctions.
local IMF = ImmersedForever
local SG = IMF.Signet
local M, P = SG.Market, SG.Panel
local HI = SG.History
local T = { name = "Auctions", budget = false, chips = false, tipKey = "auctionsTooltip" }
SG.Auctions = T

IMF.RegisterDefaults({
    signet = {
        auctionsCheck = true, auctionsSold = true, auctionsSort = "time", auctionsKeep = 3,
        auctionsSeen = {}, auctionsBack = {},
    },
})
-- (what you listed and what came back are data, not settings: never in a
-- profile, an export or an import)
if IMF.Profiles and IMF.Profiles.KeepOut then IMF.Profiles.KeepOut("signet", { "auctionsSeen", "auctionsBack" }) end

local AH = C_AuctionHouse
local TAG = "auctions"
local FRESH = 120            -- seconds an undercut check stays current
local KEEP_DAYS = { 1, 2, 3, 7 }  -- how long "Came back" can remember (the filters)
local BACK_MAX = 40          -- the most "Came back" holds
local SOLD_KEEP = 3 * 3600   -- a sold auction the list still shows, after this: gone
local LATE = 3600            -- past the end of its time, still listed: expired
local CHECK_MAX = 40         -- items looked up in one go
local GREY = { 0.7, 0.7, 0.7 }
local RED = { 1, 0.45, 0.4 }
local GREEN = { 0.4, 1, 0.5 }
local AMBER = { 1, 0.75, 0.2 }
local function S() return IMF.DB("signet") end
local function Glyph(key, size) return IMF.Glyphs.Markup(key, size or 20) end

local owned = { list = {}, done = false, at = nil, asking = false }
local market = {}            -- key string -> { lowest, mine, at, searching }
local cancelling = {}        -- auctionID -> true: asked to cancel
local check = nil            -- { left, undercut, told }: the current look
local watch                  -- a cancel waiting for its answer
local view = "auctions"      -- or "history" (Y)

local function RealmKey()
    return (GetRealmName and GetRealmName() or "?") .. "-" .. tostring(UnitFactionGroup and UnitFactionGroup("player") or "?")
end
local function Mine(field)
    local s = S()
    s[field] = s[field] or {}
    local k = RealmKey()
    s[field][k] = s[field][k] or {}
    return s[field][k]
end

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------
local function QualityColor(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if c then return { c.r, c.g, c.b } end
    return { 1, 1, 1 }
end

local function KeyInfo(key)
    if not (key and AH and AH.GetItemKeyInfo) then return nil end
    local ok, info = pcall(AH.GetItemKeyInfo, key)
    return ok and type(info) == "table" and info or nil
end

-- (an auction's item: { id, name, icon, quality, link, commodity })
-- The name is the first that has any letters, from the auction's link
-- (with its suffix: "of the Gorilla"), the item's info, then the item key's.
-- On Forever the key's name can come back blank for gear, which left the
-- undercut rows nameless; a name still missing is looked up again as the
-- rows are drawn.
local function Named(s) return type(s) == "string" and s:find("%S") and s or nil end
local function Icon(i) return ((type(i) == "number" and i > 0) or Named(i)) and i or nil end
local function Describe(a)
    local id = a.key and a.key.itemID
    local info = KeyInfo(a.key)
    local get = C_Item and C_Item.GetItemInfo or _G.GetItemInfo
    local name, link, quality, icon, stack
    if get and (a.link or id) then
        local ok, n, l, q, _, _, _, _, st, _, ic = pcall(get, a.link or id)
        if ok then name, link, quality, stack, icon = n, l, q, st, ic end
    end
    if not (Named(name) and Icon(icon)) and get and id and a.link then
        local ok, n, _, q, _, _, _, _, st, _, ic = pcall(get, id)
        if ok then
            name, quality, icon = Named(name) or n, quality or q, Icon(icon) or ic
            stack = stack or st
        end
    end
    local commodity = info and info.isCommodity
    if commodity == nil then commodity = (stack or 1) > 1 end
    link = a.link or link
    local icon2 = Icon(info and info.iconFileID) or Icon(icon)
    if not icon2 and id and C_Item and C_Item.GetItemIconByID then
        local ok, ic = pcall(C_Item.GetItemIconByID, id)
        icon2 = ok and Icon(ic) or nil
    end
    return { id = id, name = Named(link and link:match("%[(.-)%]")) or Named(name) or Named(info and info.itemName),
        icon = icon2, quality = (info and info.quality) or quality, link = link, commodity = commodity and true or false }
end

-- (a name or icon missing at first, filled in once the game has it)
local function Fill(a)
    if a.item.name and a.item.icon then return end
    local again = Describe(a)
    a.item.name = a.item.name or again.name
    a.item.icon = a.item.icon or again.icon
    a.item.quality = a.item.quality or again.quality
end

-- What one of an auction asks. A commodity's buyout is the price each (as
-- the game's own Auctions tab shows it); gear's is the whole auction's.
local function Unit(a)
    local b = IMF.Number(a.buyout) and a.buyout > 0 and a.buyout or nil
    if not b then return nil end
    if a.commodity then return b end
    return math.floor(b / math.max(1, a.quantity or 1))
end
T.Unit = Unit

---------------------------------------------------------------------------
-- Time left
---------------------------------------------------------------------------
-- (the game's bands: the most each can mean, in seconds)
local BAND_MAX = { [0] = 30 * 60, 2 * 3600, 12 * 3600, 48 * 3600 }
local BAND_TEXT = { [0] = "< 30 min", "30 min - 2 h", "2 - 12 h", "12 - 48 h" }

local function TimeText(a)
    local sec = IMF.Number(a.seconds) and a.seconds or nil
    if sec then
        if sec < 3600 then return math.max(1, math.floor(sec / 60)) .. " min" end
        local h = math.floor(sec / 3600)
        return h .. " h" .. (h < 10 and ((" %d min"):format(math.floor(sec % 3600 / 60))) or "")
    end
    return BAND_TEXT[a.timeLeft or -1] or "?"
end

-- (the latest it can run to: the seconds when the game gives them, else the
-- end of its band)
local function EndsBy(a)
    if IMF.Number(a.seconds) then return time() + a.seconds end
    local most = BAND_MAX[a.timeLeft or -1]
    return most and (time() + most) or nil
end

---------------------------------------------------------------------------
-- What came back: an auction gone from the list after its time ran out
-- (never seen sold), or one you cancelled
---------------------------------------------------------------------------
local function CameBack(entry, why)
    if entry.backed then return end
    entry.backed = true
    local back = Mine("auctionsBack")
    back[#back + 1] = { id = entry.id, link = entry.link, name = entry.name, icon = entry.icon, quality = entry.quality,
        qty = entry.qty, unit = entry.unit, why = why, at = time() }
    while #back > BACK_MAX do table.remove(back, 1) end
    HI.Back(entry, why)
end

local function KeepFor()
    local d = S().auctionsKeep
    return (IMF.Number(d) and d > 0 and d or 3) * 86400
end

local InBags
-- (too old, or in your bags once and gone from them since: sold, used, mailed)
local function Forget()
    local back = Mine("auctionsBack")
    local keep = KeepFor()
    for i = #back, 1, -1 do
        local e = back[i]
        local drop = time() - (e.at or 0) > keep
        if not drop and InBags and e.id then
            local have = InBags(e.id, e.link)
            if have > 0 then e.got = true
            elseif e.got then drop = true end
        end
        if drop then table.remove(back, i) end
    end
end
T.Forget = Forget

-- (still listed past the end of its time: the house won't sell it any more)
local function Ended(a, e)
    if a.status == 1 then return false end
    if IMF.Number(a.seconds) and a.seconds <= 0 then return true end
    return e and e.ends and time() > e.ends + LATE or false
end
T.Ended = Ended

-- (the list as it is now, against the one seen before)
local function Compare(list)
    local seen = Mine("auctionsSeen")
    local now = {}
    for _, a in ipairs(list) do now[a.auctionID] = a end
    for id, e in pairs(seen) do
        if not now[id] then
            -- (gone: cancelled; sold, when the game said so or the list
            -- showed it sold; run out. Gone early with no word of a sale
            -- isn't counted either way)
            if cancelling[id] or e.cancelled then CameBack(e, "cancelled")
            elseif e.sold or e.heardAt then HI.Sold(e)
            elseif e.ends and time() >= e.ends then CameBack(e, "expired") end
            seen[id] = nil
        end
    end
    -- (what's still worth showing: not run out, not sold hours ago)
    local keep = {}
    for _, a in ipairs(list) do
        local fresh = not seen[a.auctionID]
        local e = seen[a.auctionID] or {}
        e.id, e.link, e.name, e.icon, e.quality = a.item.id, a.item.link, a.item.name, a.item.icon, a.item.quality
        e.qty, e.unit = a.quantity, a.unit
        if fresh then
            -- (part of a commodity auction sold: a new sold auction, its
            -- start and the game's word of it the listing's it came from)
            local parent
            if a.status == 1 then
                for pid, p in pairs(seen) do
                    if pid ~= a.auctionID and p.id == e.id and not p.sold and (not parent or p.heardAt) then parent = p end
                end
            end
            if parent then
                e.postedAt, e.heardAt, e.seenAt, e.seenUnsold = parent.postedAt, parent.heardAt, parent.seenAt, true
                parent.heardAt = nil
            else
                e.postedAt = HI.Claim(e.id, e.unit, e.qty)
            end
        end
        if a.status == 1 and not e.soldAt then e.soldAt = time() end
        e.sold = e.sold or a.status == 1
        if e.sold then HI.Sold(e) end
        e.seenAt, e.seenUnsold = time(), not e.sold
        local by = EndsBy(a)
        -- (time left only shrinks: a band read again never moves the end later)
        if by and not (IMF.Number(a.seconds) and a.seconds <= 0) then e.ends = e.ends and math.min(e.ends, by) or by end
        seen[a.auctionID] = e
        if Ended(a, e) then
            CameBack(e, "expired")
        elseif not (e.sold and e.soldAt and time() - e.soldAt > SOLD_KEEP) then
            keep[#keep + 1] = a
        end
    end
    Forget()
    return keep
end
T.Compare = Compare

---------------------------------------------------------------------------
-- Looking things up: the list, then each listed item's market
---------------------------------------------------------------------------
local Render = function() if P.Current() == T then P.Render() end end

local function Undercut(a)
    local m = a.key and market[M.KeyString(a.key)]
    if not (m and m.at and m.lowest and a.unit) then return false end
    return m.lowest < a.unit
end
T.Undercut = Undercut

local function Tell()
    if not check or check.left > 0 or check.told then return end
    check.told = true
    local n, total = 0, 0
    for _, a in ipairs(owned.list) do
        if a.status ~= 1 then
            total = total + 1
            if Undercut(a) then n = n + 1 end
        end
    end
    if total == 0 then return end
    if n > 0 then
        P.Banner("warn", ("%d of your %d auctions %s undercut. Signet's Auctions tab lists them first."):format(
            n, total, n == 1 and "is" or "are"))
    elseif P.Current() == T then
        P.Banner("ok", "None of your auctions is undercut.", 4)
    end
end

local function LookUp(a, again)
    local k = M.KeyString(a.key)
    local m = market[k] or {}
    market[k] = m
    if m.searching or (not again and m.at and GetTime() - m.at < FRESH) then return false end
    m.searching = true
    M.Ask({ kind = "search", tag = TAG, key = a.key, commodity = a.commodity, cap = 60 }, function(results)
        m.searching = false
        local lowest
        for _, r in ipairs(results or {}) do
            if not r.mine then
                local unit = r.unit or (IMF.Number(r.buyout) and r.buyout > 0 and
                    math.floor(r.buyout / math.max(1, r.quantity or 1))) or nil
                if unit and (not lowest or unit < lowest) then lowest = unit end
            end
        end
        m.lowest, m.at = lowest, GetTime()
        if check then check.left = math.max(0, check.left - 1) end
        Tell()
        Render()
    end)
    return true
end

local function CheckAll(again)
    if not M.IsOpen() then return end
    local keys, n = {}, 0
    check = { left = 0 }
    for _, a in ipairs(owned.list) do
        local k = a.key and M.KeyString(a.key)
        if a.status ~= 1 and k and not keys[k] and n < CHECK_MAX then
            keys[k] = true
            n = n + 1
            if LookUp(a, again) then check.left = check.left + 1 end
        end
    end
    -- (all fresh already: nothing to wait for)
    if check.left == 0 and again then Tell() end
end

-- The list of your auctions; then, when the setting's on (or asked), the
-- market of each
function T.Look(again)
    if not M.IsOpen() then return P.Banner("warn", "Open the auction house first.") end
    -- (one look at a time; R3 starts over, and a look gone quiet is dropped)
    if owned.asking and not again and GetTime() - (owned.askedAt or 0) < 15 then return end
    M.Clear("owned", TAG)
    owned.asking, owned.askedAt = true, GetTime()
    -- (the lookups still waiting are dropped: asked again after the list)
    M.Clear("search", TAG)
    for _, m in pairs(market) do m.searching = false end
    check = nil
    M.Ask({ kind = "owned", tag = TAG, urgent = again }, function(results)
        owned.asking = false
        local list = {}
        for _, r in ipairs(results or {}) do
            local item = Describe(r)
            local a = { auctionID = r.auctionID, key = r.key, link = r.link or item.link, status = r.status,
                quantity = r.quantity or 1, buyout = r.buyout, bid = r.bid, bidder = r.bidder, timeLeft = r.timeLeft,
                seconds = r.seconds, item = item, commodity = item.commodity }
            a.unit = Unit(a)
            list[#list + 1] = a
        end
        owned.list, owned.done, owned.at = Compare(list), true, GetTime()
        if again or S().auctionsCheck ~= false then CheckAll(again) end
        Render()
    end)
    Render()
end

---------------------------------------------------------------------------
-- The rows
---------------------------------------------------------------------------
local SORTS = { "time", "name", "price" }
local SORT_NAMES = { time = "Time left", name = "Name", price = "Price" }

local function Sorted(list)
    local by = S().auctionsSort or "time"
    table.sort(list, function(a, b)
        if by == "name" and (a.item.name or "") ~= (b.item.name or "") then return (a.item.name or "~") < (b.item.name or "~") end
        if by == "price" and (a.unit or 0) ~= (b.unit or 0) then return (a.unit or 0) > (b.unit or 0) end
        local ta, tb = a.seconds or BAND_MAX[a.timeLeft or 3] or 0, b.seconds or BAND_MAX[b.timeLeft or 3] or 0
        if ta ~= tb then return ta < tb end
        return (a.item.name or "~") < (b.item.name or "~")
    end)
    return list
end

function InBags(id, link)
    local found = 0
    for _, bag in ipairs(IMF.BagIDs()) do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and (info.itemID == id or (link and info.hyperlink == link)) then
                found = found + (info.stackCount or 1)
            end
        end
    end
    return found
end
T.InBags = InBags

local function AuctionRow(a, under)
    Fill(a)
    local m = a.key and market[M.KeyString(a.key)]
    local lowest
    if m and m.searching and not m.at then lowest = "checking..."
    elseif m and m.at then lowest = m.lowest and SG.Money(m.lowest) or "only yours" end
    local sold = a.status == 1
    local sub
    if sold then sub = ("Sold: %s by mail"):format(SG.Money(math.floor((a.unit or 0) * (a.quantity or 1) * 0.95)))
    elseif under then sub = ("Someone asks %s less"):format(SG.Money(a.unit - m.lowest))
    elseif a.bidder then sub = "Someone has bid on it" end
    return {
        kind = "item", id = "a" .. tostring(a.auctionID), auction = a, icon = a.item.icon, link = a.link,
        color = QualityColor(a.item.quality), dim = sold,
        text = (a.item.name or ("Item " .. tostring(a.item.id))) .. ((a.quantity or 1) > 1 and (" |cffaaaaaax" .. a.quantity .. "|r") or ""),
        sub = sub,
        cols = { qty = tostring(a.quantity or 1), time = sold and "sold" or TimeText(a),
            each = a.unit and SG.Money(a.unit) or "no buyout", lowest = sold and "" or (lowest or "-") },
        colColors = { lowest = under and RED or (m and m.at and GREEN) or GREY, each = under and AMBER or nil },
        right = a.unit and SG.Money(a.unit) or "",
    }
end

---------------------------------------------------------------------------
-- The sales history (Y): one line an item
---------------------------------------------------------------------------
local function Cap(s) return s and (s:sub(1, 1):upper() .. s:sub(2)) or nil end

local function HistoryRow(st)
    local have = st.id and InBags(st.id, nil) or 0
    local sub = Cap(HI.Sentence(st)) or "Cancelled only"
    if have > 0 then sub = sub .. ("  |cffaaaaaa(%d in your bags)|r"):format(have) end
    return {
        kind = "item", id = "h" .. tostring(st.id), history = st, icon = st.icon, link = st.link,
        color = QualityColor(st.quality),
        text = st.name or ("Item " .. tostring(st.id)), sub = sub,
        cols = { sold = st.sold > 0 and (st.qty > st.sold and ("%d |cffaaaaaa(%d)|r"):format(st.sold, st.qty) or tostring(st.sold)) or "-",
            took = HI.Took(st.took) or (st.sold > 0 and "?" or "-"),
            each = st.unit and SG.Money(st.unit) or "-",
            back = st.back > 0 and tostring(st.back) or "-" },
        colColors = { back = st.back > 0 and (st.sold == 0 and RED or AMBER) or GREY, took = GREY },
        right = st.unit and SG.Money(st.unit) or "",
    }
end

local function HistoryRows()
    local sells, stuck = {}, {}
    for _, st in ipairs(HI.Items()) do
        if st.sold > 0 then sells[#sells + 1] = st
        elseif st.back > 0 then stuck[#stuck + 1] = st end
    end
    local rows = {}
    if #sells > 0 then
        rows[#rows + 1] = { kind = "header", text = ("Sells  |cffaaaaaa(%d)|r"):format(#sells), color = GREEN }
        for _, st in ipairs(sells) do rows[#rows + 1] = HistoryRow(st) end
    end
    if #stuck > 0 then
        rows[#rows + 1] = { kind = "header", text = ("Keeps coming back  |cffaaaaaa(%d)|r"):format(#stuck), color = RED }
        for _, st in ipairs(stuck) do rows[#rows + 1] = HistoryRow(st) end
    end
    if #rows == 0 then
        rows[1] = { kind = "note", dim = true,
            text = "No sales yet. From now on Signet keeps what sells, for how much, how long it takes, and what comes back." }
    end
    return rows
end

function T.Rows()
    if view == "history" then return HistoryRows() end
    if not M.IsOpen() then return { { kind = "note", text = "Open the auction house." } } end
    if not owned.done then return { { kind = "note", text = "Looking up your auctions...", dim = true } } end
    local under, listed, sold = {}, {}, {}
    for _, a in ipairs(owned.list) do
        if a.status == 1 then sold[#sold + 1] = a
        elseif Undercut(a) then under[#under + 1] = a
        else listed[#listed + 1] = a end
    end
    local rows = {}
    local function Group(title, list, isUnder, color)
        if #list == 0 then return end
        rows[#rows + 1] = { kind = "header", text = title .. ("  |cffaaaaaa(%d)|r"):format(#list), color = color }
        for _, a in ipairs(Sorted(list)) do rows[#rows + 1] = AuctionRow(a, isUnder) end
    end
    Group("Undercut", under, true, RED)
    Group("Listed", listed, false)
    if S().auctionsSold ~= false then Group("Sold", sold, false) end
    Forget()
    local back = Mine("auctionsBack")
    if #back > 0 then
        rows[#rows + 1] = { kind = "header", text = ("Came back  |cffaaaaaa(%d)|r"):format(#back) }
        for i = #back, 1, -1 do
            local e = back[i]
            local have = InBags(e.id, e.link)
            local days = math.floor((time() - (e.at or time())) / 86400)
            rows[#rows + 1] = {
                kind = "item", id = "b" .. i .. ":" .. tostring(e.id) .. ":" .. tostring(e.at), back = e, icon = e.icon,
                link = e.link, color = QualityColor(e.quality), dim = have == 0,
                text = (e.name or ("Item " .. tostring(e.id))) .. ((e.qty or 1) > 1 and (" |cffaaaaaax" .. e.qty .. "|r") or ""),
                sub = (e.why == "cancelled" and "Cancelled" or "Expired") ..
                    (have > 0 and (": in your bags, A relists it") or ": in your mailbox (take it, then relist)"),
                cols = { qty = tostring(e.qty or 1),
                    time = (e.why == "cancelled" and "cancelled" or "expired") .. (days > 0 and (" " .. days .. "d ago") or ""),
                    each = e.unit and SG.Money(e.unit) or "", lowest = "" },
                colColors = { time = GREY },
                right = e.unit and SG.Money(e.unit) or "",
            }
        end
    end
    if #rows == 0 then
        rows[1] = { kind = "note", text = "You have nothing listed. Sell (the tab before) posts what's worth it.", dim = true }
    end
    return rows
end

function T.Columns()
    if view == "history" then
        return {
            { key = "name", title = "Item" },
            { key = "sold", title = "Sold", width = 60 },
            { key = "took", title = "Took", width = 96, wide = true },
            { key = "each", title = "Sold at", shortTitle = "At", width = 110, narrow = 96 },
            { key = "back", title = "Came back", shortTitle = "Back", width = 90, narrow = 60 },
        }
    end
    return {
        { key = "name", title = "Item" },
        { key = "qty", title = "Qty", width = 40 },
        { key = "time", title = "Time left", width = 96, wide = true },
        { key = "each", title = "Yours each", shortTitle = "Each", width = 110, narrow = 96 },
        { key = "lowest", title = "Lowest other", shortTitle = "Lowest", width = 110, narrow = 96 },
    }
end

function T.Summary()
    if view == "history" then
        local n = #HI.Items()
        return ("Sales history: %d %s   %s Your auctions"):format(n, n == 1 and "item" or "items", Glyph("PAD4", 18))
    end
    local n, under = 0, 0
    for _, a in ipairs(owned.list) do
        if a.status ~= 1 then
            n = n + 1
            if Undercut(a) then under = under + 1 end
        end
    end
    local words = owned.done and ("%d listed%s"):format(n, under > 0 and (" · |cffff7366%d undercut|r"):format(under) or "")
        or "Your auctions"
    return words .. "   " .. Glyph("PAD4", 18) .. " History"
end

---------------------------------------------------------------------------
-- Cancelling (A on a listed auction, then A in the confirm window)
---------------------------------------------------------------------------
local function EndWatch(ok, why)
    local w = watch
    if not w then return end
    watch = nil
    if w.timer then w.timer:Cancel() end
    if ok then
        local text = ("Cancelled %s. It comes back by mail."):format(w.name)
        P.Banner("ok", text)
        IMF.Print(text)
        local seen = Mine("auctionsSeen")
        if seen[w.id] then seen[w.id].cancelled = true end
    elseif ok == false then
        cancelling[w.id] = nil
        P.Banner("fail", ("Not cancelled: %s."):format(why or "the auction house said no"))
    else
        P.Banner("fail", ("No answer cancelling %s: look again (%s) before trying again."):format(w.name, Glyph("PADRSTICK")))
    end
    C_Timer.After(0.5, function() T.Look(true) end)
    Render()
end

local function CancelCost(id)
    if not (AH and AH.GetCancelCost) then return nil end
    local ok, v = pcall(AH.GetCancelCost, id)
    return ok and IMF.Number(v) and v or nil
end

local function Cancel(a)
    if watch then return P.Banner("info", "Still waiting on the last cancel...") end
    if a.status == 1 then return P.Banner("info", "That one sold: the gold comes by mail.") end
    if AH.CanCancelAuction then
        local ok, can = pcall(AH.CanCancelAuction, a.auctionID)
        if ok and can == false then return P.Banner("warn", "The auction house won't cancel that one.") end
    end
    local cost = CancelCost(a.auctionID)
    local m = a.key and market[M.KeyString(a.key)]
    local lines = {
        { "Quantity", tostring(a.quantity or 1) },
        { "Yours each", a.unit and SG.Money(a.unit) or "no buyout", { 1, 1, 1 } },
        { "Lowest other", m and m.at and (m.lowest and SG.Money(m.lowest) or "only yours") or "not checked", GREY },
        { "Time left", TimeText(a) },
    }
    if cost and cost > 0 then lines[#lines + 1] = { "To cancel", SG.Money(cost), RED } end
    if cost and cost > (GetMoney() or 0) then
        return P.Confirm({ icon = a.item.icon, name = a.item.name, color = QualityColor(a.item.quality), okText = false,
            ready = false, lines = lines, wait = "You don't have enough money to cancel it." })
    end
    local name = a.item.name or "it"
    P.Confirm({ icon = a.item.icon, name = name, color = QualityColor(a.item.quality), okText = "Cancel auction",
        cancelText = "Keep it", ready = true, lines = lines,
        warn = a.bidder and "Someone has bid: cancelling gives them their gold back. The deposit isn't returned."
            or "It comes back by mail; the deposit isn't returned. Once it's in your bags, A relists it here.",
        warnColor = AMBER,
        onOK = function()
            local ok = pcall(AH.CancelAuction, a.auctionID)
            if not ok then return P.Banner("fail", "Not cancelled: the auction house didn't take it. Try again.") end
            cancelling[a.auctionID] = true
            watch = { id = a.auctionID, name = name }
            if C_Timer.NewTimer then
                local w = watch
                w.timer = C_Timer.NewTimer(8, function() if watch == w then EndWatch(nil) end end)
            end
            P.Banner("info", ("Cancelling %s..."):format(name))
        end })
end
T.Cancel = Cancel

M.Listen(function(event, arg)
    if event == "AUCTION_HOUSE_SHOW" or event == "AUCTION_HOUSE_CLOSED" then
        -- (the queue is emptied as the house closes: nothing still waits)
        wipe(market)
        owned.done, owned.list, owned.asking, check = false, {}, false, nil
        view = "auctions"
    end
    if event == "AUCTION_HOUSE_SHOW" then
        -- (looked up as the house opens: the undercut banner needs no visit)
        C_Timer.After(1, function() if M.IsOpen() then T.Look(false) end end)
        return
    end
    -- (cancelled in the game's own tab too: it comes back, it didn't sell)
    if event == "AUCTION_CANCELED" and arg and not (watch and watch.id == arg) then cancelling[arg] = true end
    if not watch then return end
    if event == "AUCTION_CANCELED" then EndWatch(true)
    elseif event == "AUCTION_HOUSE_SHOW_ERROR" then EndWatch(false)
    elseif event == "AUCTION_HOUSE_CLOSED" then EndWatch(nil) end
end)

-- (relisted from Sell's Post window: off "Came back")
local relisting
SG.Sell.OnPosted(function(id)
    if not relisting or relisting.id ~= id then return end
    local back = Mine("auctionsBack")
    for i = #back, 1, -1 do
        if back[i] == relisting then table.remove(back, i) break end
    end
    relisting = nil
    C_Timer.After(0.5, function() if M.IsOpen() then T.Look(false) end end)
end)

local function Relist(e)
    if InBags(e.id, e.link) == 0 then
        return P.Banner("info", "It's in your mailbox: take it out first (Satchel's Take all, or R3 at the mailbox), then relist.")
    end
    relisting = e
    if not SG.Sell.PostFromBags(e.id, e.link) then
        relisting = nil
        return P.Banner("warn", "The auction house won't take it from your bags.")
    end
end
T.Relist = Relist

---------------------------------------------------------------------------
-- The pad
---------------------------------------------------------------------------
function T.Filters()
    local s = S()
    return {
        { text = "Check for undercuts as the auction house opens", value = s.auctionsCheck ~= false and "Yes" or "No",
            Change = function() s.auctionsCheck = s.auctionsCheck == false end },
        { text = "Show what sold", value = s.auctionsSold ~= false and "Yes" or "No",
            Change = function() s.auctionsSold = s.auctionsSold == false end },
        { text = "Order by", value = SORT_NAMES[s.auctionsSort or "time"],
            Change = function(dir)
                local i = 1
                for n, v in ipairs(SORTS) do if v == s.auctionsSort then i = n end end
                s.auctionsSort = SORTS[(i - 1 + dir) % #SORTS + 1]
            end },
        { text = "Keep \"Came back\" for", value = ("%d %s"):format(s.auctionsKeep or 3, (s.auctionsKeep or 3) == 1 and "day" or "days"),
            Change = function(dir)
                local i = 3
                for n, v in ipairs(KEEP_DAYS) do if v == (s.auctionsKeep or 3) then i = n end end
                s.auctionsKeep = KEEP_DAYS[math.max(1, math.min(#KEEP_DAYS, i + dir))]
                Forget()
            end },
        { text = "Clear \"Came back\" now", value = ("%d"):format(#Mine("auctionsBack")),
            Change = function() wipe(Mine("auctionsBack")) end },
    }
end

-- (Y: your auctions / the sales history)
function T.SetView(v)
    view = v == "history" and "history" or "auctions"
    if P.Current() == T and P.Home then P.Home() end
end
function T.View() return view end

function T.Back()
    if view ~= "history" then return false end
    T.SetView("auctions")
    return true
end

function T.Act(row, action)
    if action == "Y" then
        T.SetView(view == "history" and "auctions" or "history")
        return
    end
    if view == "history" then
        local st = row and row.history
        if action == "R3" then
            T.Look(true)
            return P.Message("Looking again...")
        end
        if not st then return end
        if action == "X" then
            HI.Forget(st.id)
            return P.Message("Its history is forgotten.")
        end
        if action == "A" or action == "hold" then
            if InBags(st.id, nil) == 0 then return P.Banner("info", "None in your bags to sell.") end
            if not SG.Sell.PostFromBags(st.id, nil) then P.Banner("warn", "The auction house won't take it from your bags.") end
        end
        return
    end
    if action == "R3" then
        T.Look(true)
        return P.Message("Looking again...")
    end
    if action == "X" and row and row.back then
        -- (dropped from "Came back" by hand)
        local back = Mine("auctionsBack")
        for i = #back, 1, -1 do
            if back[i] == row.back then table.remove(back, i) break end
        end
        return P.Message("Taken off the list.")
    end
    if action ~= "A" and action ~= "hold" then return end
    if not row then return end
    if row.auction then return Cancel(row.auction) end
    if row.back then return Relist(row.back) end
end

function T.Shown()
    if M.IsOpen() and not owned.asking and (not owned.done or GetTime() - (owned.at or 0) > FRESH) then T.Look(false) end
end

function T.Busy()
    if owned.asking then return "Looking up your auctions..." end
    if check and check.left > 0 then return ("Checking the market: %d to go..."):format(check.left) end
end

function T.Status()
    if not owned.done then return "" end
    local ago = GetTime() - (owned.at or GetTime())
    return "Looked up " .. (ago < 60 and "just now" or (math.floor(ago / 60) .. " min ago"))
end

function T.Legend()
    local H = P.Hint
    local row = P.Focused()
    local list = {}
    if view == "history" then
        if row and row.history then
            if InBags(row.history.id, nil) > 0 then list[#list + 1] = H({ "PAD1" }, "Sell...", "A") end
            list[#list + 1] = H({ "PAD3" }, "Forget", "X")
        end
        list[#list + 1] = H({ "PAD4" }, "Your auctions", "Y")
        list[#list + 1] = H({ "PADLTRIGGER" }, "Group", "groupPrev")
        list[#list + 1] = H({ "PADRTRIGGER" }, "Group", "groupNext")
        list[#list + 1] = H({ "PADBACK" }, "Tooltip", "BACK")
        list[#list + 1] = H({ "PAD2" }, "Back", "B")
        return list
    end
    if row and row.auction and row.auction.status ~= 1 then list[#list + 1] = H({ "PAD1" }, "Cancel...", "A")
    elseif row and row.back then
        list[#list + 1] = H({ "PAD1" }, "Relist...", "A")
        list[#list + 1] = H({ "PAD3" }, "Drop", "X")
    end
    list[#list + 1] = H({ "PAD4" }, "History", "Y")
    list[#list + 1] = H({ "PADLSTICK" }, "Filters", "L3")
    list[#list + 1] = H({ "PADLTRIGGER" }, "Group", "groupPrev")
    list[#list + 1] = H({ "PADRTRIGGER" }, "Group", "groupNext")
    list[#list + 1] = H({ "PADBACK" }, "Tooltip", "BACK")
    list[#list + 1] = H({ "PADRSTICK" }, "Look again", "R3")
    list[#list + 1] = H({ "PAD2" }, "Back", "B")
    return list
end

---------------------------------------------------------------------------
-- The game's word: "A buyer has been found for your auction of Linen
-- Cloth." (when it sold, even away from the auction house) and "Your
-- auction of ... has expired."
---------------------------------------------------------------------------
local function Pattern(fmt)
    if type(fmt) ~= "string" or not fmt:find("%s", 1, true) then return nil end
    local p = fmt:gsub("([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1"):gsub("%%s", "(.+)")
    return "^" .. p .. "$"
end
local SOLD_LINE = Pattern(_G.ERR_AUCTION_SOLD_S) or Pattern("A buyer has been found for your auction of %s.")
local EXPIRED_LINE = Pattern(_G.ERR_AUCTION_EXPIRED_S) or Pattern("Your auction of %s has expired.")

-- (the auction it speaks of: the oldest of yours by that name the game
-- hasn't spoken of yet)
local function ByName(name)
    local best
    for _, e in pairs(Mine("auctionsSeen")) do
        if e.name == name and not e.sold and not e.heardAt and not e.backed then
            if not best or (e.postedAt or 0) < (best.postedAt or 0) then best = e end
        end
    end
    return best
end

function T.Heard(msg)
    if type(msg) ~= "string" then return end
    local name = SOLD_LINE and msg:match(SOLD_LINE)
    if name then
        local e = ByName(name)
        if e then e.heardAt = time() end
        return e and "sold"
    end
    name = EXPIRED_LINE and msg:match(EXPIRED_LINE)
    if name then
        local e = ByName(name)
        if e then e.ends = math.min(e.ends or time(), time()) end
        return e and "expired"
    end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("CHAT_MSG_SYSTEM")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
-- (an item's name arriving: the row draws it)
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
ev:RegisterEvent("ITEM_KEY_ITEM_INFO_RECEIVED")
ev:SetScript("OnEvent", function(_, event, msg)
    if event == "CHAT_MSG_SYSTEM" then return T.Heard(msg) end
    if event ~= "BAG_UPDATE_DELAYED" then
        if P.Current() ~= T then return end
        local missing = false
        for _, a in ipairs(owned.list) do
            if not (a.item.name and a.item.icon) then missing = true break end
        end
        if not missing then return end
    end
    if P.frame:IsShown() then Render() end
end)

P.Tab(T)
