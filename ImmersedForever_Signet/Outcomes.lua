-- What became of your auctions: sold, expired, cancelled. An auction only
-- ever leaves the list, and the list doesn't say why, so Signet goes by who
-- can tell, and says "ended" until one of them has:
--   the list        shows some sales as sold for a while
--   the game        "A buyer has been found for your auction of ...": the
--                   AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION event, with the
--                   auction's number, while you're online (the client writes
--                   the chat line itself: no CHAT_MSG_SYSTEM comes)
--   you             cancelled it: only when a cancel was asked for.
--                   AUCTION_CANCELED alone isn't proof of one
--   your mail       every outcome sends one: read as the mailbox opens, the
--                   one word there is for what sold while you were away
-- A mail names an item, not an auction. Of several alike it settles one; if
-- that one is then still listed, its word goes to one that's gone.
--   O.Compare(list, partial) -> the auctions worth showing
--   O.All() / IsMine(e) / Count() / Drop(e) / Clear()   what ended or came back
--   O.CancelAsked(id) / Cancelled(id) / CancelRefused()
--   O.ReadMail()             the mailbox, each mail counted once
local IMF = ImmersedForever
local SG = IMF.Signet
local HI = SG.History
local O = {}
SG.Outcomes = O

IMF.RegisterDefaults({ signet = { auctionsSeen = {}, auctionsBack = {}, auctionsMail = {} } })
-- (data, not settings: never in a profile, an export or an import)
if IMF.Profiles and IMF.Profiles.KeepOut then
    IMF.Profiles.KeepOut("signet", { "auctionsSeen", "auctionsBack", "auctionsMail", "outcomesFixed" })
end

local BACK_MAX = 40          -- the most kept of what ended or came back
local SOLD_KEEP = 3 * 3600   -- a sold auction the list still shows, after this: gone
local LATE = 3600            -- past the end of its time, still listed: over
local CANCEL_WAIT = 10       -- a cancel asked for this long ago, still listed: it didn't happen
local STAY = 30              -- days the auction house's mail waits
local SAME_MAIL = 600        -- a mail's arrival, worked out twice, differs by less

local function RealmKey()
    return (GetRealmName and GetRealmName() or "?") .. "-" .. tostring(UnitFactionGroup and UnitFactionGroup("player") or "?")
end
local function Mine(field)
    local s = IMF.DB("signet")
    s[field] = s[field] or {}
    local k = RealmKey()
    s[field][k] = s[field][k] or {}
    return s[field][k]
end
-- (the list is one character's: another's auctions aren't gone from it.
-- One kept without a name, by an older Signet: whoever looks first's)
local function Me() return UnitName and UnitName("player") or "?" end
local function IsMine(e) return e.who == nil or e.who == Me() end
O.IsMine = IsMine

---------------------------------------------------------------------------
-- What ended or came back
---------------------------------------------------------------------------
function O.All() return Mine("auctionsBack") end
function O.Count()
    local n = 0
    for _, e in ipairs(O.All()) do if IsMine(e) then n = n + 1 end end
    return n
end
function O.Drop(e)
    local back = O.All()
    for i = #back, 1, -1 do
        if back[i] == e then table.remove(back, i) return end
    end
end
function O.Clear()
    local back = O.All()
    for i = #back, 1, -1 do
        if IsMine(back[i]) then table.remove(back, i) end
    end
end
local function BackOf(id)
    if not id then return nil end
    for _, b in ipairs(O.All()) do if b.aid == id then return b end end
end

-- An auction's outcome: why = "sold", "expired", "cancelled", or "ended" (not
-- known yet; one of the others can follow)
local function Settle(id, e, why, b)
    if e.settled == why or (why == "ended" and e.settled) then return end
    local first = not e.settled
    e.settled = why
    b = b or BackOf(id)
    if why == "sold" then
        if b then O.Drop(b) end
        return HI.Sold(e)
    end
    if b then
        b.why, b.settled = why, why
    elseif first then
        local back = O.All()
        back[#back + 1] = { aid = id, who = Me(), id = e.id, link = e.link, name = e.name, icon = e.icon, quality = e.quality,
            qty = e.qty, unit = e.unit, postedAt = e.postedAt, soldQty = e.soldQty, why = why, settled = why, at = time() }
        while #back > BACK_MAX do table.remove(back, 1) end
    end
    if why ~= "ended" then HI.Back(e, why) end
end

---------------------------------------------------------------------------
-- Cancelling
---------------------------------------------------------------------------
local cancelling = {}        -- auctionID -> when it was asked
local lastAsked
function O.CancelAsked(id)
    if not id then return end
    cancelling[id], lastAsked = GetTime(), id
end
function O.Cancelled(id)
    local e = cancelling[id] and Mine("auctionsSeen")[id]
    if e then e.cancelled = true end
end
function O.CancelRefused()
    if lastAsked then cancelling[lastAsked] = nil end
    lastAsked = nil
end
if C_AuctionHouse and C_AuctionHouse.CancelAuction then hooksecurefunc(C_AuctionHouse, "CancelAuction", O.CancelAsked) end

---------------------------------------------------------------------------
-- The list as it is now, against the one seen before
---------------------------------------------------------------------------
-- (the game's bands: the most each can mean, in seconds)
local BAND_MAX = { [0] = 30 * 60, 2 * 3600, 12 * 3600, 48 * 3600 }
O.BAND_MAX = BAND_MAX
-- (the latest it can run to: the seconds when the game gives them, else the
-- end of its band)
local function EndsBy(a)
    if IMF.Number(a.seconds) then return time() + a.seconds end
    local most = BAND_MAX[a.timeLeft or -1]
    return most and (time() + most) or nil
end

-- (still listed past the end of its time: the house won't sell it any more)
local function Over(a, e)
    if a.status == 1 then return false end
    if IMF.Number(a.seconds) and a.seconds <= 0 then return true end
    return e and e.ends and time() > e.ends + LATE or false
end

-- (e.word: what the game or a mail said of it; e.sure: by its number)
local function Outcome(id, e)
    if e.sold then return "sold" end
    if e.sure and e.word then return e.word end
    if cancelling[id] or e.cancelled then return "cancelled" end
    return e.word or "ended"
end
local WORD = { "word", "wordAt", "heardAt", "soldQty", "mailed", "logged" }
local function MoveWord(from, to)
    for _, k in ipairs(WORD) do
        if to then to[k] = from[k] end
        from[k] = nil
    end
    from.sure = nil
end

function O.Compare(list, partial)
    local seen = Mine("auctionsSeen")
    local now, gone = {}, {}
    for _, a in ipairs(list) do now[a.auctionID] = a end
    for id, e in pairs(seen) do
        if IsMine(e) then
            e.who = Me()
            local a = now[id]
            if a and cancelling[id] and GetTime() - cancelling[id] > CANCEL_WAIT then
                cancelling[id], e.cancelled = nil, nil
            end
            if a and Over(a, e) or not a and not partial then gone[id] = e end
        end
    end
    -- (a word that went by name, on one still up for sale or cancelled: it
    -- was another's of that name, one that's gone; none: one never seen here)
    for id, e in pairs(seen) do
        if e.word and not e.sure and not e.settled and IsMine(e) and (now[id] and not gone[id] or cancelling[id] or e.cancelled) then
            local to
            for gid, g in pairs(gone) do
                if g ~= e and HI.SameName(g.name, e.name) and Outcome(gid, g) == "ended" and not g.settled then to = g break end
            end
            MoveWord(e, to)
        end
    end
    for id, e in pairs(gone) do
        if not now[id] then
            Settle(id, e, Outcome(id, e))
            seen[id], cancelling[id] = nil, nil
        end
    end
    -- (what's still worth showing: not run out, not sold hours ago)
    local keep, less = {}, {}
    for _, a in ipairs(list) do
        local id = a.auctionID
        local fresh = not seen[id]
        local e = seen[id] or { who = Me() }
        if e.qty and (a.quantity or 1) < e.qty then less[#less + 1] = e end
        e.id, e.link, e.name, e.icon, e.quality = a.item.id, a.item.link, a.item.name, a.item.icon, a.item.quality
        e.qty, e.unit = a.quantity, a.unit
        if fresh then
            -- (part of a commodity auction sold: a new sold auction, its
            -- start and the game's word of it the listing's it came from)
            local parent
            if a.status == 1 then
                for pid, p in pairs(seen) do
                    if pid ~= id and p.id == e.id and not p.sold and IsMine(p) and (not parent or p.heardAt) then parent = p end
                end
            end
            -- (back on the list: it was never gone)
            local b = BackOf(id)
            if b then O.Drop(b) end
            if parent then
                e.postedAt, e.heardAt, e.seenAt, e.seenUnsold = parent.postedAt, parent.heardAt, parent.seenAt, true
                MoveWord(parent)
            elseif b and b.postedAt then
                e.postedAt = b.postedAt
            else
                e.postedAt = HI.Claim(e.id, e.unit, e.qty)
            end
        end
        if a.status == 1 and not e.soldAt then e.soldAt = time() end
        e.sold = e.sold or a.status == 1
        if e.sold then Settle(id, e, "sold") end
        e.seenAt, e.seenUnsold = time(), not e.sold
        local by = EndsBy(a)
        -- (time left only shrinks: a band read again never moves the end later)
        if by and not (IMF.Number(a.seconds) and a.seconds <= 0) then e.ends = e.ends and math.min(e.ends, by) or by end
        seen[id] = e
        if Over(a, e) then
            Settle(id, e, Outcome(id, e))
        elseif not (e.sold and e.soldAt and time() - e.soldAt > SOLD_KEEP) then
            keep[#keep + 1] = a
        end
    end
    -- (part of it sold: the game's word was of that part, the rest goes on)
    for _, e in ipairs(less) do
        if not e.sold and not e.settled then MoveWord(e) end
    end
    if SG.Auctions and SG.Auctions.Forget then SG.Auctions.Forget() end
    return keep
end

---------------------------------------------------------------------------
-- The game's word, as it happens (away from the auction house too)
---------------------------------------------------------------------------
local function Kind(name, number)
    local e = Enum and Enum.AuctionHouseNotification
    local v = type(e) == "table" and e[name]
    return type(v) == "number" and v or number
end

function O.Heard(what, name, id)
    local word = what == Kind("AuctionSold", 4) and "sold" or what == Kind("AuctionExpired", 5) and "expired"
    if not word then return end
    local seen = Mine("auctionsSeen")
    local e
    if IMF.Number(id) and id > 0 then
        -- (not one we know: posted and gone since the last look; its mail tells)
        e = seen[id]
        if not e then return end
        e.sure = true
    elseif type(name) == "string" then
        name = name:match("%[(.-)%]") or name
        for _, x in pairs(seen) do
            if IsMine(x) and HI.SameName(x.name, name) and not x.sold and not x.word and not x.settled
                and (not e or (x.postedAt or 0) < (e.postedAt or 0)) then e = x end
        end
        if not e then return end
    else return end
    e.word, e.wordAt = word, time()
    if word == "sold" then e.heardAt = time() end
    return word
end

---------------------------------------------------------------------------
-- The mailbox: { kind, name, qty, unit, at } of each mail about an auction
---------------------------------------------------------------------------
local function AMail(i)
    local ah, kind, name = IMF.AuctionMail(i)
    if not (ah and name and (kind == "sold" or kind == "expired" or kind == "cancelled")) then return nil end
    local _, _, _, _, _, _, days = GetInboxHeaderInfo(i)
    local m = { kind = kind, at = time() - (IMF.Number(days) and STAY - days or 0) * 86400 }
    local ok, invoice, _, _, bid, _, _, _, _, _, _, count = pcall(GetInboxInvoiceInfo, i)
    if ok and invoice then
        m.qty = IMF.Number(count) and count > 0 and count or 1
        if IMF.Number(bid) and bid > 0 then m.unit = math.floor(bid / m.qty) end
    else
        -- ("Linen Cloth (20)")
        local plain, n = name:match("^(.-) %((%d+)%)$")
        if plain then name, m.qty = plain, tonumber(n) end
    end
    m.name = name
    return m
end

local function Fits(m, e)
    return HI.SameName(e.name, m.name) and m.at >= (e.postedAt or 0) - 3600
end

-- (the auction a mail speaks of: one that's ended and waits for word first,
-- then one the last look still had; the right number of them before any)
local function Find(m)
    local best, id, isBack, score = nil, nil, nil, 0
    local function Try(e, aid, b, base)
        local n = base + ((not m.qty or m.qty == (e.qty or 1)) and 2 or 0)
        -- (more than it had: not it)
        if m.qty and m.qty > (e.qty or 1) then return end
        if n > score or (n == score and (e.postedAt or 0) < (best.postedAt or 0)) then best, id, isBack, score = e, aid, b, n end
    end
    for _, b in ipairs(O.All()) do
        if IsMine(b) and b.why == "ended" and Fits(m, b) then Try(b, b.aid, true, 2) end
    end
    for aid, e in pairs(Mine("auctionsSeen")) do
        if IsMine(e) and not e.settled and not e.sold and not e.word and Fits(m, e)
            and (m.kind ~= "expired" or not e.ends or time() >= e.ends) then Try(e, aid, false, 1) end
    end
    return best, id, isBack
end

-- (its outcome was known already: this is only its mail)
local function Known(m)
    local function hit(e, why)
        if why == m.kind and not e.mailed and IsMine(e) and Fits(m, e)
            and (why ~= "sold" or not m.qty or m.qty == (e.qty or 1)) then e.mailed = true return true end
    end
    for _, b in ipairs(O.All()) do if hit(b, b.why) then return true end end
    for aid, e in pairs(Mine("auctionsSeen")) do
        if not e.settled and hit(e, Outcome(aid, e)) then return true end
    end
    return false
end

local function Tell(m)
    local e, id, isBack = Find(m)
    local sale, new
    if m.kind == "sold" then
        if m.unit then
            sale, new = HI.Paid({ id = e and e.id, name = m.name, qty = m.qty, unit = m.unit, at = math.min(time(), math.floor(m.at)) })
            if sale and not new then return end
        else
            -- (no bill to read yet: a sale the history has, else this one's)
            local r = HI.Unpaid({ name = m.name, qty = m.qty, at = m.at })
            if r and not r.mailed then r.mailed = true return end
        end
    end
    if Known(m) or not e then return end
    if m.kind == "sold" and m.qty and m.qty < (e.qty or 1) then
        -- (part of it, one buyer of several: each is in the history by itself)
        if sale then sale.early = nil end
        e.soldQty = (e.soldQty or 0) + m.qty
        if e.soldQty < e.qty then return end
        e.logged = true
    end
    e.wordAt, e.mailed = math.floor(m.at), true
    if not isBack then
        e.word = m.kind
        return
    end
    if m.kind ~= "sold" and m.qty then e.qty = m.qty end
    local s = id and Mine("auctionsSeen")[id]
    if s then
        s.wordAt, s.mailed, s.qty, s.logged = e.wordAt, true, e.qty, s.logged or e.logged
    end
    Settle(id, s or e, m.kind, e)
end

-- Each mail once: known again by its item, kind and when it came
function O.ReadMail()
    if not GetInboxNumItems then return end
    local n = GetInboxNumItems()
    if not IMF.Number(n) then return end
    local read, used, told = Mine("auctionsMail"), {}, false
    for i = #read, 1, -1 do
        if time() - (read[i].at or 0) > (STAY + 2) * 86400 then table.remove(read, i) end
    end
    for i = n, 1, -1 do
        local m = AMail(i)
        if m then
            local r
            for _, x in ipairs(read) do
                if not used[x] and IsMine(x) and x.kind == m.kind and x.name == m.name and math.abs(x.at - m.at) < SAME_MAIL
                    and (not x.qty or not m.qty or x.qty == m.qty) then r = x break end
            end
            if not r then
                r = { who = Me(), kind = m.kind, name = m.name, qty = m.qty, at = math.floor(m.at), paid = m.unit ~= nil or nil }
                read[#read + 1] = r
                Tell(m)
                told = true
            elseif m.unit and not r.paid then
                -- (its bill came after it did)
                r.paid, r.qty = true, m.qty
                HI.Paid({ name = m.name, qty = m.qty, unit = m.unit, at = math.min(time(), math.floor(m.at)) })
            end
            used[r] = true
        end
    end
    return told
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("MAIL_INBOX_UPDATE")
pcall(ev.RegisterEvent, ev, "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION")
ev:SetScript("OnEvent", function(_, event, ...)
    if event == "MAIL_INBOX_UPDATE" then return O.ReadMail() end
    O.Heard(...)
end)

---------------------------------------------------------------------------
-- Up to 1.27.0 most sales were kept as cancelled or expired. What's in "Came
-- back" waits for its mail again; the history's are marked "unsure", and
-- count for nothing (they leave it with age)
---------------------------------------------------------------------------
function O.Fix()
    local s = IMF.DB("signet")
    if s.outcomesFixed then return end
    s.outcomesFixed = true
    for _, back in pairs(s.auctionsBack or {}) do
        for _, b in ipairs(back) do b.why = "ended" end
    end
    for _, log in pairs(s.salesLog or {}) do
        for _, r in ipairs(log) do
            if r.how == "expired" or r.how == "cancelled" then r.was, r.how = r.how, "unsure" end
        end
    end
    -- (and those the old list had settled: looked at afresh)
    for _, seen in pairs(s.auctionsSeen or {}) do
        for _, e in pairs(seen) do e.backed, e.cancelled, e.logged = nil, nil, e.sold and e.logged or nil end
    end
end
IMF.OnLogin(O.Fix)
