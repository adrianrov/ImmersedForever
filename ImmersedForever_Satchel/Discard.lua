-- Satchel: when the bags are nearly full, pick what's least worth keeping
-- (grey items first, then the cheapest: Auctionator's price when it has one,
-- else the vendor's), mark those in the bags with a red cross and say so on
-- a card. Nothing is thrown away for you: the game's own item menu does
-- that (Destroy), or sell them.
local IMF = ImmersedForever
local S = IMF.Satchel
local D = IMF.Module("SatchelDiscard")
S.Discard = D

D.picks = {}   -- "bag:slot" -> rank
D.list = {}

local function Key(bag, slot) return bag .. ":" .. slot end

local function AuctionPrice(link)
    if IMF.DB("satchel").prices == "vendor" then return nil end
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if not (api and api.GetAuctionPriceByItemLink) then return nil end
    local ok, p = pcall(api.GetAuctionPriceByItemLink, "Immersed Forever", link)
    if ok and IMF.Number(p) and p > 0 then return p end
end

local function InSet(bag, slot)
    local get = C_Container.GetContainerItemEquipmentSetInfo
    if not get then return false end
    local ok, inSet = pcall(get, bag, slot)
    return ok and inSet == true
end

function D.Scan()
    wipe(D.picks)
    wipe(D.list)
    local s = IMF.DB("satchel")
    local free = S.Cleanup.Free()
    D.free = free
    if not (s.enabled and s.full) or free > (s.fullAt or 2) then return end
    local candidates = {}
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local link = info and info.hyperlink
            local quest = link and C_Container.GetContainerItemQuestInfo(bag, slot)
            if link and not info.hasNoValue and not info.isLocked and not (quest and quest.isQuestItem) then
                local it = S.ItemInfo(link)
                local ok = it and IMF.Number(it.sell) and it.sell > 0
                if ok and s.keepConsumables and it.classID == 0 then ok = false end
                if ok and s.keepRare and type(it.quality) == "number" and it.quality >= 3 then ok = false end
                if ok and S.Upgrades.cache[link] == true then ok = false end
                if ok and InSet(bag, slot) then ok = false end
                if ok then
                    local count = info.stackCount or 1
                    local each = AuctionPrice(link)
                    candidates[#candidates + 1] = {
                        bag = bag, slot = slot, link = link, icon = info.iconFileID, count = count,
                        quality = it.quality or 1, name = it.name,
                        value = (each or it.sell) * count, auction = each ~= nil,
                    }
                end
            end
        end
    end
    table.sort(candidates, function(a, b)
        local ga, gb = a.quality == 0, b.quality == 0
        if ga ~= gb then return ga end
        if a.value ~= b.value then return a.value < b.value end
        return Key(a.bag, a.slot) < Key(b.bag, b.slot)
    end)
    for i = 1, math.min(s.picks or 3, #candidates) do
        local c = candidates[i]
        D.list[i] = c
        D.picks[Key(c.bag, c.slot)] = i
    end
end

S.Painter("discard", function(b, bag, slot, info, o, on)
    local s = IMF.DB("satchel")
    local pick = on and s.full and s.marks and D.picks[Key(bag, slot)] and info ~= nil
    if pick then o.rim:SetSize(b:GetWidth() * 1.8, b:GetHeight() * 1.8) end
    o.rim:SetShown(pick and true or false)
    o.cross:SetShown(pick and true or false)
end)

---------------------------------------------------------------------------
-- The card (Lens's card look when Lens is installed, else a chat line)
---------------------------------------------------------------------------
local stack
local function Stack()
    if stack or not IMF.CardStack then return stack end
    stack = IMF.CardStack.New("ImmersedForeverSatchelNotices", "satchel", "left", 1)
    IMF.Movable(stack.anchor, "satchel", "Satchel: full bags")
    local runner = CreateFrame("Frame")
    runner:SetScript("OnUpdate", function(_, elapsed) stack:Update(elapsed) end)
    return stack
end

local GOLD, GREY, RED = { 1, 0.82, 0.2 }, { 0.75, 0.75, 0.75 }, { 1, 0.35, 0.25 }
local function QualityColor(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

local function Content()
    local free = D.free or 0
    local lines = { { lt = free == 0 and "Bags full" or "Bags almost full", lr = GOLD[1], lg = GOLD[2], lb = GOLD[3],
        rt = free .. " free", rr = RED[1], rg = RED[2], rb = RED[3] } }
    for _, c in ipairs(D.list) do
        local r, g, b = QualityColor(c.quality)
        local name = (c.name or "?") .. (c.count > 1 and (" x" .. c.count) or "")
        lines[#lines + 1] = { lt = name, lr = r, lg = g, lb = b, rt = S.Money(c.value), rr = 0.9, rg = 0.9, rb = 0.9 }
    end
    if #D.list > 0 then
        lines[#lines + 1] = { lt = "Marked with a red cross in your bags.", lr = GREY[1], lg = GREY[2], lb = GREY[3] }
        lines[#lines + 1] = { lt = IMF.Glyphs.Markup("PAD4", 14) .. " on one: Destroy, or sell it.",
            lr = GREY[1], lg = GREY[2], lb = GREY[3] }
    else
        lines[#lines + 1] = { lt = "Nothing Satchel would throw away.", lr = GREY[1], lg = GREY[2], lb = GREY[3] }
    end
    local first = D.list[1]
    return { key = "satchelfull", sig = "satchelfull" .. free .. (first and first.link or ""), tint = RED,
        portrait = function(t) IMF.Card.Icon(t, first and first.icon or "Interface\\Icons\\INV_Misc_Bag_08") end,
        lines = lines }
end

function D.Report(quiet)
    local s = IMF.DB("satchel")
    if s.card and Stack() then
        stack:Push(Content(), 8)
        return
    end
    if quiet and #D.list == 0 then return end
    IMF.Print(("Bags: %d free."):format(D.free or 0))
    for i, c in ipairs(D.list) do IMF.Print(("  %d. %s - %s"):format(i, c.link, S.Money(c.value))) end
    if #D.list == 0 then IMF.Print("  Nothing Satchel would throw away.") end
end

---------------------------------------------------------------------------
-- When: a bag change (once things settle), and opening the bags
---------------------------------------------------------------------------
local wasLow = false
local function Check(opened)
    if IMF.InCombat() then return end
    local before = D.list[1] and D.list[1].link
    D.Scan()
    local s = IMF.DB("satchel")
    local low = s.enabled and s.full and (D.free or 99) <= (s.fullAt or 2)
    -- (said when the bags turn low, when they're opened low, or the pick changed)
    if low and (not wasLow or opened or (D.list[1] and D.list[1].link) ~= before) then D.Report(true) end
    if not low and stack then stack:Clear() end
    wasLow = low
    S.Dirty()
end
D.Check = Check

local pending = false
local ev = CreateFrame("Frame")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function()
    if pending then return end
    pending = true
    C_Timer.After(0.3, function() pending = false; Check(false) end)
end)
S.OnBags(function() if S.BagsOpen() then Check(true) end end)

function D.Apply()
    local s = IMF.DB("satchel")
    if stack then IMF.Place(stack.anchor, "satchel") end
    if not (s.enabled and s.full) and stack then stack:Clear() end
end

IMF.OnLogin(function() Stack() end)
