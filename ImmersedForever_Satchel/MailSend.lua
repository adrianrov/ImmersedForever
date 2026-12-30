-- Satchel at the mailbox: sending. Who to (your characters, friends, the
-- guild, who you wrote to lately), what of your bags goes in, and the
-- sending itself.
-- The letter is a plan until it's sent: nothing in your bags is touched
-- while you put it together. Then each mail in turn: stacks split where
-- only a part goes, everything attached, checked, sent, and the game's word
-- waited for. More than 12 stacks go as several mails.
-- With Signet, it knows what your other characters still need from their
-- shopping lists, and what's worth selling at the auction house; with the
-- core's recipe data, what their professions use.
--   D.Characters()        your characters here, but this one
--   D.People()            everyone to pick from
--   D.Bags()              what can be mailed, less what's in the letter
--   D.Put / D.Drop        in and out of the letter
--   D.Send()              off it goes; D.Problem(): why it can't yet
local IMF = ImmersedForever
local S = IMF.Satchel
local M = S.Mail
local D = {}
M.Send = D

IMF.RegisterDefaults({ satchel = { mailChars = {}, mailRecent = {} } })
-- (your characters and who you write to are data: never in a profile or an export)
if IMF.Profiles and IMF.Profiles.KeepOut then IMF.Profiles.KeepOut("satchel", { "mailChars", "mailRecent" }) end

local STACKS = 12           -- a mail's most (ATTACHMENTS_MAX_SEND)
local RECENT = 12           -- the most people remembered
local COD_MAX = 10000 * 10000
local STEP, WAIT = 0.2, 20  -- seconds between steps; the longest wait for the game's word
local function Most() return tonumber(rawget(_G, "ATTACHMENTS_MAX_SEND")) or STACKS end

---------------------------------------------------------------------------
-- Who
---------------------------------------------------------------------------
local function RealmKey()
    return (GetRealmName and GetRealmName() or "?") .. "-" .. tostring(UnitFactionGroup and UnitFactionGroup("player") or "?")
end
local function Mine(field)
    local s = IMF.DB("satchel")
    s[field] = s[field] or {}
    local k = RealmKey()
    s[field][k] = s[field][k] or {}
    return s[field][k]
end
-- (a name's letters alone: "Chata Rogfire", "Chata-Rogfire" and the like
-- are one person, however the game writes the last name)
local function Plain(name) return (tostring(name or ""):lower():gsub("[%s%-%.'_]", "")) end
D.Plain = Plain

-- The game's own list of who a name can be: { name, priority }, asked a
-- letter at a time (it answers nothing to an empty name)
local known, knownAt
function D.Known(afresh)
    if known and not afresh and GetTime() - knownAt < 60 then return known end
    known, knownAt = {}, GetTime()
    local get = C_AutoComplete and C_AutoComplete.GetAutoCompleteResults
    if type(get) ~= "function" then return known end
    local bnet = Enum and type(Enum.AutoCompleteEntryFlag) == "table" and tonumber(Enum.AutoCompleteEntryFlag.Bnet) or 0
    local seen = {}
    for c = 97, 122 do
        local ok, list = pcall(get, string.char(c), 20, 1, true, 0xffffffff, bnet)
        for _, r in ipairs(ok and type(list) == "table" and list or {}) do
            if type(r) == "table" and type(r.name) == "string" and not seen[Plain(r.name)] then
                seen[Plain(r.name)] = true
                known[#known + 1] = { name = r.name, priority = r.priority }
            end
        end
    end
    return known
end

-- This character, for the others to write to: noted as you log in and as
-- the mailbox opens
function D.Note()
    if not (IMF.Profiles and IMF.Profiles.CharKey) then return end
    local first = UnitName("player")
    if type(first) ~= "string" or IMF.Secret(first) then return end
    local name = first
    -- (the last name, where the game has them: UnitFullName's second answer,
    -- which elsewhere is the realm)
    local ok, _, last = pcall(UnitFullName, "player")
    if ok and type(last) == "string" and last ~= "" and not IMF.Secret(last)
        and Plain(last) ~= Plain(GetRealmName and GetRealmName() or "") then name = first .. " " .. last end
    local _, class = UnitClass("player")
    local e = { name = name, first = first, class = type(class) == "string" and class or nil,
        level = IMF.Number(UnitLevel("player")) and UnitLevel("player") or nil, skills = {} }
    for line, rank in pairs(IMF.Game and IMF.Game.Professions() or {}) do e.skills[line] = rank end
    Mine("mailChars")[IMF.Profiles.CharKey()] = e
end

local function MyKey() return IMF.Profiles and IMF.Profiles.CharKey and IMF.Profiles.CharKey() or nil end

-- (the name the way the game's list writes it, when it's on it)
local function Written(name, list)
    for _, r in ipairs(list) do if Plain(r.name) == Plain(name) then return r.name end end
    return name
end

function D.Characters()
    local out, me = {}, MyKey()
    local list = D.Known()
    for key, e in pairs(Mine("mailChars")) do
        if key ~= me and type(e) == "table" and e.name then
            out[#out + 1] = { name = Written(e.name, list), char = key, class = e.class, level = e.level, skills = e.skills or {} }
        end
    end
    table.sort(out, function(a, b)
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
        return a.name < b.name
    end)
    return out
end

local function Label(priority)
    local P = Enum and type(Enum.AutoCompletePriority) == "table" and Enum.AutoCompletePriority or {}
    if priority == nil then return "", 9 end
    if priority == P.AccountCharacter or priority == P.AccountCharacterSameRealm then return "Yours", 1 end
    if priority == P.Friend then return "Friend", 2 end
    if priority == P.InGroup then return "In your group", 3 end
    if priority == P.Guild then return "Guild", 4 end
    return "", 5
end

-- Everyone to pick from, likeliest first: { name, label, char, skills, class }
function D.People()
    local out, seen = {}, {}
    local me = Mine("mailChars")[MyKey() or ""]
    if me then seen[Plain(me.name)] = true end
    seen[Plain(UnitName("player"))] = true
    local chars, byName = D.Characters(), {}
    for _, c in ipairs(chars) do byName[Plain(c.name)] = c end
    local list = D.Known()
    local function add(name, label, c)
        if seen[Plain(name)] then return end
        seen[Plain(name)] = true
        c = c or byName[Plain(name)]
        if c then
            local need = D.ListFor(c)
            local n = 0
            for _ in pairs(need) do n = n + 1 end
            label = ("Your %s%s"):format(c.level and ("level %d "):format(c.level) or "",
                c.class and (_G.LOCALIZED_CLASS_NAMES_MALE and type(rawget(_G.LOCALIZED_CLASS_NAMES_MALE, c.class)) == "string"
                    and rawget(_G.LOCALIZED_CLASS_NAMES_MALE, c.class):lower() or c.class:lower()) or "character")
            if n > 0 then label = label .. ", needs " .. n .. (n == 1 and " thing" or " things") end
        end
        out[#out + 1] = { name = c and c.name or name, label = label, char = c and c.char, skills = c and c.skills, class = c and c.class }
    end
    for _, name in ipairs(Mine("mailRecent")) do add(Written(name, list), "Wrote to lately") end
    for _, c in ipairs(chars) do add(c.name, nil, c) end
    local rest = {}
    for _, r in ipairs(list) do
        local label, order = Label(r.priority)
        rest[#rest + 1] = { name = r.name, label = label, order = order }
    end
    table.sort(rest, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.name < b.name
    end)
    for _, r in ipairs(rest) do add(r.name, r.label) end
    return out
end

-- A name typed: the one person it begins, written the game's way, else as it is
function D.Match(text)
    local want = Plain(text)
    if want == "" then return nil end
    local hit
    for _, p in ipairs(D.People()) do
        local plain = Plain(p.name)
        if plain == want then return p end
        if plain:sub(1, #want) == want then
            if hit then hit = false else hit = hit == nil and p or false end
        end
    end
    return hit or { name = strtrim(text), stranger = true }
end

local function Remember(name)
    local list = Mine("mailRecent")
    for i = #list, 1, -1 do if Plain(list[i]) == Plain(name) then table.remove(list, i) end end
    table.insert(list, 1, name)
    while #list > RECENT do table.remove(list) end
end

---------------------------------------------------------------------------
-- What you usually send them: learned as you send, per character
---------------------------------------------------------------------------
local function Usual(name)
    local c = S.Char()
    c.mailed = c.mailed or {}
    local k = Plain(name)
    c.mailed[k] = c.mailed[k] or {}
    return c.mailed[k]
end
function D.IsUsual(name, itemID) return name ~= nil and itemID ~= nil and Usual(name)[itemID] == true end
function D.SetUsual(name, itemID, on) if name and itemID then Usual(name)[itemID] = on and true or nil end end

-- Signet's shopping list of one of your characters: { [itemID] = how many }
function D.ListFor(person)
    local L = person and person.char and IMF.Signet and IMF.Signet.List
    if not (L and L.NeedOf) then return {} end
    local ok, need = pcall(L.NeedOf, person.char)
    return ok and type(need) == "table" and need or {}
end

---------------------------------------------------------------------------
-- The letter: a plan
---------------------------------------------------------------------------
local letter
function D.Clear()
    letter = { to = nil, subject = "", body = "", money = 0, cod = false, items = {} }
    D.letter = letter
    return letter
end
D.Clear()

local function InLetter(key)
    for i, e in ipairs(letter.items) do if e.key == key then return e, i end end
end
D.InLetter = InLetter

-- What of your bags the mail takes: one row an item (as the bank's), only
-- the stacks that aren't bound; { ..., have = how many }
local function Mailable()
    local out = {}
    for _, it in ipairs(S.Bank.Items(1)) do
        local stacks, have = {}, 0
        for _, st in ipairs(it.stacks) do
            local info = C_Container.GetContainerItemInfo(st.bag, st.slot)
            if info and not info.isBound and not info.isLocked then
                stacks[#stacks + 1] = st
                have = have + st.count
            end
        end
        if have > 0 and it.classID ~= 12 then
            it.stacks, it.have = stacks, have
            out[#out + 1] = it
        end
    end
    return out
end
D.Mailable = Mailable

local GROUPS = {
    { key = "list" }, { key = "usual" }, { key = "craft" },
    { key = "auction", text = "Worth selling at the auction house" },
    { key = "reagent", text = "Reagents and trade goods" }, { key = "gear", text = "Gear" },
    { key = "consumable", text = "Food, potions and the like" }, { key = "recipe", text = "Recipes" },
    { key = "other", text = "Everything else" }, { key = "quest", text = "For your own quests" },
}
D.GROUPS = GROUPS
local ORDER = {}
for i, g in ipairs(GROUPS) do ORDER[g.key] = i end
-- (the first name: a header has little room)
local function First(name) return tostring(name):match("^[^%s%-]+") or tostring(name) end
D.First = First
function D.GroupText(key)
    local to = letter.to and First(letter.to.name) or "them"
    if key == "list" then return ("On %s's shopping list"):format(to) end
    if key == "usual" then return ("You usually send %s these"):format(to) end
    if key == "craft" then return ("For %s's professions"):format(to) end
    return GROUPS[ORDER[key]].text
end

-- What's left to put in, grouped by who it's for: B.Items's rows with
-- have (how many are left), group, why, want (how many the list asks for)
function D.Bags()
    local out, to = {}, letter.to
    local need = D.ListFor(to)
    local sell = {}
    local Sell = IMF.Signet and IMF.Signet.Sell
    if Sell and Sell.WorthSelling then
        local ok, v = pcall(Sell.WorthSelling)
        sell = ok and type(v) == "table" and v or {}
    end
    for _, it in ipairs(Mailable()) do
        local e = InLetter(it.key)
        local left = it.have - (e and e.qty or 0)
        if left > 0 then
            local id = it.itemID
            local want = id and need[id] and need[id] - (e and e.qty or 0) or 0
            local line = to and to.skills and id and IMF.Game and IMF.Game.ReagentFor(id, to.skills)
            local ownWhy = it.why
            if it.group == "quest" then
                -- (your own quest first: they can still have it, if you say so)
                if want > 0 then it.why = ("%s, %s needs %d"):format(it.why or "", First(to.name), want) end
            elseif want > 0 then
                it.group, it.why, it.want = "list", ("needs %d"):format(want), want
            elseif to and D.IsUsual(to.name, id) then
                it.group, it.why = "usual", nil
            elseif line then
                it.group, it.why = "craft", (IMF.Game.SkillName(line) or "a profession")
            elseif sell[id] then
                it.group = "auction"
            else
                if it.group == "usual" then it.group = it.classID == 7 and "reagent" or "other" end
                it.why = ownWhy ~= "you usually bank it" and ownWhy or nil
            end
            it.left = left
            out[#out + 1] = it
        end
    end
    table.sort(out, function(a, b)
        if a.group ~= b.group then return ORDER[a.group] < ORDER[b.group] end
        if a.name ~= b.name then return a.name < b.name end
        return a.key < b.key
    end)
    return out
end

-- The stacks that make up qty of an item: whole ones first, then a part of
-- the smallest that will do. { { bag, slot, link, n, split } }
local function Stacks(it, qty)
    local list, out = {}, {}
    for _, st in ipairs(it.stacks) do list[#list + 1] = st end
    table.sort(list, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end)
    local rest = {}
    for _, st in ipairs(list) do
        if st.count <= qty then
            out[#out + 1] = { bag = st.bag, slot = st.slot, link = st.link, n = st.count }
            qty = qty - st.count
        else rest[#rest + 1] = st end
    end
    if qty > 0 and #rest > 0 then
        local st = rest[#rest]
        out[#out + 1] = { bag = st.bag, slot = st.slot, link = st.link, n = qty, split = true }
        qty = 0
    end
    return out, qty
end
D.Stacks = Stacks

function D.Put(it, qty)
    qty = math.max(1, math.min(qty or it.left, it.left))
    local e = InLetter(it.key)
    if not e then
        e = { key = it.key, id = it.itemID, name = it.name, icon = it.icon, quality = it.quality, link = it.link, qty = 0 }
        letter.items[#letter.items + 1] = e
    end
    e.qty = e.qty + qty
    return e
end
function D.SetQty(key, qty)
    local e, i = InLetter(key)
    if not e then return end
    if qty <= 0 then table.remove(letter.items, i) else e.qty = qty end
end
function D.Drop(key) D.SetQty(key, 0) end
-- What they need, and what you usually send: how many kinds
function D.PutWanted(items)
    local n = 0
    for _, it in ipairs(items or D.Bags()) do
        if it.group == "list" then D.Put(it, it.want) n = n + 1
        elseif it.group == "usual" then D.Put(it) n = n + 1 end
    end
    return n
end
function D.Wanted(items)
    local n = 0
    for _, it in ipairs(items) do if it.group == "list" or it.group == "usual" then n = n + 1 end end
    return n
end

-- (each item's market price, for all of it; second: whether all are known)
function D.Worth()
    local sum, all = 0, #letter.items > 0
    for _, e in ipairs(letter.items) do
        local each = IMF.Prices and (IMF.Prices.Usual(e.link) or IMF.Prices.Get(e.link))
        if IMF.Number(each) then sum = sum + each * e.qty else all = false end
    end
    return sum, all
end

-- The stacks it takes, as the bags are now: { ... }, and the item short of its count
function D.Plan()
    local by, out = {}, {}
    for _, it in ipairs(Mailable()) do by[it.key] = it end
    for _, e in ipairs(letter.items) do
        local it = by[e.key]
        if not it then return out, e end
        local list, short = Stacks(it, e.qty)
        if short > 0 then return out, e end
        for _, st in ipairs(list) do
            st.key, st.id, st.name = e.key, e.id, e.name
            out[#out + 1] = st
        end
    end
    return out
end

-- The mails it makes, and their postage
function D.Mails(stacks)
    return math.max(1, math.ceil(#(stacks or (D.Plan())) / Most()))
end
-- (30 copper a stack, 30 for a letter alone: the game's own word comes from
-- GetSendMailPrice once things are attached)
function D.Postage(stacks)
    return math.max(1, #(stacks or (D.Plan()))) * 30
end

function D.Subject()
    if letter.subject ~= "" then return letter.subject end
    local first = letter.items[1]
    if first then
        local text = first.qty > 1 and ("%s (%d)"):format(first.name, first.qty) or first.name
        return #letter.items > 1 and ("%s and %d more"):format(first.name, #letter.items - 1) or text
    end
    if letter.money > 0 then return "Money" end
    return letter.body ~= "" and "A letter" or ""
end

-- Why it can't go yet, in words; nil when it can
function D.Problem()
    if not letter.to then return "Pick who it goes to." end
    if #letter.items == 0 and letter.money <= 0 and letter.body == "" and letter.subject == "" then
        return "Nothing in it yet: a thing from your bags, money or a message."
    end
    if letter.cod then
        if #letter.items == 0 then return "Cash on delivery needs something to deliver." end
        if letter.money <= 0 then return "Cash on delivery needs a price." end
        if letter.money > COD_MAX then return "Cash on delivery stops at 10,000 gold." end
    end
    local stacks, short = D.Plan()
    if short then return ("You don't have %d x %s to send any more."):format(short.qty, short.name) end
    if letter.cod and #stacks > Most() then
        return ("Cash on delivery goes in one mail: %d stacks at most."):format(Most())
    end
    local pay = D.Postage(stacks) + (letter.cod and 0 or letter.money)
    if pay > (GetMoney() or 0) then return ("It takes %s: more than you have."):format(S.Money(pay)) end
    for _, st in ipairs(stacks) do
        if st.split and M.FreeSlots() < 1 then return "Sending part of a stack needs a free bag slot." end
    end
end

-- What A should ask about first: money leaving, a price asked, a name
-- nobody here knows; nil when it can just go
function D.Ask()
    if letter.money > 0 and not letter.cod then return ("send %s to %s"):format(S.Money(letter.money), letter.to.name) end
    if letter.cod then return ("ask %s for %s"):format(letter.to.name, S.Money(letter.money)) end
    if letter.to.stranger then return ("send it to %s, a name the game doesn't list"):format(letter.to.name) end
end

---------------------------------------------------------------------------
-- Sending: one mail after another
---------------------------------------------------------------------------
local job
local ticker = CreateFrame("Frame")
ticker:Hide()
function D.Busy() return job ~= nil end
function D.Waiting() return job ~= nil and job.phase == "wait" end
function D.Progress() return job and job.at, job and #job.mails end

-- (what's on the game's send page taken off again: nothing left locked)
local function Detach()
    if CursorHasItem and CursorHasItem() then ClearCursor() end
    for a = 1, Most() do
        if HasSendMailItem(a) then ClickSendMailItemButton(a, true) end
    end
    SetSendMailCOD(0)
    SetSendMailMoney(0)
end

local function Tell(text, ok) if D.OnSent then D.OnSent(text, ok) else IMF.Print(text) end end

-- (off the letter: what went)
local function Gone(mail)
    local L = IMF.Signet and IMF.Signet.List
    for _, st in ipairs(mail.stacks) do
        local e = InLetter(st.key)
        if e then D.SetQty(st.key, e.qty - st.n) end
        D.SetUsual(job.to.name, st.id, true)
        if job.to.char and st.id and L and L.SentTo then pcall(L.SentTo, job.to.char, st.id, st.n) end
    end
    letter.money = 0
end

local function Stop(why)
    local j = job
    if not j then return end
    job = nil
    ticker:Hide()
    Detach()
    SetSendMailShowing(false)
    local text = why
    if j.at > 1 then text = ("%d of %d mails went. %s"):format(j.at - 1, #j.mails, why) end
    Tell(text, false)
end
D.Stop = Stop

local function Done()
    local j = job
    job = nil
    ticker:Hide()
    SetSendMailShowing(false)
    -- (the next letter starts with the same person)
    D.Clear().to = j.to
    j.to.stranger = nil
    Tell(#j.mails > 1 and ("Sent to %s, in %d mails."):format(j.to.name, #j.mails) or ("Sent to %s."):format(j.to.name), true)
end

local function At(st) return C_Container.GetContainerItemInfo(st.bag, st.slot) end
local function FreeSlot()
    for _, bag in ipairs(IMF.BagIDs()) do
        local ok, _, family = pcall(C_Container.GetContainerNumFreeSlots, bag)
        if ok and (family == 0 or family == nil) then
            for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
                if not C_Container.GetContainerItemInfo(bag, slot) then return bag, slot end
            end
        end
    end
end

local PHASE = {}
-- (a part of a stack: put in a slot of its own first)
function PHASE.split(mail)
    for _, st in ipairs(mail.stacks) do
        if st.landing then
            local info = At(st)
            if info and info.hyperlink == st.link and info.stackCount == st.n and not info.isLocked then st.landing = nil
            else return end   -- (still on its way: the wait runs out if it never comes)
        elseif st.split then
            local info = At(st)
            if not info or info.hyperlink ~= st.link or (info.stackCount or 1) < st.n then
                return Stop(("%s moved in your bags: nothing more was sent."):format(st.name))
            end
            if info.isLocked then return end
            local bag, slot = FreeSlot()
            if not bag then return Stop("Sending part of a stack needs a free bag slot.") end
            if CursorHasItem() then ClearCursor() end
            C_Container.SplitContainerItem(st.bag, st.slot, st.n)
            C_Container.PickupContainerItem(bag, slot)
            st.bag, st.slot, st.split, st.landing = bag, slot, nil, true
            return
        end
    end
    job.phase, job.waited = "attach", 0
end

function PHASE.attach(mail)
    for _, st in ipairs(mail.stacks) do
        local info = At(st)
        if not info or info.hyperlink ~= st.link or (info.stackCount or 1) ~= st.n then
            return Stop(("%s moved in your bags: nothing more was sent."):format(st.name))
        end
        if info.isLocked then return end
    end
    SetSendMailShowing(true)
    Detach()
    for a, st in ipairs(mail.stacks) do
        C_Container.PickupContainerItem(st.bag, st.slot)
        ClickSendMailItemButton(a)
        if CursorHasItem() then
            ClearCursor()
            return Stop(("The game won't mail %s."):format(st.name))
        end
    end
    job.phase, job.waited = "check", 0
end

function PHASE.check(mail)
    for a, st in ipairs(mail.stacks) do
        if not HasSendMailItem(a) then
            if job.waited < 1 then return end
            return Stop(("The game won't mail %s."):format(st.name))
        end
    end
    local price = GetSendMailPrice and GetSendMailPrice()
    if IMF.Number(price) and price + (job.cod and 0 or mail.money) > (GetMoney() or 0) then
        return Stop("Not enough money for the postage.")
    end
    if job.cod then SetSendMailCOD(mail.money) elseif mail.money > 0 then SetSendMailMoney(mail.money) end
    job.phase, job.waited, job.error = "wait", 0, nil
    SendMail(job.to.name, mail.subject, job.body)
end

function PHASE.wait()
    -- (no word at all: the game may be asking you something first)
    if job.waited > 2 and not job.asked then
        job.asked = true
        if D.OnAsked then D.OnAsked() end
    end
    if job.waited > (job.asked and 3 * WAIT or WAIT) and not job.asking then
        return Stop("The game gave no word on that mail: look in your bags before you send it again.")
    end
end

local function Step(elapsed)
    if not job then return ticker:Hide() end
    if not (MailFrame and MailFrame:IsShown()) then return Stop("Stopped: the mailbox closed.") end
    job.waited = job.waited + (elapsed or STEP)
    local phase = job.phase
    if phase ~= "wait" and phase ~= "check" and job.waited > 5 then return Stop("Your bags are busy: nothing more was sent. Try again.") end
    if job.pause and job.pause > 0 then job.pause = job.pause - (elapsed or STEP) return end
    PHASE[phase](job.mails[job.at])
end
D.Step = Step
local since = 0
ticker:SetScript("OnUpdate", function(_, elapsed)
    since = since + elapsed
    if since < STEP then return end
    local dt = since
    since = 0
    Step(dt)
end)

function D.Send()
    if job or M.Taking() then return false, "One thing at a time: still busy with the last." end
    local why = D.Problem()
    if why then return false, why end
    local stacks = D.Plan()
    local mails, subject = {}, D.Subject()
    for i, st in ipairs(stacks) do
        local at = math.ceil(i / Most())
        mails[at] = mails[at] or { stacks = {}, money = 0 }
        table.insert(mails[at].stacks, st)
    end
    if #mails == 0 then mails[1] = { stacks = {}, money = 0 } end
    mails[1].money = letter.money
    for i, m in ipairs(mails) do
        m.subject = #mails > 1 and ("%s (%d of %d)"):format(subject:sub(1, 50), i, #mails) or subject:sub(1, 64)
    end
    job = { to = letter.to, body = letter.body, cod = letter.cod, mails = mails, at = 1, phase = "split", waited = 0 }
    since = STEP
    ticker:Show()
    return true
end

local REFUSED = "The game didn't send it"
local ev = CreateFrame("Frame")
for _, e in ipairs({ "MAIL_SEND_SUCCESS", "MAIL_FAILED", "MAIL_LOCK_SEND_ITEMS", "UI_ERROR_MESSAGE", "MAIL_CLOSED",
    "SECURE_TRANSFER_CONFIRM_SEND_MAIL", "SECURE_TRANSFER_CANCEL" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, a1, a2)
    if not job then return end
    if event == "UI_ERROR_MESSAGE" then
        job.error = type(a2) == "string" and a2 or type(a1) == "string" and a1 or nil
    elseif event == "MAIL_CLOSED" then Stop("Stopped: the mailbox closed.")
    elseif event == "MAIL_LOCK_SEND_ITEMS" then
        Stop("Something in it can still be returned to its merchant: send that one from the game's own window.")
    elseif job.phase ~= "wait" then return
    elseif event == "MAIL_SEND_SUCCESS" then
        Remember(job.to.name)
        Gone(job.mails[job.at])
        job.body = ""   -- (the message goes with the first)
        if job.at >= #job.mails then return Done() end
        job.at, job.phase, job.waited, job.pause, job.asked, job.asking = job.at + 1, "split", 0, 0.5, nil, nil
        if D.OnNext then D.OnNext() end
    elseif event == "MAIL_FAILED" then
        Stop(job.error and (REFUSED .. ": " .. job.error) or (REFUSED .. ". Is the name right?"))
    elseif event == "SECURE_TRANSFER_CONFIRM_SEND_MAIL" then
        job.asked, job.asking = true, true
        if D.OnAsked then D.OnAsked() end
    elseif event == "SECURE_TRANSFER_CANCEL" then Stop("Not sent.")
    end
end)

IMF.OnLogin(function() C_Timer.After(3, D.Note) end)
