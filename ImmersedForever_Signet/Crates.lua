-- Signet's Crates tab: Waylaid Crates (Merchant's Favor) at today's prices.
-- A Waylaid Crate drops from monsters from level 10; filled with any one of
-- the bundles on its label, it becomes a sealed crate the camp's quartermaster
-- takes for Merchant's Favor (Marcy Baker at Three Corners in Redridge for
-- the Alliance, Dokimi west of the Crossroads for the Horde). Empty crates
-- aren't bound: they sell on the auction house.
-- For each crate: what it costs you to fill one (the crate, unless you carry
-- one, and its cheapest bundle, less what you carry), the Favor it gives and
-- the gold each Favor costs, the cheapest first. Crates you carry come first.
-- On the pad (Signet's one layout):
--   A          a crate: its bundles open beneath it (A again folds them);
--              "Buy all": the crate and the cheapest bundle, one after another;
--              a bundle: Buy... what's missing of it
--   left/right how many crates to fill (what's needed follows)
--   X          the order: gold a Favor, least to pay, name
--   R3         check prices: the crates, then each bundle's material
--   L3         filters, L2 / R2 the groups, View the tooltip, B back
-- The crates' item ids aren't in our tables: they're learned by name, from
-- your bags and from the auction house's answers (kept for every character).
local IMF = ImmersedForever
local SG = IMF.Signet
local M, P = SG.Market, SG.Panel
local T = { name = "Crates", budget = false, chips = false, tipKey = "cratesTooltip",
    keys = { left = true, right = true } }
SG.Crates = T

IMF.RegisterDefaults({
    signet = {
        -- order: "favor" (gold a Favor), "pay" (least to pay), "name";
        -- carry: what you carry counts as "free" (already yours) or "price";
        -- level: only the crates your level can fill; kind: "all", "raw",
        -- "made"; unpriced: list the ones not priced yet
        crateSort = "favor", crateCarry = "free", crateLevel = true, crateKind = "all", crateUnpriced = true,
        crateIDs = {},
    },
})
-- (the crates' item ids, learned: data, not settings)
if IMF.Profiles and IMF.Profiles.KeepOut then IMF.Profiles.KeepOut("signet", { "crateIDs" }) end

local TAG = "crates"
local CHECK_MAX = 60          -- materials searched in one price check
local FRESH = 10              -- seconds the list is kept before it's worked out again
local GREY = { 0.7, 0.7, 0.7 }
local GREEN = { 0.4, 1, 0.5 }
local WHITE = { 0.9, 0.9, 0.9 }
local GOLD = { 1, 0.82, 0.2 }
local TIMES = { 1, 2, 3, 4, 5, 10, 15, 20 }
local function S() return IMF.DB("signet") end
local function Glyph(key, size) return IMF.Glyphs.Markup(key, size or 20) end
local function Tick() PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115) end

---------------------------------------------------------------------------
-- The crates: what each takes (any one bundle) and gives
-- (from the guides for WoW Forever, December 2026: zockify.com/forever,
-- timesaver.gg, bald.gg; the item ids are the game's for these materials)
---------------------------------------------------------------------------
local TIERS = {
    { name = "Apprentice", level = 10, favor = 5 },
    { name = "Journeyman", level = 10, favor = 10 },
    { name = "Expert", level = 20, favor = 15 },
    { name = "Artisan", level = 35, favor = 20 },
}
-- (made: a crate of crafted goods, twice the Favor)
local function C(tier, label, made, bundles)
    return { tier = tier, label = label, made = made, bundles = bundles }
end
local CRATES = {
    -- Herbs
    C(1, "Apprentice Herbs", false, { { 2447, 20, "Peacebloom" }, { 765, 20, "Silverleaf" }, { 2449, 10, "Earthroot" },
        { 785, 10, "Mageroyal" }, { 2450, 10, "Briarthorn" } }),
    C(2, "Journeyman Herbs", false, { { 3820, 10, "Stranglekelp" }, { 2453, 10, "Bruiseweed" },
        { 3355, 10, "Wild Steelbloom" }, { 3369, 10, "Grave Moss" }, { 3356, 10, "Kingsblood" } }),
    C(3, "Earthly Expert Herbs", false, { { 3357, 20, "Liferoot" }, { 3818, 10, "Fadeleaf" }, { 3821, 10, "Goldthorn" },
        { 3358, 10, "Khadgar's Whisker" } }),
    C(3, "Flowering Expert Herbs", false, { { 3819, 10, "Wintersbite" }, { 4625, 10, "Firebloom" },
        { 8831, 20, "Purple Lotus" }, { 8836, 10, "Arthas' Tears" } }),
    C(4, "Earthly Artisan Herbs", false, { { 13464, 10, "Golden Sansam" }, { 8838, 20, "Sungrass" },
        { 8839, 10, "Blindweed" }, { 8845, 10, "Ghost Mushroom" }, { 8846, 10, "Gromsblood" } }),
    C(4, "Flowering Artisan Herbs", false, { { 13463, 20, "Dreamfoil" }, { 13465, 20, "Mountain Silversage" },
        { 13466, 20, "Plaguebloom" }, { 13467, 20, "Icecap" } }),
    -- Ore
    C(1, "Apprentice Ore", false, { { 2770, 20, "Copper Ore" }, { 2771, 20, "Tin Ore" } }),
    C(2, "Journeyman Ore", false, { { 2775, 10, "Silver Ore" }, { 2772, 20, "Iron Ore" } }),
    C(3, "Expert Ore", false, { { 2776, 10, "Gold Ore" }, { 3858, 20, "Mithril Ore" } }),
    C(4, "Artisan Ore", false, { { 7911, 10, "Truesilver Ore" }, { 10620, 20, "Thorium Ore" },
        { 11370, 20, "Dark Iron Ore" } }),
    -- Textiles
    C(1, "Apprentice Textiles", false, { { 2589, 40, "Linen Cloth" }, { 2318, 20, "Light Leather" } }),
    C(2, "Journeyman Textiles", false, { { 2592, 20, "Wool Cloth" }, { 4306, 40, "Silk Cloth" },
        { 2319, 20, "Medium Leather" } }),
    C(3, "Expert Textiles", false, { { 4338, 40, "Mageweave Cloth" }, { 4234, 20, "Heavy Leather" } }),
    C(4, "Artisan Textiles", false, { { 14047, 40, "Runecloth" }, { 4304, 20, "Thick Leather" },
        { 8170, 20, "Rugged Leather" } }),
    -- Curiosities
    C(1, "Apprentice Curiosities", false, { { 10940, 20, "Strange Dust" }, { 10939, 4, "Greater Magic Essence" },
        { 10978, 6, "Small Glimmering Shard" }, { 11084, 2, "Large Glimmering Shard" } }),
    C(2, "Journeyman Curiosities", false, { { 11083, 20, "Soul Dust" }, { 11082, 4, "Greater Astral Essence" },
        { 11138, 6, "Small Glowing Shard" }, { 11139, 2, "Large Glowing Shard" } }),
    C(3, "Expert Curiosities", false, { { 11137, 20, "Vision Dust" }, { 11135, 4, "Greater Mystic Essence" },
        { 11177, 6, "Small Radiant Shard" }, { 11178, 2, "Large Radiant Shard" } }),
    C(4, "Artisan Curiosities", false, { { 11176, 20, "Dream Dust" }, { 11175, 4, "Greater Nether Essence" },
        { 14343, 6, "Small Brilliant Shard" }, { 14344, 2, "Large Brilliant Shard" } }),
    -- Fabrics
    C(1, "Apprentice Fabrics", true, { { 4231, 2, "Cured Light Hide" }, { 2996, 20, "Bolt of Linen Cloth" } }),
    C(2, "Journeyman Fabrics", true, { { 2997, 6, "Bolt of Woolen Cloth" }, { 4305, 10, "Bolt of Silk Cloth" },
        { 4233, 2, "Cured Medium Hide" } }),
    C(3, "Expert Fabrics", true, { { 4339, 8, "Bolt of Mageweave" }, { 4236, 2, "Cured Heavy Hide" } }),
    C(4, "Artisan Fabrics", true, { { 14048, 8, "Bolt of Runecloth" }, { 8172, 2, "Cured Thick Hide" } }),
    -- Ingots
    C(1, "Apprentice Ingots", true, { { 2840, 20, "Copper Bar" }, { 3576, 20, "Tin Bar" }, { 2841, 10, "Bronze Bar" } }),
    C(2, "Journeyman Ingots", true, { { 2842, 10, "Silver Bar" }, { 3575, 20, "Iron Bar" } }),
    C(3, "Expert Ingots", true, { { 3860, 20, "Mithril Bar" }, { 3859, 15, "Steel Bar" }, { 3577, 10, "Gold Bar" } }),
    C(4, "Artisan Ingots", true, { { 11371, 2, "Dark Iron Bar" }, { 6037, 10, "Truesilver Bar" },
        { 12359, 20, "Thorium Bar" } }),
    -- Parts
    C(1, "Apprentice Parts", true, { { 4359, 16, "Handful of Copper Bolts" }, { 4361, 16, "Copper Tube" },
        { 4363, 4, "Copper Modulator" } }),
    C(2, "Journeyman Parts", true, { { 4371, 8, "Bronze Tube" }, { 4375, 7, "Whirring Bronze Gizmo" },
        { 4382, 4, "Bronze Framework" }, { 10558, 45, "Gold Power Core" } }),
    C(3, "Expert Parts", true, { { 4387, 8, "Iron Strut" }, { 10559, 5, "Mithril Tube" },
        { 10560, 12, "Unstable Trigger" }, { 10561, 5, "Mithril Casing" } }),
    C(4, "Artisan Parts", true, { { 15994, 5, "Thorium Widget" }, { 18631, 5, "Truesilver Transformer" },
        { 16000, 2, "Thorium Tube" } }),
}
for _, c in ipairs(CRATES) do
    local t = TIERS[c.tier]
    c.level = t.level
    c.favor = t.favor * (c.made and 2 or 1)
    c.name = "Waylaid Crate: " .. c.label
    c.match = c.label:lower()
    for i, b in ipairs(c.bundles) do c.bundles[i] = { id = b[1], count = b[2], name = b[3] } end
end
T.CRATES, T.TIERS = CRATES, TIERS

-- Which crate an item's name is ("Waylaid Crate: Apprentice Herbs"), or nil;
-- "sealed" for a filled one, ready to hand in
local function Which(name)
    if type(name) ~= "string" or name == "" then return nil end
    local low = name:lower()
    if low:find("sealed", 1, true) and low:find("crate", 1, true) then return "sealed" end
    if not low:find("waylaid", 1, true) then return nil end
    local label = low:match("waylaid crate:%s*(.+)$") or low
    for _, c in ipairs(CRATES) do
        if label == c.match then return c end
    end
    -- (worded a little differently: the crate whose label it holds, longest first)
    local best
    for _, c in ipairs(CRATES) do
        if label:find(c.match, 1, true) and (not best or #c.match > #best.match) then best = c end
    end
    return best
end
T.Which = Which

local function IDs()
    local s = S()
    s.crateIDs = s.crateIDs or {}
    return s.crateIDs
end
local function Learn(c, id)
    if type(c) == "table" and IMF.Number(id) and IDs()[c.label] ~= id then IDs()[c.label] = id end
end

---------------------------------------------------------------------------
-- What you carry, what you bought (in the mail), what things cost
---------------------------------------------------------------------------
local list = nil              -- { entries, at, sig, have, crates, sealed }: kept FRESH seconds
local open = {}               -- crate label -> true: its bundles shown
local times = {}              -- crate label -> how many to fill
local mailed = {}             -- item id -> how many bought since the auction house opened
local check = nil             -- { left, total, at }: the price check under way
local function Dirty() list = nil end
T.Dirty = Dirty

local function Info(id)
    local get = C_Item and C_Item.GetItemInfo or _G.GetItemInfo
    if not get then return nil end
    local ok, name, link, quality, _, _, _, _, stack, _, icon = pcall(get, id)
    if not ok or type(name) ~= "string" or name == "" then return nil end
    return { name = name, link = type(link) == "string" and link or nil, quality = IMF.Number(quality) and quality or nil,
        stack = IMF.Number(stack) and stack or nil, icon = (IMF.Number(icon) or type(icon) == "string") and icon or nil }
end
T.Info = Info

local function QualityColor(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if type(c) == "table" and IMF.Number(rawget(c, "r")) then return { c.r, c.g, c.b } end
    return { 1, 1, 1 }
end

-- (the bags: { [itemID] = count }, the crates by label, sealed ones)
local function ReadBags()
    local have, crates, sealed = {}, {}, 0
    for _, bag in ipairs(IMF.BagIDs()) do
        local okN, n = pcall(C_Container.GetContainerNumSlots, bag)
        for slot = 1, (okN and IMF.Number(n)) and n or 0 do
            local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
            local id = ok and type(info) == "table" and rawget(info, "itemID")
            if IMF.Number(id) then
                local count = IMF.Number(rawget(info, "stackCount")) and info.stackCount or 1
                have[id] = (have[id] or 0) + count
                local name = rawget(info, "itemName")
                if type(name) ~= "string" then
                    local link = rawget(info, "hyperlink")
                    name = type(link) == "string" and link:match("%[(.-)%]") or nil
                end
                if type(name) ~= "string" then
                    local i = Info(id)
                    name = i and i.name
                end
                local c = Which(name)
                if c == "sealed" then
                    sealed = sealed + count
                elseif c then
                    Learn(c, id)
                    crates[c.label] = (crates[c.label] or 0) + count
                end
            end
        end
    end
    return have, crates, sealed
end

local function Price(id)
    if IMF.ReagentPrice then
        local ok, each, from = pcall(IMF.ReagentPrice, id)
        if ok and IMF.Number(each) then return each, from end
        return nil
    end
    local each = IMF.Prices.Usual(id) or IMF.Prices.Get(id)
    return each, each and "auction" or nil
end
local function CratePrice(c)
    local id = IDs()[c.label]
    if not id then return nil end
    local each = IMF.Prices.Usual(id) or IMF.Prices.Get(id)
    return IMF.Number(each) and each or nil
end

-- (what it costs you to make a material yourself, when it's one of your
-- professions': each, or nil)
local function MakeEach(id)
    if not IMF.Crafting then return nil end
    local ok, c = pcall(IMF.Crafting, id)
    if not (ok and type(c) == "table" and c.cost and c.missing == 0) then return nil end
    local mine = IMF.Game and IMF.Game.Professions and IMF.Game.Professions() or {}
    if c.line and not mine[c.line] then return nil end
    return c.cost
end

local function Faction()
    local ok, f = pcall(UnitFactionGroup, "player")
    return ok and f or nil
end
local function Level()
    local ok, l = pcall(UnitLevel, "player")
    return ok and IMF.Number(l) and l or 60
end

-- Merchant's Favor you have, where the game lists it among your currencies
function T.Favor()
    local cur = C_CurrencyInfo
    if not (cur and cur.GetCurrencyListSize and cur.GetCurrencyListInfo) then return nil end
    local ok, n = pcall(cur.GetCurrencyListSize)
    for i = 1, (ok and IMF.Number(n)) and n or 0 do
        local okI, info = pcall(cur.GetCurrencyListInfo, i)
        if okI and type(info) == "table" and type(rawget(info, "name")) == "string"
            and info.name:lower():find("merchant's favor", 1, true) then
            return IMF.Number(rawget(info, "quantity")) and info.quantity or nil
        end
    end
    return nil
end

---------------------------------------------------------------------------
-- The sums
---------------------------------------------------------------------------
local function Times(c) return times[c.label] or 1 end
local function Free() return S().crateCarry ~= "price" end

-- One bundle for n crates: need, have, short, each, from, pay (nil: no
-- price for what you must buy), worth (all of it at its price)
local function Bundle(b, n, have)
    local need = b.count * n
    local got = (have[b.id] or 0) + (mailed[b.id] or 0)
    local short = math.max(0, need - got)
    local each, from = Price(b.id)
    local o = { b = b, need = need, have = got, short = short, each = each, from = from }
    o.worth = each and each * need or nil
    if Free() then
        o.pay = short == 0 and 0 or (each and each * short or nil)
    else
        o.pay = o.worth
    end
    o.make = MakeEach(b.id)
    return o
end

local function Sum(c, have, crates)
    local n = Times(c)
    local e = { c = c, n = n, favor = c.favor * n }
    e.haveCrates = (crates[c.label] or 0) + (IDs()[c.label] and mailed[IDs()[c.label]] or 0)
    -- (needCrates: what you must buy; buyCrates: what the sum counts)
    e.needCrates = math.max(0, n - e.haveCrates)
    e.buyCrates = Free() and e.needCrates or n
    e.crateEach = CratePrice(c)
    e.bundles = {}
    local best
    for _, b in ipairs(c.bundles) do
        local o = Bundle(b, n, have)
        e.bundles[#e.bundles + 1] = o
        if o.pay and (not best or o.pay < best.pay or (o.pay == best.pay and o.short < best.short)) then best = o end
    end
    e.best = best
    if best then best.cheapest = true end
    local cratePay = e.buyCrates == 0 and 0 or (e.crateEach and e.crateEach * e.buyCrates or nil)
    e.cratePay = cratePay
    if cratePay and best then
        e.pay = cratePay + best.pay
        e.perFavor = e.pay / e.favor
    end
    -- (each bundle as if picked: for comparing them)
    for _, o in ipairs(e.bundles) do
        if cratePay and o.pay then o.perFavor = (cratePay + o.pay) / e.favor end
    end
    return e
end
T.Sum = Sum

local function Signature()
    local s = S()
    return table.concat({ tostring(s.crateSort), tostring(s.crateCarry), tostring(s.crateLevel), tostring(s.crateKind),
        tostring(s.crateUnpriced) }, ":")
end

local function Better(a, b)
    local by = S().crateSort or "favor"
    if (a.pay ~= nil) ~= (b.pay ~= nil) then return a.pay ~= nil end
    if by ~= "name" and a.pay and b.pay then
        local va, vb = a.perFavor, b.perFavor
        if by == "pay" then va, vb = a.pay, b.pay end
        if va ~= vb then return va < vb end
    end
    if a.c.tier ~= b.c.tier then return a.c.tier < b.c.tier end
    return a.c.label < b.c.label
end

local function Keep(c, e)
    local s = S()
    if e.haveCrates > 0 then return true end      -- (what you carry always shows)
    if s.crateLevel ~= false and Level() < c.level then return false end
    if s.crateKind == "raw" and c.made then return false end
    if s.crateKind == "made" and not c.made then return false end
    if s.crateUnpriced == false and not e.pay then return false end
    return true
end

local function Build()
    local have, crates, sealed = ReadBags()
    local entries = {}
    for _, c in ipairs(CRATES) do
        local e = Sum(c, have, crates)
        if Keep(c, e) then entries[#entries + 1] = e end
    end
    table.sort(entries, Better)
    list = { entries = entries, at = GetTime(), sig = Signature(), have = have, crates = crates, sealed = sealed }
    return list
end

local function List()
    if not list or list.sig ~= Signature() or GetTime() - list.at > FRESH then Build() end
    return list
end
function T.Entries() return List().entries end

-- The best crate to buy now (not one you carry): the entry, or nil
function T.BestBuy()
    for _, e in ipairs(List().entries) do
        if e.pay and e.haveCrates == 0 then return e end
    end
end

---------------------------------------------------------------------------
-- Buying: a bundle's missing part, or the crate and its cheapest bundle
-- one after another (each through Buy...'s confirm window)
---------------------------------------------------------------------------
local chain = nil
local function Commodity(id, info)
    local AH = C_AuctionHouse
    if AH and AH.GetItemCommodityStatus then
        local ok, st = pcall(AH.GetItemCommodityStatus, id)
        local E = Enum and Enum.ItemCommodityStatus
        if ok and E and st == E.Commodity then return true end
        if ok and E and st == E.Item then return false end
    end
    return not info or (info.stack or 1) > 1
end
local function ItemKey(id)
    if C_AuctionHouse and C_AuctionHouse.MakeItemKey then
        local ok, k = pcall(C_AuctionHouse.MakeItemKey, id)
        if ok and type(k) == "table" and rawget(k, "itemID") then return k end
    end
    return { itemID = id, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
end

-- (one purchase: { id, qty, each, name, why }; done() when it's bought)
local function Order(o, done)
    local info = Info(o.id)
    local commodity = Commodity(o.id, info)
    SG.Consumables.OpenBuy({ itemID = o.id, key = ItemKey(o.id), name = info and info.name or o.name,
        icon = info and info.icon, quality = info and info.quality, link = info and info.link, commodity = commodity,
        unit = o.each, available = commodity and o.qty or 1, qty = commodity and o.qty or 1, qtyHint = o.why,
        onBought = function()
            mailed[o.id] = (mailed[o.id] or 0) + (commodity and o.qty or 1)
            Dirty()
            if done then done(commodity and o.qty or 1) end
        end })
    return commodity
end

local function RunChain()
    local ch = chain
    if not ch then return end
    local o = ch.steps[ch.at]
    if not o then
        chain = nil
        return P.Banner("ok", ch.doneText or "All bought: it's in your mailbox.", 6)
    end
    local function nextStep(got)
        if chain ~= ch then return end
        o.qty = o.qty - (got or o.qty)
        if o.qty <= 0 then ch.at = ch.at + 1 end
        -- (the auction house answers one purchase at a time)
        C_Timer.After(0.5, RunChain)
    end
    Order(o, nextStep)
end
function T.Chain() return chain end

-- What filling the crate(s) takes: the purchases, or nil and why not
local function Steps(entries)
    local steps, total = {}, 0
    for _, e in ipairs(entries) do
        local c = e.c
        if e.needCrates > 0 then
            if not (IDs()[c.label] and e.crateEach) then
                return nil, c.label .. ": the crate has no price yet. R3 checks prices."
            end
            steps[#steps + 1] = { id = IDs()[c.label], qty = e.needCrates, each = e.crateEach, name = c.name,
                why = ("crates to fill: %d"):format(e.n) }
            total = total + e.crateEach * e.needCrates
        end
        local b = e.best
        if not b then return nil, c.label .. ": no bundle has a price yet. R3 checks prices." end
        if b.short > 0 then
            if b.from == "merchant" then
                return nil, ("A merchant sells %s for %s: buy it there."):format(b.b.name, SG.Money(b.each))
            end
            steps[#steps + 1] = { id = b.b.id, qty = b.short, each = b.each, name = b.b.name,
                why = ("what's missing to fill %d"):format(e.n) }
            total = total + b.each * b.short
        end
    end
    return steps, total
end
T.Steps = Steps

local function BuyAll(entries, what)
    if not M.IsOpen() then return P.Banner("warn", "Open the auction house first.") end
    local steps, why = Steps(entries)
    if not steps then return P.Banner("warn", why) end
    if #steps == 0 then
        return P.Banner("info", "You have all it takes: right-click the crate and add the bundle.")
    end
    chain = { steps = steps, at = 1, doneText = ("All bought for %s: it's in your mailbox."):format(what) }
    RunChain()
end
T.BuyAll = BuyAll

local function BuyBundle(e, o)
    if not M.IsOpen() then return P.Banner("warn", "Open the auction house first.") end
    if o.short <= 0 then return P.Banner("info", ("You have enough %s for %d."):format(o.b.name, e.n)) end
    if o.from == "merchant" then
        return P.Banner("info", ("A merchant sells %s for %s: cheaper than here."):format(o.b.name, SG.Money(o.each)))
    end
    if not o.each then return P.Banner("warn", ("%s has no price yet: R3 checks prices."):format(o.b.name)) end
    chain = nil
    Order({ id = o.b.id, qty = o.short, each = o.each, name = o.b.name,
        why = ("what's missing to fill %d"):format(e.n) })
end

---------------------------------------------------------------------------
-- The rows
---------------------------------------------------------------------------
local function Money(v) return v and SG.Money(math.floor(v + 0.5)) or "?" end
local function HaveText(n, inMail)
    if inMail and inMail > 0 then return ("%d |cff999999(%d mail)|r"):format(n, inMail) end
    return tostring(n)
end

local function CrateRow(e)
    local c = e.c
    local b = e.best
    local id = IDs()[c.label]
    local info = id and Info(id)
    local sub
    if b then
        sub = ("Fill with %d %s"):format(b.need, b.b.name)
        if Free() and b.have > 0 then
            sub = sub .. (b.short > 0 and (" (you have %d)"):format(b.have) or " (you have them)")
        end
    else
        sub = "No bundle priced yet"
    end
    sub = sub .. ("  ·  %d Favor  ·  level %d"):format(e.favor, c.level)
    local per = e.perFavor and Money(e.perFavor) or (e.pay == nil and "?" or "")
    return {
        kind = "item", id = "c" .. c.label, entry = e, icon = info and info.icon, link = info and info.link,
        color = QualityColor(info and info.quality or (c.made and 2 or 1)),
        text = c.label, sub = sub,
        cols = {
            make = ("%s %d %s"):format("|cffaaaaaa<|r", e.n, "|cffaaaaaa>|r"),
            have = HaveText(e.haveCrates, id and mailed[id]),
            each = e.crateEach and Money(e.crateEach) or (id and "?" or "not seen"),
            pay = e.pay and Money(e.pay) or "?",
            per = per,
        },
        colColors = { each = e.crateEach and WHITE or GREY, pay = e.pay and WHITE or GREY,
            per = e.perFavor and GOLD or GREY, have = e.haveCrates > 0 and GREEN or GREY },
        right = e.perFavor and (Money(e.perFavor) .. " a Favor") or "",
    }
end

local function BuyAllRow(e)
    local steps, total = Steps({ e })
    local text, pay
    if not steps then
        text, pay = "      Buy all: not priced yet", "?"
    elseif #steps == 0 then
        text, pay = "      You have all it takes", "-"
    else
        local parts = {}
        for _, o in ipairs(steps) do parts[#parts + 1] = o.qty .. " " .. o.name:gsub("^Waylaid Crate: ", "") end
        text, pay = "      Buy all: " .. table.concat(parts, " + "), Money(total)
    end
    return { kind = "item", id = "a" .. e.c.label, entry = e, all = true, text = text,
        color = GOLD, cols = { make = "", have = "", each = "", pay = pay, per = "" },
        colColors = { pay = GOLD }, right = pay }
end

local function BundleRow(e, o)
    local info = Info(o.b.id)
    local sub
    if o.make and o.each and o.make < o.each then
        sub = ("You can make it for %s each"):format(Money(o.make))
    elseif o.from == "merchant" then
        sub = "A merchant sells it cheaper"
    end
    return {
        kind = "item", id = "b" .. e.c.label .. ":" .. o.b.id, entry = e, bundle = o, icon = info and info.icon,
        link = info and info.link, color = QualityColor(info and info.quality), dim = not o.pay,
        text = ("      %d x %s%s"):format(o.need, info and info.name or o.b.name, o.cheapest and "  |cff66ff80cheapest|r" or ""),
        sub = sub,
        cols = {
            make = o.short > 0 and ("buy " .. o.short) or "enough",
            have = HaveText(o.have, mailed[o.b.id]),
            each = o.each and Money(o.each) or "?",
            pay = o.pay and Money(o.pay) or "?",
            per = o.perFavor and Money(o.perFavor) or "",
        },
        colColors = { make = o.short > 0 and WHITE or GREEN, have = GREY, each = o.each and WHITE or GREY,
            pay = o.pay and WHITE or GREY, per = o.cheapest and GOLD or GREY },
        right = o.pay and Money(o.pay) or "",
    }
end

local function HandIn()
    if Faction() == "Horde" then return "Dokimi, west of the Crossroads (The Barrens)" end
    return "Marcy Baker, at Three Corners (Redridge Mountains)"
end

function T.Rows()
    local l = List()
    local rows = {}
    local function Add(e)
        rows[#rows + 1] = CrateRow(e)
        if open[e.c.label] then
            rows[#rows + 1] = BuyAllRow(e)
            for _, o in ipairs(e.bundles) do rows[#rows + 1] = BundleRow(e, o) end
        end
    end
    if l.sealed > 0 then
        rows[#rows + 1] = { kind = "note", text = ("%d sealed crate%s ready: hand them in to %s."):format(
            l.sealed, l.sealed == 1 and "" or "s", HandIn()) }
    end
    local mine, priced, unpriced = {}, {}, {}
    for _, e in ipairs(l.entries) do
        if e.haveCrates > 0 then mine[#mine + 1] = e
        elseif e.pay then priced[#priced + 1] = e
        else unpriced[#unpriced + 1] = e end
    end
    if #mine > 0 then
        rows[#rows + 1] = { kind = "header", text = ("In your bags  |cffaaaaaa(%d)|r"):format(#mine) }
        if #mine > 1 then
            local steps, total = Steps(mine)
            if steps and #steps > 0 then
                rows[#rows + 1] = { kind = "item", id = "allmine", allMine = mine, color = GOLD,
                    text = ("Fill every crate you carry: %d purchases"):format(#steps),
                    cols = { make = "", have = "", each = "", pay = Money(total), per = "" },
                    colColors = { pay = GOLD }, right = Money(total) }
            end
        end
        for _, e in ipairs(mine) do Add(e) end
    end
    if #priced > 0 then
        rows[#rows + 1] = { kind = "header", text = ("Best Favor for your gold  |cffaaaaaa(%d)|r"):format(#priced) }
        for _, e in ipairs(priced) do Add(e) end
    end
    if #unpriced > 0 then
        rows[#rows + 1] = { kind = "header", text = ("Not priced yet  |cffaaaaaa(%d)|r"):format(#unpriced),
            right = "R3 checks prices" }
        for _, e in ipairs(unpriced) do Add(e) end
    end
    if #l.entries == 0 then
        rows[#rows + 1] = { kind = "note", dim = true, text = Level() < 10
            and "Waylaid Crates can be filled from level 10." or "No crates fit the filters (L3)." }
    end
    return rows
end

function T.Columns()
    return {
        { key = "name", title = "Crate" },
        { key = "make", title = "Fill", width = 64, justify = "CENTER" },
        { key = "have", title = "You have", shortTitle = "Have", width = 76, wide = true },
        { key = "each", title = "Each", width = 90, narrow = 80, wide = true },
        { key = "pay", title = "You pay", shortTitle = "Pay", width = 100, narrow = 88 },
        { key = "per", title = "A Favor", width = 90, narrow = 80 },
    }
end

local SORT_NAMES = { favor = "cheapest Favor first", pay = "least to pay first", name = "by tier" }
function T.Summary()
    local entries = List().entries
    local have = 0
    for _, e in ipairs(entries) do have = have + (e.haveCrates > 0 and 1 or 0) end
    local favor = T.Favor()
    return ("%d crates · %d in your bags%s · %s   %s Filters"):format(#entries, have,
        favor and (" · " .. favor .. " Favor") or "", SORT_NAMES[S().crateSort or "favor"], Glyph("PADLSTICK", 18))
end

---------------------------------------------------------------------------
-- Checking prices: the crates (one browse by name: it teaches us their ids
-- too), then each bundle's material, searched on the auction house
---------------------------------------------------------------------------
local function KeyName(key)
    local AH = C_AuctionHouse
    if AH and AH.GetItemKeyInfo then
        local ok, info = pcall(AH.GetItemKeyInfo, key)
        local name = ok and type(info) == "table" and rawget(info, "itemName")
        if type(name) == "string" and name ~= "" then return name end
    end
    local i = Info(key.itemID)
    return i and i.name
end

-- (the browse's answer: each crate it names, learned with its price)
function T.ReadCrates(results)
    local n = 0
    for _, r in ipairs(results or {}) do
        local key = r.key
        if type(key) == "table" and IMF.Number(key.itemID) then
            local c = Which(KeyName(key))
            if type(c) == "table" then
                Learn(c, key.itemID)
                n = n + 1
            end
        end
    end
    return n
end

function T.ToCheck()
    local want, seen = {}, {}
    local function add(id)
        if id and not seen[id] and #want < CHECK_MAX then seen[id] = true; want[#want + 1] = id end
    end
    local entries = List().entries
    -- (crates you carry first, then the list's order; what has no price first)
    local order = {}
    for _, e in ipairs(entries) do if e.haveCrates > 0 then order[#order + 1] = e end end
    for _, e in ipairs(entries) do if e.haveCrates == 0 then order[#order + 1] = e end end
    for _, e in ipairs(order) do
        for _, o in ipairs(e.bundles) do if not o.each then add(o.b.id) end end
    end
    for _, e in ipairs(order) do
        for _, o in ipairs(e.bundles) do if o.from ~= "merchant" then add(o.b.id) end end
    end
    return want
end

function T.Check()
    if not M.IsOpen() then return P.Banner("warn", "Open the auction house first.") end
    M.Clear("search", TAG)
    M.Clear("browse", TAG)
    local want = T.ToCheck()
    local this = { left = #want + 1, total = #want + 1 }
    check = this
    local function one()
        if check ~= this then return end
        this.left = math.max(0, this.left - 1)
        if this.left == 0 then
            this.at = GetTime()
            P.Banner("ok", ("Prices checked: the crates and %d materials."):format(#want), 4)
        end
        if this.left == 0 or this.left % 5 == 0 then Dirty() end
        if P.Current() == T then P.Render() end
    end
    local query = { searchString = "Waylaid Crate",
        sorts = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } }, filters = {} }
    M.Ask({ kind = "browse", tag = TAG, query = query, cap = 100 }, function(results)
        T.ReadCrates(results)
        one()
    end)
    for _, id in ipairs(want) do
        local info = Info(id)
        M.Ask({ kind = "search", tag = TAG, key = ItemKey(id), commodity = Commodity(id, info), cap = 20 }, one)
    end
    P.Banner("info", ("Checking the crates and %d materials..."):format(#want), 4)
end

---------------------------------------------------------------------------
-- The pad
---------------------------------------------------------------------------
local SORTS = { "favor", "pay", "name" }
local KINDS = { "all", "raw", "made" }
local KIND_NAMES = { all = "All", raw = "Gathered (herbs, ore, textiles, curiosities)",
    made = "Crafted (fabrics, ingots, parts: twice the Favor)" }
local function Step(listOf, cur, dir)
    local i = 1
    for n, v in ipairs(listOf) do if v == cur then i = n end end
    return listOf[(i - 1 + dir) % #listOf + 1]
end

function T.Filters()
    local s = S()
    local function yes(v) return v and "Yes" or "No" end
    return {
        { text = "Order", value = SORT_NAMES[s.crateSort or "favor"],
            Change = function(dir) s.crateSort = Step(SORTS, s.crateSort or "favor", dir); Dirty() end },
        { text = "What you carry", value = s.crateCarry == "price" and "Counts at its price" or "Counts as free",
            Change = function() s.crateCarry = s.crateCarry == "price" and "free" or "price"; Dirty() end },
        { text = "Only crates your level can fill", value = yes(s.crateLevel ~= false),
            Change = function() s.crateLevel = s.crateLevel == false; Dirty() end },
        { text = "Which crates", value = KIND_NAMES[s.crateKind or "all"],
            Change = function(dir) s.crateKind = Step(KINDS, s.crateKind or "all", dir); Dirty() end },
        { text = "Show the ones not priced yet", value = yes(s.crateUnpriced ~= false),
            Change = function() s.crateUnpriced = s.crateUnpriced == false; Dirty() end },
    }
end

function T.Act(row, action)
    if action == "R3" then return T.Check() end
    if action == "X" then
        local s = S()
        s.crateSort = Step(SORTS, s.crateSort or "favor", 1)
        Dirty()
        Tick()
        return P.Message("Order: " .. SORT_NAMES[s.crateSort])
    end
    if not row then return end
    if row.allMine then
        if action == "A" or action == "hold" then return BuyAll(row.allMine, "every crate you carry") end
        return
    end
    local e = row.entry
    if not e then return end
    if action == "left" or action == "right" then
        local cur = Times(e.c)
        local at = 1
        for i, n in ipairs(TIMES) do if n <= cur then at = i end end
        at = math.max(1, math.min(#TIMES, at + (action == "right" and 1 or -1)))
        times[e.c.label] = TIMES[at]
        Dirty()
        return Tick()
    end
    if action ~= "A" and action ~= "hold" then return end
    if row.all then return BuyAll({ e }, e.c.label) end
    if row.bundle then return BuyBundle(e, row.bundle) end
    open[e.c.label] = not open[e.c.label] or nil
    Tick()
end

function T.Shown() Dirty() end

function T.Busy()
    if check and check.left > 0 then return ("Checking prices: %d to go..."):format(check.left) end
end

function T.Status()
    if chain then return ("Buying: step %d of %d"):format(chain.at, #chain.steps) end
    if not (check and check.at) then
        local best = T.BestBuy()
        if best then return ("Best buy: %s, %s a Favor"):format(best.c.label, Money(best.perFavor)) end
        return ""
    end
    local ago = GetTime() - check.at
    return "Prices checked " .. (ago < 60 and "just now" or (math.floor(ago / 60) .. " min ago"))
end

function T.Legend()
    local H = P.Hint
    local row = P.Focused()
    local out = {}
    if row and (row.all or row.allMine) then out[#out + 1] = H({ "PAD1" }, "Buy all...", "A")
    elseif row and row.bundle then out[#out + 1] = H({ "PAD1" }, "Buy...", "A")
    elseif row and row.entry then
        out[#out + 1] = H({ "PAD1" }, open[row.entry.c.label] and "Fold" or "Bundles", "A")
    end
    if row and row.entry then
        out[#out + 1] = H({ "PADDLEFT" }, "Fewer", "left")
        out[#out + 1] = H({ "PADDRIGHT" }, "More", "right")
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
-- Events: bags, item names, the auction house
---------------------------------------------------------------------------
local namesSoon = false
local ev = CreateFrame("Frame")
for _, e in ipairs({ "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
    if event == "AUCTION_HOUSE_SHOW" then
        -- (what you bought last time is in your bags or mailbox by now)
        for k in pairs(mailed) do mailed[k] = nil end
    elseif event == "AUCTION_HOUSE_CLOSED" then
        check, chain = nil, nil
    end
    if P.Current() ~= T then return Dirty() end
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
