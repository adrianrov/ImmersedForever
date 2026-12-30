-- Satchel at the mailbox: everything the auction house sent, taken in one
-- press: what you bought, the gold from what sold, what expired or was
-- cancelled, and refunds when outbid. Never mail from players, never cash on
-- delivery; stops when the bags are full. A button on the inbox, and R3
-- while it's open; then what it came to.
local IMF = ImmersedForever
local S = IMF.Satchel
local M = IMF.Module("SatchelMail")
S.Mail = M


local STEP = 0.35   -- seconds between takes: the server's pace

-- (from the auction house: an invoice says so, or the sender, or a subject
-- the game uses for its auction mail)
local function FromAH(i)
    local ok, invoice = pcall(GetInboxInvoiceInfo, i)
    if ok and invoice then return true end
    local _, _, sender, subject, _, cod = GetInboxHeaderInfo(i)
    if (cod or 0) > 0 then return false end
    local ah = _G.BUTTON_LAG_AUCTIONHOUSE or _G.AUCTION_HOUSE_MAIL_SENDER or "Auction House"
    if sender and (sender == ah or sender:find("Auction House", 1, true)) then return true end
    if type(subject) ~= "string" then return false end
    for _, key in ipairs({ "AUCTION_EXPIRED_MAIL_SUBJECT", "AUCTION_REMOVED_MAIL_SUBJECT", "AUCTION_OUTBID_MAIL_SUBJECT",
        "AUCTION_SOLD_MAIL_SUBJECT", "AUCTION_WON_MAIL_SUBJECT" }) do
        local pattern = _G[key]
        if type(pattern) == "string" then
            pattern = "^" .. pattern:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", ".+") .. "$"
            if subject:find(pattern) then return true end
        end
    end
    return false
end
M.FromAH = FromAH

local function FreeSlots()
    local free = 0
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        local ok, n, family = pcall(C_Container.GetContainerNumFreeSlots, bag)
        if ok and IMF.Number(n) and (family or 0) == 0 then free = free + n end
    end
    return free
end

-- What's waiting: { mails, items, money }
function M.Waiting()
    local n = GetInboxNumItems and GetInboxNumItems() or 0
    local mails, items, money = 0, 0, 0
    for i = 1, n do
        if FromAH(i) then
            local _, _, _, _, gold, _, _, hasItem = GetInboxHeaderInfo(i)
            mails = mails + 1
            money = money + (gold or 0)
            if hasItem then
                for a = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
                    if GetInboxItem(i, a) then items = items + 1 end
                end
            end
        end
    end
    return mails, items, money
end

-- Taking, one thing a step, from the last mail up (the list shifts as
-- mails empty and go)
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
    local text = #parts > 0 and ("Took " .. table.concat(parts, " and ") .. " from the auction house's mail.")
        or "No auction house mail to take."
    if why then text = text .. " " .. why end
    IMF.Print(text)
    if M.button then M.Refresh() end
end

ticker:SetScript("OnUpdate", function(self, elapsed)
    local r = run
    if not r then return self:Hide() end
    r.wait = (r.wait or 0) - elapsed
    if r.wait > 0 then return end
    r.wait = STEP
    if not (MailFrame and MailFrame:IsShown()) then return Finish("Stopped: the mailbox closed.") end
    local i = r.index
    while i >= 1 and not FromAH(i) do i = i - 1 end
    r.index = i
    if i < 1 then return Finish() end
    local _, _, _, _, gold, _, _, hasItem = GetInboxHeaderInfo(i)
    if (gold or 0) > 0 then
        r.money = r.money + gold
        TakeInboxMoney(i)
        return
    end
    if hasItem then
        if FreeSlots() < 1 then return Finish("Stopped: your bags are full.") end
        for a = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
            if GetInboxItem(i, a) then
                r.items = r.items + 1
                TakeInboxItem(i, a)
                return
            end
        end
    end
    -- (nothing left on it: the next mail up)
    r.index = i - 1
    r.wait = 0
end)

function M.TakeAll()
    if run then return end
    if not (MailFrame and MailFrame:IsShown()) then return end
    run = { index = GetInboxNumItems and GetInboxNumItems() or 0, items = 0, money = 0, wait = 0 }
    ticker:Show()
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

local function Bind(on)
    if InCombatLockdown() or not M.button then return end
    ClearOverrideBindings(M.button)
    if on then SetOverrideBindingClick(M.button, true, "PADRSTICK", M.button:GetName()) end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("MAIL_SHOW")
ev:RegisterEvent("MAIL_CLOSED")
ev:RegisterEvent("MAIL_INBOX_UPDATE")
ev:SetScript("OnEvent", function(_, event)
    if not IMF.DB("satchel").mailTake then return end
    if event == "MAIL_SHOW" then
        MakeButton()
        if M.button then M.button:Show() end
        M.Refresh()
        Bind(true)
    elseif event == "MAIL_CLOSED" then
        Bind(false)
        if run then Finish("Stopped: the mailbox closed.") end
    elseif event == "MAIL_INBOX_UPDATE" then
        M.Refresh()
    end
end)
