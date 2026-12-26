-- Signet's orders: buying a list of things one after another, each through
-- the Buy... window with its live price (Crates' "Buy all", the shopping
-- list's "Buy it all"), and the small item helpers its tabs share.
--   Or.Buy(o)              one order: { id, qty, each, name, why, key, bought(got) }
--   Or.Run(steps, done)    the orders in turn; done: the words when all's bought
--   Or.Chain() / Or.Stop() the run under way: { steps, at }, or nil
-- A purchase that's cancelled, refused or not answered ends the run: what's
-- left stays to buy, and nothing is counted as bought.
local IMF = ImmersedForever
local SG = IMF.Signet
local P = SG.Panel
local Or = {}
SG.Orders = Or

function Or.Info(id)
    local get = C_Item and C_Item.GetItemInfo or _G.GetItemInfo
    if not get then return nil end
    local ok, name, link, quality, _, _, _, _, stack, _, icon = pcall(get, id)
    if not ok or type(name) ~= "string" or name == "" then return nil end
    return { name = name, link = type(link) == "string" and link or nil, quality = IMF.Number(quality) and quality or nil,
        stack = IMF.Number(stack) and stack or nil, icon = (IMF.Number(icon) or type(icon) == "string") and icon or nil }
end

-- What can be said of an item the game is still loading: its icon (always at
-- hand), and its name from its tooltip, which can be there first. No stack
-- or quality: those come with Or.Info.
function Or.Early(id)
    local C = C_Item
    if C and C.RequestLoadItemDataByID then pcall(C.RequestLoadItemDataByID, id) end
    local icon
    if C and C.GetItemInfoInstant then
        local ok, _, _, _, _, tex = pcall(C.GetItemInfoInstant, id)
        icon = ok and (IMF.Number(tex) or type(tex) == "string") and tex or nil
    end
    -- (a line alone is the game's "Retrieving item information")
    local lines = IMF.Items.TipLines and IMF.Items.TipLines(id)
    local name = lines and #lines > 1 and type(lines[1]) == "string" and lines[1] ~= ""
        and lines[1] ~= _G.RETRIEVING_ITEM_INFO and lines[1] or nil
    return { name = name, icon = icon, link = "item:" .. id }
end

function Or.QualityColor(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if type(c) == "table" and IMF.Number(rawget(c, "r")) then return { c.r, c.g, c.b } end
    return { 1, 1, 1 }
end

-- (what you carry: itemID -> how many)
function Or.BagCounts()
    local have = {}
    for _, bag in ipairs(IMF.BagIDs()) do
        local okN, n = pcall(C_Container.GetContainerNumSlots, bag)
        for slot = 1, (okN and IMF.Number(n)) and n or 0 do
            local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
            if ok and type(info) == "table" and IMF.Number(rawget(info, "itemID")) then
                have[info.itemID] = (have[info.itemID] or 0) + (IMF.Number(rawget(info, "stackCount")) and info.stackCount or 1)
            end
        end
    end
    return have
end

-- (whether the auction house sells it by the piece, any number at once)
function Or.Commodity(id, info)
    local AH = C_AuctionHouse
    if AH and AH.GetItemCommodityStatus then
        local ok, st = pcall(AH.GetItemCommodityStatus, id)
        local E = Enum and Enum.ItemCommodityStatus
        if ok and E and st == E.Commodity then return true end
        if ok and E and st == E.Item then return false end
    end
    return not info or (info.stack or 1) > 1
end

function Or.ItemKey(id)
    if C_AuctionHouse and C_AuctionHouse.MakeItemKey then
        local ok, k = pcall(C_AuctionHouse.MakeItemKey, id)
        if ok and type(k) == "table" and rawget(k, "itemID") then return k end
    end
    return { itemID = id, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
end

local chain = nil
function Or.Chain() return chain end
function Or.Stop() chain = nil end

local function Send(o, done)
    local info = Or.Info(o.id)
    local commodity = Or.Commodity(o.id, info)
    -- (what isn't sold by the piece: one auction at a time)
    local qty = commodity and o.qty or 1
    local function stop() if done then chain = nil end end
    SG.Consumables.OpenBuy({ itemID = o.id, key = o.key or Or.ItemKey(o.id), name = info and info.name or o.name,
        icon = info and info.icon, quality = info and info.quality, link = info and info.link, commodity = commodity,
        unit = o.each, available = qty, qty = qty, qtyHint = o.why, listed = o.listed,
        onBought = function()
            if o.bought then o.bought(qty) end
            if done then done(qty) end
        end,
        onCancel = stop, onFail = stop,
        onGone = function()
            stop()
            if o.gone then o.gone() end
        end })
end

function Or.Buy(o)
    chain = nil
    Send(o)
end

local function Step()
    local ch = chain
    if not ch then return end
    local o = ch.steps[ch.at]
    if not o then
        chain = nil
        return P.Banner("ok", ch.done or "All bought: it's in your mailbox.", 6)
    end
    Send(o, function(got)
        if chain ~= ch then return end
        o.qty = o.qty - got
        if o.qty <= 0 then ch.at = ch.at + 1 end
        -- (the auction house answers one purchase at a time)
        C_Timer.After(0.5, function() if chain == ch then Step() end end)
    end)
end
function Or.Run(steps, done)
    chain = { steps = steps, at = 1, done = done }
    Step()
end

SG.Market.Listen(function(event)
    if event == "AUCTION_HOUSE_CLOSED" then chain = nil end
end)
