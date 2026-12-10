-- Services: what one component asks of another, answered by whichever is
-- installed, so each component stands on its own and alternatives are a
-- setting away (the core's "Sources" page):
--   IMF.Provide(service, key, provider)  provider = { name, order (lower
--       first), Available() (optional), ...the service's functions }
--   IMF.Use(service) -> the provider: the one picked in the settings when
--       it's there, else the first available
--   IMF.Providers(service) -> { { key, name, available } ... }
-- The services, and what the core answers on its own:
--   prices   Auction(link) -> a unit price or nil; Vendor(link)
--            core: Auctionator's prices (when installed), else vendor only
--   verdict  Judge(bag, slot) -> { verdict = "junk" | "auction" | "vendor" |
--            "keep", why, link, itemID, name, quality, count, icon, each,
--            value, ahEach, locked }; Bags(filter) -> entries
--            core: greys are junk, worth clearly more at the auction house
--            is "auction", quest items and upgrades kept; Satchel's smarter
--            one when installed
local IMF = ImmersedForever

IMF.RegisterDefaults({ services = { prices = "auto", verdict = "auto" } })

-- Money as the game writes it (its coin icons)
function IMF.Money(copper)
    if type(copper) ~= "number" then return "?" end
    local fn = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString) or _G.GetCoinTextureString
    if fn then
        local ok, s = pcall(fn, copper)
        if ok and type(s) == "string" then return s end
    end
    return ("%dg %ds %dc"):format(copper / 10000, (copper / 100) % 100, copper % 100)
end

local registry = {}

function IMF.Provide(service, key, provider)
    registry[service] = registry[service] or {}
    provider.key = key
    provider.order = provider.order or 50
    registry[service][key] = provider
end

local function Available(p)
    if not p.Available then return true end
    local ok, v = pcall(p.Available)
    return ok and v and true or false
end

local function Sorted(service)
    local list = {}
    for _, p in pairs(registry[service] or {}) do list[#list + 1] = p end
    table.sort(list, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.key < b.key
    end)
    return list
end

function IMF.Use(service)
    local want = IMF.DB("services")[service]
    local list = Sorted(service)
    if want and want ~= "auto" then
        local p = registry[service] and registry[service][want]
        if p and Available(p) then return p end
    end
    for _, p in ipairs(list) do
        if Available(p) then return p end
    end
end

function IMF.Providers(service)
    local out = {}
    for _, p in ipairs(Sorted(service)) do
        out[#out + 1] = { key = p.key, name = p.name or p.key, available = Available(p) }
    end
    return out
end

-- (for the settings' dropdowns: "Automatic", then each, unavailable ones marked)
function IMF.ProviderChoices(service)
    return function()
        local list = { { "auto", "Automatic (the best installed)" } }
        for _, p in ipairs(IMF.Providers(service)) do
            list[#list + 1] = { p.key, p.name .. (p.available and "" or " (not installed)") }
        end
        return list
    end
end

---------------------------------------------------------------------------
-- Prices
---------------------------------------------------------------------------
local function Vendor(link)
    local it = IMF.ItemInfo(link)
    return it and IMF.Number(it.sell) and it.sell or 0
end

IMF.Provide("prices", "auctionator", {
    name = "Auctionator", order = 10,
    Available = function()
        local api = _G.Auctionator and _G.Auctionator.API and _G.Auctionator.API.v1
        return api and api.GetAuctionPriceByItemLink ~= nil
    end,
    Auction = function(link)
        local api = _G.Auctionator.API.v1
        local ok, p = pcall(api.GetAuctionPriceByItemLink, "Immersed Forever", link)
        if ok and IMF.Number(p) and p > 0 then return p end
    end,
    Vendor = Vendor,
})
IMF.Provide("prices", "vendor", {
    name = "Vendor prices only", order = 90,
    Auction = function() return nil end,
    Vendor = Vendor,
})

---------------------------------------------------------------------------
-- The verdict, simple: what the core can say alone
---------------------------------------------------------------------------
local AH_CUT = 0.95
local function BasicJudge(bag, slot)
    local info = C_Container.GetContainerItemInfo(bag, slot)
    local link = info and info.hyperlink
    if not link then return nil end
    local it = IMF.ItemInfo(link)
    if not it then return nil end
    local e = { bag = bag, slot = slot, link = link, itemID = info.itemID, name = it.name, quality = it.quality or 1,
        count = info.stackCount or 1, icon = info.iconFileID, locked = info.isLocked }
    e.each = IMF.Number(it.sell) and it.sell or 0
    e.value = e.each * e.count
    local prices = IMF.Use("prices")
    e.ahEach = prices and prices.Auction(link) or nil
    local quest = C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(bag, slot)
    if type(quest) == "table" and (quest.isQuestItem or quest.questID) then
        e.verdict, e.why = "keep", "a quest item"
    elseif info.hasNoValue or e.each <= 0 then
        e.verdict, e.why = "keep", "a vendor won't buy it"
    elseif not InCombatLockdown() and IMF.Items and IMF.Items.IsBetter(bag, slot, link) then
        e.verdict, e.why = "keep", "an upgrade"
    elseif e.ahEach and not info.isBound and e.ahEach * e.count * AH_CUT >= e.value * 2
        and e.ahEach * e.count * AH_CUT - e.value >= 2000 then
        e.verdict, e.why = "auction", "worth more at the auction house"
    elseif e.quality == 0 then
        e.verdict, e.why = "junk", "grey"
    else
        e.verdict, e.why = "vendor", "a vendor buys it"
    end
    return e
end

IMF.Provide("verdict", "basic", {
    name = "Simple (greys are junk)", order = 90,
    Judge = BasicJudge,
    Bags = function(filter)
        local out = {}
        for bag = 0, (NUM_BAG_SLOTS or 4) do
            for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
                local e = BasicJudge(bag, slot)
                if e and (not filter or filter(e)) then out[#out + 1] = e end
            end
        end
        return out
    end,
})
