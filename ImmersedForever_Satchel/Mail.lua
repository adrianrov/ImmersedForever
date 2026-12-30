-- Satchel at the mailbox: what each mail is, and taking what's in it. The
-- pad's own window for it is MailWindow.lua, sending MailSend.lua; in the
-- game's window (that one off, or left with B) there's one button:
-- everything the auction house sent, taken in one
-- press: what you bought, the gold from what sold, what expired or was
-- cancelled, and refunds when outbid. Never mail from players, never cash on
-- delivery; stops when the bags are full. A button on the inbox, and R3
-- while it's open; then what it came to.
local IMF = ImmersedForever
local S = IMF.Satchel
local M = IMF.Module("SatchelMail")
S.Mail = M


local STEP = 0.35   -- seconds between takes: the server's pace
local TRIES = 6     -- the same thing asked for this often: left where it is
local STAY = 30     -- days the auction house's mail waits

---------------------------------------------------------------------------
-- What a mail is
---------------------------------------------------------------------------
-- (the subjects the game uses for its auction mail: their kind, the item)
local SUBJECTS = {
    { "AUCTION_SOLD_MAIL_SUBJECT", "sold" }, { "AUCTION_WON_MAIL_SUBJECT", "bought" },
    { "AUCTION_EXPIRED_MAIL_SUBJECT", "expired" }, { "AUCTION_REMOVED_MAIL_SUBJECT", "cancelled" },
    { "AUCTION_OUTBID_MAIL_SUBJECT", "outbid" }, { "AUCTION_INVOICE_MAIL_SUBJECT", "pending" },
}
local INVOICE = { seller = "sold", buyer = "bought", seller_temp_invoice = "pending" }
local function BySubject(subject)
    if type(subject) ~= "string" then return nil end
    for _, s in ipairs(SUBJECTS) do
        local pattern = _G[s[1]]
        if type(pattern) == "string" and pattern:find("%s", 1, true) then
            pattern = "^" .. pattern:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)") .. "$"
            local item = subject:match(pattern)
            if item then return s[2], item end
        end
    end
end

-- (from the auction house: an invoice says so, or the sender, or the
-- subject; then its kind and the item's name, as far as they're told)
local function FromAH(i)
    local ok, invoice, name = pcall(GetInboxInvoiceInfo, i)
    if ok and invoice then return true, INVOICE[invoice], type(name) == "string" and name or nil end
    local _, _, sender, subject, _, cod = GetInboxHeaderInfo(i)
    if (cod or 0) > 0 then return false end
    local kind, item = BySubject(subject)
    if kind then return true, kind, item end
    local ah = _G.BUTTON_LAG_AUCTIONHOUSE or _G.AUCTION_HOUSE_MAIL_SENDER or "Auction House"
    if type(sender) == "string" and (sender == ah or sender:find("Auction House", 1, true)) then return true end
    return false
end
M.FromAH = FromAH

function M.Count()
    local n, total
    if GetInboxNumItems then n, total = GetInboxNumItems() end
    n = IMF.Number(n) and n or 0
    return n, IMF.Number(total) and total or n
end

-- A sale's or a purchase's bill: { name, who, qty, paid, deposit, cut, got }
function M.Invoice(i)
    local ok, kind, name, who, bid, _, deposit, cut, _, _, _, count = pcall(GetInboxInvoiceInfo, i)
    if not (ok and type(kind) == "string") then return nil end
    bid, deposit, cut = IMF.Number(bid) and bid or 0, IMF.Number(deposit) and deposit or 0, IMF.Number(cut) and cut or 0
    return { kind = INVOICE[kind], name = type(name) == "string" and name or nil, who = type(who) == "string" and who or nil,
        qty = IMF.Number(count) and count > 0 and count or 1, paid = bid, deposit = deposit, cut = cut,
        got = bid + deposit - cut }
end

-- (an attachment can be there before the game knows its name)
local function Has(i, a)
    return (HasInboxItem and HasInboxItem(i, a) == true) or GetInboxItem(i, a) ~= nil
end

-- What's in it: { { slot, name, itemID, icon, count, quality, link } }
function M.Attached(i)
    local out = {}
    for a = 1, (tonumber(ATTACHMENTS_MAX_RECEIVE) or 16) do
        if Has(i, a) then
            local name, itemID, icon, count, quality = GetInboxItem(i, a)
            local ok, link = pcall(GetInboxItemLink, i, a)
            out[#out + 1] = { slot = a, name = name or "An item still loading", itemID = IMF.Number(itemID) and itemID or nil, icon = icon,
                count = IMF.Number(count) and count or 1, quality = IMF.Number(quality) and quality or 1,
                link = ok and type(link) == "string" and link or nil }
        end
    end
    return out
end

-- (sender, subject and what it holds: a mail has no id of its own)
function M.Mark(i)
    local _, _, sender, subject = GetInboxHeaderInfo(i)
    return tostring(sender) .. "\1" .. tostring(subject)
end

-- One mail: { i, mark, sender, subject, money, cod, days, items (how many),
-- read, returned, canReply, group = "cod" | "auction" | "people" | "other",
-- kind (an auction's), item (its name), icon }
function M.Read(i)
    local pack, stationery, sender, subject, money, cod, days, items, read, returned, _, canReply, gm = GetInboxHeaderInfo(i)
    local ah, kind, item = FromAH(i)
    local m = { i = i, mark = M.Mark(i), sender = type(sender) == "string" and sender or nil,
        subject = type(subject) == "string" and subject or "", money = IMF.Number(money) and money or 0,
        cod = IMF.Number(cod) and cod or 0, days = IMF.Number(days) and days or nil,
        items = IMF.Number(items) and items or 0, read = read and true or false, returned = returned and true or false,
        canReply = canReply and true or false, kind = kind, item = item,
        icon = (not gm and pack) or stationery }
    m.group = m.cod > 0 and "cod" or ah and "auction" or (m.canReply or m.returned) and "people" or "other"
    return m
end

local function FreeSlots()
    local free = 0
    for _, bag in ipairs(IMF.BagIDs()) do
        local ok, n, family = pcall(C_Container.GetContainerNumFreeSlots, bag)
        if ok and IMF.Number(n) and (family or 0) == 0 then free = free + n end
    end
    return free
end
M.FreeSlots = FreeSlots

-- What's waiting: mails, items, money (all: from everyone, but nothing
-- that's cash on delivery; else the auction house's)
function M.Waiting(all)
    local mails, items, money = 0, 0, 0
    for i = 1, (M.Count()) do
        local _, _, _, _, gold, cod, _, hasItem = GetInboxHeaderInfo(i)
        if (all and (cod or 0) == 0) or (not all and FromAH(i)) then
            local full = (gold or 0) > 0
            money = money + (gold or 0)
            if hasItem then
                for a = 1, (tonumber(ATTACHMENTS_MAX_RECEIVE) or 16) do
                    if Has(i, a) then items, full = items + 1, true end
                end
            end
            if full or not all then mails = mails + 1 end
        end
    end
    return mails, items, money
end

-- (a sale's gold taken: Signet's sales history hears what it went for)
local function TellSignet(i)
    local H = IMF.Signet and IMF.Signet.History
    if not (H and H.Paid) then return end
    local bill = M.Invoice(i)
    if not (bill and bill.kind == "sold" and bill.name) then return end
    local _, _, _, _, _, _, days = GetInboxHeaderInfo(i)
    local ago = IMF.Number(days) and math.max(0, STAY - days) * 86400 or 0
    pcall(H.Paid, { name = bill.name, qty = bill.qty, unit = math.floor(bill.paid / bill.qty), at = math.floor(time() - ago) })
end

---------------------------------------------------------------------------
-- Taking, one thing a step, from the last mail up (the list shifts as
-- mails empty and go)
---------------------------------------------------------------------------
local run
local ticker = CreateFrame("Frame")
ticker:Hide()
local function Finish(why)
    local r = run
    run = nil
    ticker:Hide()
    if not r then return end
    local parts = {}
    if r.items > 0 then parts[#parts + 1] = r.items .. (r.items == 1 and " item" or " items") end
    if r.money > 0 then parts[#parts + 1] = S.Money(r.money) end
    local from = r.how == "auctions" and "the auction house's mail" or "your mail"
    local text = #parts > 0 and ("Took " .. table.concat(parts, " and ") .. " from " .. from .. ".")
        or r.how == "auctions" and "No auction house mail to take." or "Nothing to take."
    if r.left then text = text .. " The game wouldn't hand over " .. r.left .. "." end
    if why then text = text .. " " .. why end
    if M.OnTaken and M.OnTaken(text) then return end
    IMF.Print(text)
    if M.button then M.Refresh() end
end
M.Stop = Finish
function M.Taking() return run ~= nil end

-- (whether this run takes from mail i. One mail alone: once it's gone, the
-- next may look just like it, so the count tells)
local function Wants(r, i)
    if r.how == "auctions" then return (FromAH(i)) end
    if r.only then return i == r.only and M.Count() == r.n and M.Mark(i) == r.mark end
    local _, _, _, _, _, cod = GetInboxHeaderInfo(i)
    return (cod or 0) == 0
end

-- (the same thing asked for again: it wasn't handed over yet; after a few
-- tries it's left, something you can have only one of, say)
local function Again(r, what)
    if r.last == what then
        r.tries = r.tries + 1
        return true, r.tries >= TRIES
    end
    r.last, r.tries = what, 0
    return false, false
end

local function Step()
    local r = run
    if not r then return ticker:Hide() end
    r.wait = STEP
    if not (MailFrame and MailFrame:IsShown()) then return Finish("Stopped: the mailbox closed.") end
    -- (the last take still on its way)
    if C_Mail and C_Mail.IsCommandPending and IMF.Flag(C_Mail.IsCommandPending) and (r.pending or 0) < 20 then
        r.pending = (r.pending or 0) + 1
        return
    end
    r.pending = 0
    local n = M.Count()
    local i = math.min(r.index, n)
    while i >= 1 and not Wants(r, i) do i = i - 1 end
    r.index = i
    if i < 1 then return Finish() end
    local _, _, _, subject, gold, _, _, hasItem = GetInboxHeaderInfo(i)
    r.skip = r.skip or {}
    if (gold or 0) > 0 and not r.skip[i .. "$"] then
        local again, enough = Again(r, n .. ":" .. i .. ":$")
        if enough then
            r.skip[i .. "$"], r.left = true, "the money in \"" .. tostring(subject) .. "\""
            return
        end
        if not again then
            r.money = r.money + gold
            TellSignet(i)
            TakeInboxMoney(i)
        elseif r.tries == 3 then
            TakeInboxMoney(i)
        end
        return
    end
    if hasItem then
        for a = 1, (tonumber(ATTACHMENTS_MAX_RECEIVE) or 16) do
            if Has(i, a) and not r.skip[i .. ":" .. a] then
                if FreeSlots() < 1 then return Finish("Stopped: your bags are full.") end
                local again, enough = Again(r, n .. ":" .. i .. ":" .. a)
                if enough then
                    r.items = r.items - 1
                    r.skip[i .. ":" .. a], r.left = true, GetInboxItem(i, a) or "an item"
                    return
                end
                if not again then r.items = r.items + 1 end
                if not again or r.tries == 3 then TakeInboxItem(i, a) end
                return
            end
        end
    end
    -- (nothing left on it: the next mail up)
    r.index = i - 1
    r.wait = 0
end
M.Step = Step

ticker:SetScript("OnUpdate", function(self, elapsed)
    if not run then return self:Hide() end
    run.wait = (run.wait or 0) - elapsed
    if run.wait > 0 then return end
    Step()
end)

local function Start(how, index, o)
    if run or not (MailFrame and MailFrame:IsShown()) then return false end
    run = { how = how, index = index, items = 0, money = 0, wait = 0, tries = 0 }
    for k, v in pairs(o or {}) do run[k] = v end
    ticker:Show()
    return true
end
-- Everything the auction house sent; everything but cash on delivery; all
-- of one mail (cash on delivery too: the window asks first)
function M.TakeAll() return Start("auctions", (M.Count())) end
function M.TakeEverything() return Start("all", (M.Count())) end
function M.TakeMail(i) return Start("one", i, { only = i, n = (M.Count()), mark = M.Mark(i) }) end

-- One thing of a mail: an attachment's slot, or "money"
function M.TakeOne(i, what)
    if run then return false end
    if what == "money" then
        TellSignet(i)
        TakeInboxMoney(i)
    else
        if FreeSlots() < 1 then return false, "Your bags are full." end
        TakeInboxItem(i, what)
    end
    return true
end

---------------------------------------------------------------------------
-- The button on the inbox, and R3 while the mailbox is open
---------------------------------------------------------------------------
local function MakeButton()
    if M.button or not _G.InboxFrame then return end
    local b = CreateFrame("Button", "ImmersedForeverSatchelMailTake", InboxFrame, "UIPanelButtonTemplate")
    b:SetSize(244, 24)
    b:SetPoint("TOP", InboxFrame, "TOP", 10, -36)
    b:SetFrameLevel(InboxFrame:GetFrameLevel() + 20)
    b:SetScript("OnClick", function() M.TakeAll() end)
    M.button = b
end

function M.Refresh()
    if not M.button then return end
    local mails, items, money = M.Waiting()
    local glyph = IMF.Glyphs and IMF.Glyphs.Markup("PADRSTICK", M.button:GetFontString()) or ""
    if mails == 0 then
        M.button:SetText("No auction house mail")
        M.button:Disable()
    else
        local what = {}
        if items > 0 then what[#what + 1] = items .. (items == 1 and " item" or " items") end
        if money > 0 then what[#what + 1] = S.Money(money) end
        M.button:SetText(glyph .. " Take " .. (#what > 0 and table.concat(what, " + ") or "all") .. " (auctions)")
        M.button:Enable()
    end
end

local atMail = false
local function Bind(on)
    if InCombatLockdown() or not M.button then return end
    ClearOverrideBindings(M.button)
    -- (R3 is the pad's window's own while that's up)
    if on and atMail and IMF.DB("satchel").mailTake and not (M.Pad and M.Pad.IsOpen()) then
        SetOverrideBindingClick(M.button, true, "PADRSTICK", M.button:GetName())
    end
end

M.Bind = Bind

local ev = CreateFrame("Frame")
ev:RegisterEvent("MAIL_SHOW")
ev:RegisterEvent("MAIL_CLOSED")
ev:RegisterEvent("MAIL_INBOX_UPDATE")
ev:SetScript("OnEvent", function(_, event)
    if event == "MAIL_CLOSED" then
        atMail = false
        Bind(false)
        if run then Finish("Stopped: the mailbox closed.") end
        return
    end
    atMail = atMail or event == "MAIL_SHOW"
    if not IMF.DB("satchel").mailTake then return end
    if event == "MAIL_SHOW" then
        MakeButton()
        if M.button then M.button:Show() end
        M.Refresh()
        Bind(true)
    elseif event == "MAIL_INBOX_UPDATE" then
        M.Refresh()
    end
end)
