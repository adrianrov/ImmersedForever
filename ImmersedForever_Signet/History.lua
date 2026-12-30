-- Signet's sales history: what you sold, for how much, how long it took to
-- sell, and what came back unsold. Kept per realm and faction, the last
-- 90 days (at most 400 entries). Fed by the Auctions tab, which watches
-- your auctions (and the game's "A buyer has been found for your auction
-- of ..." notice, the closest thing to when it sold), and by Sell, which says
-- when it posted something (so the time to sell starts at the post, not at
-- the next look).
-- Sell prices from it: "Linen sells in about 2 h at 9s". The Auctions tab
-- shows it, one line an item (Y there switches to it).
--   H.Posted(id, unit, qty)        Sell posted it
--   H.Claim(id, unit, qty) -> when it was posted (a matching post, else now)
--   H.Sold(e) / H.Back(e, why)     an auction sold / came back (once each)
--   H.Stats(id) -> { sold, back, unit, took, qty, lastBack, at } or nil
--   H.Cancelled(id, within)        how many you took down
--   H.Paid(o)                      the mail with a sale's gold (Satchel's mailbox)
--   H.Items() -> the same, one an item, with its name and icon
--   H.Forget(id)                   an item's history off the list
local IMF = ImmersedForever
local SG = IMF.Signet
local H = {}
SG.History = H

IMF.RegisterDefaults({ signet = { salesLog = {}, salesPosted = {} } })
-- (your sales are data, not settings: never in a profile or an export)
if IMF.Profiles and IMF.Profiles.KeepOut then IMF.Profiles.KeepOut("signet", { "salesLog", "salesPosted" }) end

local KEEP = 90 * 86400      -- the history's reach
local MAX = 400              -- the most it holds
local RECENT = 30 * 86400    -- what prices: the last 30 days
local PRICE_FROM = 10        -- the last this many sales of an item
local POST_KEEP = 3 * 86400  -- a post never matched to an auction: dropped
local POST_MAX = 60
local EARLY = 3 * 86400      -- a sale known from its mail, and the auction it was

local function S() return IMF.DB("signet") end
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
H.Log = function() return Mine("salesLog") end

local function Median(list)
    if #list == 0 then return nil end
    table.sort(list)
    local m = math.floor((#list + 1) / 2)
    if #list % 2 == 0 then return math.floor((list[m] + list[m + 1]) / 2 + 0.5) end
    return list[m]
end
H.Median = Median

---------------------------------------------------------------------------
-- Posts: Sell says what went up; the next look at your auctions claims it
---------------------------------------------------------------------------
function H.Posted(id, unit, qty)
    if not id then return end
    local posts = Mine("salesPosted")
    posts[#posts + 1] = { id = id, unit = unit, qty = qty, at = time() }
    while #posts > POST_MAX do table.remove(posts, 1) end
end

-- (an auction seen for the first time: when it went up. The oldest post of
-- that item at that price, else of that item; none: now, the first we saw)
function H.Claim(id, unit, qty)
    local posts = Mine("salesPosted")
    for i = #posts, 1, -1 do
        if time() - (posts[i].at or 0) > POST_KEEP then table.remove(posts, i) end
    end
    local best
    for i, p in ipairs(posts) do
        if p.id == id then
            if p.unit == unit then best = i break end
            best = best or i
        end
    end
    if not best then return time(), false end
    local p = table.remove(posts, best)
    -- (a post of several stacks makes several auctions: the rest stay to be claimed)
    if p.qty and qty and p.qty > qty then
        table.insert(posts, best, { id = p.id, unit = p.unit, qty = p.qty - qty, at = p.at })
    end
    return p.at, true
end

---------------------------------------------------------------------------
-- What happened to an auction (e: the Auctions tab's entry for it)
---------------------------------------------------------------------------
local function Trim()
    local log = Mine("salesLog")
    for i = #log, 1, -1 do
        if time() - (log[i].at or 0) > KEEP then table.remove(log, i) end
    end
    while #log > MAX do table.remove(log, 1) end
end
H.Trim = Trim

local function Add(e, how, at, took)
    if not (e and e.id) or e.logged then return end
    e.logged = true
    local log = Mine("salesLog")
    log[#log + 1] = { id = e.id, name = e.name, link = e.link, icon = e.icon, quality = e.quality,
        qty = e.qty or 1, unit = e.unit, how = how, at = at or time(), took = took }
    Trim()
end

-- (sold: the time it took when it's known well enough; heard from the
-- game's line, or between two looks less than an hour apart)
function H.Sold(e)
    if not e or e.logged then return end
    local at, took = time(), nil
    if e.heardAt then
        at = e.heardAt
    elseif e.seenAt and e.seenUnsold and time() - e.seenAt <= 3600 then
        at = math.floor((e.seenAt + time()) / 2)
    elseif e.wordAt then
        at = math.min(time(), e.wordAt)
    end
    if e.postedAt and (e.heardAt or (e.seenAt and e.seenUnsold and time() - e.seenAt <= 3600)) then
        took = math.max(0, at - e.postedAt)
    end
    -- (its gold was taken from the mail first: that sale, now with its time)
    for _, r in ipairs(Mine("salesLog")) do
        if r.early and r.id == e.id and r.qty == (e.qty or 1) and math.abs(at - (r.at or 0)) <= EARLY then
            r.early, e.logged = nil, true
            r.took, r.link, r.icon, r.quality = took, r.link or e.link, r.icon or e.icon, r.quality or e.quality
            return
        end
    end
    Add(e, "sold", at, took)
end

-- The mail with a sale's gold: o = { id (when known), name, qty, unit, at }.
-- The surest word there is of a sale: the price it really went for. It
-- settles the sale already in the history; one it doesn't have yet is added
-- when its item can be told from its name, and the next look at your
-- auctions finds it there (H.Sold) instead of adding it again. Returns the
-- sale, and true when the history didn't have it.
local function SameName(a, b) return type(a) == "string" and type(b) == "string" and a:lower() == b:lower() end
H.SameName = SameName
-- (a sale in the history whose gold hasn't been seen: about when the mail came)
function H.Unpaid(o)
    local log = Mine("salesLog")
    for i = #log, 1, -1 do
        local r = log[i]
        if r.how == "sold" and not r.paid and (not o.qty or (r.qty or 1) == o.qty) and SameName(r.name, o.name)
            and math.abs((r.at or 0) - (o.at or time())) <= EARLY then return r end
    end
end
function H.Paid(o)
    if not (o and o.name) then return nil end
    local log = Mine("salesLog")
    local qty = o.qty or 1
    local function settle(r)
        r.paid = true
        if IMF.Number(o.unit) and o.unit > 0 then r.unit = o.unit end
        return r
    end
    local r = H.Unpaid(o)
    if r then return settle(r), false end
    local id = o.id
    for i = #log, id and #log + 1 or 1, -1 do
        if SameName(log[i].name, o.name) then id = log[i].id break end
    end
    if not id then
        for _, e in pairs(Mine("auctionsSeen")) do
            if SameName(e.name, o.name) then id = e.id break end
        end
    end
    local info = not id and C_Item and C_Item.GetItemInfoInstant
    if info then
        local ok, found = pcall(info, o.name)
        id = ok and IMF.Number(found) and found or nil
    end
    if not id then return nil end
    Add({ id = id, name = o.name, qty = qty, unit = o.unit }, "sold", o.at)
    r = log[#log]
    if r then r.paid, r.early = true, true end
    return r, true
end

function H.Back(e, why)
    if not e or e.logged then return end
    Add(e, why == "cancelled" and "cancelled" or "expired", time(), nil)
end

---------------------------------------------------------------------------
-- Reading it
---------------------------------------------------------------------------
-- (one item: what it sold for, how long it took, what came back. Cancelled
-- auctions don't count against it: you took those down)
local function Gather(id, within)
    local units, took, out = {}, {}, nil
    local log = Mine("salesLog")
    for i = #log, 1, -1 do
        local r = log[i]
        -- ("unsure": what an older Signet guessed came back; Outcomes.lua)
        if r.id == id and r.how ~= "unsure" and (not within or time() - (r.at or 0) <= within) then
            out = out or { id = id, sold = 0, back = 0, cancelled = 0, qty = 0, name = r.name, icon = r.icon,
                quality = r.quality, link = r.link, at = r.at }
            out.name = out.name or r.name
            out.icon = out.icon or r.icon
            if r.how == "sold" then
                out.sold = out.sold + 1
                out.qty = out.qty + (r.qty or 1)
                if r.unit and #units < PRICE_FROM then units[#units + 1] = r.unit end
                if r.took and #took < PRICE_FROM then took[#took + 1] = r.took end
                out.lastSold = out.lastSold or r.unit
                out.soldAt = out.soldAt or r.at
            elseif r.how == "expired" then
                out.back = out.back + 1
                out.lastBack = out.lastBack or r.unit
            else
                out.cancelled = out.cancelled + 1
            end
        end
    end
    if out then out.unit, out.took = Median(units), Median(took) end
    return out
end

function H.Stats(id)
    if not id then return nil end
    local st = Gather(id, RECENT)
    if not st or (st.sold == 0 and st.back == 0) then return nil end
    return st
end

-- (what Sell prices from: the middle of your last sales, when there are any)
function H.Price(id)
    local st = H.Stats(id)
    return st and st.sold > 0 and st.unit or nil, st
end

-- (how many of it you took down yourself lately)
function H.Cancelled(id, within)
    local n = 0
    for _, r in ipairs(Mine("salesLog")) do
        if r.id == id and r.how == "cancelled" and time() - (r.at or 0) <= within then n = n + (r.qty or 1) end
    end
    return n
end

function H.Items()
    local seen, out = {}, {}
    local log = Mine("salesLog")
    for i = #log, 1, -1 do
        local id = log[i].id
        if id and not seen[id] then
            seen[id] = true
            local st = Gather(id, KEEP)
            if st then out[#out + 1] = st end
        end
    end
    return out
end

function H.Forget(id)
    local log = Mine("salesLog")
    for i = #log, 1, -1 do
        if log[i].id == id then table.remove(log, i) end
    end
end

-- (a duration in words: "40 min", "about 2 h", "1 day")
function H.Took(sec)
    if not IMF.Number(sec) then return nil end
    if sec < 3600 then return math.max(1, math.floor(sec / 60 + 0.5)) .. " min" end
    if sec < 86400 then return "about " .. math.floor(sec / 3600 + 0.5) .. " h" end
    local d = math.floor(sec / 86400 + 0.5)
    return d .. (d == 1 and " day" or " days")
end

-- (the line Sell and Auctions show: "sells in about 2 h at 9s")
function H.Sentence(st)
    if not st then return nil end
    local parts = {}
    if st.sold > 0 and st.unit then
        local took = H.Took(st.took)
        parts[1] = took and ("sells in %s at %s"):format(took, SG.Money(st.unit)) or ("sells at %s"):format(SG.Money(st.unit))
    end
    if st.back > 0 then
        parts[#parts + 1] = st.sold > 0 and ("came back %d of %d"):format(st.back, st.back + st.sold)
            or ("came back unsold %s"):format(st.back == 1 and "once" or (st.back .. " times"))
    end
    return table.concat(parts, ", ")
end
