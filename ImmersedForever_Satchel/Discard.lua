-- Satchel: when the bags are nearly full, pick what's least worth keeping
-- (junk first, then the cheapest a vendor buys; never a quest's item or one
-- worth more at the auction house: Junk.lua), mark those in the bags with
-- a red cross and say so on a card. Nothing is thrown away here: the game's
-- own item menu does that (Destroy), or sell them; or, when something won't
-- fit as you loot, Room.lua's list destroys the one you pick.
local IMF = ImmersedForever
local S = IMF.Satchel
local D = IMF.Module("SatchelDiscard")
S.Discard = D

D.picks = {}   -- "bag:slot" -> rank
D.list = {}

local function Key(bag, slot) return bag .. ":" .. slot end

local function InSet(bag, slot)
    local get = C_Container.GetContainerItemEquipmentSetInfo
    if not get then return false end
    local ok, inSet = pcall(get, bag, slot)
    return ok and inSet == true
end

-- Everything Satchel would throw away, least worth keeping first: junk,
-- then by vendor value (what's kept, a quest's, worth more at the auction
-- house, in an equipment set, or held back by the Full bags page's rules
-- never shows up)
function D.Candidates()
    local s = IMF.DB("satchel")
    local candidates = {}
    for _, e in ipairs(S.Junk.Bags()) do
        local ok = (e.verdict == "junk" or e.verdict == "vendor") and not e.locked
        local it = ok and S.ItemInfo(e.link)
        if ok and e.verdict ~= "junk" then
            if s.keepConsumables and it and it.classID == 0 then ok = false end
            if s.keepRare and e.quality >= 3 then ok = false end
            if InSet(e.bag, e.slot) then ok = false end
        end
        if ok then
            candidates[#candidates + 1] = { bag = e.bag, slot = e.slot, link = e.link, icon = e.icon, count = e.count,
                quality = e.quality, name = e.name, value = e.value, junk = e.verdict == "junk", why = e.why }
        end
    end
    table.sort(candidates, function(a, b)
        local ga, gb = a.junk, b.junk
        if ga ~= gb then return ga end
        if a.value ~= b.value then return a.value < b.value end
        return Key(a.bag, a.slot) < Key(b.bag, b.slot)
    end)
    return candidates
end

function D.Scan()
    wipe(D.picks)
    wipe(D.list)
    local s = IMF.DB("satchel")
    local free = S.Cleanup.Free()
    D.free = free
    if not (s.enabled and s.full) or free > (s.fullAt or 2) then return end
    local candidates = D.Candidates()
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
        lines[#lines + 1] = { lt = IMF.Glyphs.Markup("PAD4", IMF.DB("satchel").textSize) .. " on one: Destroy, or sell it.",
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
    if s.card and S.Stack() then
        S.Notify(Content(), 8)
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
    if not low and S.Stack() then S.Stack():Push({ key = "satchelfull", sig = "gone", lines = {} }, 0) end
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

function D.Apply() end

IMF.OnLogin(function() S.Stack() end)
