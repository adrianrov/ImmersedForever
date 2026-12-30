-- Signet's "Recipes worth buying", a page of Crafting: the recipes of your
-- professions you don't know yet that are for sale (on the auction house, or
-- from a merchant you've visited), and how many times you'd make and sell
-- the item before the recipe has paid for itself. The ones whose item is
-- selling first (Trends.lua), the quickest of those on top.
-- What it earns is Crafting's sum: the item's usual price less the 5% cut
-- and its reagents.
-- On the pad (Signet's one layout):
--   A          Buy... the recipe (Y there: onto the shopping list)
--   X          the order: what sells, pays for itself soonest, most profit,
--              cheapest
--   R3         look for recipes again, and price what isn't
--   L3         filters, L2 / R2 the groups, View the tooltip, B back
local IMF = ImmersedForever
local SG = IMF.Signet
local M, P, Or = SG.Market, SG.Panel, SG.Orders
local T = { name = "Recipes", title = "Recipes worth buying", under = "Crafting", budget = false, chips = false,
    tipKey = "recipesTooltip" }
SG.Recipes = T

IMF.RegisterDefaults({
    signet = {
        -- order: "selling" (what sells, the soonest paid off first), "soon"
        -- (pays for itself soonest), "profit", "price"; later: the ones your
        -- skill is too low for yet
        recipeSort = "selling", recipeLater = true,
    },
})

local TAG = "recipes"
local CHECK_MAX = 40          -- items searched in one price check
local LOOK = 600              -- seconds a look for recipes is trusted
local FRESH = 10
local GREY = { 0.7, 0.7, 0.7 }
local GREEN = { 0.4, 1, 0.5 }
local WHITE = { 0.9, 0.9, 0.9 }
local ORANGE = { 1, 0.6, 0.3 }
local look = nil              -- { at, done, full, price = { [itemID] = lowest } }
local check = nil             -- { left }: reagents and products being priced
local list = nil
local waiting = {}            -- itemID -> true: listed, and the game is still loading it
local function S() return IMF.DB("signet") end
local function Dirty() list = nil end
T.Dirty = Dirty

local function Mine() return IMF.Game and IMF.Game.Professions and IMF.Game.Professions() or {} end

-- (every recipe of your professions that an item teaches and you don't know)
local function Unknown()
    local mine, known, out = Mine(), SG.Crafting.Known(), {}
    if next(mine) == nil then return out end
    for spell, row in pairs(IMF.Data and IMF.Data.Recipes and IMF.Data.Recipes.recipes or {}) do
        if mine[row[1]] and (row[4] or 0) ~= 0 and row[2] ~= 0 and not known[spell] then
            local ok, yes = false, false
            if IsPlayerSpell then ok, yes = pcall(IsPlayerSpell, spell) end
            if not (ok and yes == true) then out[#out + 1] = { spell = spell, line = row[1], id = row[4] } end
        end
    end
    return out
end
function T.Any() return #Unknown() > 0 end

-- (an item's name and icon, or what's known of it until the game has loaded
-- it: the list is drawn again once it has)
local function Info(id)
    local info = Or.Info(id)
    waiting[id] = not info or nil
    return info or Or.Early(id)
end

-- What the recipe's own tooltip says: the skill it takes, and whether you
-- know it (what the profession window hasn't told Signet yet)
local function Asks(id)
    local lines = IMF.Items.TipLines and IMF.Items.TipLines(id) or {}
    local need, known
    local already = type(ITEM_SPELL_KNOWN) == "string" and ITEM_SPELL_KNOWN or "Already known"
    for _, text in ipairs(lines) do
        if type(text) == "string" then
            if text == already then known = true end
            need = need or tonumber(text:match("^[^:]+%((%d+)%)$") or "")
        end
    end
    return need, known
end

-- (what the recipe costs, the cheaper; where from)
local function PriceOf(id)
    local ah
    if look and look.done then
        ah = look.price[id]
        -- (not every page came: what was seen lately still counts)
        if not ah and not look.full then ah = IMF.Prices.Get(id) end
    else
        ah = IMF.Prices.Get(id)
    end
    local shop = IMF.MerchantPrice and IMF.MerchantPrice(id)
    if shop and (not ah or shop <= ah) then return shop, "merchant" end
    return ah, "auction"
end

local function Better(a, b)
    local by = S().recipeSort or "selling"
    if by == "selling" and a.market.rank ~= b.market.rank then return a.market.rank > b.market.rank end
    local va, vb = a.crafts or math.huge, b.crafts or math.huge
    if by == "profit" then va, vb = -(a.profit or 0), -(b.profit or 0) elseif by == "price" then va, vb = a.price, b.price end
    if va ~= vb then return va < vb end
    if a.price ~= b.price then return a.price < b.price end
    return a.spell < b.spell
end

-- The list: now (you could learn it today), quiet (so too, but what it
-- makes isn't trading), later (skill too low),
-- unpriced (its sums miss a price); losing: how many wouldn't earn anything
local function Build()
    local mine = Mine()
    wipe(waiting)
    list = { now = {}, quiet = {}, later = {}, unpriced = {}, losing = 0, at = GetTime(), sort = S().recipeSort }
    for _, r in ipairs(Unknown()) do
        local price, from = PriceOf(r.id)
        local need, known
        if price then need, known = Asks(r.id) end
        if price and not known then
            local ok, c = pcall(IMF.CraftingRecipe, r.spell)
            c = ok and type(c) == "table" and c or nil
            local info = Info(r.id)
            local e = { spell = r.spell, line = r.line, id = r.id, price = price, from = from, c = c, need = need,
                info = info, name = info.name or ("Recipe " .. r.id) }
            if c and c.profit then
                e.profit = c.profit * c.made
                if e.profit > 0 then e.crafts = math.max(1, math.ceil(price / e.profit)) end
            end
            e.market = SG.Trends.Of(c and c.makes, c and c.sells)
            local rank = mine[r.line]
            if c and not c.profit then table.insert(list.unpriced, e)
            elseif not e.crafts then list.losing = list.losing + 1
            -- (a rank of 1: the game hasn't said yours, so no guess)
            elseif need and rank and rank > 1 and need > rank then table.insert(list.later, e)
            else table.insert(list.now, e) end
        end
    end
    for _, k in ipairs({ "now", "later", "unpriced" }) do table.sort(list[k], Better) end
    -- (what isn't trading, apart: it may take long to pay off)
    if S().recipeSort == "selling" then
        for i = #list.now, 1, -1 do
            if list.now[i].market.rank == 1 then table.insert(list.quiet, 1, table.remove(list.now, i)) end
        end
    end
    return list
end
function T.List()
    if not list or list.sort ~= S().recipeSort or GetTime() - list.at > FRESH then Build() end
    return list
end

local function Row(e, group)
    local rank = Mine()[e.line]
    local low = group == "later"
    local makes = e.c and e.c.makes and Info(e.c.makes)
    local days = e.c and e.c.makes and select(2, IMF.Prices.Usual(e.c.makes)) or 0
    return {
        kind = "item", id = "k" .. e.spell, recipe = e, icon = e.info.icon, link = e.info.link,
        color = Or.QualityColor(e.info.quality), dim = low, text = e.name,
        cols = {
            skill = e.need and tostring(e.need) or "?", price = SG.Money(e.price) .. (e.from == "merchant" and " *" or ""),
            profit = e.profit and ("+" .. SG.Money(e.profit)) or "?",
            pays = e.crafts and (e.crafts == 1 and "1 sale" or (e.crafts .. " sales")) or "?",
            market = not e.market.tag and "-" or nil,
        },
        colColors = { skill = low and ORANGE or GREY, price = WHITE, profit = e.profit and GREEN or GREY, pays = WHITE,
            market = GREY },
        market = e.market,
        right = SG.Money(e.price),
        detail = ("%s%s%s%s%s"):format(IMF.Game.SkillName(e.line) or "",
            low and (" %d, yours is %d"):format(e.need, rank) or "",
            makes and makes.name and ("  ·  makes " .. makes.name) or "",
            days > 0 and ("  ·  its price rests on %d day%s"):format(days, days == 1 and "" or "s") or "",
            e.market.why and ("  ·  " .. e.market.why) or ""),
    }
end

function T.Rows()
    local l, rows = T.List(), {}
    local function Add(key, title, right)
        if #l[key] == 0 then return end
        rows[#rows + 1] = { kind = "header", text = ("%s  |cffaaaaaa(%d)|r"):format(title, #l[key]), right = right }
        for _, e in ipairs(l[key]) do rows[#rows + 1] = Row(e, key) end
    end
    Add("now", "These would pay for themselves", "* from a merchant")
    Add("quiet", "These would too, but the item isn't trading lately")
    if S().recipeLater ~= false then Add("later", "Once your skill is higher") end
    Add("unpriced", "Can't tell yet", "R3 prices their reagents")
    if #rows == 0 then
        rows[1] = { kind = "note", dim = true, text = next(Mine()) == nil and "You have no crafting profession."
            or l.losing > 0 and ("%d for sale, none would earn anything at today's prices."):format(l.losing)
            or "None for sale that you don't know. R3 looks again." }
    end
    return rows
end

function T.Columns()
    return {
        { key = "name", title = "Recipe" },
        { key = "skill", title = "Skill", width = 50, wide = true },
        { key = "price", title = "Costs", width = 110, narrow = 92 },
        { key = "profit", title = "Profit each time", shortTitle = "Profit", width = 116, narrow = 92 },
        { key = "pays", title = "Pays off after", shortTitle = "Pays off", width = 100, narrow = 72 },
        { key = "market", title = "Market", width = 96, justify = "LEFT", wide = true },
    }
end

local SORTS = { "selling", "soon", "profit", "price" }
local SORT_NAMES = { selling = "what sells first", soon = "pays for itself soonest", profit = "most profit first", price = "cheapest first" }
function T.Summary() return SORT_NAMES[S().recipeSort or "selling"] end

-- (its line on Crafting)
function T.Blurb()
    local n = #T.List().now
    if n == 0 then return "Look for some" end
    return n == 1 and "1 would pay for itself" or (n .. " would pay for themselves")
end

---------------------------------------------------------------------------
-- Looking: every recipe on the auction house in one search, then (R3) what
-- the sums miss
---------------------------------------------------------------------------
function T.Look(done)
    M.Clear("browse", TAG)
    look = { at = GetTime(), done = false, price = look and look.price or {} }
    local this = look
    local E = Enum and Enum.ItemClass
    local class = E and IMF.Number(E.Recipe) and E.Recipe or 9
    M.Ask({ kind = "browse", tag = TAG, cap = 2000, query = { searchString = "",
        sorts = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } }, filters = {},
        itemClassFilters = { { classID = class } } } }, function(results)
        if look ~= this then return end
        this.price = {}
        for _, r in ipairs(results) do
            local id = r.key.itemID
            if r.price > 0 and (not this.price[id] or r.price < this.price[id]) then this.price[id] = r.price end
        end
        -- (no answer at all isn't "none for sale", nor is stopping at a
        -- page's end: the price book's answer counts then)
        this.done, this.full = true, #results > 0 and #results % 500 ~= 0
        Dirty()
        if done then done() end
        if P.Current() == T then P.Render() end
    end)
end

function T.ToCheck()
    local want, seen = {}, {}
    local function add(id)
        if id and not seen[id] and #want < CHECK_MAX then seen[id] = true; want[#want + 1] = id end
    end
    local l = T.List()
    for _, e in ipairs(l.unpriced) do
        if not e.c.sells then add(e.c.makes) end
        for _, part in ipairs(e.c.parts) do if not part.each then add(part.id) end end
    end
    for _, k in ipairs({ "now", "quiet" }) do
        for _, e in ipairs(l[k]) do add(e.c.makes) end
    end
    return want
end

function T.Check()
    if not M.IsOpen() then return P.Banner("warn", "Open the auction house first.") end
    M.Clear("search", TAG)
    check = nil
    T.Look(function()
        local want = T.ToCheck()
        local this = { left = #want }
        check = this
        for _, id in ipairs(want) do
            M.Ask({ kind = "search", tag = TAG, key = Or.ItemKey(id), commodity = Or.Commodity(id, Or.Info(id)), cap = 20 }, function()
                if check ~= this then return end
                this.left = this.left - 1
                if this.left % 5 == 0 then Dirty() end
                if P.Current() == T then P.Render() end
            end)
        end
    end)
end

---------------------------------------------------------------------------
-- The pad
---------------------------------------------------------------------------
local function NextSort(dir)
    local at = 1
    for i, v in ipairs(SORTS) do if v == S().recipeSort then at = i end end
    S().recipeSort = SORTS[(at - 1 + dir) % #SORTS + 1]
end

function T.Filters()
    return {
        { text = "Order", value = SORT_NAMES[S().recipeSort or "selling"], Change = NextSort },
        { text = "Show the ones above your skill", value = S().recipeLater ~= false and "Yes" or "No",
            Change = function() S().recipeLater = S().recipeLater == false end },
    }
end

function T.Act(row, action)
    if action == "R3" then return T.Check() end
    if action == "X" then
        NextSort(1)
        return P.Message("Order: " .. SORT_NAMES[S().recipeSort])
    end
    local e = row and row.recipe
    if not e or (action ~= "A" and action ~= "hold") then return end
    if e.from == "merchant" then
        return P.Banner("info", ("A merchant sells it for %s: one you've visited."):format(SG.Money(e.price)))
    end
    if not M.IsOpen() then return P.Banner("warn", "Open the auction house first.") end
    Or.Buy({ id = e.id, qty = 1, each = e.price, name = e.name, why = e.crafts
        and ("pays for itself after %d sale%s"):format(e.crafts, e.crafts == 1 and "" or "s") or "not known if it pays off",
        bought = function()
            if look then look.price[e.id] = nil end
            Dirty()
        end })
end

function T.Shown()
    Dirty()
    if M.IsOpen() and T.Any() and (not look or GetTime() - look.at > LOOK) then T.Look() end
end

function T.Busy()
    if look and not look.done and M.IsOpen() then return "Looking for recipes for sale..." end
    if check and check.left > 0 then return ("Checking prices: %d to go..."):format(check.left) end
end

function T.Status()
    if not (look and look.done) then return "" end
    local ago = GetTime() - look.at
    return "Looked " .. (ago < 60 and "just now" or (math.floor(ago / 60) .. " min ago"))
end

function T.Legend()
    local H = P.Hint
    local row = P.Focused()
    local out = {}
    if row and row.recipe and row.recipe.from ~= "merchant" then out[1] = H({ "PAD1" }, "Buy...", "A") end
    out[#out + 1] = H({ "PAD3" }, "Order", "X")
    out[#out + 1] = H({ "PADLSTICK" }, "Filters", "L3")
    out[#out + 1] = H({ "PADLTRIGGER" }, "Group", "groupPrev")
    out[#out + 1] = H({ "PADRTRIGGER" }, "Group", "groupNext")
    out[#out + 1] = H({ "PADBACK" }, "Tooltip", "BACK")
    out[#out + 1] = H({ "PADRSTICK" }, "Look again", "R3")
    out[#out + 1] = H({ "PAD2" }, "Back", "B")
    return out
end

local namesSoon = false
local ev = CreateFrame("Frame")
for _, e in ipairs({ "NEW_RECIPE_LEARNED", "AUCTION_HOUSE_CLOSED", "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, id, ok)
    if event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
        -- (only for what's listed without its name, and only once it's there:
        -- asking again for one the game can't load would never end)
        if not waiting[id] or ok == false or namesSoon then return end
        namesSoon = true
        -- (they come by the dozen: drawn again once, a little later)
        return C_Timer.After(0.3, function()
            namesSoon = false
            Dirty()
            if P.Current() == T and P.frame:IsShown() then P.Render() end
        end)
    end
    if event == "AUCTION_HOUSE_CLOSED" then look, check = nil, nil end
    Dirty()
end)

P.Tab(T)
