-- Signet's shopping list, a page of Buy: what you need, less what you carry,
-- at today's prices, bought in one go.
-- Things get on it from any Buy... window (Y), and from a recipe on Crafting
-- (all it's missing at once). Kept for each character.
-- On the pad (Signet's one layout):
--   A          "Buy it all": every purchase in turn, each with its Buy...
--              window; on an item: Buy... that one
--   left/right how many to buy
--   X          take it off the list
--   Y          the budget
--   R3         check prices
--   L3         take off what you have, empty the list
-- What's bought goes off the list; a part of it bought counts as yours while
-- it's in the mail.
local IMF = ImmersedForever
local SG = IMF.Signet
local M, P, Or = SG.Market, SG.Panel, SG.Orders
local T = { name = "Shopping list", under = "Buy", tipKey = "listTooltip", keys = { left = true, right = true } }
SG.List = T

IMF.RegisterDefaults({ signet = { shopList = {} } })
-- (each character's list is data, not a setting)
if IMF.Profiles and IMF.Profiles.KeepOut then IMF.Profiles.KeepOut("signet", { "shopList" }) end

local TAG = "list"
local FRESH = 300             -- seconds an auction house look is trusted
local GREY = { 0.7, 0.7, 0.7 }
local GOLD = { 1, 0.82, 0.2 }
local WHITE = { 0.9, 0.9, 0.9 }
local live = {}               -- itemID -> { results, commodity, at }: its auctions, looked up
local check = nil             -- { left, at }: the price check under way
local function Tick() PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115) end

---------------------------------------------------------------------------
-- The list: { id, name, key, hand = how many asked by hand,
-- by = { [recipe] = { n, name } }, mail = bought and on its way,
-- base = what you carried then }
---------------------------------------------------------------------------
local function CharKey()
    if IMF.Profiles and IMF.Profiles.CharKey then return IMF.Profiles.CharKey() end
    return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
end
local function Items(char)
    local s = IMF.DB("signet")
    s.shopList = s.shopList or {}
    local k = char or CharKey()
    s.shopList[k] = s.shopList[k] or {}
    return s.shopList[k]
end
T.Items = Items

local function Find(id)
    for i, e in ipairs(Items()) do if e.id == id then return e, i end end
end
T.Find = Find

local function Need(e)
    local n = e.hand or 0
    for _, b in pairs(e.by or {}) do n = n + b.n end
    return math.max(0, n)
end
-- (on its way: bought, and not in your bags yet)
local function Mail(e, have)
    if not e.mail then return 0 end
    return math.max(0, e.mail - math.max(0, (have[e.id] or 0) - (e.base or 0)))
end

local function Entry(id, name, key)
    local e = Find(id)
    if not e then
        e = { id = id, hand = 0, by = {} }
        table.insert(Items(), e)
    end
    e.name = name or e.name
    if key then
        e.key = { itemID = key.itemID, itemLevel = key.itemLevel or 0, itemSuffix = key.itemSuffix or 0,
            battlePetSpeciesID = key.battlePetSpeciesID or 0 }
    end
    return e
end

-- n more than what you have (and have asked for already)
function T.More(id, n, name, key)
    local have = Or.BagCounts()
    local e = Entry(id, name, key)
    local need = Need(e)
    e.hand = (e.hand or 0) + math.max(0, (have[id] or 0) + Mail(e, have) - need) + n
end

-- what a recipe needs in all: asked again, the new count replaces the old
function T.For(from, fromName, id, n, name)
    local e = Entry(id, name)
    e.by = e.by or {}
    e.by[from] = { n = n, name = fromName }
end

function T.Remove(id)
    local _, i = Find(id)
    if i then table.remove(Items(), i) end
end

-- Another of your characters' list (Satchel's mail: what to send them), by
-- their key (IMF.Profiles.CharKey's): { [itemID] = how many they still need },
-- less what they carried when they last looked at it and what's on its way
function T.NeedOf(char)
    local out = {}
    local all = IMF.DB("signet").shopList or {}
    for _, e in ipairs(char and all[char] or {}) do
        local have = { [e.id] = e.seen or 0 }
        local n = Need(e) - have[e.id] - Mail(e, have)
        if e.id and n > 0 then out[e.id] = n end
    end
    return out
end
-- (sent to them: on its way, as if they had bought it)
function T.SentTo(char, id, n)
    local all = IMF.DB("signet").shopList or {}
    for _, e in ipairs(char and all[char] or {}) do
        if e.id == id then
            local have = { [id] = e.seen or 0 }
            e.mail = Mail(e, have) + n
            e.base = have[id]
            return true
        end
    end
    return false
end

-- (bought, wherever in Signet: off the list, or on its way for a part)
function T.Bought(id, n)
    local e = Find(id)
    if not e then return end
    local have = Or.BagCounts()
    e.mail = Mail(e, have) + n
    e.base = have[id] or 0
    live[id] = nil
    if e.base + e.mail >= Need(e) then T.Remove(id) end
end

---------------------------------------------------------------------------
-- The sums
---------------------------------------------------------------------------
-- (what n of them cost at the cheapest auctions, and how many there are)
local function Cheapest(l, n)
    if l.commodity then
        local avail = SG.Buy.Available(l)
        local buy = math.min(n, avail)
        return buy > 0 and SG.Buy.Cost(l, buy) or nil, avail
    end
    local prices = {}
    for _, r in ipairs(l.results) do
        if not r.mine and IMF.Number(r.buyout) and r.buyout > 0 then prices[#prices + 1] = r.buyout end
    end
    table.sort(prices)
    local total
    for i = 1, math.min(n, #prices) do total = (total or 0) + prices[i] end
    return total, #prices
end

-- One item: { e, need, have, short, buy, each, pay, avail, state }; state:
-- "buy", "none" (nobody sells it now), "unpriced", "merchant", "have"
local function Work(e, have)
    local o = { e = e, need = Need(e), have = (have[e.id] or 0), mail = Mail(e, have) }
    e.seen = o.have
    o.short = math.max(0, o.need - o.have - o.mail)
    o.buy = o.short
    if o.short == 0 then
        o.state = "have"
        return o
    end
    local l = live[e.id]
    if l and GetTime() - l.at <= FRESH then
        o.pay, o.avail = Cheapest(l, o.short)
        o.buy = math.min(o.short, o.avail)
        o.each = o.pay and math.ceil(o.pay / o.buy) or nil
    else
        o.each = IMF.Prices.Get(e.id) or IMF.Prices.Usual(e.id)
        o.pay = o.each and o.each * o.short or nil
        o.guess = true
    end
    local shop = IMF.MerchantPrice and IMF.MerchantPrice(e.id)
    if shop and (not o.each or shop <= o.each) then
        o.state, o.each, o.pay, o.buy = "merchant", shop, nil, o.short
    elseif o.avail == 0 then o.state = "none"
    elseif not o.each then o.state = "unpriced"
    else o.state = "buy" end
    return o
end

-- (each item worked out, and what the ones to buy come to)
function T.Sum()
    local have, out = Or.BagCounts(), { all = {}, buy = {}, none = {}, unpriced = {}, merchant = {}, have = {}, total = 0 }
    for _, e in ipairs(Items()) do
        local o = Work(e, have)
        out.all[#out.all + 1] = o
        table.insert(out[o.state], o)
        if o.state == "buy" then out.total = out.total + o.pay end
    end
    return out
end

---------------------------------------------------------------------------
-- The rows
---------------------------------------------------------------------------
local function For(e)
    local names = {}
    for _, b in pairs(e.by or {}) do names[#names + 1] = b.name end
    if #names == 0 then return nil end
    table.sort(names)
    return #names == 1 and names[1] or (#names .. " recipes")
end

local function ItemRow(o)
    local e = o.e
    local info = Or.Info(e.id)
    local name = info and info.name or e.name or ("Item " .. e.id)
    local note
    if o.state == "buy" and o.avail and o.avail < o.short then note = ("only %d for sale"):format(o.avail)
    else
        local from = For(e)
        note = from and ("for " .. from)
    end
    local pay = o.pay and SG.Money(o.pay) or ""
    if o.state == "merchant" then pay = "merchant"
    elseif o.state == "none" then pay = "none for sale"
    elseif o.state == "unpriced" then pay = "?"
    elseif o.state == "have" then pay = "-" end
    return {
        kind = "item", id = "s" .. e.id, item = o, icon = info and info.icon, link = info and info.link,
        color = Or.QualityColor(info and info.quality), dim = o.state == "have",
        text = name .. (note and ("  |cff999999" .. note .. "|r") or ""),
        cols = {
            need = tostring(o.need),
            have = tostring(o.have) .. (o.mail > 0 and (" |cff999999+%d mail|r"):format(o.mail) or ""),
            buy = o.short > 0 and ("|cffaaaaaa<|r %d |cffaaaaaa>|r"):format(o.short) or "-",
            each = o.each and SG.Money(o.each) or "", pay = pay,
        },
        colColors = { need = GREY, have = GREY, each = GREY, pay = o.state == "buy" and WHITE or GREY },
        right = pay,
    }
end

local GROUPS = {
    { "buy", "To buy" }, { "none", "Nobody sells these now" }, { "unpriced", "Not priced yet", "R3 checks prices" },
    { "merchant", "Cheaper from a merchant" }, { "have", "You have these" },
}
function T.Rows()
    local sum = T.Sum()
    local rows = {}
    if #sum.all == 0 then
        return { { kind = "note", dim = true, text = ("Nothing on it yet: %s in a Buy... window adds what you're looking at.")
            :format(IMF.Glyphs.Markup("PAD4", 14)) },
            { kind = "note", dim = true, text = "On Crafting, open a recipe to add everything it's missing." } }
    end
    if #sum.buy > 0 then
        rows[1] = { kind = "item", id = "all", all = true, color = GOLD,
            text = #sum.buy == 1 and "Buy it all: 1 item" or ("Buy it all: %d items, one after another"):format(#sum.buy),
            cols = { pay = SG.Money(sum.total) }, colColors = { pay = GOLD }, right = SG.Money(sum.total) }
    end
    for _, g in ipairs(GROUPS) do
        local list = sum[g[1]]
        if #list > 0 then
            rows[#rows + 1] = { kind = "header", text = ("%s  |cffaaaaaa(%d)|r"):format(g[2], #list), right = g[3] }
            for _, o in ipairs(list) do rows[#rows + 1] = ItemRow(o) end
        end
    end
    return rows
end

function T.Columns()
    return {
        { key = "name", title = "Item" },
        { key = "need", title = "Need", width = 54, wide = true },
        { key = "have", title = "You have", shortTitle = "Have", width = 90, narrow = 60 },
        { key = "buy", title = "Buy", width = 76, justify = "CENTER" },
        { key = "each", title = "Each", width = 90, wide = true },
        { key = "pay", title = "You pay", shortTitle = "Pay", width = 110, narrow = 92 },
    }
end

function T.Summary()
    local sum = T.Sum()
    if #sum.buy == 0 then return ("%d on the list · nothing to buy here now"):format(#sum.all) end
    local budget = SG.Budget()
    local left = budget and budget - sum.total
    return ("%d to buy · %s in all%s"):format(#sum.buy, SG.Money(sum.total),
        left and (left >= 0 and (" · %s left of your budget"):format(SG.Money(left))
            or (" · |cffff7359%s over your budget|r"):format(SG.Money(-left))) or "")
end

-- (its line on Buy's first page)
function T.Blurb()
    local sum = T.Sum()
    if #sum.all == 0 then return "Empty" end
    if #sum.buy == 0 then return #sum.have == #sum.all and "You have it all" or (#sum.all .. " on it") end
    return ("%d to buy, about %s"):format(#sum.buy, SG.Money(sum.total))
end

---------------------------------------------------------------------------
-- Checking prices: each item's auctions, looked up
---------------------------------------------------------------------------
local function LookUp(e, done)
    local commodity = Or.Commodity(e.id, Or.Info(e.id))
    M.Ask({ kind = "search", tag = TAG, key = e.key or Or.ItemKey(e.id), commodity = commodity, cap = 100 }, function(results)
        live[e.id] = { results = results or {}, commodity = commodity, at = GetTime() }
        if done then done() end
        if P.Current() == T then P.Render() end
    end)
end

function T.Check()
    if not M.IsOpen() then return P.Banner("warn", "Open the auction house first.") end
    M.Clear("search", TAG)
    local want = {}
    for _, o in ipairs(T.Sum().all) do if o.short > 0 then want[#want + 1] = o.e end end
    local this = { left = #want, at = #want == 0 and GetTime() or nil }
    check = this
    for _, e in ipairs(want) do
        LookUp(e, function()
            this.left = this.left - 1
            if this.left == 0 then this.at = GetTime() end
        end)
    end
end

---------------------------------------------------------------------------
-- Buying
---------------------------------------------------------------------------
local function Step(o)
    return { id = o.e.id, qty = o.buy, each = o.each, name = o.e.name or ("item " .. o.e.id), key = o.e.key,
        why = "from your shopping list", listed = true, gone = function() LookUp(o.e) end }
end

local function CanBuy()
    if not M.IsOpen() then P.Banner("warn", "Open the auction house first.") return false end
    if check and check.left > 0 then P.Banner("info", "Still checking prices...") return false end
    return true
end

function T.BuyAll()
    if not CanBuy() then return end
    local sum, steps = T.Sum(), {}
    if sum.total > (GetMoney() or 0) then
        return P.Banner("warn", ("All of it is %s more than you have: buy fewer, or one at a time."):format(
            SG.Money(sum.total - (GetMoney() or 0))))
    end
    local budget = SG.Budget()
    if budget and sum.total > budget then return P.Banner("warn", "All of it is above your budget (Y changes it).") end
    for _, o in ipairs(sum.buy) do steps[#steps + 1] = Step(o) end
    if #steps > 0 then Or.Run(steps, "Your shopping's done: it's in your mailbox.") end
end

local function BuyOne(o)
    if o.state == "have" then return P.Banner("info", "You have enough of it. X takes it off the list.") end
    if o.state == "merchant" then
        return P.Banner("info", ("A merchant sells it for %s: cheaper than here."):format(SG.Money(o.each)))
    end
    if not CanBuy() then return end
    if o.state == "none" then return P.Banner("warn", "Nobody sells it now. R3 looks again.") end
    if o.state == "unpriced" then return P.Banner("warn", "It has no price yet: R3 checks prices.") end
    Or.Buy(Step(o))
end

-- Y in a Buy... window (o: the window; c: itemID, name, key; recipe: when
-- it's a recipe's reagent, { key, name, need })
function T.Offer(o, c, qty)
    -- (gear with random stats: the list couldn't tell one from another)
    if not c.itemID or (c.key and (c.key.itemSuffix or 0) ~= 0) then return end
    o.hint = IMF.Glyphs.Markup("PAD4", 12) .. " Add to your shopping list"
    o.keys = o.keys or {}
    o.keys.Y = function()
        if c.recipe then T.For(c.recipe.key, c.recipe.name, c.itemID, c.recipe.need, c.name)
        else T.More(c.itemID, qty or 1, c.name, c.key) end
        P.CloseConfirm(false)
        P.Banner("ok", ("On your shopping list: %d x %s."):format(qty or 1, c.name or "it"), 4)
    end
end

---------------------------------------------------------------------------
-- The pad
---------------------------------------------------------------------------
function T.Filters()
    local sum = T.Sum()
    return {
        { text = "Take off what you have", value = tostring(#sum.have),
            Change = function() for _, o in ipairs(sum.have) do T.Remove(o.e.id) end end },
        { text = "Empty the list", value = tostring(#sum.all), Change = function()
            if #sum.all == 0 then return end
            P.Confirm({ name = "Empty your shopping list?", okText = "Empty it", ready = true,
                lines = { { "On it", tostring(#sum.all) } }, onOK = function() wipe(Items()) end })
        end },
    }
end

function T.Act(row, action, repeats)
    if action == "R3" then return T.Check() end
    if not row then return end
    if row.all then
        if action == "A" or action == "hold" then T.BuyAll() end
        return
    end
    local o = row.item
    if not o then return end
    if action == "X" then
        T.Remove(o.e.id)
        return P.Message("Taken off the list.")
    end
    if action == "left" or action == "right" then
        local mult = (repeats or 0) > 20 and 20 or (repeats or 0) > 8 and 5 or 1
        local want = math.max(1, o.short + (action == "right" and mult or -mult))
        o.e.hand = (o.e.hand or 0) + (o.have + o.mail + want) - o.need
        return Tick()
    end
    if action == "A" or action == "hold" then return BuyOne(o) end
end

function T.Shown()
    if M.IsOpen() and #Items() > 0 and not (check and (check.left > 0 or GetTime() - (check.at or 0) <= FRESH)) then T.Check() end
end
function T.BudgetChanged() end

function T.Busy()
    if check and check.left > 0 then return ("Checking prices: %d to go..."):format(check.left) end
end

function T.Status()
    local ch = Or.Chain()
    if ch then return ("Buying: %d of %d"):format(math.min(ch.at, #ch.steps), #ch.steps) end
    if not (check and check.at) then return "" end
    local ago = GetTime() - check.at
    return "Prices checked " .. (ago < 60 and "just now" or (math.floor(ago / 60) .. " min ago"))
end

function T.Legend()
    local H = P.Hint
    local row = P.Focused()
    local out = {}
    if row and row.all then out[1] = H({ "PAD1" }, "Buy all...", "A")
    elseif row and row.item then
        if row.item.state == "buy" then out[1] = H({ "PAD1" }, "Buy...", "A") end
        out[#out + 1] = H({ "PADDLEFT" }, "Amount", "left")
        out[#out + 1] = H({ "PADDRIGHT" }, "Amount", "right")
        out[#out + 1] = H({ "PAD3" }, "Remove", "X")
    end
    out[#out + 1] = H({ "PADLSTICK" }, "Options", "L3")
    out[#out + 1] = H({ "PAD4" }, "Budget", "Y")
    out[#out + 1] = H({ "PADBACK" }, "Tooltip", "BACK")
    out[#out + 1] = H({ "PADRSTICK" }, "Check prices", "R3")
    out[#out + 1] = H({ "PAD2" }, "Back", "B")
    return out
end

---------------------------------------------------------------------------
-- Events: bags and item names
---------------------------------------------------------------------------
local soon = false
local ev = CreateFrame("Frame")
for _, e in ipairs({ "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "AUCTION_HOUSE_CLOSED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
    if event == "AUCTION_HOUSE_CLOSED" then
        check = nil
        wipe(live)
        return
    end
    if soon or P.Current() ~= T or not P.frame:IsShown() then return end
    soon = true
    C_Timer.After(0.3, function()
        soon = false
        if P.Current() == T then P.Render() end
    end)
end)

P.Tab(T)
