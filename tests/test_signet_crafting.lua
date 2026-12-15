-- Signet's Crafting tab: your recipes at today's prices, the most profit
-- first; the recipes you know read from the profession window; reagents
-- opened under a recipe, bought for what's missing
local T = ...
local W, IMF = T.W, T.IMF
local SG = IMF.Signet
local C, P = SG.Crafting, SG.Panel
local Prices = IMF.Prices

-- { skill line, makes, how many, teaches, reagent, count, ... }
local RECIPES = {
    [11] = { 197, 9001, 1, 0, 101, 2 },           -- 2 x 101 (100) -> 9001 (1000): +750
    [12] = { 197, 9002, 1, 0, 101, 1 },           -- 1 x 101 (100) -> 9002 (110): -   (5% cut: 104 - 100 = +4)
    [13] = { 197, 9003, 1, 0, 101, 1, 103, 1 },   -- 103 has no price
    [14] = { 197, 9004, 1, 0, 102, 1 },           -- 102 (10) -> 9004 (400): +370, not known
    [15] = { 165, 9005, 1, 0, 101, 1 },           -- another profession's
    [16] = { 197, 0, 0, 0, 101, 1 },              -- makes no item
}

local saved
local function Setup(known)
    local db = _G.ImmersedForeverDB
    db.priceBook, db.merchantPrices = nil, {}
    saved = { ui = _G.C_TradeSkillUI, recipes = IMF.Data.Recipes.recipes, prof = IMF.Game.Professions,
        open = SG.Consumables.OpenBuy }
    _G.C_TradeSkillUI = {}
    IMF.Data.Recipes.recipes = RECIPES
    IMF.Game.Professions = function() return { [197] = 150 } end
    local s = db.signet
    s.craftKnown, s.craftWhich, s.craftGroup, s.craftProfitOnly, s.craftUnpriced, s.craftSort = {}, "known", false, false, true, "profit"
    for _, spell in ipairs(known or {}) do C.Known()[spell] = RECIPES[spell][1] end
    Prices.Record(101, nil, 100, W.now)
    Prices.Record(102, nil, 10, W.now)
    Prices.Record(9001, nil, 1000, W.now)
    Prices.Record(9002, nil, 110, W.now)
    Prices.Record(9003, nil, 500, W.now)
    Prices.Record(9004, nil, 400, W.now)
    C.Dirty()
end
local function Teardown()
    _G.C_TradeSkillUI = saved.ui
    IMF.Data.Recipes.recipes = saved.recipes
    IMF.Game.Professions = saved.prof
    SG.Consumables.OpenBuy = saved.open
    local db = _G.ImmersedForeverDB
    db.priceBook, db.merchantPrices = nil, {}
    db.signet.craftKnown = {}
    W.bags = {}
    C.Dirty()
end
local function Run(fn)
    local ok, err = pcall(fn)
    Teardown()
    if not ok then error(err, 0) end
end

local function Spells()
    local out = {}
    for _, e in ipairs(C.Entries()) do out[#out + 1] = tostring(e.spell) end
    return table.concat(out, ",")
end

T.test("Crafting: a tab after Auctions", function()
    local names = {}
    for i = 1, P.TabCount() do P.SetTab(i); names[#names + 1] = P.Current().name end
    T.ok(table.concat(names, ","):find("Auctions,Crafting", 1, true), "order: " .. table.concat(names, ","))
end)

T.test("Crafting: the recipes you know, the most profit first, the unpriced last", function()
    Run(function()
        Setup({ 11, 12, 13, 15, 16 })
        T.eq(Spells(), "11,12,13", "known, of your professions, that make an item")
        local e = C.Entries()[1]
        T.eq(e.c.cost, 200, "cost")
        T.eq(e.c.profit, 750, "profit after the cut")
        local rows = C.Rows()
        T.ok(rows[1].kind == "header" and rows[1].text:find("Best first"), "best first")
        T.eq(rows[2].entry.spell, 11, "the top one")
        local last = rows[#rows - 1]
        T.ok(last.kind == "header" and last.text:find("Not priced"), "unpriced group")
        T.eq(rows[#rows].cols.profit, "1 not priced", "says what's missing")
    end)
end)

T.test("Crafting: filters (every recipe of your professions, only profit, order)", function()
    Run(function()
        Setup({ 11, 12, 13 })
        local s = _G.ImmersedForeverDB.signet
        s.craftWhich = "all"
        T.eq(Spells(), "11,14,12,13", "the ones you don't know too")
        s.craftProfitOnly = true
        T.eq(Spells(), "11,14,12", "only those that profit")
        s.craftSort = "name"
        local names = {}
        for _, e in ipairs(C.Entries()) do names[#names + 1] = e.name end
        T.eq(table.concat(names, ","), "Item 9001,Item 9002,Item 9004", "by name")
        s.craftSort = "margin"
        T.eq(Spells(), "14,11,12", "for each gold: 370 on 10 first")
    end)
end)

T.test("Crafting: nothing known yet says to open the profession window", function()
    Run(function()
        Setup({})
        local rows = C.Rows()
        T.eq(#rows, 1, "one note")
        T.ok(rows[1].text:find("profession's window"), rows[1].text)
    end)
end)

T.test("Crafting: the profession window teaches it your recipes, not a linked one's", function()
    Run(function()
        Setup({})
        local learned = { [11] = true, [12] = false, [14] = true }
        _G.C_TradeSkillUI = {
            GetAllRecipeIDs = function() return { 11, 12, 14 } end,
            GetRecipeInfo = function(id) return { recipeID = id, learned = learned[id] } end,
            IsTradeSkillLinked = function() return false end,
        }
        T.eq(C.Learn(), 2, "two learned")
        T.eq(C.Known()[11], 197, "kept with its skill line")
        T.eq(C.Known()[12], nil, "not learned")
        _G.C_TradeSkillUI.IsTradeSkillLinked = function() return true end
        learned[11] = false
        T.eq(C.Learn(), 0, "a linked window: nothing read")
        T.eq(C.Known()[11], 197, "still known")
    end)
end)

T.test("Crafting: A opens the reagents, left / right how many, A on one buys what's missing", function()
    Run(function()
        Setup({ 11 })
        W.bags = { [0] = { { itemID = 101, stackCount = 3 } } }
        C.Dirty()
        local rows = C.Rows()
        local r = rows[2]
        T.eq(r.cols.can, "1", "enough in your bags for one")
        C.Act(r, "A")
        rows = C.Rows()
        local g = rows[3]
        T.ok(g.part and g.part.id == 101, "its reagent under it")
        T.eq(g.cols.make, "enough", "2 needed, 3 carried")
        C.Act(rows[2], "right")
        C.Act(rows[2], "right")
        rows = C.Rows()
        T.eq(rows[2].cols.make:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""), "< 3 >", "make 3")
        T.eq(rows[3].cols.make, "buy 3", "6 needed, 3 carried")
        local got
        SG.Consumables.OpenBuy = function(c) got = c end
        local isOpen = SG.Market.IsOpen
        SG.Market.IsOpen = function() return true end
        local ok, err = pcall(C.Act, rows[3], "A")
        SG.Market.IsOpen = isOpen
        T.ok(ok, tostring(err))
        T.ok(got, "the buy window")
        T.eq(got.itemID, 101, "the reagent")
        T.eq(got.qty, 3, "what's missing")
        T.eq(got.unit, 100, "at its price")
        C.Act(rows[2], "A")
        T.eq(#C.Rows(), 2, "folded")
    end)
end)

T.test("Crafting: a price check searches what has no price first", function()
    Run(function()
        Setup({ 11, 13 })
        local want = C.ToCheck()
        T.eq(want[1], 103, "the unpriced reagent first")
        local has = {}
        for _, id in ipairs(want) do has[id] = true end
        T.ok(has[9001] and has[101], "the top recipe's product and reagents")
    end)
end)
