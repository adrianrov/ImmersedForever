-- Satchel's mailbox on the pad: what each mail is, taking it, the letter,
-- sending it (several mails, part of a stack), what Signet hears and says
local T = ...
local IMF = T.IMF
local S = IMF.Satchel
local M, W0 = S.Mail, S.Mail.Pad
local D = M.Send
local W = T.W
local SG = IMF.Signet

local NAMES = { "GetInboxNumItems", "GetInboxHeaderInfo", "GetInboxInvoiceInfo", "GetInboxItem", "GetInboxItemLink", "HasInboxItem",
    "TakeInboxMoney", "TakeInboxItem", "InboxItemCanDelete", "DeleteInboxItem", "ReturnInboxItem", "GetInboxText", "MailFrame",
    "SetSendMailMoney", "SetSendMailCOD", "SetSendMailShowing", "GetSendMailPrice", "HasSendMailItem", "ClickSendMailItemButton",
    "SendMail", "CursorHasItem", "ClearCursor", "GetMoney", "C_Mail", "C_AutoComplete", "Enum", "UnitFullName", "InboxFrame",
    "AUCTION_SOLD_MAIL_SUBJECT", "AUCTION_EXPIRED_MAIL_SUBJECT", "ATTACHMENTS_MAX_SEND", "ATTACHMENTS_MAX_RECEIVE" }
local saved = {}
for _, k in ipairs(NAMES) do saved[k] = rawget(_G, k) end
local savedInfo, savedReason, savedNeeded, savedPrint = S.ItemInfo, S.Quest.Reason, S.Quest.NeededFor, IMF.Print
local savedC = {}
for _, k in ipairs({ "GetContainerNumFreeSlots", "PickupContainerItem", "SplitContainerItem", "GetContainerItemInfo" }) do
    savedC[k] = rawget(C_Container, k)
end

local function Link(id, name) return ("|cffffffff|Hitem:%d|h[%s]|h|r"):format(id, name) end
local LINEN, SWORD, ORE, RING = Link(2589, "Linen Cloth"), Link(2488, "Gladius"), Link(2770, "Copper Ore"), Link(1, "Bound Ring")
local INFO = {
    [LINEN] = { name = "Linen Cloth", quality = 1, stack = 20, classID = 7 },
    [ORE] = { name = "Copper Ore", quality = 1, stack = 20, classID = 7 },
    [SWORD] = { name = "Gladius", quality = 1, stack = 1, classID = 2 },
    [RING] = { name = "Bound Ring", quality = 2, stack = 1, classID = 4 },
}
local ID = { [LINEN] = 2589, [ORE] = 2770, [SWORD] = 2488, [RING] = 1 }

local box, log, cursor, slots, money, cod, printed
local function Stack(link, n, bound) return { hyperlink = link, itemID = ID[link], stackCount = n, isBound = bound } end

-- (a mailbox: { sender, subject, money, cod, days, items = { { id, name, n } }, read, reply, bill, delete })
local function Setup(mails)
    box, log, cursor, slots, money, cod, printed = mails or {}, {}, nil, {}, 0, 0, {}
    IMF.Print = function(text) printed[#printed + 1] = text end
    _G.ATTACHMENTS_MAX_SEND, _G.ATTACHMENTS_MAX_RECEIVE = 12, 16
    _G.AUCTION_SOLD_MAIL_SUBJECT, _G.AUCTION_EXPIRED_MAIL_SUBJECT = "Auction successful: %s", "Auction expired: %s"
    _G.Enum = { BagIndex = {}, AutoCompleteEntryFlag = { Bnet = 8 }, AutoCompletePriority = { Friend = 5, Guild = 4, AccountCharacter = 7 } }
    _G.C_AutoComplete = { GetAutoCompleteResults = function(text)
        local out = {}
        for _, r in ipairs({ { name = "Ana Rogfire", priority = 7 }, { name = "Mira Vale", priority = 5 } }) do
            if r.name:lower():sub(1, #text) == text then out[#out + 1] = r end
        end
        return out
    end }
    _G.InboxFrame = false
    _G.UnitFullName = function() return "Tester", "Rogfire" end
    _G.C_Mail = { IsCommandPending = function() return false end }
    local shown = true
    _G.MailFrame = { IsShown = function() return shown end, GetAlpha = function() return 1 end, SetAlpha = function() end }
    _G.GetMoney = function() return 50000 end
    _G.GetInboxNumItems = function() return #box, #box end
    _G.GetInboxHeaderInfo = function(i)
        local m = box[i]
        if not m then return nil end
        local n = 0
        for _ in pairs(m.items or {}) do n = n + 1 end
        return m.icon, "paper", m.sender, m.subject, m.money or 0, m.cod or 0, m.days or 20, n > 0 and n or nil, m.read, false, not m.reply, m.reply, false
    end
    _G.GetInboxInvoiceInfo = function(i)
        local b = box[i] and box[i].bill
        if b then return b.kind, b.name, b.who, b.bid, 0, b.deposit or 0, b.cut or 0, 0, 0, 0, b.n end
    end
    _G.GetInboxItem = function(i, a)
        local it = box[i] and box[i].items and box[i].items[a]
        if it then return it[2], it[1], "icon", it[3], 1, true end
    end
    _G.GetInboxItemLink = function(i, a)
        local it = box[i] and box[i].items and box[i].items[a]
        return it and Link(it[1], it[2])
    end
    _G.HasInboxItem = function(i, a) return GetInboxItem(i, a) ~= nil end
    -- (as the game does it: the auction house's mail goes once it's empty)
    local function empty(i)
        local m = box[i]
        if (m.money or 0) == 0 and next(m.items or {}) == nil and not m.reply then table.remove(box, i) end
    end
    _G.TakeInboxMoney = function(i) log[#log + 1] = "money " .. box[i].money; if box[i].stuck then return end box[i].money = 0; empty(i) end
    _G.TakeInboxItem = function(i, a)
        log[#log + 1] = "item " .. box[i].items[a][2]
        if box[i].stuck then return end
        if (box[i].cod or 0) > 0 then log[#log + 1] = "paid " .. box[i].cod; box[i].cod = 0 end
        box[i].items[a] = nil
        empty(i)
    end
    _G.InboxItemCanDelete = function(i) return box[i].delete == true end
    _G.DeleteInboxItem = function(i) log[#log + 1] = "delete " .. box[i].subject; table.remove(box, i) end
    _G.ReturnInboxItem = function(i) log[#log + 1] = "return " .. box[i].subject; table.remove(box, i) end
    _G.GetInboxText = function(i) return box[i].body end
    -- (the bags and the send page)
    S.ItemInfo = function(link) return INFO[link] end
    S.Quest.Reason = function() end
    S.Quest.NeededFor = function() end
    W.bags = { [0] = {} }
    _G.C_Container.GetContainerItemInfo = function(bag, slot) return W.bags[bag] and W.bags[bag][slot] end
    _G.C_Container.GetContainerNumFreeSlots = function(bag)
        if not W.bags[bag] then return 0, 0 end
        local n = 16
        for _ in pairs(W.bags[bag]) do n = n - 1 end
        return n, 0
    end
    _G.C_Container.PickupContainerItem = function(bag, slot)
        if cursor and cursor.split then
            W.bags[bag][slot] = Stack(cursor.link, cursor.split)
            cursor = nil
        else
            local i = W.bags[bag][slot]
            i.isLocked = true
            cursor = { bag = bag, slot = slot, link = i.hyperlink }
        end
    end
    _G.C_Container.SplitContainerItem = function(bag, slot, n)
        local i = W.bags[bag][slot]
        i.stackCount = i.stackCount - n
        cursor = { link = i.hyperlink, split = n }
    end
    _G.CursorHasItem = function() return cursor ~= nil end
    _G.ClearCursor = function()
        if cursor and cursor.bag then W.bags[cursor.bag][cursor.slot].isLocked = nil end
        cursor = nil
    end
    _G.HasSendMailItem = function(a) return slots[a] ~= nil end
    _G.ClickSendMailItemButton = function(a, off)
        if off then
            W.bags[slots[a].bag][slots[a].slot].isLocked = nil
            slots[a] = nil
        elseif cursor and cursor.link ~= SWORD then slots[a], cursor = cursor, nil end   -- (the game won't mail the sword)
    end
    _G.SetSendMailMoney = function(v) money = v end
    _G.SetSendMailCOD = function(v) cod = v end
    _G.SetSendMailShowing = function() end
    _G.GetSendMailPrice = function() return 30 end
    _G.SendMail = function(to, subject, body)
        local n, units = 0, 0
        for _, c in pairs(slots) do n = n + 1; units = units + W.bags[c.bag][c.slot].stackCount end
        log[#log + 1] = { to = to, subject = subject, body = body, stacks = n, units = units, money = money, cod = cod }
    end
    IMF.DB("satchel").mailChars, IMF.DB("satchel").mailRecent = {}, {}
    IMF.DB("signet").shopList = {}
    S.Char().mailed, S.Char().mailFold = {}, {}
    D.Known(true)
    D.Clear()
    W.Fire("MAIL_SHOW")
    W0.Open()
    -- (nothing is drawn while the stand-in frame says it's hidden: read it here)
    W0.message = nil
    W0.Refresh()
end

local function Restore()
    D.Stop("test over")
    M.Stop()
    W.Fire("MAIL_CLOSED")
    for _, k in ipairs(NAMES) do rawset(_G, k, saved[k]) end
    for k, v in pairs(savedC) do rawset(C_Container, k, v) end
    S.ItemInfo, S.Quest.Reason, S.Quest.NeededFor, IMF.Print = savedInfo, savedReason, savedNeeded, savedPrint
    W.bags = {}
    IMF.DB("signet").shopList, IMF.DB("signet").salesLog = {}, {}
    IMF.DB("satchel").mailChars, IMF.DB("satchel").mailRecent = {}, {}
    D.Clear()
end

local function Test(name, mails, fn)
    T.test(name, function()
        local ok, err = pcall(function() Setup(mails); fn() end)
        Restore()
        if not ok then error(err, 0) end
    end)
end

local function Take() for _ = 1, 60 do if M.Taking() then M.Step() end end end
-- (the game sends what it's given and says so, the bags emptied of it)
local function Went()
    for a, c in pairs(slots) do W.bags[c.bag][c.slot] = nil; slots[a] = nil end
    W.Fire("MAIL_SEND_SUCCESS")
end
local function Run() for _ = 1, 12 do if D.Busy() and not D.Waiting() then D.Step(0.2) end end end
local function Focus(side, key)
    W0.side = side
    for i, r in ipairs(W0.rows[W0.page][side]) do if r.key == key then W0.focus[W0.page][side] = i return r end end
    error("no row " .. tostring(key), 2)
end
local function Sent(n)
    local out = {}
    for _, l in ipairs(log) do if type(l) == "table" then out[#out + 1] = l end end
    return n and out[n] or out
end

local function Sale() return { sender = "Alliance Auction House", subject = "Auction successful: Linen Cloth", money = 1950, days = 29,
    bill = { kind = "seller", name = "Linen Cloth", who = "Bob", bid = 2000, deposit = 50, cut = 100, n = 20 } } end
local function Mails()
    return {
        { sender = "Mira Vale", subject = "For you", reply = true, items = { { 2770, "Copper Ore", 20 } }, body = "Hi!" },
        Sale(),
        { sender = "Alliance Auction House", subject = "Auction expired: Gladius", items = { { 2488, "Gladius", 1 } } },
        { sender = "Trader", subject = "Ore", reply = true, cod = 900, items = { { 2770, "Copper Ore", 20 }, { 2589, "Linen Cloth", 5 } } },
    }
end

Test("inbox: each mail in its group, an auction's by its item", Mails(), function()
    local rows = W0.rows.inbox[1]
    T.eq(rows[1].key, "cod", "cash on delivery first")
    T.eq(rows[3].key, "people", "then people")
    T.eq(rows[4].m.sender, "Mira Vale", "Mira's")
    T.eq(rows[5].key, "auction", "then the auction house")
    T.eq(rows[6].m.kind, "sold", "a sale")
    T.eq(rows[7].m.kind, "expired", "one that came back, by its subject")
    T.eq(rows[7].m.item, "Gladius", "and its item")
    local bill = M.Invoice(2)
    T.eq(bill.got, 1950, "what the bill comes to")
end)

Test("taking everything leaves cash on delivery", Mails(), function()
    W0.Press("Y")
    Take()
    T.eq(#box, 2, "the emptied auction mail is gone, Mira's letter stays")
    T.eq(box[2].cod, 900, "cash on delivery untouched")
    T.eq(#box[2].items, 2, "with its items")
    T.eq(W.bags ~= nil and #log, 3, "gold, sword and ore")
end)

Test("the auction house's alone: not Mira's", Mails(), function()
    M.TakeAll()
    Take()
    T.eq(next(box[1].items) ~= nil, true, "Mira's stays")
    T.eq(#log, 2, "the gold and the sword")
end)

Test("one mail's things, and not the next one that looks like it", { Sale(), Sale(), Sale() }, function()
    M.TakeMail(2)
    Take()
    T.eq(#log, 1, "one sale's gold")
    T.eq(#box, 2, "two left")
end)

Test("what the game won't hand over is left, and said", { { sender = "Ana", subject = "One only", reply = true, stuck = true,
    items = { { 1, "Bound Ring", 1 } } } }, function()
    M.TakeMail(1)
    Take()
    T.ok(not M.Taking(), "it doesn't go on for ever")
    T.ok(#log <= 2, "asked twice at most, not every step")
    T.ok(table.concat(printed, " "):find("wouldn't hand over Bound Ring", 1, true), "said")
end)

Test("cash on delivery: the first A asks, the second pays", Mails(), function()
    Focus(1, W0.rows.inbox[1][2].key)
    W0.Press("A")
    T.eq(#log, 0, "nothing paid yet")
    T.ok(W0.armed, "asked")
    W0.Press("A")
    Take()
    T.eq(log[2], "paid 900", "paid")
    T.eq(#log, 3, "and both things taken")
end)

Test("cash on delivery dearer than your purse is refused", { { sender = "Trader", subject = "Ore", reply = true, cod = 9000000,
    items = { { 2770, "Copper Ore", 20 } } } }, function()
    Focus(1, W0.rows.inbox[1][2].key)
    W0.Press("A")
    W0.Press("A")
    Take()
    T.eq(#log, 0, "nothing taken")
end)

Test("a letter: X reads, X again answers; an empty one is deleted with A twice", { { sender = "Mira Vale", subject = "Hello", reply = true,
    body = "Hi!", delete = true } }, function()
    Focus(1, W0.rows.inbox[1][2].key)
    T.ok(not W0.MailText(W0.FocusedMail()):find("Hi!", 1, true), "not read without being asked")
    W0.Press("X")
    box[1].read = true
    W0.Refresh()
    T.ok(W0.MailText(W0.FocusedMail()):find("Hi!", 1, true), "read")
    W0.Press("A")
    T.eq(#log, 0, "A asks first")
    W0.Press("A")
    T.eq(log[1], "delete Hello", "then deletes")
    box = { { sender = "Mira Vale", subject = "Hello", reply = true, read = true } }
    W0.Refresh()
    Focus(1, W0.rows.inbox[1][2].key)
    W0.Press("X")
    T.eq(W0.page, "send", "the send page")
    T.eq(D.letter.to.name, "Mira Vale", "to her")
end)

Test("who: your characters, friends; a name typed finds its owner", nil, function()
    IMF.DB("satchel").mailChars = { ["Testrealm-Alliance"] = { ["Ana - Testrealm"] = { name = "Ana Rogfire", first = "Ana", level = 22, skills = {} } } }
    local people = D.People()
    T.eq(people[1].name, "Ana Rogfire", "your own first")
    T.eq(people[1].char, "Ana - Testrealm", "known as your character")
    T.eq(people[2].label, "Friend", "then a friend")
    T.eq(D.Match("mir").name, "Mira Vale", "the start of a name is enough")
    T.eq(D.Match("Zed").stranger, true, "an unknown name is marked")
end)

Test("the letter: bound things stay out; nothing in the bags moves", nil, function()
    W.bags[0] = { Stack(LINEN, 20), Stack(LINEN, 7), Stack(RING, 1, true) }
    W0.Page("send")
    local rows = W0.rows.send[1]
    T.eq(#rows, 2, "a header and the linen")
    Focus(1, "id:2589")
    W0.Press("A")
    T.eq(D.letter.items[1].qty, 27, "all of it in")
    T.eq(#W0.rows.send[1], 0, "and off the bags' side")
    T.eq(cursor, nil, "nothing picked up")
    T.eq(#log, 0, "nothing sent")
    T.eq(D.Problem(), "Pick who it goes to.", "who is missing")
end)

Test("part of a stack is split off, attached and sent", nil, function()
    W.bags[0] = { Stack(LINEN, 20), Stack(LINEN, 7) }
    D.letter.to = D.Match("Mira Vale")
    D.Put(D.Bags()[1], 25)
    T.ok(D.Send(), "goes")
    Run()
    local m = Sent(1)
    T.eq(m.to, "Mira Vale", "to her")
    T.eq(m.stacks, 2, "a stack and a part")
    T.eq(m.units, 25, "25 in all")
    T.eq(m.subject, "Linen Cloth (25)", "a subject of its own")
    Went()
    T.ok(not D.Busy(), "done")
    T.eq(#D.letter.items, 0, "the letter is empty again")
    T.ok(D.IsUsual("Mira Vale", 2589), "remembered as usual for her")
    T.eq(W.bags[0][2].stackCount, 2, "the rest stays")
end)

Test("more than 12 stacks go as two mails, the money with the first", nil, function()
    for i = 1, 14 do W.bags[0][i] = Stack(ORE, 20) end
    D.letter.to, D.letter.money = D.Match("Mira Vale"), 500
    D.Put(D.Bags()[1])
    D.Send()
    Run()
    T.eq(Sent(1).stacks, 12, "twelve")
    T.eq(Sent(1).money, 500, "with the money")
    T.eq(#Sent(), 1, "the second waits for the game's word")
    Went()
    for _ = 1, 4 do D.Step(0.2) end
    Run()
    T.eq(Sent(2).stacks, 2, "then the other two")
    T.eq(Sent(2).money, 0, "without it")
    Went()
    T.ok(not D.Busy(), "done")
end)

Test("money and cash on delivery ask first; cash on delivery keeps to one mail", nil, function()
    W.bags[0] = { Stack(ORE, 20) }
    D.letter.to = D.Match("Mira Vale")
    D.Put(D.Bags()[1])
    D.letter.money, D.letter.cod = 700, true
    W0.SendIt()
    T.ok(not D.Busy(), "asked first")
    W0.SendIt()
    Run()
    T.eq(Sent(1).cod, 700, "the price set")
    T.eq(Sent(1).money, 0, "no money sent")
    Went()
    for i = 1, 13 do W.bags[0][i] = Stack(ORE, 20) end
    D.Put(D.Bags()[1])
    D.letter.money, D.letter.cod = 700, true
    T.ok(D.Problem():find("one mail", 1, true), "13 stacks are too many")
end)

Test("refused by the game: said, the letter and the bags as they were", nil, function()
    W.bags[0] = { Stack(ORE, 20) }
    D.letter.to = D.Match("Zed")
    D.Put(D.Bags()[1])
    D.Send()
    Run()
    W.Fire("UI_ERROR_MESSAGE", 1, "Cannot find mail recipient.")
    W.Fire("MAIL_FAILED")
    T.ok(not D.Busy(), "stopped")
    T.eq(#D.letter.items, 1, "still in the letter")
    T.eq(W.bags[0][1].isLocked, nil, "nothing left locked")
    T.ok(W0.message:find("Cannot find mail recipient", 1, true), "in the game's words")
end)

Test("what the mail won't take stops before anything is sent", nil, function()
    W.bags[0] = { Stack(SWORD, 1) }
    D.letter.to = D.Match("Mira Vale")
    D.Put(D.Bags()[1])
    D.Send()
    Run()
    T.eq(#Sent(), 0, "nothing sent")
    T.ok(W0.message:find("won't mail Gladius", 1, true), "said")
end)

Test("View is only ours while the mailbox is on the screen, however it closed", nil, function()
    local set, clear, view = _G.SetOverrideBindingClick, _G.ClearOverrideBindings, nil
    local shown, hide = true, nil
    _G.SetOverrideBindingClick = function(f, _, key) if f == _G.ImmersedForeverSatchelMailOpen and key == "PADBACK" then view = true end end
    _G.ClearOverrideBindings = function(f) if f == _G.ImmersedForeverSatchelMailOpen then view = nil end end
    _G.MailFrame.IsShown = function() return shown end
    _G.MailFrame.HookScript = function(_, _, f) hide = f end
    _G.Enum.PlayerInteractionType = { MailInfo = 17, Banker = 8 }
    local ok, err = pcall(function()
        local function At() shown = true; W.Fire("MAIL_SHOW"); W0.Opener() end
        At()
        T.ok(view, "at the mailbox")
        W.Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 8)
        T.ok(view, "something else closing")
        W.Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 17)
        T.ok(not view, "closed by the interaction")
        At()
        hide()
        T.ok(not view, "closed by the game's window going")
        At()
        W.Fire("PLAYER_REGEN_DISABLED")
        T.ok(not view, "given back as a fight begins")
        W.Fire("PLAYER_REGEN_ENABLED")
        T.ok(view, "ours again after it")
        -- (no event at all)
        shown = false
        _G.ImmersedForeverSatchelMailOpen:GetScript("OnClick")()
        T.ok(not view, "given back at the press")
        T.ok(not W0.Open(), "and nothing opens")
    end)
    W.Fire("PLAYER_REGEN_ENABLED")
    _G.SetOverrideBindingClick, _G.ClearOverrideBindings = set, clear
    if not ok then error(err, 0) end
end)

Test("the mailbox closing stops it", nil, function()
    W.bags[0] = { Stack(ORE, 20) }
    D.letter.to = D.Match("Mira Vale")
    D.Put(D.Bags()[1])
    D.Send()
    W.Fire("MAIL_CLOSED")
    Run()
    T.eq(#Sent(), 0, "nothing sent")
    T.ok(not D.Busy(), "stopped")
end)

Test("Signet: what your other character needs, put in by Y and marked on its way", nil, function()
    IMF.DB("satchel").mailChars = { ["Testrealm-Alliance"] = { ["Ana - Testrealm"] = { name = "Ana Rogfire", first = "Ana", level = 22, skills = {} } } }
    IMF.DB("signet").shopList = { ["Ana - Testrealm"] = { { id = 2589, name = "Linen Cloth", hand = 12, by = {}, seen = 2 } } }
    W.bags[0] = { Stack(LINEN, 20), Stack(ORE, 20) }
    D.letter.to = D.Match("Ana Rogfire")
    W0.Page("send")
    T.eq(W0.rows.send[1][1].text, "On Ana's shopping list", "a group of its own")
    T.eq(W0.wanted, 1, "one thing")
    W0.Press("Y")
    T.eq(#D.letter.items, 1, "only the linen")
    T.eq(D.letter.items[1].qty, 10, "the ten still missing")
    D.Send()
    Run()
    T.eq(Sent(1).units, 10, "ten sent")
    Went()
    T.eq(next(SG.List.NeedOf("Ana - Testrealm")), nil, "nothing more to send her")
end)

Test("Signet's sales history hears a sale's gold once", { Sale() }, function()
    IMF.DB("signet").salesLog, IMF.DB("signet").auctionsMail = {}, {}
    local H = SG.History
    H.Sold({ id = 2589, name = "Linen Cloth", qty = 20, unit = 120 })
    M.TakeAll()
    Take()
    local sales = H.Log()
    T.eq(#sales, 1, "not twice")
    T.eq(sales[1].unit, 100, "at what it really went for")
    -- (the gold taken before the auction house was looked at again)
    H.Paid({ name = "Linen Cloth", qty = 5, unit = 90, at = time() })
    T.eq(#sales, 2, "a sale it didn't know")
    H.Sold({ id = 2589, name = "Linen Cloth", qty = 5, unit = 90, postedAt = time() - 600, heardAt = time() })
    T.eq(#sales, 2, "found, not added again")
    T.eq(sales[2].took, 600, "now with its time")
end)

Test("an amount and money on the pad", nil, function()
    W.bags[0] = { Stack(ORE, 20) }
    W0.Page("send")
    Focus(1, "id:2770")
    W0.Press("X")
    T.eq(W0.over.kind, "amount", "how many")
    W0.Press("GROUPPREV")
    W0.Press("RIGHT")
    W0.Press("UP")
    W0.Press("A")
    T.eq(D.letter.items[1].qty, 12, "one, ten and one")
    Focus(2, "money")
    W0.Press("A")
    W0.Press("RIGHT")
    W0.Press("UP")
    W0.Press("TABNEXT")
    W0.Press("A")
    T.eq(D.letter.money, 1100, "11 silver")
    W0.Press("L3")
    T.eq(W0.over.kind, "list", "the options")
    W0.Press("B")
    T.eq(W0.over, nil, "closed")
end)
