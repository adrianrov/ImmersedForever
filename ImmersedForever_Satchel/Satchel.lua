-- Immersed Forever: Satchel. Additions to the game's own bags, never a
-- replacement: upgrade arrows, clean-up on a stick press, junk sold and gear
-- repaired at merchants, and a helper for what to throw away when the bags
-- fill up. Built on the Immersed Forever core (needs it).
--
-- Taint: the bags stay the game's. Satchel hooks their UpdateItems after the
-- game (hooksecurefunc) and lays its own small frame over each item button;
-- it never changes the buttons' scripts or the game's own icons.
local IMF = ImmersedForever

local S = IMF.Component({ key = "satchel", title = "Satchel", addon = "ImmersedForever_Satchel",
    notes = "Additions to the game's bags: upgrade arrows, clean-up, junk selling, repairs, a full-bags helper." })
IMF.Satchel = S

IMF.RegisterDefaults({
    satchel = {
        enabled = true,
        -- upgrade arrows
        upgrades = true, source = "auto", scoring = "auto", margin = 0, armorOnly = true,
        arrowColor = "green", arrowSize = 18, arrowCorner = "TOPLEFT",
        -- merchants
        sellJunk = true, repair = true, guildRepair = true, report = true,
        -- clean-up
        cleanup = true, cleanupKey = "PADLSTICK", hint = true,
        -- full bags
        full = true, fullAt = 2, picks = 3, marks = true, keepConsumables = true, keepRare = true,
        prices = "auto", card = true,
        x = -420, y = 40, scale = 1.0, font = "morpheus", titleSize = 15, textSize = 12, gap = 8,
    },
})
IMF.ColorSettings({ "satchel.arrowColor" })

function S.On() return IMF.DB("satchel").enabled end

---------------------------------------------------------------------------
-- The game's bag windows and their item buttons
---------------------------------------------------------------------------
local function Frames()
    local list = {}
    if ContainerFrameCombinedBags then list[#list + 1] = ContainerFrameCombinedBags end
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f then list[#list + 1] = f end
    end
    return list
end
S.Frames = Frames

-- The first bag window open (the combined one, else the backpack)
function S.OpenFrame()
    for _, f in ipairs(Frames()) do
        if f:IsShown() then return f end
    end
end
function S.BagsOpen() return S.OpenFrame() ~= nil end

-- fn(button, bag, slot) for each item button in an open bag window
function S.Buttons(fn)
    for _, f in ipairs(Frames()) do
        if f:IsShown() and f.EnumerateValidItems then
            for _, b in f:EnumerateValidItems() do
                if b and b.GetBagID and b:IsShown() then
                    local ok, bag = pcall(b.GetBagID, b)
                    if ok and type(bag) == "number" then fn(b, bag, b:GetID()) end
                end
            end
        end
    end
end

-- Our own layer over an item button (the button itself untouched)
local layers = setmetatable({}, { __mode = "k" })
function S.Layer(b)
    local o = layers[b]
    if o then return o end
    o = CreateFrame("Frame", nil, b)
    o:SetAllPoints(b)
    o:SetFrameLevel(b:GetFrameLevel() + 4)
    o:EnableMouse(false)
    o.arrow = o:CreateTexture(nil, "OVERLAY", nil, 6)
    o.arrow:SetAtlas("bags-greenarrow")
    o.arrow:Hide()
    -- (a discard pick: a red rim and a cross)
    o.rim = o:CreateTexture(nil, "OVERLAY", nil, 5)
    o.rim:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    o.rim:SetBlendMode("ADD")
    o.rim:SetVertexColor(1, 0.15, 0.1)
    o.rim:SetPoint("CENTER")
    o.rim:Hide()
    o.cross = o:CreateTexture(nil, "OVERLAY", nil, 7)
    o.cross:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
    o.cross:SetSize(16, 16)
    o.cross:SetPoint("BOTTOMRIGHT", -1, 1)
    o.cross:Hide()
    layers[b] = o
    return o
end
function S.Layers() return layers end

---------------------------------------------------------------------------
-- Redrawing: each piece registers a painter; the game's UpdateItems (and
-- our own changes) ask for one pass, the next frame
---------------------------------------------------------------------------
local painters = {}
function S.Painter(name, fn) painters[#painters + 1] = { name = name, fn = fn, guard = IMF.Guard("Satchel " .. name) } end

local queued = false
local function Paint()
    queued = false
    local on = S.On()
    for _, p in ipairs(painters) do
        if p.begin then p.begin() end
    end
    S.Buttons(function(b, bag, slot)
        local o = S.Layer(b)
        local info = C_Container.GetContainerItemInfo(bag, slot)
        for _, p in ipairs(painters) do p.guard(p.fn, b, bag, slot, info, o, on) end
    end)
end
function S.Dirty()
    if queued then return end
    queued = true
    C_Timer.After(0, Paint)
end

-- (a bag window shown or redrawn: our layer follows)
local hooked = {}
local function Hook()
    for _, f in ipairs(Frames()) do
        if not hooked[f] and f.UpdateItems then
            hooksecurefunc(f, "UpdateItems", S.Dirty)
            hooked[f] = true
        end
    end
end
S.Hook = Hook

local listen = {}
-- fn() when a bag window opens or closes
function S.OnBags(fn) listen[#listen + 1] = fn end
local function BagsChanged()
    S.Dirty()
    for _, fn in ipairs(listen) do pcall(fn) end
end
S.BagsChanged = BagsChanged

IMF.OnLogin(function()
    Hook()
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("ContainerFrame.OpenBag", function() C_Timer.After(0, BagsChanged) end, S)
        EventRegistry:RegisterCallback("ContainerFrame.CloseBag", function() C_Timer.After(0, BagsChanged) end, S)
    end
end)

local m = IMF.Module("SatchelBags")
function m.Apply()
    Hook()
    BagsChanged()
end

---------------------------------------------------------------------------
-- Small helpers the pieces share
---------------------------------------------------------------------------
function S.Loaded(name)
    local fn = C_AddOns and C_AddOns.IsAddOnLoaded or _G.IsAddOnLoaded
    if not fn then return false end
    local ok, v = pcall(fn, name)
    return ok and v and true or false
end

function S.Money(copper)
    if type(copper) ~= "number" then return "?" end
    local fn = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString) or _G.GetCoinTextureString
    if fn then
        local ok, s = pcall(fn, copper)
        if ok and type(s) == "string" then return s end
    end
    return ("%dg %ds %dc"):format(copper / 10000, (copper / 100) % 100, copper % 100)
end

-- Item info that may still be loading: nil until the game has it
function S.ItemInfo(link)
    local get = C_Item and C_Item.GetItemInfo or _G.GetItemInfo
    if not (get and link) then return nil end
    local ok, name, _, quality, _, minLevel, _, _, _, equipLoc, _, sell, classID, subclassID = pcall(get, link)
    if not ok or not name then return nil end
    return { name = name, quality = quality, minLevel = minLevel, equipLoc = equipLoc, sell = sell,
        classID = classID, subclassID = subclassID }
end

-- (the game said it has an item's info now: redraw)
local loader = CreateFrame("Frame")
loader:RegisterEvent("GET_ITEM_INFO_RECEIVED")
loader:SetScript("OnEvent", function() if S.BagsOpen() then S.Dirty() end end)

IMF.Command("satchel", function(rest)
    rest = (rest or ""):lower()
    if rest == "full" and S.Discard then S.Discard.Report()
    elseif rest == "sort" and S.Cleanup then S.Cleanup.Sort()
    elseif rest == "source" and S.Upgrades then S.Upgrades.Report()
    else
        IMF.Print("/imf satchel full - what Satchel would throw away")
        IMF.Print("/imf satchel sort - clean up the bags")
        IMF.Print("/imf satchel source - where the upgrade arrows come from")
    end
end, "/imf satchel [full | sort | source] - the bag helpers")
