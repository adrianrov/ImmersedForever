-- Satchel: the mailbox on the pad. When it opens, a window in the bank's
-- style with two pages:
--   Inbox   your mail on the left (what's cash on delivery, from people,
--           from the auction house, the rest), the focused one on the right:
--           its letter or its bill, and what's in it
--   Send    your bags on the left, grouped by what the one you write to
--           needs; the letter on the right: who, subject, message, money or
--           cash on delivery, what's in it
-- The pad:
--   L1 / R1   the other page        D-pad      move, left / right the other side
--   L2 / R2   the previous / next group
--   Inbox:  A take all of a mail (cash on delivery: A twice pays), on the
--           right one thing; a mail with nothing left: delete it (A twice).
--           X read the letter, then reply. Y take everything (never cash on
--           delivery). R3 only the auction house's
--   Send:   A put all of it in, on the right take it out or change a line.
--           X how many; on a group the whole group. Y what they need and
--           what you usually send them. R3 search your bags
--   L3        options    View   the item's tooltip
--   B         leave it to the game's window (View brings it back)
-- When the game asks its own question first (money to or from a stranger),
-- the window steps aside for it and comes back after.
-- Out of a fight only: the pad's presses are lent to it while it's up.
local IMF = ImmersedForever
local S = IMF.Satchel
local M, N = S.Mail, S.Window
local D = M.Send
local W = IMF.Module("SatchelMailWindow")
M.Pad = W

IMF.RegisterDefaults({ satchel = { mail = true, mailHideGame = true, mailTip = true } })

local ROWS, PANE_ROWS, BODY = 10, 6, 126
local ROW_H, COL_W, PAD, HEAD, FOOT, TITLE = N.ROW_H, N.COL_W, N.PAD, N.HEAD, 64, N.TITLE + 26
local GREY, ORANGE, RED, GOLD, GREEN = { 0.7, 0.7, 0.7 }, { 1, 0.5, 0.1 }, { 1, 0.35, 0.25 }, { 1, 0.82, 0.2 }, { 0.4, 1, 0.5 }
local ICON = "Interface\\Icons\\"

W.page, W.side = "inbox", 1
W.focus = { inbox = { 1, 1 }, send = { 1, 1 } }
W.rows = { inbox = { {}, {} }, send = { {}, {} } }
W.search = ""
W.over = nil       -- (a small window over it: a list, an amount, words)
W.armed = nil      -- (what A was pressed on once: the next A does it)

local atMail, aside, fight = false, false, false
local frame, over, edit
local cols, buttons = {}, {}
local first = { inbox = { 1, 1 }, send = { 1, 1 } }

local function DB() return IMF.DB("satchel") end
local function Glyph(k, size) return IMF.Glyphs.Markup(k, size or 13) end
local function Sound(kit, id) if PlaySound then PlaySound(SOUNDKIT and SOUNDKIT[kit] or id) end end
local function Tick() Sound("U_CHAT_SCROLL_BUTTON", 1115) end
local function Signet(part) return IMF.Signet and IMF.Signet[part] or nil end
function W.IsOpen() return frame ~= nil and frame:IsShown() == true end

local function Folds() local c = S.Char(); c.mailFold = c.mailFold or {}; return c.mailFold end
local function Folded(key) return Folds()[W.page .. ":" .. key] == true end
local function SetFolded(key, on) Folds()[W.page .. ":" .. key] = on and true or nil end

---------------------------------------------------------------------------
-- The inbox's rows
---------------------------------------------------------------------------
local INBOX = { { "cod", "Cash on delivery" }, { "people", "From people" }, { "auction", "From the auction house" },
    { "other", "Everything else" } }

local function DaysText(days)
    if not days then return nil end
    if days >= 1 then
        local d = math.floor(days)
        return d .. (d == 1 and " day" or " days") .. " left"
    end
    return math.max(1, math.floor(days * 24)) .. " h left"
end

-- The line under a mail's name
local KIND = { sold = "Sold", bought = "Bought", expired = "Came back unsold", cancelled = "You took it down",
    outbid = "Someone bid more: your gold back", pending = "Sold: its gold comes in a while" }
local function MailWhy(m)
    if m.group == "auction" then
        local why = KIND[m.kind] or "Auction house"
        local bill = (m.kind == "sold" or m.kind == "bought") and M.Invoice(m.i)
        if bill and bill.who then why = why .. (m.kind == "sold" and " to " or " from ") .. bill.who end
        return why
    end
    local why = (m.returned and "Sent back by " or "From ") .. (m.sender or "someone")
    local days = DaysText(m.days)
    return days and (why .. ", " .. days) or why
end

function W.InboxRows()
    local by, rows = {}, {}
    local seen = {}
    for i = 1, (M.Count()) do
        local m = M.Read(i)
        by[m.group] = by[m.group] or {}
        table.insert(by[m.group], m)
        local mark = m.mark .. m.money .. ":" .. m.cod
        seen[mark] = (seen[mark] or 0) + 1
        m.key = mark .. "#" .. seen[mark]
    end
    for _, g in ipairs(INBOX) do
        local list = by[g[1]]
        if list then
            local folded = Folded(g[1])
            rows[#rows + 1] = { kind = "header", key = g[1], text = g[2], n = #list, folded = folded }
            if not folded then for _, m in ipairs(list) do rows[#rows + 1] = { kind = "mail", key = m.key, m = m } end end
        end
    end
    return rows
end

-- What an item in the mail is to you: for a quest, on your shopping list,
-- else what it goes for
local function AttachedWhy(a)
    local title = S.Quest.NeededFor(a.name)
    if title then return ('Needed for "%s"'):format(title), ORANGE end
    local L = Signet("List")
    if L and L.Find and a.itemID and L.Find(a.itemID) then return "On your shopping list", GREEN end
    local each = a.itemID and IMF.Prices and (IMF.Prices.Usual(a.link or a.itemID) or IMF.Prices.Get(a.link or a.itemID))
    if IMF.Number(each) then return ("Goes for about %s%s"):format(S.Money(each), a.count > 1 and " each" or ""), GREY end
end

local function FocusedMail()
    local r = W.rows.inbox[1][W.focus.inbox[1]]
    return r and r.kind == "mail" and r.m or nil
end
W.FocusedMail = FocusedMail

function W.PaneRows()
    local rows, m = {}, FocusedMail()
    if not m then return rows end
    if m.money > 0 then rows[1] = { kind = "money", key = "money", copper = m.money } end
    for _, a in ipairs(m.items > 0 and M.Attached(m.i) or {}) do
        rows[#rows + 1] = { kind = "att", key = "a" .. a.slot, a = a }
    end
    return rows
end

-- The words on the right: the letter, a bill, what it means
function W.MailText(m)
    local lines = {}
    if m.cod > 0 then
        lines[1] = ("%s wants %s for this."):format(m.sender or "The sender", S.Money(m.cod))
        local sum = 0
        for _, a in ipairs(M.Attached(m.i)) do
            local each = IMF.Prices and (IMF.Prices.Usual(a.link or a.itemID) or IMF.Prices.Get(a.link or a.itemID))
            sum = sum and IMF.Number(each) and sum + each * a.count or nil
        end
        if sum and sum > 0 then
            lines[2] = ("The auction house usually has it for about %s."):format(S.Money(sum))
        end
    end
    if m.group == "auction" then
        local bill = M.Invoice(m.i)
        if bill and bill.kind == "sold" then
            lines[#lines + 1] = ("Sold for %s%s"):format(S.Money(bill.paid),
                bill.qty > 1 and (" (%s each)"):format(S.Money(math.floor(bill.paid / bill.qty))) or "")
            lines[#lines + 1] = ("Deposit back %s"):format(S.Money(bill.deposit))
            lines[#lines + 1] = ("The house's cut -%s"):format(S.Money(bill.cut))
            lines[#lines + 1] = ("You get %s"):format(S.Money(bill.got))
        elseif bill and bill.kind == "bought" then
            lines[#lines + 1] = ("You paid %s"):format(S.Money(bill.paid))
        elseif bill and bill.kind == "pending" then
            lines[#lines + 1] = ("%s is on its way."):format(S.Money(bill.got))
        end
        local H = Signet("History")
        if H and (m.kind == "expired" or m.kind == "cancelled") then
            local a = M.Attached(m.i)[1]
            local words = a and a.itemID and H.Sentence(H.Stats(a.itemID))
            if words and words ~= "" then lines[#lines + 1] = "Lately it " .. words .. "." end
            lines[#lines + 1] = "Once it's in your bags, Signet's Auctions can list it again."
        end
        return table.concat(lines, "\n")
    end
    -- (asking for the words marks the mail read, and a read letter keeps for
    -- less time: only when you say so)
    if m.read then
        local ok, body = pcall(GetInboxText, m.i)
        if ok and type(body) == "string" and body ~= "" then lines[#lines + 1] = body end
    else
        lines[#lines + 1] = ("%s reads the letter."):format(Glyph("PAD3"))
    end
    return table.concat(lines, "\n\n")
end

---------------------------------------------------------------------------
-- The send page's rows
---------------------------------------------------------------------------
function W.BagRows()
    local rows, counts, items = {}, {}, {}
    for _, it in ipairs(D.Bags()) do
        if W.search == "" or (it.name or ""):lower():find(W.search:lower(), 1, true) then
            items[#items + 1] = it
            counts[it.group] = (counts[it.group] or 0) + 1
        end
    end
    W.wanted = D.Wanted(items)
    local last, folded
    for _, it in ipairs(items) do
        if it.group ~= last then
            last = it.group
            folded = W.search == "" and Folded(it.group)
            rows[#rows + 1] = { kind = "header", key = it.group, text = D.GroupText(it.group), n = counts[it.group], folded = folded }
        end
        if not folded then rows[#rows + 1] = { kind = "item", key = it.key, it = it } end
    end
    return rows
end

function W.LetterRows()
    local L = D.letter
    local stacks = D.Plan()
    local problem = D.Problem()
    local mails = D.Mails(stacks)
    local worth, all = D.Worth()
    local rows = {
        { kind = "field", key = "to", icon = "INV_Misc_GroupNeedMore", name = L.to and L.to.name or "Who to?",
            why = L.to and (L.to.label ~= "" and L.to.label or L.to.stranger and "Not a name the game lists") or "A picks", dim = not L.to },
        { kind = "field", key = "subject", icon = "INV_Misc_Note_01", name = D.Subject() ~= "" and D.Subject() or "Subject",
            why = L.subject ~= "" and "Subject" or "Subject (written for you)", dim = L.subject == "" },
        { kind = "field", key = "body", icon = "INV_Letter_02", name = L.body ~= "" and L.body:gsub("\n", " ") or "No message",
            why = "Message", dim = L.body == "" },
        { kind = "field", key = "money", icon = "INV_Misc_Coin_01",
            name = L.money > 0 and (L.cod and ("They pay %s"):format(S.Money(L.money)) or ("Send %s"):format(S.Money(L.money))) or "No money",
            why = L.cod and "Cash on delivery" or "Money", dim = L.money == 0 },
        { kind = "send", key = "send", icon = "INV_Letter_15",
            name = D.Busy() and ("Sending %d of %d..."):format(D.Progress()) or mails > 1 and ("Send it, in %d mails"):format(mails) or "Send it",
            why = D.Busy() and "" or problem or W.armed == "send" and ("%s again: %s"):format(Glyph("PAD1", 11), D.Ask() or "send it")
                or ("Postage %s"):format(S.Money(D.Postage(stacks))),
            bad = problem ~= nil, armed = W.armed == "send" and not problem },
    }
    if #L.items > 0 then
        rows[#rows + 1] = { kind = "header", key = "parts", n = #L.items, fixed = true,
            text = "In it" .. (worth > 0 and ("  |cffaaaaaa%s%s|r"):format(all and "about " or "over ", S.Money(worth)) or "") }
        for _, e in ipairs(L.items) do rows[#rows + 1] = { kind = "part", key = e.key, e = e } end
    end
    return rows
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function Tint(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end

-- (any row but a header: icon, name, the line under it, the right end)
local function Draw(row, o, focused, faint, r, g, b)
    row.head:SetText("")
    row.toggle:Hide()
    row.rule:Hide()
    row.icon:Show()
    row.icon:SetTexture(o.icon)
    N.Rim(row, o.quality, true)
    row.label:SetText(o.name or "?")
    if o.color then Tint(row.label, o.color) else row.label:SetTextColor(N.QualityColor(o.quality)) end
    row.why:SetText(o.why or "")
    Tint(row.why, o.whyColor or GREY)
    row.count:SetText(o.count or "")
    Tint(row.count, o.countColor or { 1, 1, 1 })
    N.Band(row, r, g, b, focused and 0.35 or (faint and 0.12 or 0))
end

local function Look(e)
    if e.kind == "mail" then
        local m = e.m
        local o = { icon = m.icon, why = MailWhy(m), color = m.read and { 0.75, 0.75, 0.75 } or { 1, 1, 1 } }
        o.name = m.group == "auction" and m.item or m.subject
        local bill = m.kind == "sold" and M.Invoice(m.i)
        if bill and bill.qty > 1 then o.name = ("%s x%d"):format(o.name, bill.qty) end
        if m.cod > 0 then
            o.count, o.countColor = "-" .. S.Money(m.cod), RED
            if W.armed == m.key then o.why, o.whyColor = ("%s again: pay %s for it"):format(Glyph("PAD1", 11), S.Money(m.cod)), RED end
        elseif m.money > 0 then o.count = S.Money(m.money)
        elseif m.items > 1 then o.count = m.items .. " items"
        elseif m.items == 1 and m.group == "auction" then
            local a = M.Attached(m.i)[1]
            o.count = a and a.count > 1 and ("x" .. a.count) or ""
        end
        if W.armed == m.key and m.cod == 0 then o.why, o.whyColor = ("%s again: delete it"):format(Glyph("PAD1", 11)), RED end
        if m.days and m.days < 3 and m.group ~= "auction" and not o.whyColor then o.whyColor = ORANGE end
        return o
    elseif e.kind == "money" then
        return { icon = ICON .. "INV_Misc_Coin_01", name = S.Money(e.copper), why = "Money", color = { 1, 1, 1 } }
    elseif e.kind == "att" then
        local a = e.a
        local why, color = AttachedWhy(a)
        return { icon = a.icon, name = a.name, quality = a.quality, why = why, whyColor = color, count = a.count > 1 and ("x" .. a.count) }
    elseif e.kind == "item" then
        local it = e.it
        return { icon = it.icon, name = it.name, quality = it.quality, why = it.why,
            whyColor = it.group == "quest" and ORANGE or it.group == "list" and GREEN or GREY, count = it.left > 1 and ("x" .. it.left) }
    elseif e.kind == "part" then
        return { icon = e.e.icon, name = e.e.name, quality = e.e.quality, count = "x" .. e.e.qty, why = "" }
    end
    return { icon = ICON .. e.icon, name = e.name, why = e.why, color = e.kind == "send" and (e.bad and GREY or GOLD) or e.dim and GREY or { 1, 1, 1 },
        whyColor = e.armed and RED or e.bad and ORANGE or GREY }
end

local function Shown(side) return W.page == "inbox" and side == 2 and PANE_ROWS or ROWS end
local function Clicked(side, index, name)
    W.side, W.focus[W.page][side] = side, index
    W.Press(name)
end

local function DrawColumn(side)
    local col = cols[side]
    local rows, max = W.rows[W.page][side], Shown(side)
    local r, g, b = N.Accent()
    local at = W.focus[W.page][side]
    local f = first[W.page][side]
    if at < f then f = at elseif at > f + max - 1 then f = at - max + 1 end
    f = math.max(1, math.min(f, math.max(1, #rows - max + 1)))
    first[W.page][side] = f
    local shown = math.min(max, #rows)
    local top = W.page == "inbox" and side == 2 and HEAD + BODY or HEAD
    for i = 1, math.max(shown, #col.rows) do
        local row = col.rows[i] or (i <= shown and N.Row(col, i, Clicked))
        local index = f + i - 1
        local e = i <= shown and rows[index]
        if row then
            row:SetShown(e and true or false)
            row.index = e and index or nil
            if e then
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -top - (i - 1) * ROW_H)
                local focused = side == W.side and not W.over and index == at
                if e.kind == "header" then
                    N.DrawHeader(row, e, focused, r, g, b)
                    if e.fixed then row.toggle:Hide() end
                else Draw(row, Look(e), focused, index == at, r, g, b) end
            end
        end
    end
    if side == W.side then col.title:SetTextColor(r, g, b) else col.title:SetTextColor(0.75, 0.75, 0.75) end
end

local function DrawHeads()
    local left, right = cols[1], cols[2]
    local free = M.FreeSlots()
    left.empty:SetText("")
    right.empty:SetText("")
    right.body:SetText("")
    if W.page == "inbox" then
        local n, total = M.Count()
        local mails, items, money = unpack(W.all or { 0, 0, 0 })
        left.title:SetText("Inbox")
        local parts = {}
        if items > 0 then parts[#parts + 1] = items .. (items == 1 and " item" or " items") end
        if money > 0 then parts[#parts + 1] = S.Money(money) end
        left.free:SetText((total > n and ("%d of %d mails, "):format(n, total) or "")
            .. (mails > 0 and ("%s to take, "):format(table.concat(parts, " and ")) or "") .. ("%d bag slots free"):format(free))
        if n == 0 then left.empty:SetText("No mail.") end
        local m = FocusedMail()
        right.title:SetText(m and (m.group == "auction" and m.item or m.subject) or "")
        right.free:SetText(m and MailWhy(m) or "")
        if m then
            local text = W.MailText(m)
            right.body:SetText(text)
            right.body:SetHeight(#W.rows.inbox[2] > 0 and BODY - 10 or ROWS * ROW_H - 10)
        end
    else
        left.title:SetText(W.search ~= "" and ('Your bags: "%s"'):format(W.search) or "Your bags")
        left.free:SetText(("%d bag slots free"):format(free))
        if #W.rows.send[1] == 0 then
            left.empty:SetText(W.search ~= "" and "Nothing called that to send." or "Nothing left in your bags the mail takes.")
        end
        right.title:SetText("Your letter")
        right.free:SetText(("You have %s"):format(S.Money(GetMoney and GetMoney() or 0)))
    end
end

local function DrawTabs()
    local r, g, b = N.Accent()
    local n = M.Count()
    for i, page in ipairs({ "inbox", "send" }) do
        local t = frame.tabs[i]
        t.text:SetText(page == "inbox" and (n > 0 and ("Inbox (%d)"):format(n) or "Inbox") or "Send")
        local on = W.page == page
        if on then t.text:SetTextColor(r, g, b) else t.text:SetTextColor(0.65, 0.65, 0.65) end
        t.line:SetShown(on)
        t.line:SetVertexColor(r, g, b, 1)
    end
end

local function FocusedRow(side)
    side = side or W.side
    return W.rows[W.page][side][W.focus[W.page][side]]
end
W.FocusedRow = FocusedRow

local function Tooltip()
    if not GameTooltip then return end
    local e = FocusedRow()
    if not (W.IsOpen() and DB().mailTip and e and not W.over) or not (e.kind == "att" or e.kind == "item" or e.kind == "part"
        or (e.kind == "mail" and e.m.items == 1)) then
        if GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
        return
    end
    GameTooltip:SetOwner(frame, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    if W.side == 1 then GameTooltip:SetPoint("TOPRIGHT", frame, "TOPLEFT", -6, 0)
    else GameTooltip:SetPoint("TOPLEFT", frame, "TOPRIGHT", 6, 0) end
    if e.kind == "mail" then
        local a = M.Attached(e.m.i)[1]
        pcall(GameTooltip.SetInboxItem, GameTooltip, e.m.i, a and a.slot or 1)
    elseif e.kind == "att" then
        local m = FocusedMail()
        if m then pcall(GameTooltip.SetInboxItem, GameTooltip, m.i, e.a.slot) end
    elseif e.kind == "item" then
        local st = e.it.stacks[1]
        pcall(GameTooltip.SetBagItem, GameTooltip, st.bag, st.slot)
    else pcall(GameTooltip.SetHyperlink, GameTooltip, e.e.link) end
    GameTooltip:Show()
end

local function Legend()
    local o = W.over
    if o then
        if o.kind == "list" then return ("%s Choose    %s Close"):format(Glyph("PAD1"), Glyph("PAD2")), "" end
        if o.kind == "words" then
            return "Type it. On the Steam Deck: Steam + X for its keyboard.", ("%s Done    %s Cancel"):format(Glyph("PAD1"), Glyph("PAD2"))
        end
        if o.kind == "amount" then
            return ("%s More    %s Fewer    %s %s By ten    %s One    %s All"):format(Glyph("PADDUP"), Glyph("PADDDOWN"),
                Glyph("PADDLEFT"), Glyph("PADDRIGHT"), Glyph("PADLTRIGGER"), Glyph("PADRTRIGGER")),
                ("%s Set    %s Cancel"):format(Glyph("PAD1"), Glyph("PAD2"))
        end
        return ("%s More    %s Less    %s %s Coin    %s -10    %s +10"):format(Glyph("PADDUP"), Glyph("PADDDOWN"),
            Glyph("PADDLEFT"), Glyph("PADDRIGHT"), Glyph("PADLSHOULDER"), Glyph("PADRSHOULDER")),
            ("%s Set    %s %s    %s None    %s Cancel"):format(Glyph("PAD1"), Glyph("PAD3"),
                o.cod and "Send it instead" or "Cash on delivery", Glyph("PAD4"), Glyph("PAD2"))
    end
    local e, parts = FocusedRow(), {}
    local function add(key, words) parts[#parts + 1] = Glyph(key) .. " " .. words end
    if W.page == "inbox" then
        local m = FocusedMail()
        if W.side == 2 and e then add("PAD1", (m and m.cod > 0) and "Pay and take" or "Take this")
        elseif e and e.kind == "header" then add("PAD1", e.folded and "Unfold" or "Fold")
        elseif m then
            if m.cod > 0 then add("PAD1", "Pay and take") elseif m.money > 0 or m.items > 0 then add("PAD1", "Take")
            elseif m.read or m.group == "auction" then add("PAD1", W.CanDelete(m) and "Delete" or "Send back") else add("PAD1", "Read") end
        end
        if m and m.group ~= "auction" then
            if not m.read then add("PAD3", "Read") elseif m.canReply then add("PAD3", "Reply") end
        end
        if W.all and W.all[1] > 0 then add("PAD4", "Take everything") end
        if W.house and W.house[1] > 0 then add("PADRSTICK", "Auction mail") end
    else
        if W.side == 1 and e and e.kind == "header" then
            add("PAD1", e.folded and "Unfold" or "Fold")
            add("PAD3", "Put them all in")
        elseif W.side == 1 and e then
            add("PAD1", "Put in")
            if e.it.left > 1 then add("PAD3", "How many") end
        elseif e and e.kind == "part" then
            add("PAD1", "Take out")
            add("PAD3", "How many")
        elseif e and e.kind == "send" then add("PAD1", "Send")
        elseif e and e.kind == "field" then
            add("PAD1", "Change")
            if e.key ~= "to" then add("PAD3", "Clear") end
        end
        if (W.wanted or 0) > 0 then add("PAD4", ("What %s wants (%d)"):format(D.First(D.letter.to and D.letter.to.name or "?"), W.wanted)) end
        add("PADRSTICK", "Search")
    end
    local line2 = ("%s Options    %s %s %s    %s Tooltip    %s %s"):format(Glyph("PADLSTICK"), Glyph("PADLSHOULDER"), Glyph("PADRSHOULDER"),
        W.page == "inbox" and "Send" or "Inbox", Glyph("PADBACK"), Glyph("PAD2"), W.search ~= "" and W.page == "send" and "Clear search" or "Game's mailbox")
    return table.concat(parts, "    "), line2
end

---------------------------------------------------------------------------
-- The small window: a list to pick from, an amount, money, words
---------------------------------------------------------------------------
local LIST = 10
local UNIT = { 10000, 100, 1 }

local function MoneyWords(v, field)
    local parts = { math.floor(v / 10000) .. "g", math.floor(v / 100) % 100 .. "s", v % 100 .. "c" }
    parts[field] = "|cffffd133[ " .. parts[field] .. " ]|r"
    return table.concat(parts, "   ")
end

local function DrawOver()
    local o = W.over
    if not o then
        if over then over:Hide() end
        if edit then edit:ClearFocus(); edit:Hide() end
        return
    end
    over.title:SetText(o.title)
    over.big:SetText("")
    over.note:SetText("")
    local n = o.kind == "list" and math.min(LIST, #o.lines) or 0
    if n > 0 then
        o.at = math.max(1, math.min(o.at, #o.lines))
        local f = o.first or 1
        if o.at < f then f = o.at elseif o.at > f + LIST - 1 then f = o.at - LIST + 1 end
        o.first = f
    end
    local r, g, b = N.Accent()
    for i = 1, math.max(n, #over.lines) do
        local l = over.lines[i]
        if not l then
            l = CreateFrame("Button", nil, over)
            l:SetSize(400, 28)
            l:SetPoint("TOP", 0, -36 - (i - 1) * 28)
            l.bg = l:CreateTexture(nil, "BACKGROUND")
            l.bg:SetAllPoints()
            l.bg:SetTexture(IMF.WHITE)
            l.text = IMF.Text(l, IMF.FONT_PLAIN, 14)
            l.text:SetPoint("LEFT", 10, 0)
            l.right = IMF.Text(l, IMF.FONT_PLAIN, 12)
            l.right:SetPoint("RIGHT", -10, 0)
            l.right:SetTextColor(0.7, 0.7, 0.7)
            l.text:SetPoint("RIGHT", l.right, "LEFT", -8, 0)
            l.text:SetJustifyH("LEFT")
            l:SetScript("OnClick", function(self)
                if W.over and W.over.kind == "list" and self.index then W.over.at = self.index; W.Press("A") end
            end)
            over.lines[i] = l
        end
        local line = i <= n and o.lines[o.first + i - 1]
        l:SetShown(line and true or false)
        l.index = line and o.first + i - 1 or nil
        if line then
            l.text:SetText(line.text)
            l.right:SetText(line.right or "")
            l.bg:SetVertexColor(r, g, b, l.index == o.at and 0.3 or 0)
        end
    end
    if o.kind == "amount" then
        over.big:SetText(("%d of %d"):format(o.value, o.max))
        over.note:SetText(o.note or "")
    elseif o.kind == "money" then
        over.big:SetText(MoneyWords(o.value, o.field))
        over.note:SetText(o.note and o.note(o) or "")
    end
    if edit then edit:SetShown(o.kind == "words") end
    over:SetHeight(o.kind == "list" and 48 + n * 28 or o.kind == "words" and (o.tall and 190 or 90) or 120)
    over:Show()
end

function W.Render()
    if not frame then return end
    frame.message:SetText(W.message or "")
    DrawHeads()
    for side = 1, 2 do DrawColumn(side) end
    DrawTabs()
    local l1, l2 = Legend()
    frame.legend:SetText(l1)
    frame.legend2:SetText(l2)
    DrawOver()
    Tooltip()
end

-- (new rows on a side: the focus stays on the same one where it's still there)
local function Keep(side, rows)
    local page, was, at = W.page, FocusedRow(side), nil
    for i, r in ipairs(rows) do if was and r.kind == was.kind and r.key == was.key then at = i break end end
    W.rows[page][side] = rows
    W.focus[page][side] = at or math.max(1, math.min(W.focus[page][side], math.max(1, #rows)))
end

-- (only the focus moved: the lists stay as they were read)
function W.Moved()
    if W.page == "inbox" and W.side == 1 then
        W.focus.inbox[2] = 1
        W.rows.inbox[2] = W.PaneRows()
    end
    W.Render()
end

function W.Refresh()
    if W.page == "inbox" then
        Keep(1, W.InboxRows())
        Keep(2, W.PaneRows())
        W.all, W.house = { M.Waiting(true) }, { M.Waiting() }
        if #W.rows.inbox[2] == 0 and W.side == 2 then W.side = 1 end
    else
        Keep(1, W.BagRows())
        Keep(2, W.LetterRows())
    end
    W.Render()
end

local function Close() W.over = nil; Tick() end

-- (a list: lines = { text, right, pick = fn })
function W.List(title, lines) W.over = { kind = "list", title = title, lines = lines, at = 1 } end

-- (words typed: done(text) as A or Enter ends it)
function W.Words(o)
    W.over = { kind = "words", title = o.title, tall = o.tall, done = o.done }
    if not edit then return end
    if edit.SetMultiLine then edit:SetMultiLine(o.tall and true or false) end
    edit:SetMaxLetters(o.max or 60)
    edit:SetSize(380, o.tall and 130 or 28)
    edit:SetText(o.text or "")
    edit:Show()
    edit:SetFocus()
end
local function WordsDone(keep)
    local o = W.over
    if not (o and o.kind == "words") then return end
    local text = keep and edit and edit:GetText() or nil
    W.over = nil
    if type(text) == "string" then o.done(strtrim(text)) end
    W.Refresh()
end

function W.PressOver(name)
    local o = W.over
    if o.kind == "words" then
        if name == "A" then WordsDone(true) elseif name == "B" then WordsDone(false) end
        return
    end
    if name == "B" or (name == "L3" and o.kind == "list") then Close() return W.Refresh() end
    if o.kind == "list" then
        if name == "UP" then o.at = o.at <= 1 and #o.lines or o.at - 1
        elseif name == "DOWN" then o.at = o.at >= #o.lines and 1 or o.at + 1
        elseif name == "GROUPPREV" then o.at = math.max(1, o.at - LIST)
        elseif name == "GROUPNEXT" then o.at = math.min(#o.lines, o.at + LIST)
        elseif name == "A" then
            local line = o.lines[o.at]
            W.over = nil
            if line and line.pick then line.pick() end
            return W.Refresh()
        end
    elseif o.kind == "amount" then
        local by = ({ UP = 1, DOWN = -1, LEFT = -10, RIGHT = 10 })[name]
        if by then o.value = math.max(1, math.min(o.max, o.value + by))
        elseif name == "GROUPPREV" then o.value = 1
        elseif name == "GROUPNEXT" then o.value = o.max
        elseif name == "A" then
            W.over = nil
            o.done(o.value)
            return W.Refresh()
        end
    elseif o.kind == "money" then
        local by = ({ UP = 1, DOWN = -1, TABPREV = -10, TABNEXT = 10 })[name]
        if by then o.value = math.max(0, math.min(99999999, o.value + by * UNIT[o.field]))
        elseif name == "LEFT" then o.field = math.max(1, o.field - 1)
        elseif name == "RIGHT" then o.field = math.min(3, o.field + 1)
        elseif name == "X" then
            o.cod = not o.cod
            -- (a price to start from: what it goes for at the auction house)
            if o.cod and o.value == 0 then o.value = math.floor((D.Worth())) end
        elseif name == "Y" then o.value = 0
        elseif name == "A" then
            W.over = nil
            o.done(o.value, o.cod)
            return W.Refresh()
        end
    end
    W.Render()
end

---------------------------------------------------------------------------
-- What the presses do: the inbox
---------------------------------------------------------------------------
function W.CanDelete(m) return IMF.Flag(InboxItemCanDelete, m.i) end

local function Delete(m)
    if M.Mark(m.i) ~= m.mark then return end   -- (the list moved under it)
    if W.CanDelete(m) then
        DeleteInboxItem(m.i)
        W.message = ("Deleted \"%s\"."):format(m.subject)
    else
        ReturnInboxItem(m.i)
        W.message = ("Sent back to %s."):format(m.sender or "the sender")
    end
end

local function Read(m)
    pcall(GetInboxText, m.i)
    m.read = true
end

local function Reply(m)
    D.Clear()
    D.letter.to = D.Match(m.sender)
    local re = _G.MAIL_REPLY_PREFIX
    re = type(re) == "string" and re or "RE:"
    D.letter.subject = (m.subject:sub(1, #re) == re and m.subject or (re .. " " .. m.subject)):sub(1, 64)
    W.Page("send")
    W.side = 2
end

local function PayFor(m)
    if m.cod > (GetMoney() or 0) then
        W.message = ("That costs %s: more than you have."):format(S.Money(m.cod))
        return false
    end
    if W.armed ~= m.key then
        W.armed = m.key
        return false
    end
    W.armed = nil
    return true
end

local function PressInbox(name)
    local e, m = FocusedRow(), FocusedMail()
    if M.Taking() and (name == "A" or name == "Y" or name == "R3") then
        W.message = "Still taking the last..."
        return
    end
    if name == "Y" then
        if M.Waiting(true) > 0 then M.TakeEverything() W.message = "Taking everything..."
        else W.message = "Nothing to take." end
    elseif name == "R3" then
        if M.Waiting() > 0 then M.TakeAll() W.message = "Taking the auction house's mail..."
        else W.message = "No auction house mail to take." end
    elseif name == "A" and e and e.kind == "header" then
        SetFolded(e.key, not e.folded)
        Tick()
    elseif name == "A" and m and W.side == 2 and e then
        if m.cod > 0 and not PayFor(m) then W.side = 1 return end
        if m.cod > 0 then M.TakeMail(m.i) return end
        local ok, why = M.TakeOne(m.i, e.kind == "money" and "money" or e.a.slot)
        if not ok and why then W.message = why end
        Sound("IG_BACKPACK_OPEN", 862)
    elseif name == "A" and m then
        if m.cod > 0 then
            if PayFor(m) then M.TakeMail(m.i) end
        elseif m.money > 0 or m.items > 0 then
            M.TakeMail(m.i)
            Sound("IG_BACKPACK_OPEN", 862)
        elseif not m.read and m.group ~= "auction" then Read(m)
        elseif W.armed == m.key then
            W.armed = nil
            Delete(m)
        else W.armed = m.key end
    elseif name == "X" and m and m.group ~= "auction" then
        if not m.read then Read(m)
        elseif m.canReply and m.sender then Reply(m)
        else W.message = "You can't answer that one." end
    end
end

---------------------------------------------------------------------------
-- What the presses do: the letter
---------------------------------------------------------------------------
local function Pick(person)
    D.letter.to = person
    W.message = nil
    Tick()
end
function W.PickPerson()
    local lines = {}
    lines[1] = { text = "Type a name...", pick = function()
        W.Words({ title = "Who to?", max = 60, done = function(text)
            local p = D.Match(text)
            if p then Pick(p) end
        end })
    end }
    for _, p in ipairs(D.People()) do
        lines[#lines + 1] = { text = p.name, right = p.label, pick = function() Pick(p) end }
    end
    W.List("Who to?", lines)
    if #lines > 1 then W.over.at = 2 end
end

local function HowMany(name, value, max, note, done)
    W.over = { kind = "amount", title = name, value = math.max(1, math.min(max, value)), max = max, note = note, done = done }
end

local function EditMoney()
    local L = D.letter
    W.over = { kind = "money", title = "Money", value = L.money, field = 1, cod = L.cod,
        note = function(o)
            if not o.cod then return "Goes with the letter." end
            local worth = D.Worth()
            return worth > 0 and ("They pay this to take it. The auction house has it for about %s."):format(S.Money(worth)) or "They pay this to take it."
        end,
        done = function(v, cod) L.money, L.cod = v, cod and v > 0 or false end }
end

function W.SendIt()
    local ask = not D.Problem() and D.Ask()
    if ask and W.armed ~= "send" then
        W.armed = "send"
        Sound("IG_MAINMENU_OPTION_CHECKBOX_ON", 856)
        return
    end
    W.armed = nil
    local ok, why = D.Send()
    W.message = ok and "Sending..." or why
end

local function PressSend(name)
    local e, L = FocusedRow(), D.letter
    if D.Busy() then W.message = "Still sending the last..." return end
    if name == "R3" then
        return W.Words({ title = "Search your bags", text = W.search, max = 40, done = function(text)
            W.search = text
            W.side, W.focus.send[1] = 1, 1
        end })
    elseif name == "Y" then
        if not L.to then return W.PickPerson() end
        local n = D.PutWanted()
        W.message = n > 0 and ("%d %s put in for %s."):format(n, n == 1 and "thing" or "things", D.First(L.to.name))
            or ("Nothing here %s is known to want. What you send is remembered."):format(D.First(L.to.name))
    elseif not e then return
    elseif W.side == 1 and e.kind == "header" then
        if name == "A" then SetFolded(e.key, not e.folded) Tick()
        elseif name == "X" then
            for _, it in ipairs(D.Bags()) do
                if it.group == e.key and (W.search == "" or it.name:lower():find(W.search:lower(), 1, true)) then
                    D.Put(it, it.want)
                end
            end
            Sound("IG_BACKPACK_OPEN", 862)
        end
    elseif W.side == 1 and e.it then
        if name == "A" then
            D.Put(e.it)
            Sound("IG_BACKPACK_OPEN", 862)
        elseif name == "X" and e.it.left > 1 then
            local st = e.it.stacks[1]
            HowMany(e.it.name, e.it.want or math.min(st.count, e.it.left), e.it.left, e.it.why, function(v) D.Put(e.it, v) end)
        elseif name == "X" then D.Put(e.it) end
    elseif e.kind == "part" then
        if name == "A" then D.Drop(e.key) Tick()
        elseif name == "X" then
            local have = 0
            for _, it in ipairs(D.Mailable()) do if it.key == e.key then have = it.have end end
            HowMany(e.e.name, e.e.qty, math.max(have, 1), nil, function(v) D.SetQty(e.key, v) end)
        end
    elseif e.kind == "send" then
        if name == "A" then W.SendIt() end
    elseif e.kind == "field" then
        if e.key == "to" then
            if name == "A" then W.PickPerson() end
        elseif e.key == "subject" then
            if name == "A" then W.Words({ title = "Subject", text = L.subject, max = 64, done = function(t) L.subject = t end })
            elseif name == "X" then L.subject = "" end
        elseif e.key == "body" then
            if name == "A" then W.Words({ title = "Message", text = L.body, max = 500, tall = true, done = function(t) L.body = t end })
            elseif name == "X" then L.body = "" end
        elseif name == "A" then EditMoney()
        elseif name == "X" then L.money, L.cod = 0, false end
    end
end

---------------------------------------------------------------------------
-- L3: options
---------------------------------------------------------------------------
function W.Options()
    local lines, e = {}, FocusedRow(1)
    if W.page == "inbox" then
        local m = FocusedMail()
        if m then
            if m.canReply and m.sender then lines[#lines + 1] = { text = "Reply", right = D.First(m.sender), pick = function() Reply(m) end } end
            local del = W.CanDelete(m)
            lines[#lines + 1] = { text = del and "Delete this mail" or "Send it back", right = not del and m.sender and D.First(m.sender) or nil, pick = function()
                if del and (m.money > 0 or m.items > 0) then
                    -- (never what's still in it by one slip)
                    return W.List("It still holds things. Delete them for good?", {
                        { text = "Keep it" }, { text = "Delete it all", pick = function() Delete(m) end } })
                end
                Delete(m)
            end }
        end
    else
        local it = e and e.kind == "item" and e.it
        local to = D.letter.to
        if to and it and it.itemID then
            local on = D.IsUsual(to.name, it.itemID)
            lines[#lines + 1] = { text = it.name, right = on and ("stop sending " .. D.First(to.name) .. " this") or ("usually for " .. D.First(to.name)),
                pick = function() D.SetUsual(to.name, it.itemID, not on) end }
        end
        local sell = 0
        local bags = D.Bags()
        for _, b in ipairs(bags) do if b.group == "auction" then sell = sell + 1 end end
        if sell > 0 then
            lines[#lines + 1] = { text = "Put in what's worth selling", right = sell .. (sell == 1 and " thing" or " things"), pick = function()
                for _, b in ipairs(bags) do if b.group == "auction" then D.Put(b) end end
            end }
        end
        lines[#lines + 1] = { text = "Start the letter over", pick = function() D.Clear() end }
    end
    local open = false
    for _, r in ipairs(W.rows[W.page][1]) do if r.kind == "header" and not r.folded then open = true end end
    lines[#lines + 1] = { text = open and "Fold every group" or "Unfold every group", pick = function()
        for _, r in ipairs(W.rows[W.page][1]) do if r.kind == "header" then SetFolded(r.key, open) end end
    end }
    W.List("Options", lines)
end

---------------------------------------------------------------------------
-- The pad
---------------------------------------------------------------------------
local function Move(dir)
    local rows, f = W.rows[W.page][W.side], W.focus[W.page]
    if #rows == 0 then return end
    local i = f[W.side] + dir
    if i < 1 then i = #rows elseif i > #rows then i = 1 end
    f[W.side] = i
end

local function Jump(dir)
    local rows, f = W.rows[W.page][W.side], W.focus[W.page]
    local i, target = f[W.side], nil
    if dir > 0 then
        for k = i + 1, #rows do if rows[k].kind == "header" then target = k break end end
        for k = 1, i do if not target and rows[k].kind == "header" then target = k end end
    else
        for k = i - 1, 1, -1 do if rows[k].kind == "header" then target = k break end end
        for k = #rows, i, -1 do if not target and rows[k] and rows[k].kind == "header" then target = k end end
    end
    f[W.side] = target or i
end

-- (the letter's side opens on what's next: who, else sending it)
local function LetterFocus()
    local want = D.letter.to and "send" or "to"
    for i, r in ipairs(W.rows.send[2]) do if r.key == want then W.focus.send[2] = i end end
end

function W.Page(page)
    if page == W.page then return end
    W.page, W.armed, W.side = page, nil, 1
    if page == "send" and not D.Busy() then W.message = nil end
    W.Refresh()
end

function W.Press(name)
    if W.over then return W.PressOver(name) end
    if name ~= "A" then W.armed = nil end
    if name ~= "A" and name ~= "B" and not M.Taking() and not D.Busy() then W.message = nil end
    if name == "B" then
        if W.page == "send" and W.search ~= "" then W.search = "" return W.Refresh() end
        return W.Close()
    elseif name == "TABPREV" or name == "TABNEXT" then
        W.Page(W.page == "inbox" and "send" or "inbox")
        return Tick()
    elseif name == "UP" or name == "DOWN" or name == "GROUPPREV" or name == "GROUPNEXT" then
        if name == "UP" or name == "DOWN" then Move(name == "UP" and -1 or 1)
        else Jump(name == "GROUPPREV" and -1 or 1) end
        -- (the letter's lines carry what was armed: read again)
        if W.page == "send" and W.side == 2 then return W.Refresh() end
        return W.Moved()
    elseif name == "LEFT" or name == "RIGHT" then
        local to = W.side == 1 and 2 or 1
        if W.page == "inbox" and #W.rows.inbox[2] == 0 then to = 1 end
        W.side = to
        if W.page == "send" and to == 2 then LetterFocus() end
        Tick()
    elseif name == "L3" then W.Options()
    elseif name == "BACK" then DB().mailTip = not DB().mailTip
    elseif W.page == "inbox" then PressInbox(name)
    else PressSend(name) end
    W.Refresh()
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local REPEATS = { UP = true, DOWN = true, LEFT = true, RIGHT = true }
local held, heldFor

local function Column(side)
    local col = CreateFrame("Frame", nil, frame)
    col:SetSize(COL_W, HEAD + ROWS * ROW_H)
    col:SetPoint("TOPLEFT", PAD + (side - 1) * (COL_W + PAD), -PAD - TITLE)
    col.side, col.rows = side, {}
    col.title = IMF.Text(col, IMF.FONT, 16)
    col.title:SetPoint("TOPLEFT", 4, -4)
    col.title:SetWidth(COL_W - 8)
    col.title:SetJustifyH("LEFT")
    col.free = IMF.Text(col, IMF.FONT_PLAIN, 12)
    col.free:SetPoint("TOPLEFT", col.title, "BOTTOMLEFT", 0, -4)
    col.free:SetTextColor(0.75, 0.75, 0.75)
    col.empty = IMF.Text(col, IMF.FONT_PLAIN, 13)
    col.empty:SetPoint("TOP", 0, -HEAD - 12)
    col.empty:SetTextColor(0.75, 0.75, 0.75)
    cols[side] = col
end

local function Tab(i)
    local t = CreateFrame("Button", nil, frame)
    t:SetSize(110, 24)
    t:SetPoint("TOP", (i == 1 and -1 or 1) * 60, -PAD - 14)
    t.text = IMF.Text(t, IMF.FONT, 16)
    t.text:SetPoint("CENTER")
    t.line = t:CreateTexture(nil, "ARTWORK")
    t.line:SetTexture(IMF.WHITE)
    t.line:SetHeight(2)
    t.line:SetPoint("BOTTOMLEFT", 12, 0)
    t.line:SetPoint("BOTTOMRIGHT", -12, 0)
    t:SetScript("OnClick", function() if not W.over then W.Page(i == 1 and "inbox" or "send") end end)
    return t
end

local function Make()
    frame = CreateFrame("Frame", "ImmersedForeverSatchelMail", nil, "BackdropTemplate")
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetSize(COL_W * 2 + PAD * 3, PAD * 2 + TITLE + HEAD + ROWS * ROW_H + FOOT)
    frame:SetPoint("CENTER", 0, 20)
    frame:EnableMouse(true)
    N.Chrome(frame, function() W.CloseMail() end)
    frame.tabs = { Tab(1), Tab(2) }
    for i, key in ipairs({ "PADLSHOULDER", "PADRSHOULDER" }) do
        local g = IMF.Text(frame, IMF.FONT_PLAIN, 14)
        g:SetPoint(i == 1 and "RIGHT" or "LEFT", frame.tabs[i], i == 1 and "LEFT" or "RIGHT", 0, 0)
        g:SetText(Glyph(key, 14))
    end
    Column(1)
    Column(2)
    local body = IMF.Text(cols[2], IMF.FONT_PLAIN, 13)
    body:SetPoint("TOPLEFT", 6, -HEAD - 2)
    body:SetSize(COL_W - 12, BODY - 10)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    body:SetWordWrap(true)
    body:SetSpacing(2)
    body:SetTextColor(0.92, 0.9, 0.84)
    cols[2].body = body
    frame.divider = frame:CreateTexture(nil, "ARTWORK")
    frame.divider:SetTexture(IMF.WHITE)
    frame.divider:SetVertexColor(0.55, 0.55, 0.6, 0.45)
    frame.divider:SetWidth(1)
    frame.divider:SetPoint("TOP", 0, -PAD - TITLE - 8)
    frame.divider:SetPoint("BOTTOM", 0, FOOT)
    frame.message = IMF.Text(frame, IMF.FONT_PLAIN, 13)
    frame.message:SetPoint("BOTTOM", 0, PAD + 40)
    frame.message:SetTextColor(1, 0.82, 0.2)
    frame.legend = IMF.Text(frame, IMF.FONT_PLAIN, 13)
    frame.legend:SetPoint("BOTTOM", 0, PAD + 20)
    frame.legend2 = IMF.Text(frame, IMF.FONT_PLAIN, 13)
    frame.legend2:SetPoint("BOTTOM", 0, PAD)
    N.Foot(frame, FOOT)
    over = N.Panel(frame, 420, 200)
    over.lines = {}
    over.big = IMF.Text(over, IMF.FONT_PLAIN, 20)
    over.big:SetPoint("TOP", 0, -44)
    over.note = IMF.Text(over, IMF.FONT_PLAIN, 12)
    over.note:SetPoint("TOP", over.big, "BOTTOM", 0, -12)
    over.note:SetTextColor(0.75, 0.75, 0.75)
    edit = CreateFrame("EditBox", "ImmersedForeverSatchelMailWords", over)
    edit:SetPoint("TOP", 0, -40)
    edit:SetAutoFocus(false)
    if edit.SetFontObject then edit:SetFontObject("GameFontHighlight") end
    if edit.SetTextInsets then edit:SetTextInsets(6, 6, 4, 4) end
    local ground = edit:CreateTexture(nil, "BACKGROUND")
    ground:SetAllPoints()
    ground:SetColorTexture(0.1, 0.09, 0.07, 1)
    edit:SetScript("OnEnterPressed", function() WordsDone(true) end)
    edit:SetScript("OnEscapePressed", function() WordsDone(false) end)
    edit:Hide()
    frame:Hide()
    for key, name in pairs(S.Bank.NAV) do
        local b = CreateFrame("Button", "ImmersedForeverSatchelMailKey" .. key, frame)
        -- (the D-pad held down goes on moving)
        if REPEATS[name] then
            b:RegisterForClicks("AnyDown", "AnyUp")
            b:SetScript("OnClick", function(_, _, down)
                if down then
                    held, heldFor = name, -0.35
                    W.Press(name)
                else held = nil end
            end)
        else b:SetScript("OnClick", function() W.Press(name) end) end
        buttons[key] = b
    end
    frame:SetScript("OnUpdate", function(_, elapsed)
        if not held then return end
        heldFor = heldFor + elapsed
        if heldFor < 0.07 then return end
        heldFor = 0
        W.Press(held)
    end)
    frame:SetScript("OnShow", function()
        if InCombatLockdown() then return end
        for key, b in pairs(buttons) do SetOverrideBindingClick(frame, true, key, b:GetName()) end
    end)
    frame:SetScript("OnHide", function()
        if not InCombatLockdown() then ClearOverrideBindings(frame) end
        held = nil
        W.over, W.armed = nil, nil
        DrawOver()
        if GameTooltip and GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
    end)
end

---------------------------------------------------------------------------
-- The game's own windows: faded while ours is up, given back as it closes
---------------------------------------------------------------------------
local faded = {}
local function Fade(on)
    if on and DB().mailHideGame then
        local list = { _G.MailFrame, _G.OpenMailFrame }
        for _, f in ipairs(S.Frames()) do list[#list + 1] = f end
        for _, f in ipairs(list) do
            if f.IsShown and f:IsShown() and not faded[f] then
                faded[f] = f:GetAlpha() or 1
                f:SetAlpha(0)
            end
        end
    else
        for f, alpha in pairs(faded) do f:SetAlpha(alpha) end
        wipe(faded)
    end
end

function W.CloseMail()
    if CloseMail then pcall(CloseMail) end
end

local opener = CreateFrame("Button", "ImmersedForeverSatchelMailOpen", UIParent)
opener:SetSize(1, 1)
opener:RegisterForClicks("AnyDown")
-- View (and B) are only ours while the game's mailbox is on the screen. Its
-- window is asked too, not only the events: a close that was never heard
-- would leave View opening the mailbox anywhere
local function Here()
    local f = _G.MailFrame
    return atMail and not (f and f.IsShown and not f:IsShown())
end
opener:SetScript("OnClick", function()
    if Here() then W.Open() else W.OnClosed() end
end)
local closer = CreateFrame("Button", "ImmersedForeverSatchelMailClose", UIParent)
closer:SetSize(1, 1)
closer:RegisterForClicks("AnyDown")
closer:SetScript("OnClick", function() W.CloseMail() end)
local function Opener()
    if InCombatLockdown() then return end
    ClearOverrideBindings(opener)
    if Here() and not fight and S.On() and DB().mail and not W.IsOpen() then
        SetOverrideBindingClick(opener, true, "PADBACK", opener:GetName())
        -- (the game's own pad controls close it with B themselves; and B
        -- answers the game's question while it asks one)
        local native = InputUtil and InputUtil.IsGamepadUIEnabled and IMF.Flag(InputUtil.IsGamepadUIEnabled)
        if not native and not aside then SetOverrideBindingClick(opener, true, "PAD2", closer:GetName()) end
    end
end
W.Opener = Opener

function W.Open()
    if IMF.InCombat() or not atMail then return false end
    -- (back from the game's question without an answer: that mail is off)
    if aside and D.Waiting() then
        aside = false
        D.Stop("Not sent.")
    end
    aside = false
    if not frame then Make() end
    local ok, scale = pcall(UIParent.GetEffectiveScale, UIParent)
    if ok and IMF.Number(scale) and scale > 0 then frame:SetScale(scale) end
    N.Portrait(frame, "Mail", "Interface\\MailFrame\\Mail-Icon")
    frame:Show()
    Fade(true)
    M.Bind(false)
    W.Refresh()
    Opener()
    Sound("IG_CHARACTER_INFO_OPEN", 839)
    return true
end

local function Away()
    if frame and frame:IsShown() then frame:Hide() end
    Fade(false)
    Opener()
end
function W.Close()
    Away()
    M.Bind(true)
    IMF.Print(("Satchel: the game's mailbox. %s brings the pad's back."):format(Glyph("PADBACK", 14)))
end

-- (the game asks something of its own: its window is under ours, and its
-- buttons need the pad)
function W.Aside()
    if not W.IsOpen() then return end
    aside = true
    Away()
end
local function Back()
    if aside and atMail then W.Open() end
end

M.OnTaken = function(text)
    if not W.IsOpen() then return false end
    W.message = text
    W.Refresh()
    return true
end
D.OnAsked = W.Aside
D.OnNext = function() if aside then Back() elseif W.IsOpen() then W.Refresh() end end
D.OnSent = function(text, ok)
    W.message, W.armed = text, nil
    if ok then Sound("IG_ABILITY_PAGE_TURN", 836) end
    if aside then Back() end
    if W.IsOpen() then W.Refresh() else IMF.Print(text) end
end

---------------------------------------------------------------------------
-- When
---------------------------------------------------------------------------
local hooked
function W.OnMail()
    atMail, aside = true, false
    -- (the game's window going away is the mailbox closing, always)
    local f = _G.MailFrame
    if f and f.HookScript and hooked ~= f then
        hooked = f
        f:HookScript("OnHide", function() if atMail then W.OnClosed() end end)
    end
    D.Note()
    if not (S.On() and DB().mail) then return end
    W.page, W.side, W.message, W.search = "inbox", 1, nil, ""
    -- (a moment later: after the game's own window and bags are up)
    C_Timer.After(0.1, function() if atMail and not W.IsOpen() then W.Open() end end)
end
function W.OnClosed()
    atMail, aside = false, false
    M.Closed()
    D.Stop("Stopped: the mailbox closed.")
    Away()
end
local function MailType()
    return Enum and type(Enum.PlayerInteractionType) == "table" and Enum.PlayerInteractionType.MailInfo or nil
end

local ev = CreateFrame("Frame")
for _, event in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "MAIL_INBOX_UPDATE", "BAG_UPDATE_DELAYED", "PLAYER_MONEY", "MAIL_SUCCESS",
    "GET_ITEM_INFO_RECEIVED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE",
    "SECURE_TRANSFER_CONFIRM_TAKE_MAIL_MONEY", "SECURE_TRANSFER_CANCEL" }) do
    pcall(ev.RegisterEvent, ev, event)
end
local soon = false
ev:SetScript("OnEvent", function(_, event, a1)
    if event == "MAIL_SHOW" then W.OnMail()
    elseif event == "MAIL_CLOSED" then W.OnClosed()
    elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
        if a1 ~= nil and a1 == MailType() then W.OnClosed() end
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- (the buttons can't be given back in a fight: before it starts)
        fight = true
        M.Bind(false)
        Away()
    elseif event == "PLAYER_REGEN_ENABLED" then
        fight = false
        Opener()
        M.Bind(true)
    elseif not atMail then return
    elseif event == "SECURE_TRANSFER_CONFIRM_TAKE_MAIL_MONEY" then
        if W.IsOpen() then
            M.Stop("The game asks you about that one first.")
            W.Aside()
        end
    elseif aside then
        if (event == "MAIL_SUCCESS" or event == "SECURE_TRANSFER_CANCEL") and not D.Waiting() then Back() end
    elseif W.IsOpen() and not soon then
        soon = true
        C_Timer.After(0.05, function()
            soon = false
            if not W.IsOpen() or W.over then return end
            W.Refresh()
        end)
    end
end)

function W.Apply()
    if not (S.On() and DB().mail) and W.IsOpen() then Away() end
    Opener()
end
