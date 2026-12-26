-- Signet's four tabs and their pages, the shopping list (what you need less
-- what you carry, bought in turn) and the recipes worth buying
local T = ...
local W, IMF = T.W, T.IMF
local SG = IMF.Signet
local L, R, C, P, Or = SG.List, SG.Recipes, SG.Crafting, SG.Panel, SG.Orders
local Prices = IMF.Prices

local saved
local function Setup()
    local db = _G.ImmersedForeverDB
    db.priceBook, db.merchantPrices = nil, {}
    db.signet.shopList, db.signet.budget = {}, "none"
    saved = { open = SG.Consumables.OpenBuy, isOpen = SG.Market.IsOpen, ask = SG.Market.Ask, money = _G.GetMoney,
        recipes = IMF.Data.Recipes.recipes, prof = IMF.Game.Professions, tip = IMF.Items.TipLines, ui = _G.C_TradeSkillUI }
    SG.Market.IsOpen = function() return true end
    _G.GetMoney = function() return 1000000 end
    W.bags, W.timers = {}, {}
end
local function Teardown()
    local db = _G.ImmersedForeverDB
    SG.Consumables.OpenBuy, SG.Market.IsOpen, SG.Market.Ask, _G.GetMoney = saved.open, saved.isOpen, saved.ask, saved.money
    IMF.Data.Recipes.recipes, IMF.Game.Professions, IMF.Items.TipLines = saved.recipes, saved.prof, saved.tip
    _G.C_TradeSkillUI = saved.ui
    db.priceBook, db.merchantPrices, db.signet.shopList, db.signet.craftKnown = nil, {}, {}, {}
    db.signet.budget = "carry"
    W.bags, W.timers = {}, {}
    W.Fire("AUCTION_HOUSE_CLOSED")
    C.Dirty()
    R.Dirty()
end
local function Run(fn)
    Setup()
    local ok, err = pcall(fn)
    if P.Confirming() then P.CloseConfirm(false) end
    Teardown()
    if not ok then error(err, 0) end
end
local function Flush()
    local list = W.timers
    W.timers = {}
    for _, fn in ipairs(list) do fn() end
end
local function Row(id) for _, r in ipairs(L.Rows()) do if r.id == id then return r end end end

T.test("four tabs; the rest are pages, B steps back to their line", function()
    rawset(P.frame, "IsShown", function() return true end)
    local names = {}
    for i = 1, P.TabCount() do
        P.SetTab(i)
        P.TabClicked(i)          -- (out of a page left open)
        P.SetTab(i)
        while P.LeavePage() do end
        names[#names + 1] = P.Current().name
    end
    T.eq(table.concat(names, ","), "Buy,Sell,Auctions,Crafting", "the line")
    local open = SG.Market.IsOpen
    SG.Market.IsOpen = function() return true end
    P.SetTab(1)
    local pages = {}
    for _, r in ipairs(SG.Buy.Rows()) do if r.page then pages[#pages + 1] = r.text end end
    T.eq(table.concat(pages, ","), "Shopping list,Upgrades,Consumables,Waylaid Crates", "Buy's pages")
    T.eq(P.Focused().text, "Shopping list", "the first line")
    P.Click("A")
    T.eq(P.Current(), L, "A opens it")
    P.Click("tabNext")
    T.eq(P.Current().name, "Sell", "R1: the next tab")
    P.Click("tabPrev")
    T.eq(P.Current(), L, "L1: back to the page")
    P.Go(SG.Consumables)
    P.Click("B")
    T.eq(P.Current(), SG.Buy, "B: out of the page")
    T.eq(P.Focused().page, SG.Consumables, "on its line")
    SG.Market.IsOpen = open
    rawset(P.frame, "IsShown", function() return false end)
end)

T.test("List: what you need less what you carry; asked again adds, a recipe's count replaces", function()
    Run(function()
        Prices.Record(101, nil, 100, W.now)
        W.bags = { [0] = { { itemID = 101, stackCount = 12 } } }
        L.More(101, 5, "Silk")
        T.eq(Row("s101").item.short, 5, "5 more than the 12 carried")
        L.More(101, 5, "Silk")
        T.eq(Row("s101").item.short, 10, "5 more again")
        T.eq(L.Sum().total, 1000, "at 1s")
        L.Remove(101)
        L.For("r1", "Pack", 101, 40, "Silk")
        L.For("r1", "Pack", 101, 40, "Silk")
        T.eq(Row("s101").item.need, 40, "a recipe asked twice counts once")
        T.eq(Row("s101").item.short, 28, "less what you carry")
        L.Act(Row("s101"), "left")
        T.eq(Row("s101").item.short, 27, "one fewer")
        for _ = 1, 40 do L.Act(Row("s101"), "left") end
        T.eq(Row("s101").item.short, 1, "never none: X does that")
        L.Act(Row("s101"), "X")
        T.eq(#L.Items(), 0, "off the list")
    end)
end)

T.test("List: the merchant's, the unpriced and what you have are set apart from the total", function()
    Run(function()
        Prices.Record(101, nil, 100, W.now)
        Prices.Record(102, nil, 100, W.now)
        _G.ImmersedForeverDB.merchantPrices[102] = 40
        W.bags = { [0] = { { itemID = 104, stackCount = 20 } } }
        L.More(101, 2); L.More(102, 2); L.More(103, 2)
        L.For("r1", "Pack", 104, 10)
        local sum = L.Sum()
        T.eq(#sum.buy, 1, "to buy")
        T.eq(sum.merchant[1].e.id, 102, "cheaper from a merchant")
        T.eq(sum.unpriced[1].e.id, 103, "no price")
        T.eq(sum.have[1].e.id, 104, "enough carried")
        T.eq(sum.total, 200, "only what's bought here")
    end)
end)

T.test("List: buys in turn, bought goes off; a cancelled one stops it and stays", function()
    Run(function()
        Prices.Record(101, nil, 100, W.now)
        Prices.Record(102, nil, 50, W.now)
        Prices.Record(103, nil, 50, W.now)
        L.More(101, 3); L.More(102, 4); L.More(103, 1)
        local got = {}
        SG.Consumables.OpenBuy = function(c) got[#got + 1] = c end
        L.Act(Row("all"), "A")
        T.eq(#got, 1, "one at a time")
        T.eq(got[1].itemID .. "x" .. got[1].qty, "101x3", "the first")
        T.ok(got[1].listed, "no offer to list it again")
        L.Bought(101, 3)              -- (as the Buy window's end tells it)
        got[1].onBought()
        Flush()
        T.eq(got[2].itemID, 102, "then the next")
        T.eq(L.Find(101), nil, "bought: off the list")
        got[2].onCancel()
        Flush()
        T.eq(#got, 2, "cancelled: no more windows")
        T.eq(Or.Chain(), nil, "the run is over")
        T.ok(L.Find(102) and L.Find(103), "still to buy")
        L.Bought(102, 1)
        T.eq(Row("s102").item.short, 3, "a part bought counts while it's in the mail")
        W.bags = { [0] = { { itemID = 102, stackCount = 1 } } }
        T.eq(Row("s102").item.short, 3, "and once, not twice, when it's in your bags")
    end)
end)

T.test("List: more than your money or budget doesn't start", function()
    Run(function()
        Prices.Record(101, nil, 100, W.now)
        L.More(101, 3)
        local n = 0
        SG.Consumables.OpenBuy = function() n = n + 1 end
        _G.GetMoney = function() return 299 end
        L.BuyAll()
        T.eq(n, 0, "a copper short")
        _G.GetMoney = function() return 300 end
        L.BuyAll()
        T.eq(n, 1, "enough")
    end)
end)

T.test("List: a price check costs what's really listed, and says when too few are", function()
    Run(function()
        L.More(101, 10)
        SG.Market.Ask = function(job, done)
            done({ { unit = 20, quantity = 4 }, { unit = 10, quantity = 3 }, { unit = 1, quantity = 50, mine = true } }, job)
        end
        L.Check()
        local o = Row("s101").item
        T.eq(o.avail, 7, "yours don't count")
        T.eq(o.buy, 7, "all there are")
        T.eq(o.pay, 110, "3 at 10, 4 at 20")
        T.ok(Row("s101").text:find("only 7 for sale", 1, true), "said")
        SG.Market.Ask = function(job, done) done({}, job) end
        L.Check()
        T.eq(Row("s101").item.state, "none", "nobody sells it")
    end)
end)

T.test("Buy window: Y puts it on the list, and an order that can't be filled isn't counted as bought", function()
    Run(function()
        rawset(P.frame, "IsShown", function() return true end)
        SG.Consumables.OpenBuy({ itemID = 101, name = "Silk", commodity = true, unit = 10, available = 5, qty = 5 })
        T.ok(P.Confirming(), "the window")
        P.Click("Y")
        T.eq(P.Confirming(), nil, "closed")
        T.eq(L.Find(101).hand, 5, "listed, 5")
        SG.Consumables.OpenBuy({ itemID = 7, key = { itemID = 7, itemSuffix = 12 }, name = "Boots", unit = 10 })
        T.eq(P.Confirming().keys, nil, "random stats: not offered")
        P.Click("B")
        local bought, gone = 0, 0
        Or.Buy({ id = 101, qty = 5, each = 10, name = "Silk", bought = function() bought = bought + 1 end,
            gone = function() gone = gone + 1 end })
        W.Fire("COMMODITY_PRICE_UNAVAILABLE")
        rawset(P.frame, "IsShown", function() return false end)
        T.eq(bought, 0, "nothing bought")
        T.eq(gone, 1, "looked at again")
    end)
end)

-- { skill line, makes, how many, taught by, reagent, count }
local RECIPES = {
    [21] = { 197, 9001, 1, 501, 101, 1 },    -- earns 850 each: 2000 / 850 -> 3 sales
    [22] = { 197, 9002, 2, 502, 101, 1 },    -- makes 2 at 200, costs 50 each: 140 x 2 = 280; 280 -> 1 sale
    [23] = { 197, 9003, 1, 503, 101, 1 },    -- sells under its cost
    [24] = { 197, 9001, 1, 504, 101, 1 },    -- skill too low
    [25] = { 197, 9001, 1, 505, 101, 1 },    -- known already
    [26] = { 197, 9001, 1, 506, 101, 1 },    -- not for sale
    [27] = { 165, 9001, 1, 507, 101, 1 },    -- not your profession
    [28] = { 197, 9001, 1, 508, 103, 1 },    -- a reagent with no price
    [29] = { 197, 9001, 1, 509, 101, 1 },    -- its tooltip says it's known
}
T.test("Recipes: for sale, not known, soonest paid off first; the rest apart", function()
    Run(function()
        _G.C_TradeSkillUI = {}
        IMF.Data.Recipes.recipes = RECIPES
        IMF.Game.Professions = function() return { [197] = 150 } end
        IMF.Items.TipLines = function(id)
            if id == 504 then return { "Pattern", "Requires Tailoring (200)" } end
            if id == 509 then return { "Pattern", "Requires Tailoring (10)", "Already known" } end
            return { "Pattern", "Requires Tailoring (125)", "Use: Teaches you (100) things" }
        end
        C.Known()[25] = 197
        for id, price in pairs({ [101] = 100, [9001] = 1000, [9002] = 200, [9003] = 100, [501] = 2000, [502] = 280,
            [503] = 5, [504] = 10, [505] = 10, [507] = 10, [508] = 10, [509] = 10 }) do Prices.Record(id, nil, price, W.now) end
        R.Dirty()
        local l = R.List()
        local function Ids(k)
            local out = {}
            for _, e in ipairs(l[k]) do out[#out + 1] = e.spell .. ":" .. tostring(e.crafts) end
            return table.concat(out, ",")
        end
        T.eq(Ids("now"), "22:1,21:3", "worth buying")
        T.eq(Ids("later"), "24:1", "skill 200, yours is 150")
        T.eq(Ids("unpriced"), "28:nil", "can't tell")
        T.eq(l.losing, 1, "one earns nothing")
        T.eq(C.Rows()[1].page, R, "a line on Crafting opens it")
        T.eq(C.Rows()[1].right, "2 would pay for themselves", "and says how many")
        -- (all three pages drawn with something on them)
        L.For("r1", "Pack", 101, 40, "Silk")
        rawset(P.frame, "IsShown", function() return true end)
        for _, page in ipairs({ R, C, L, SG.Buy }) do
            P.Go(page)
            T.eq(P.Current(), page, page.name)
            for i, r in ipairs(P.state.rows) do if r.kind == "item" then P.Focus(i, true) end end
        end
        rawset(P.frame, "IsShown", function() return false end)
        W.timers = {}
        SG.Market.Clear()
        W.Fire("AUCTION_HOUSE_CLOSED")
        R.Dirty()
        -- (a look at the auction house: what isn't there now isn't offered)
        SG.Market.Ask = function(job, done) done({ { key = { itemID = 501 }, price = 1700 } }, job) end
        R.Look()
        l = R.List()
        T.eq(Ids("now"), "21:2", "only what's for sale now, at today's price")
    end)
end)

T.test("Recipes: named once the game has loaded them, drawn again as they come", function()
    local item, loaded = _G.C_Item, {}
    Run(function()
        _G.C_TradeSkillUI = {}
        _G.C_Item = {
            GetItemInfo = function(id) if loaded[id] then return loaded[id], "item:" .. id .. ":link", 2, 1, 1, "", "", 1, "", 77 end end,
            GetItemInfoInstant = function(id) return id, "Recipe", "Tailoring", "", 55 end,
        }
        IMF.Data.Recipes.recipes = { [21] = RECIPES[21], [22] = RECIPES[22] }
        IMF.Game.Professions = function() return { [197] = 150 } end
        -- (501's tooltip is there before its data; 502's is still loading)
        IMF.Items.TipLines = function(id)
            if id == 501 then return { "Pattern: Red Bag", "Requires Tailoring (125)" } end
            return { "Retrieving item information" }
        end
        for id, price in pairs({ [101] = 100, [9001] = 1000, [9002] = 200, [501] = 2000, [502] = 280 }) do
            Prices.Record(id, nil, price, W.now)
        end
        rawset(P.frame, "IsShown", function() return true end)
        P.Go(R)
        R.Dirty()
        P.Render()
        W.timers = {}
        local function Shown(id) for _, r in ipairs(P.state.rows) do if r.id == id then return r end end end
        T.eq(Shown("k21").text, "Pattern: Red Bag", "its tooltip's name")
        T.eq(Shown("k21").icon, 55, "an icon at once")
        T.eq(Shown("k21").link, "item:501", "and a tooltip to open")
        T.eq(Shown("k22").text, "Recipe 502", "not the loading words")
        W.Fire("GET_ITEM_INFO_RECEIVED", 4242, true)
        W.Fire("GET_ITEM_INFO_RECEIVED", 502, false)
        T.eq(#W.timers, 0, "nothing new to draw")
        loaded[502] = "Pattern: Blue Bag"
        W.Fire("GET_ITEM_INFO_RECEIVED", 502, true)
        W.Fire("ITEM_DATA_LOAD_RESULT", 502, true)
        T.eq(#W.timers, 1, "drawn again once")
        Flush()
        T.eq(Shown("k22").text, "Pattern: Blue Bag", "its name")
        T.eq(Shown("k22").icon, 77, "its icon")
    end)
    _G.C_Item = item
    rawset(P.frame, "IsShown", function() return false end)
end)

T.test("Crafting: a recipe's missing reagents go on the list at once", function()
    Run(function()
        _G.C_TradeSkillUI = {}
        IMF.Data.Recipes.recipes = { [41] = { 197, 9001, 1, 0, 101, 2, 102, 1 } }
        IMF.Game.Professions = function() return { [197] = 150 } end
        C.Known()[41] = 197
        W.bags = { [0] = { { itemID = 102, stackCount = 5 } } }
        C.Dirty()
        C.Act(C.Rows()[2], "A")
        local rows = C.Rows()
        T.ok(rows[#rows].listAll, "a line under its reagents")
        C.Act(rows[#rows], "A")
        T.eq(#L.Items(), 1, "only what's missing")
        T.eq(L.Find(101).by.r41.n, 2, "for the recipe")
        C.Act(C.Rows()[2], "A")
    end)
end)
