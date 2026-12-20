-- Crafting cost and profit (as Auctionator shows them in the profession
-- window): on the recipe picked in the game's profession window, a box under
-- its reagents with the profit after the auction house's 5% cut, what it
-- costs to make and what it sells for; the mouse over it lists each reagent.
-- Reagents are priced at their usual or lowest auction price, or what a
-- merchant asks (remembered at every merchant you visit), the cheaper.
-- Nothing goes into the game's frames: our box is a child of the recipe form,
-- placed under its reagents, and only reads what the form says.
--   IMF.CraftingRecipe(spell) -> { cost, sells, profit, made, missing, reagents, parts }
--   IMF.Crafting(itemID)      -> the same, for the recipe that makes the item
--   IMF.ReagentPrice(itemID)  -> each, "auction" | "merchant" (the cheaper)
-- Settings (tooltipPrices): window (the box, on by default); crafting, the
-- same sums in item tooltips: "off" (default), "mine", "all".
local IMF = ImmersedForever
local Prices = IMF.Prices
-- (Forever has no global GetItemInfo, only C_Item's: an error each time the
-- mouse went over the box. Name and link, or nil while it loads.)
local function ItemNameLink(id)
    local get = C_Item and C_Item.GetItemInfo or _G.GetItemInfo
    if not (get and id) then return nil end
    local ok, name, link = pcall(get, id)
    if not ok then return nil end
    return name, link
end

---------------------------------------------------------------------------
-- What a merchant asks: kept as you visit them (gold only, no tokens)
---------------------------------------------------------------------------
local function Merchants()
    local db = _G.ImmersedForeverDB
    if not db then return {} end
    db.merchantPrices = db.merchantPrices or {}
    return db.merchantPrices
end
local function ReadMerchant()
    if not (GetMerchantNumItems and GetMerchantItemInfo) then return end
    local ok, n = pcall(GetMerchantNumItems)
    if not ok or not IMF.Number(n) then return end
    local book = Merchants()
    for i = 1, n do
        local okI, _, _, price, quantity, _, _, _, extended = pcall(GetMerchantItemInfo, i)
        local okL, link = pcall(GetMerchantItemLink, i)
        local id = okL and type(link) == "string" and tonumber(link:match("item:(%d+)"))
        if okI and id and IMF.Number(price) and price > 0 and not extended then
            book[id] = math.floor(price / math.max(1, IMF.Number(quantity) and quantity or 1) + 0.5)
        end
    end
end
function IMF.MerchantPrice(id) return Merchants()[id] end

---------------------------------------------------------------------------
-- The sums
---------------------------------------------------------------------------
local function LinkOf(id)
    local _, link = ItemNameLink(id)
    return link
end
local function AuctionEach(id)
    local each = Prices.Usual(id) or Prices.Get(id)
    if each then return each end
    local from = IMF.Use("prices")
    local link = LinkOf(id)
    if link and from and from.key ~= "own" and from.key ~= "vendor" then
        local ok, v = pcall(from.Auction, link)
        if ok and IMF.Number(v) and v > 0 then return v end
    end
    return nil
end
-- (a reagent: the cheaper of the auction house and a merchant; where from)
local function ReagentEach(id)
    local ah, shop = AuctionEach(id), IMF.MerchantPrice(id)
    if ah and shop then
        if shop <= ah then return shop, "merchant" end
        return ah, "auction"
    end
    if shop then return shop, "merchant" end
    if ah then return ah, "auction" end
    return nil
end
IMF.ReagentPrice = ReagentEach

-- The recipe as the game says it (live), else as our recipe tables have it
local function Recipe(spell)
    local ui = C_TradeSkillUI
    if ui and ui.GetRecipeSchematic then
        local ok, sch = pcall(ui.GetRecipeSchematic, spell, false)
        if ok and type(sch) == "table" and type(sch.reagentSlotSchematics) == "table" then
            local r = { makes = sch.outputItemID, reagents = {} }
            local lo, hi = sch.quantityMin, sch.quantityMax
            r.made = (IMF.Number(lo) and IMF.Number(hi) and (lo + hi) / 2) or 1
            for _, slot in ipairs(sch.reagentSlotSchematics) do
                -- (the required reagents only: not optional or finishing ones)
                local basic = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
                local need = slot.required ~= false and (basic == nil or slot.reagentType == nil or slot.reagentType == basic)
                local first = slot.reagents and slot.reagents[1]
                if need and first and IMF.Number(first.itemID) then
                    r.reagents[#r.reagents + 1] = { id = first.itemID, count = slot.quantityRequired or 1 }
                end
            end
            if #r.reagents > 0 then return r end
        end
    end
    local data = IMF.Data and IMF.Data.Recipes
    local row = data and data.recipes and data.recipes[spell]
    if not row then return nil end
    local r = { makes = row[2] ~= 0 and row[2] or nil, made = math.max(1, row[3] or 1), reagents = {} }
    for i = 5, #row, 2 do r.reagents[#r.reagents + 1] = { id = row[i], count = row[i + 1] or 1 } end
    r.line = row[1]
    return r
end

function IMF.CraftingRecipe(spell)
    local r = Recipe(spell)
    if not r or #r.reagents == 0 then return nil end
    local cost, missing = 0, 0
    local out = { made = math.max(1, r.made or 1), reagents = #r.reagents, parts = {}, makes = r.makes, line = r.line }
    for _, g in ipairs(r.reagents) do
        local each, from = ReagentEach(g.id)
        out.parts[#out.parts + 1] = { id = g.id, count = g.count, each = each, from = from }
        if each then cost = cost + each * g.count else missing = missing + 1 end
    end
    out.missing = missing
    if missing < out.reagents then out.cost = math.floor(cost / out.made + 0.5) end
    out.sells = r.makes and AuctionEach(r.makes) or nil
    if out.cost and out.sells and missing == 0 then out.profit = math.floor(out.sells * 0.95) - out.cost end
    return out
end

function IMF.Crafting(itemID)
    local data = IMF.Data and IMF.Data.Recipes
    local index = IMF.Game and IMF.Game.RecipeIndex and IMF.Game.RecipeIndex()
    local spell = index and index.makes[itemID]
    if not spell then return nil end
    local c = IMF.CraftingRecipe(spell)
    if c then c.line = c.line or (data.recipes[spell] or {})[1] end
    return c
end

local function Signed(v)
    return (v >= 0 and "|cff59ff73+" or "|cffff5959-") .. IMF.Money(math.abs(v)) .. "|r"
end

---------------------------------------------------------------------------
-- The profession window: a box under the recipe's reagents
---------------------------------------------------------------------------
local box, shownSpell, wait = nil, nil, 0
local function Form()
    local page = _G.ProfessionsFrame and _G.ProfessionsFrame.CraftingPage
    return page and page.SchematicForm
end
local function FormSpell(form)
    if not (form and form.IsVisible and form:IsVisible() and form.GetRecipeInfo) then return nil end
    local ok, info = pcall(form.GetRecipeInfo, form)
    return ok and type(info) == "table" and info.recipeID or nil
end
local function Visible(f) return type(f) == "table" and f.IsShown and f:IsShown() and f or nil end

local function Place(form)
    box:ClearAllPoints()
    local under = Visible(form.OptionalReagents) or Visible(form.Reagents)
    if under then
        box:SetPoint("TOPLEFT", under, "BOTTOMLEFT", 0, -10)
    else
        box:SetPoint("BOTTOMLEFT", form, "BOTTOMLEFT", 20, 40)
    end
end

local function Fill(spell)
    local c = IMF.CraftingRecipe(spell)
    box.data = c
    if not c then box:Hide() return end
    if c.profit then
        box.top:SetText("Profit  " .. Signed(c.profit))
    elseif c.missing > 0 then
        box.top:SetText(("Profit  |cffaaaaaanot known: %d of %d reagents not priced|r"):format(c.missing, c.reagents))
    else
        box.top:SetText("Profit  |cffaaaaaanot known: no auction price for what it makes|r")
    end
    local parts = {}
    parts[#parts + 1] = "Costs " .. (c.cost and (IMF.Money(c.cost) .. (c.missing > 0 and " + ?" or "")) or "?") .. " to make"
    parts[#parts + 1] = "sells for " .. (c.sells and IMF.Money(c.sells) or "?")
    if c.made > 1 then parts[#parts + 1] = ("makes %s"):format(c.made % 1 == 0 and tostring(c.made) or ("%.1f"):format(c.made)) end
    box.bottom:SetText(table.concat(parts, "  ·  "))
    box:SetSize(math.max(box.top:GetStringWidth(), box.bottom:GetStringWidth()) + 16, 42)
    box:Show()
end

local function Tip(self)
    local c = self.data
    if not c then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Immersed Forever: crafting")
    for _, part in ipairs(c.parts) do
        local name = ItemNameLink(part.id) or ("item " .. part.id)
        local right = part.each and (IMF.Money(part.each * part.count) .. "  |cffaaaaaa" ..
            (part.from == "merchant" and "merchant" or "auction") .. "|r") or "|cffaaaaaano price yet|r"
        GameTooltip:AddDoubleLine(part.count .. " x " .. name, right, 1, 1, 1, 1, 1, 1)
    end
    if c.made > 1 then GameTooltip:AddLine("Shared over the " .. c.made .. " it makes.", 0.7, 0.7, 0.7) end
    if c.sells then
        GameTooltip:AddDoubleLine("Sells for", IMF.Money(c.sells), 1, 0.82, 0, 1, 1, 1)
        GameTooltip:AddDoubleLine("After the 5% cut", IMF.Money(math.floor(c.sells * 0.95)), 1, 0.82, 0, 1, 1, 1)
    end
    GameTooltip:Show()
end

local function Build(form)
    box = CreateFrame("Frame", nil, form, "BackdropTemplate")
    box:SetFrameLevel(form:GetFrameLevel() + 10)
    if box.SetBackdrop then
        box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        box:SetBackdropColor(0, 0, 0, 0.55)
        box:SetBackdropBorderColor(1, 0.82, 0, 0.35)
    end
    box.top = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    box.top:SetPoint("TOPLEFT", 8, -7)
    box.bottom = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    box.bottom:SetPoint("TOPLEFT", box.top, "BOTTOMLEFT", 0, -4)
    box:EnableMouse(true)
    box:SetScript("OnEnter", Tip)
    box:SetScript("OnLeave", function(self) if GameTooltip:GetOwner() == self then GameTooltip:Hide() end end)
    box:Hide()
end

-- (a light watch: the recipe picked, every fifth of a second, while the
-- profession window is open; prices may come in later, so it refills often)
local watch = CreateFrame("Frame")
local refill = 0
watch:SetScript("OnUpdate", function(_, elapsed)
    wait = wait - elapsed
    if wait > 0 then return end
    wait = 0.2
    local form = Form()
    local spell = IMF.DB("tooltipPrices").window ~= false and FormSpell(form)
    if not spell then
        if box then box:Hide() end
        shownSpell = nil
        return
    end
    if not box then Build(form) end
    refill = refill - 0.2
    if spell ~= shownSpell or refill <= 0 then
        shownSpell, refill = spell, 3
        Fill(spell)
    end
    if box:IsShown() then Place(form) end
end)
IMF.CraftingWatch = watch
function IMF.CraftingBox() return box end

---------------------------------------------------------------------------
-- The same in item tooltips (optional: off by default)
---------------------------------------------------------------------------
function IMF.CraftLines(tooltip)
    local mode = IMF.DB("tooltipPrices").crafting
    if mode == nil or mode == false or mode == "off" or IMF.InCombat() then return end
    if tooltip ~= GameTooltip and tooltip ~= _G.ItemRefTooltip then return end
    local ok, _, link = pcall(tooltip.GetItem, tooltip)
    if not ok or type(link) ~= "string" or IMF.Secret(link) then return end
    local id = Prices.Parse(link)
    local index = id and IMF.Game and IMF.Game.RecipeIndex and IMF.Game.RecipeIndex()
    if not index then return end
    -- (a recipe: what it teaches)
    local taught, product = index.teaches[id], id
    local recipes = IMF.Data.Recipes.recipes
    if taught and recipes[taught] and recipes[taught][2] ~= 0 then product = recipes[taught][2] end
    local c = IMF.Crafting(product)
    if not c or not (c.cost or c.sells) then return end
    if mode ~= "all" then
        local mine = IMF.Game.Professions and IMF.Game.Professions() or {}
        if not mine[c.line] then return end
    end
    local title = IMF.Game.SkillName(c.line) or "Crafting"
    if product ~= id then
        local name = ItemNameLink(product)
        title = title .. (name and (": " .. name) or "")
    end
    tooltip:AddLine(title .. (c.made > 1 and ("  |cffaaaaaa(makes " .. c.made .. ")|r") or ""), 0.55, 0.8, 1)
    tooltip:AddDoubleLine("Costs to make", c.cost and (IMF.Money(c.cost) .. (c.missing > 0 and " |cffaaaaaa+ ?|r" or ""))
        or "|cffaaaaaanot known yet|r", 1, 0.82, 0, 1, 1, 1)
    if c.sells then tooltip:AddDoubleLine("Sells for", IMF.Money(c.sells), 1, 0.82, 0, 1, 1, 1) end
    if c.profit then
        tooltip:AddDoubleLine("Profit", Signed(c.profit), 1, 0.82, 0, 1, 1, 1)
    elseif c.missing > 0 then
        tooltip:AddLine(("%d of %d reagents not priced yet"):format(c.missing, c.reagents), 0.6, 0.6, 0.6)
    end
    tooltip:Show()
end

IMF.OnLogin(function()
    -- (1.11.0 had them in tooltips by default: they belong in the profession window)
    local db = IMF.DB("tooltipPrices")
    if db and not db.craft111 then db.crafting = "off"; db.craft111 = true end
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("MERCHANT_SHOW")
    ev:RegisterEvent("MERCHANT_UPDATE")
    ev:SetScript("OnEvent", function() pcall(ReadMerchant) end)
end)
