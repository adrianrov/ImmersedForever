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
--            core: Auctionator's prices (when installed), then its own (the
--            lowest buyouts Signet has seen), else vendor only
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
---------------------------------------------------------------------------
-- Immersed Forever's own prices: the lowest buyout seen for each item (per
-- realm and faction), filled by whatever looks at the auction house (Signet:
-- its searches, and a full scan of every listing). So nothing needs
-- Auctionator to know what a thing sells for.
--   IMF.Prices.Session()                 a new look at the market (its id)
--   IMF.Prices.Record(itemID, suffix, unit, session)
--       within one look: the lowest kept; a newer look replaces older ones
--   IMF.Prices.Get(link or itemID) -> unit, seen (a time()) or nil
--   IMF.Prices.Count() -> items known, the last full scan's time()
---------------------------------------------------------------------------
local Prices = {}
IMF.Prices = Prices
local KEEP_DAYS = 14

local function RealmKey()
    local realm = GetRealmName and GetRealmName() or "?"
    local faction = UnitFactionGroup and UnitFactionGroup("player") or "?"
    return realm .. "-" .. tostring(faction)
end

local function Book()
    local db = _G.ImmersedForeverDB
    if not db then return nil end
    db.priceBook = db.priceBook or {}
    local key = RealmKey()
    db.priceBook[key] = db.priceBook[key] or { items = {}, count = 0 }
    return db.priceBook[key]
end

-- (an item's id and random-suffix from a link: "item:id:enchant:g1:g2:g3:g4:suffix")
function Prices.Parse(link)
    if type(link) == "number" then return link, nil end
    if type(link) ~= "string" then return nil end
    local id, rest = link:match("item:(%d+):?([%-%d:]*)")
    if not id then return nil end
    local parts = {}
    for v in (rest .. ":"):gmatch("([^:]*):") do parts[#parts + 1] = v end
    local suffix = tonumber(parts[6] or "")
    if suffix == 0 then suffix = nil end
    return tonumber(id), suffix
end

local function Key(id, suffix)
    if suffix and suffix ~= 0 then return id .. ":" .. suffix end
    return tostring(id)
end

local lastSession = 0
function Prices.Session()
    local t = time()
    if t <= lastSession then t = lastSession + 1 end
    lastSession = t
    return t
end

function Prices.Record(id, suffix, unit, session)
    if not (IMF.Number(id) and IMF.Number(unit) and unit > 0) then return end
    local book = Book()
    if not book then return end
    session = session or time()
    local k = Key(id, suffix)
    local e = book.items[k]
    if not e then
        book.items[k] = { unit, session }
        book.count = (book.count or 0) + 1
    elseif session > e[2] then
        e[1], e[2] = unit, session
    elseif session == e[2] and unit < e[1] then
        e[1] = unit
    end
    -- (the plain item too: what a suffixed piece goes for, at the least)
    if suffix and suffix ~= 0 then Prices.Record(id, nil, unit, session) end
end

function Prices.Get(link)
    local book = Book()
    if not book then return nil end
    local id, suffix = Prices.Parse(link)
    if not id then return nil end
    local e = (suffix and book.items[Key(id, suffix)]) or book.items[Key(id)]
    if not e then return nil end
    if time() - e[2] > KEEP_DAYS * 86400 then return nil end
    return e[1], e[2]
end

function Prices.Count()
    local book = Book()
    if not book then return 0, nil end
    return book.count or 0, book.fullScan
end

function Prices.MarkFullScan(t)
    local book = Book()
    if book then book.fullScan = t or time() end
end

-- (prices older than a month: let go, at login)
IMF.OnLogin(function()
    local book = Book()
    if not book then return end
    local cut, n = time() - 2 * KEEP_DAYS * 86400, 0
    for k, e in pairs(book.items) do
        if e[2] < cut then book.items[k] = nil else n = n + 1 end
    end
    book.count = n
end)

IMF.Provide("prices", "own", {
    name = "Immersed Forever's own (Signet's scans)", order = 20,
    Available = function() return (Prices.Count()) > 0 end,
    Auction = function(link)
        local p = Prices.Get(link)
        return p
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

---------------------------------------------------------------------------
-- Prices in item tooltips: what a vendor pays and the auction price (the
-- lowest Signet's scans saw, and how long ago; Auctionator's when it's the
-- chosen source), for one and for the stack under the mouse. "auto" (the
-- default): only while Auctionator, which shows its own, isn't loaded
---------------------------------------------------------------------------
IMF.RegisterDefaults({ tooltipPrices = { show = "auto" } })

local function Ago(sec)
    if sec < 3600 then return math.max(1, math.floor(sec / 60)) .. " min ago" end
    if sec < 86400 then return math.floor(sec / 3600) .. " h ago" end
    return math.floor(sec / 86400) .. " days ago"
end

-- (the stack under the mouse: a bag slot's button says which slot it is)
local function StackOf(tooltip)
    local owner = tooltip.GetOwner and tooltip:GetOwner()
    if not owner then return 1 end
    local bag = owner.GetBagID and owner:GetBagID() or (owner.GetParent and owner:GetParent() and owner:GetParent().GetID
        and owner:GetParent():GetID())
    local slot = owner.GetID and owner:GetID()
    if type(bag) == "number" and type(slot) == "number" and C_Container and C_Container.GetContainerItemInfo then
        local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
        if ok and info and IMF.Number(info.stackCount) and info.stackCount > 1 then return info.stackCount end
    end
    return 1
end

local function PriceLines(tooltip)
    local mode = IMF.DB("tooltipPrices").show
    if mode == false or mode == "off" then return end
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or _G.IsAddOnLoaded
    if mode == "auto" and loaded and loaded("Auctionator") then return end
    if IMF.InCombat() then return end
    if tooltip ~= GameTooltip and tooltip ~= _G.ItemRefTooltip then return end
    local ok, _, link = pcall(tooltip.GetItem, tooltip)
    if not ok or type(link) ~= "string" or IMF.Secret(link) then return end
    local n = StackOf(tooltip)
    local vendor = Vendor(link)
    local auction, seen = Prices.Get(link)
    local from = IMF.Use("prices")
    if not auction and from and from.key ~= "own" and from.key ~= "vendor" then auction = from.Auction(link) end
    if vendor <= 0 and not auction then return end
    local function money(each)
        if n > 1 then return IMF.Money(each * n) .. "  |cffaaaaaa(" .. IMF.Money(each) .. " each)|r" end
        return IMF.Money(each)
    end
    if vendor > 0 then tooltip:AddDoubleLine("Vendor" .. (n > 1 and (" x" .. n) or ""), money(vendor), 1, 0.82, 0, 1, 1, 1) end
    if auction then
        tooltip:AddDoubleLine("Auction" .. (n > 1 and (" x" .. n) or ""), money(auction), 1, 0.82, 0, 1, 1, 1)
        if seen then tooltip:AddLine("Lowest seen " .. Ago(time() - seen), 0.6, 0.6, 0.6) end
    end
    tooltip:Show()
end
IMF.PriceLines = PriceLines

IMF.OnLogin(function()
    local proc = _G.TooltipDataProcessor
    local kind = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
    if proc and proc.AddTooltipPostCall and kind then
        proc.AddTooltipPostCall(kind, function(tooltip) pcall(PriceLines, tooltip) end)
    elseif GameTooltip and GameTooltip.HookScript then
        GameTooltip:HookScript("OnTooltipSetItem", function(tooltip) pcall(PriceLines, tooltip) end)
    end
end)
