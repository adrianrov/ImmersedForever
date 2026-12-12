-- Crafting cost and profit: reagents at the cheaper of auction and merchant,
-- the cost per item made, the profit after the auction house's 5% cut
local T = ...
local IMF, W = T.IMF, T.W
local Prices = IMF.Prices

-- (our own recipe table only: no live profession window, no item links)
local function Setup(recipes)
    local db = _G.ImmersedForeverDB
    db.priceBook, db.merchantPrices = nil, {}
    local saved = { ui = _G.C_TradeSkillUI, info = _G.GetItemInfo, recipes = IMF.Data.Recipes.recipes }
    _G.C_TradeSkillUI = {}
    _G.GetItemInfo = function() return nil end
    IMF.Data.Recipes.recipes = recipes
    return function()
        _G.C_TradeSkillUI, _G.GetItemInfo = saved.ui, saved.info
        IMF.Data.Recipes.recipes = saved.recipes
        db.priceBook, db.merchantPrices = nil, {}
    end
end

-- { skill line, makes, how many, teaches, reagent, count, ... }
local RECIPES = {
    [1] = { 165, 9001, 1, 0, 101, 2, 102, 3 },       -- 2 x 101 + 3 x 102 -> one 9001
    [2] = { 185, 9002, 4, 0, 101, 1 },               -- 1 x 101 -> four 9002
    [3] = { 185, 9003, 1, 0, 101, 1, 103, 1 },       -- 103 has no price anywhere
    [4] = { 185, 0, 0, 0, 101, 1 },                  -- makes no item (an enchant)
}

T.test("cost adds each reagent times its count, profit takes the 5% cut", function()
    local done = Setup(RECIPES)
    Prices.Record(101, nil, 100, W.now)
    Prices.Record(102, nil, 50, W.now)
    Prices.Record(9001, nil, 1000, W.now)
    local c = IMF.CraftingRecipe(1)
    done()
    T.eq(c.cost, 2 * 100 + 3 * 50, "cost")
    T.eq(c.sells, 1000, "sells")
    T.eq(c.profit, 950 - 350, "profit after the cut")
    T.eq(c.missing, 0, "nothing missing")
    T.eq(c.reagents, 2, "reagent kinds")
    T.eq(c.parts[1].from, "auction", "priced at the auction house")
end)

T.test("a merchant's price is used when it's cheaper", function()
    local done = Setup(RECIPES)
    Prices.Record(101, nil, 100, W.now)
    Prices.Record(102, nil, 50, W.now)
    _G.ImmersedForeverDB.merchantPrices[102] = 20
    _G.ImmersedForeverDB.merchantPrices[101] = 500   -- dearer than the auction: not used
    local c = IMF.CraftingRecipe(1)
    done()
    T.eq(c.cost, 2 * 100 + 3 * 20, "cost")
    T.eq(c.parts[1].from, "auction", "101 from the auction house")
    T.eq(c.parts[2].from, "merchant", "102 from a merchant")
end)

T.test("a recipe that makes several: the cost is per item", function()
    local done = Setup(RECIPES)
    Prices.Record(101, nil, 102, W.now)
    local c = IMF.CraftingRecipe(2)
    done()
    T.eq(c.made, 4, "made")
    T.eq(c.cost, 26, "102 / 4, rounded")
end)

T.test("a reagent without a price: a partial cost and no profit", function()
    local done = Setup(RECIPES)
    Prices.Record(101, nil, 100, W.now)
    Prices.Record(9003, nil, 1000, W.now)
    local c = IMF.CraftingRecipe(3)
    done()
    T.eq(c.missing, 1, "missing")
    T.eq(c.cost, 100, "what's known")
    T.eq(c.profit, nil, "no profit claimed")
end)

T.test("a recipe that makes no item has a cost but nothing to sell", function()
    local done = Setup(RECIPES)
    Prices.Record(101, nil, 100, W.now)
    local c = IMF.CraftingRecipe(4)
    done()
    T.eq(c.cost, 100, "cost")
    T.eq(c.sells, nil, "sells")
    T.eq(c.profit, nil, "profit")
end)

T.test("no recipe, or no reagent priced: nothing", function()
    local done = Setup(RECIPES)
    local none = IMF.CraftingRecipe(999)
    local unpriced = IMF.CraftingRecipe(1)
    done()
    T.eq(none, nil, "unknown recipe")
    T.eq(unpriced.cost, nil, "no cost when nothing is priced")
end)
