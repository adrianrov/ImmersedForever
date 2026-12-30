-- Signet's Crafting tab: what your professions can make, at today's prices.
-- Each recipe you know, with what its reagents cost (the cheaper of the
-- auction house and a merchant, as the core's crafting box in the
-- profession window works it out: IMF.CraftingRecipe), what it sells for,
-- and the profit after the auction house's 5% cut. What's selling comes
-- first (Trends.lua), the most profit of those on top; recipes with a
-- reagent or the item made not priced yet go last.
-- The recipes you know are read from the profession window as it opens
-- (one look in each profession's window is enough; kept per character),
-- and from the game's known spells. L3's filters can show every recipe of
-- your professions instead, the ones you don't know yet too.
-- On the pad (Signet's one layout):
--   A          a recipe: its reagents open beneath it (A again folds them);
--              a reagent: Buy... what's missing for the number you'll make
--   left/right how many to make (the reagents' counts follow)
--   X          the order: what's selling, profit, profit for each gold
--              spent, name
--   R3         check prices: what has none, then the top recipes' reagents
--              and products, each searched on the auction house
--   L3         filters, L2 / R2 the groups, View the tooltip, B back
local IMF = ImmersedForever
local SG = IMF.Signet
local M, P, Or = SG.Market, SG.Panel, SG.Orders
local Info, QualityColor, BagCounts, ItemKey = Or.Info, Or.QualityColor, Or.BagCounts, Or.ItemKey
local T = { name = "Crafting", budget = false, chips = false, tipKey = "craftingTooltip",
    keys = { left = true, right = true } }
SG.Crafting = T

IMF.RegisterDefaults({
    signet = {
        -- which: "known" (the recipes you know) or "all" (every recipe of
        -- your professions); group by profession; only those that profit;
        -- the ones not priced yet; order: "selling", "profit", "margin",
        -- "name"
        craftWhich = "known", craftGroup = false, craftProfitOnly = false, craftUnpriced = true,
        craftSort = "selling", craftKnown = {},
    },
})
-- (the recipes each character knows are data, not settings)
if IMF.Profiles and IMF.Profiles.KeepOut then IMF.Profiles.KeepOut("signet", { "craftKnown" }) end

local TAG = "crafting"
local CHECK_MAX = 40          -- items searched in one price check
local CHECK_TOP = 15          -- recipes whose reagents and product it checks
local FRESH = 10              -- seconds the list is kept before it's worked out again
local GREY = { 0.7, 0.7, 0.7 }
local GREEN = { 0.4, 1, 0.5 }
local RED = { 1, 0.45, 0.4 }
local WHITE = { 0.9, 0.9, 0.9 }
local GOLD = { 1, 0.82, 0.2 }
local TIMES = { 1, 2, 3, 4, 5, 10, 15, 20, 25, 50, 100 }
local function S() return IMF.DB("signet") end
local function Glyph(key, text) return IMF.Glyphs.Markup(key, text or 15) end
local function Tick() PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115) end
local function Recipes() return IMF.Data and IMF.Data.Recipes and IMF.Data.Recipes.recipes or {} end

local list = nil              -- { entries, at, sig }: worked out, kept FRESH seconds
local open = {}               -- spell -> true: its reagents shown
local times = {}              -- spell -> how many to make
local check = nil             -- { left, total, at }: the price check under way

local function Dirty() list = nil end
T.Dirty = Dirty

---------------------------------------------------------------------------
-- The recipes you know: read from the profession window, kept per character
---------------------------------------------------------------------------
local function CharKey()
    if IMF.Profiles and IMF.Profiles.CharKey then return IMF.Profiles.CharKey() end
    return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
end
local function Known()
    local s = S()
    s.craftKnown = s.craftKnown or {}
    local k = CharKey()
    s.craftKnown[k] = s.craftKnown[k] or {}
    return s.craftKnown[k]
end
T.Known = Known

-- (the skill line of the profession window that's open)
local function OpenLine()
    local ui = C_TradeSkillUI
    local skills = IMF.Data and IMF.Data.Recipes and IMF.Data.Recipes.skills or {}
    if ui and ui.GetBaseProfessionInfo then
        local ok, info = pcall(ui.GetBaseProfessionInfo)
        local id = ok and type(info) == "table" and rawget(info, "professionID")
        if IMF.Number(id) and skills[id] then return id end
    end
    if ui and ui.GetTradeSkillLine then
        local ok, id = pcall(ui.GetTradeSkillLine)
        if ok and IMF.Number(id) and skills[id] then return id end
    end
    return 0
end

-- (someone else's window, linked in chat, or a guild's: not your recipes)
local function NotMine(ui)
    for _, fn in ipairs({ "IsTradeSkillLinked", "IsTradeSkillGuild", "IsNPCCrafting" }) do
        if ui[fn] then
            local ok, yes = pcall(ui[fn])
            if ok and yes == true then return true end
        end
    end
    return false
end

function T.Learn()
    local ui = C_TradeSkillUI
    if not (ui and ui.GetAllRecipeIDs and ui.GetRecipeInfo) or NotMine(ui) then return 0 end
    local ok, ids = pcall(ui.GetAllRecipeIDs)
    if not ok or type(ids) ~= "table" then return 0 end
    local known, recipes, line, n = Known(), Recipes(), nil, 0
    for _, id in ipairs(ids) do
        local okI, info = pcall(ui.GetRecipeInfo, id)
        if IMF.Number(id) and okI and type(info) == "table" then
            local learned = rawget(info, "learned")
            if learned == true then
                if not recipes[id] then line = line or OpenLine() end
                known[id] = recipes[id] and recipes[id][1] or line
                n = n + 1
            elseif learned == false then
                known[id] = nil
            end
        end
    end
    Dirty()
    return n
end

-- The recipe spells to list: spell -> skill line
local function Spells()
    local mine = IMF.Game and IMF.Game.Professions and IMF.Game.Professions() or {}
    local any = next(mine) ~= nil
    local recipes, out = Recipes(), {}
    if S().craftWhich == "all" then
        for spell, row in pairs(recipes) do
            if mine[row[1]] and row[2] ~= 0 then out[spell] = row[1] end
        end
        return out
    end
    for spell, line in pairs(Known()) do
        -- (a profession dropped since: its recipes no longer listed)
        if not any or line == 0 or mine[line] then out[spell] = line end
    end
    -- (the game's known spells too, where it answers for recipes)
    if IsPlayerSpell then
        for spell, row in pairs(recipes) do
            if not out[spell] and mine[row[1]] and row[2] ~= 0 then
                local ok, yes = pcall(IsPlayerSpell, spell)
                if ok and yes == true then out[spell] = row[1] end
            end
        end
    end
    return out
end
T.Spells = Spells

---------------------------------------------------------------------------
-- The list
---------------------------------------------------------------------------
-- (how many it can make from what's in your bags)
local function CanMake(c, have)
    local n
    for _, part in ipairs(c.parts) do
        local can = math.floor((have[part.id] or 0) / math.max(1, part.count))
        n = n and math.min(n, can) or can
    end
    return n or 0
end

local function Signature()
    local s = S()
    return table.concat({ tostring(s.craftWhich), tostring(s.craftProfitOnly), tostring(s.craftUnpriced),
        tostring(s.craftSort) }, ":")
end

local function Better(a, b)
    local by = S().craftSort or "selling"
    if (a.c.profit ~= nil) ~= (b.c.profit ~= nil) then return a.c.profit ~= nil end
    if by == "selling" and a.c.profit and b.c.profit then
        -- (a loss is no use however fast it sells)
        if (a.c.profit > 0) ~= (b.c.profit > 0) then return a.c.profit > 0 end
        if a.market.rank ~= b.market.rank then return a.market.rank > b.market.rank end
    end
    if by ~= "name" and a.c.profit and b.c.profit then
        local va, vb = a.c.profit, b.c.profit
        if by == "margin" then va, vb = a.margin or -math.huge, b.margin or -math.huge end
        if va ~= vb then return va > vb end
    end
    if a.name ~= b.name then return a.name < b.name end
    return a.spell < b.spell
end

local function Build()
    local s = S()
    local have = BagCounts()
    local entries, makesSeen = {}, {}
    for spell, line in pairs(Spells()) do
        local ok, c = pcall(IMF.CraftingRecipe, spell)
        if ok and type(c) == "table" and c.makes then
            local info = Info(c.makes)
            local e = { spell = spell, line = line or c.line or 0, c = c, info = info,
                name = info and info.name or ("Item " .. c.makes), canMake = CanMake(c, have),
                market = SG.Trends.Of(c.makes, c.sells) }
            if c.profit and c.cost and c.cost > 0 then e.margin = c.profit / c.cost end
            local keep = true
            if s.craftProfitOnly and not (c.profit and c.profit > 0) then keep = false end
            if not s.craftUnpriced and not c.profit then keep = false end
            -- (two recipes making the same item, a rank each: the better kept)
            local twin = makesSeen[c.makes]
            if keep and twin then
                if Better(e, twin) then twin.drop = true else keep = false end
            end
            if keep then
                entries[#entries + 1] = e
                makesSeen[c.makes] = e
            end
        end
    end
    for i = #entries, 1, -1 do if entries[i].drop then table.remove(entries, i) end end
    table.sort(entries, Better)
    list = { entries = entries, at = GetTime(), sig = Signature(), have = have }
    return list
end

local function List()
    if not list or list.sig ~= Signature() or GetTime() - list.at > FRESH then Build() end
    return list
end
function T.Entries() return List().entries end

---------------------------------------------------------------------------
-- The rows
---------------------------------------------------------------------------
local function Times(spell) return times[spell] or 1 end

local function Signed(v)
    return (v >= 0 and "+" or "-") .. SG.Money(math.abs(v))
end

-- (the reagents you don't carry enough of, for the number you'll make)
function T.Missing(e)
    local out, have = {}, list and list.have or {}
    for _, part in ipairs(e.c.parts) do
        local need = part.count * Times(e.spell)
        if need > (have[part.id] or 0) then out[#out + 1] = { id = part.id, need = need } end
    end
    return out
end
local function AddMissing(e)
    local missing = T.Missing(e)
    for _, m in ipairs(missing) do
        local info = Info(m.id)
        SG.List.For("r" .. e.spell, e.name, m.id, m.need, info and info.name)
    end
    P.Banner("ok", ("On your shopping list: %d reagent%s for %d x %s."):format(#missing, #missing == 1 and "" or "s",
        Times(e.spell), e.name), 5)
end

local function RecipeRow(e)
    local c = e.c
    local made = c.made > 1 and (c.made % 1 == 0 and tostring(c.made) or ("%.1f"):format(c.made)) or nil
    local n = Times(e.spell)
    local profitText
    if c.profit then profitText = Signed(c.profit)
    elseif c.missing > 0 then profitText = ("%d not priced"):format(c.missing)
    else profitText = "no price" end
    return {
        kind = "item", id = "r" .. e.spell, entry = e, icon = e.info and e.info.icon, link = e.info and e.info.link,
        color = QualityColor(e.info and e.info.quality),
        text = e.name .. (made and (" |cffaaaaaax" .. made .. "|r") or ""),
        cols = {
            make = ("%s %d %s"):format("|cffaaaaaa<|r", n, "|cffaaaaaa>|r"),
            can = e.canMake > 0 and tostring(e.canMake) or "-",
            cost = c.cost and (SG.Money(c.cost) .. (c.missing > 0 and " +?" or "")) or "?",
            sells = c.sells and SG.Money(c.sells) or "?",
            profit = profitText, market = not e.market.tag and "-" or nil,
        },
        colColors = {
            profit = c.profit and (c.profit > 0 and GREEN or RED) or GREY,
            cost = c.missing > 0 and GREY or WHITE, sells = c.sells and WHITE or GREY, can = GREY,
            market = GREY,
        },
        right = c.profit and Signed(c.profit) or "", detail = e.market.why,
        market = e.market,
        sub = (IMF.Game.SkillName(e.line) or "") .. (made and ("  ·  makes " .. made) or ""),
    }
end

local function ReagentRow(e, part)
    local info = Info(part.id)
    local need = part.count * Times(e.spell)
    local have = (list and list.have or {})[part.id] or 0
    local short = math.max(0, need - have)
    return {
        kind = "item", id = "g" .. e.spell .. ":" .. part.id, entry = e, part = part, icon = info and info.icon,
        link = info and info.link, color = QualityColor(info and info.quality), dim = short == 0,
        text = "      " .. need .. " x " .. (info and info.name or ("Item " .. part.id)),
        cols = {
            make = short > 0 and ("buy " .. short) or "enough",
            can = tostring(have),
            cost = part.each and SG.Money(part.each * need) or "?",
            sells = part.each and (part.from == "merchant" and "merchant" or "auction") or "no price",
            profit = "",
        },
        colColors = { make = short > 0 and WHITE or GREEN, can = GREY, sells = GREY, cost = part.each and WHITE or GREY },
        right = part.each and SG.Money(part.each * need) or "",
    }
end

local function NoneNote()
    local mine = IMF.Game and IMF.Game.Professions and IMF.Game.Professions() or {}
    if next(mine) == nil then return "You have no crafting profession." end
    if S().craftWhich == "all" then return "Nothing your professions make is priced yet. R3 checks prices." end
    if next(Known()) == nil then
        return "Open each profession's window once so Signet learns your recipes (or L3: every recipe of your professions)."
    end
    return "None of your recipes fit the filters (L3)."
end

function T.Rows()
    local entries = List().entries
    local s = S()
    -- (the recipes you could buy, when there are any you don't know)
    local rows = SG.Recipes.Any() and P.PageRows(T) or {}
    local links = #rows
    local function Add(e)
        rows[#rows + 1] = RecipeRow(e)
        if open[e.spell] then
            for _, part in ipairs(e.c.parts) do rows[#rows + 1] = ReagentRow(e, part) end
            local short = #T.Missing(e)
            if short > 0 then
                rows[#rows + 1] = { kind = "item", id = "l" .. e.spell, entry = e, listAll = true, color = GOLD, cols = {},
                    text = short == 1 and "      Add what's missing to your shopping list"
                        or ("      Add all %d missing to your shopping list"):format(short) }
            end
        end
    end
    if s.craftGroup then
        local byLine, lines = {}, {}
        for _, e in ipairs(entries) do
            if not byLine[e.line] then byLine[e.line] = {}; lines[#lines + 1] = e.line end
            table.insert(byLine[e.line], e)
        end
        table.sort(lines, function(a, b)
            return (IMF.Game.SkillName(a) or "~") < (IMF.Game.SkillName(b) or "~")
        end)
        for _, line in ipairs(lines) do
            local rank = (IMF.Game.Professions() or {})[line]
            rows[#rows + 1] = { kind = "header", text = (IMF.Game.SkillName(line) or "Other") ..
                ("  |cffaaaaaa(%d)|r"):format(#byLine[line]), right = rank and rank > 1 and ("skill " .. rank) or nil }
            for _, e in ipairs(byLine[line]) do Add(e) end
        end
    else
        local priced, unpriced = {}, {}
        for _, e in ipairs(entries) do
            if e.c.profit then priced[#priced + 1] = e else unpriced[#unpriced + 1] = e end
        end
        if #priced > 0 and s.craftSort == "selling" then
            -- (L2 / R2 step from one to the next)
            local groups = { { "Selling now" }, { "For sale, not seen selling" }, { "Not trading lately" }, { "No profit at today's prices" } }
            for _, e in ipairs(priced) do table.insert(groups[e.c.profit <= 0 and 4 or 4 - e.market.rank], e) end
            local first = true
            for _, g in ipairs(groups) do
                if #g > 1 then
                    rows[#rows + 1] = { kind = "header", text = ("%s  |cffaaaaaa(%d)|r"):format(g[1], #g - 1),
                        right = first and SG.Trends.Hint() or nil }
                    first = false
                    for i = 2, #g do Add(g[i]) end
                end
            end
        elseif #priced > 0 then
            rows[#rows + 1] = { kind = "header", text = ("Best first  |cffaaaaaa(%d)|r"):format(#priced) }
            for _, e in ipairs(priced) do Add(e) end
        end
        if #unpriced > 0 then
            rows[#rows + 1] = { kind = "header", text = ("Not priced yet  |cffaaaaaa(%d)|r"):format(#unpriced),
                right = "R3 checks prices" }
            for _, e in ipairs(unpriced) do Add(e) end
        end
    end
    if #rows == links then rows[#rows + 1] = { kind = "note", text = NoneNote(), dim = true } end
    return rows
end

function T.Columns()
    return {
        { key = "name", title = "Makes" },
        { key = "make", title = "Make", width = 64, justify = "CENTER" },
        { key = "can", title = "Can make", shortTitle = "Have", width = 58, wide = true },
        { key = "cost", title = "Costs", width = 104, narrow = 90 },
        { key = "sells", title = "Sells for", shortTitle = "Sells", width = 96, narrow = 84 },
        { key = "profit", title = "Profit", width = 104, narrow = 90 },
        { key = "market", title = "Market", width = 96, justify = "LEFT", wide = true },
    }
end

local SORT_NAMES = { selling = "what's selling first", profit = "most profit first", margin = "most for each gold first", name = "by name" }
function T.Summary()
    local entries = List().entries
    local gain = 0
    for _, e in ipairs(entries) do if e.c.profit and e.c.profit > 0 then gain = gain + 1 end end
    return ("%d recipes · %d profit · %s   %s Filters"):format(#entries, gain, SORT_NAMES[S().craftSort or "selling"],
        Glyph("PADLSTICK", 13))
end

---------------------------------------------------------------------------
-- Checking prices: each item searched on the auction house (its lowest
-- price goes into the price book as the search comes back)
---------------------------------------------------------------------------
-- (what it searches: what has no price first, then the top recipes')
function T.ToCheck()
    local want, seen = {}, {}
    local function add(id)
        if id and not seen[id] and #want < CHECK_MAX then seen[id] = true; want[#want + 1] = id end
    end
    local entries = List().entries
    for _, e in ipairs(entries) do
        if not e.c.sells then add(e.c.makes) end
        for _, part in ipairs(e.c.parts) do if not part.each then add(part.id) end end
    end
    for i = 1, math.min(CHECK_TOP, #entries) do
        local e = entries[i]
        add(e.c.makes)
        for _, part in ipairs(e.c.parts) do if part.from ~= "merchant" then add(part.id) end end
    end
    return want
end

function T.Check()
    if not M.IsOpen() then return P.Banner("warn", "Open the auction house first.") end
    M.Clear("search", TAG)
    local want = T.ToCheck()
    if #want == 0 then return P.Banner("info", "Nothing to check: no recipes listed.") end
    local this = { left = #want, total = #want }
    check = this
    for _, id in ipairs(want) do
        local info = Info(id)
        local commodity = not info or (info.stack or 1) > 1
        M.Ask({ kind = "search", tag = TAG, key = ItemKey(id), commodity = commodity, cap = 20 }, function()
            if check ~= this then return end
            this.left = math.max(0, this.left - 1)
            if this.left == 0 then
                this.at = GetTime()
                Dirty()
                P.Banner("ok", ("Prices checked: %d items."):format(this.total), 4)
            elseif this.left % 5 == 0 then
                Dirty()
            end
            if P.Current() == T then P.Render() end
        end)
    end
    P.Banner("info", ("Checking %d prices..."):format(#want), 4)
end

---------------------------------------------------------------------------
-- Buying a reagent: what's missing for the number you'll make
---------------------------------------------------------------------------
local function BuyReagent(row)
    local e, part = row.entry, row.part
    if not M.IsOpen() then return P.Banner("warn", "Open the auction house first.") end
    local info = Info(part.id)
    local name = info and info.name or ("item " .. part.id)
    local need = part.count * Times(e.spell)
    local have = (list and list.have or {})[part.id] or 0
    local short = need - have
    if short <= 0 then return P.Banner("info", ("You have enough %s to make %d."):format(name, Times(e.spell))) end
    if part.from == "merchant" then
        return P.Banner("info", ("A merchant sells %s for %s: cheaper than here."):format(name, SG.Money(part.each)))
    end
    if not part.each then return P.Banner("warn", ("%s has no price yet: R3 checks prices."):format(name)) end
    SG.Consumables.OpenBuy({ itemID = part.id, key = ItemKey(part.id), name = name, icon = info and info.icon,
        quality = info and info.quality, link = info and info.link, commodity = not info or (info.stack or 1) > 1,
        unit = part.each, available = short, qty = short,
        qtyHint = ("what's missing to make %d"):format(Times(e.spell)), onBought = Dirty,
        recipe = { key = "r" .. e.spell, name = e.name, need = need } })
end
T.BuyReagent = BuyReagent

---------------------------------------------------------------------------
-- The pad
---------------------------------------------------------------------------
local SORTS = { "selling", "profit", "margin", "name" }
local function Step(listOf, cur, dir)
    local i = 1
    for n, v in ipairs(listOf) do if v == cur then i = n end end
    return listOf[(i - 1 + dir) % #listOf + 1]
end

function T.Filters()
    local s = S()
    local function yes(v) return v and "Yes" or "No" end
    return {
        { text = "Which recipes", value = s.craftWhich == "all" and "All of your professions'" or "The ones you know",
            Change = function() s.craftWhich = s.craftWhich == "all" and "known" or "all"; Dirty() end },
        { text = "Order", value = SORT_NAMES[s.craftSort or "selling"],
            Change = function(dir) s.craftSort = Step(SORTS, s.craftSort or "selling", dir); Dirty() end },
        { text = "Group by profession", value = yes(s.craftGroup),
            Change = function() s.craftGroup = not s.craftGroup end },
        { text = "Only the ones that make a profit", value = yes(s.craftProfitOnly),
            Change = function() s.craftProfitOnly = not s.craftProfitOnly; Dirty() end },
        { text = "Show the ones not priced yet", value = yes(s.craftUnpriced ~= false),
            Change = function() s.craftUnpriced = s.craftUnpriced == false; Dirty() end },
    }
end

function T.Act(row, action)
    if action == "R3" then return T.Check() end
    if action == "X" then
        local s = S()
        s.craftSort = Step(SORTS, s.craftSort or "selling", 1)
        Dirty()
        Tick()
        return P.Message("Order: " .. SORT_NAMES[s.craftSort])
    end
    local e = row and row.entry
    if not e then return end
    if action == "left" or action == "right" then
        local cur = Times(e.spell)
        local at = 1
        for i, n in ipairs(TIMES) do if n <= cur then at = i end end
        at = math.max(1, math.min(#TIMES, at + (action == "right" and 1 or -1)))
        times[e.spell] = TIMES[at]
        return Tick()
    end
    if action ~= "A" and action ~= "hold" then return end
    if row.listAll then return AddMissing(e) end
    if row.part then return BuyReagent(row) end
    open[e.spell] = not open[e.spell] or nil
    Tick()
end

function T.Shown() Dirty() end

function T.Busy()
    if check and check.left > 0 then return ("Checking prices: %d to go..."):format(check.left) end
end

function T.Status()
    if not (check and check.at) then return "" end
    local ago = GetTime() - check.at
    return "Prices checked " .. (ago < 60 and "just now" or (math.floor(ago / 60) .. " min ago"))
end

function T.Legend()
    local H = P.Hint
    local row = P.Focused()
    local out = {}
    if row and row.page then out[#out + 1] = H({ "PAD1" }, "Open", "A")
    elseif row and row.listAll then out[#out + 1] = H({ "PAD1" }, "Add to list", "A")
    elseif row and row.part then out[#out + 1] = H({ "PAD1" }, "Buy...", "A")
    elseif row and row.entry then out[#out + 1] = H({ "PAD1" }, open[row.entry.spell] and "Fold" or "Reagents", "A") end
    if row and row.entry then
        out[#out + 1] = H({ "PADDLEFT" }, "Amount", "left")
        out[#out + 1] = H({ "PADDRIGHT" }, "Amount", "right")
    end
    out[#out + 1] = H({ "PAD3" }, "Order", "X")
    out[#out + 1] = H({ "PADLSTICK" }, "Filters", "L3")
    out[#out + 1] = H({ "PADLTRIGGER" }, "Group", "groupPrev")
    out[#out + 1] = H({ "PADRTRIGGER" }, "Group", "groupNext")
    out[#out + 1] = H({ "PADBACK" }, "Tooltip", "BACK")
    out[#out + 1] = H({ "PADRSTICK" }, "Check prices", "R3")
    out[#out + 1] = H({ "PAD2" }, "Back", "B")
    return out
end

---------------------------------------------------------------------------
-- Events: the profession window (your recipes), bags and item names
---------------------------------------------------------------------------
local learnSoon, namesSoon = false, false
local ev = CreateFrame("Frame")
for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "NEW_RECIPE_LEARNED", "BAG_UPDATE_DELAYED",
    "GET_ITEM_INFO_RECEIVED", "AUCTION_HOUSE_CLOSED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
    if event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" or event == "NEW_RECIPE_LEARNED" then
        -- (the list fires often as it fills: read once it settles)
        if learnSoon then return end
        learnSoon = true
        C_Timer.After(1, function()
            learnSoon = false
            pcall(T.Learn)
        end)
        return
    end
    if event == "AUCTION_HOUSE_CLOSED" then check = nil end
    if P.Current() ~= T then return Dirty() end
    -- (names arrive by the dozen: worked out again once they've come)
    if event == "GET_ITEM_INFO_RECEIVED" then
        if namesSoon then return end
        namesSoon = true
        return C_Timer.After(0.5, function()
            namesSoon = false
            Dirty()
            if P.Current() == T and P.frame:IsShown() then P.Render() end
        end)
    end
    Dirty()
    if P.frame:IsShown() then P.Render() end
end)

P.Tab(T)
