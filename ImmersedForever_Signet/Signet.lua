-- Immersed Forever: Signet. The auction house with the controller, a tab of
-- the game's own window (or beside it; never replacing it):
--   Upgrades  gear that beats what a character wears, slot by slot, within
--             a budget: the Top pick (the biggest gain) and the Best deal (the
--             most gain for each gold) in each slot; hold A to buy
--   Consumables  food, potions and the like for the character's level
--   Buy       the game's own Buy tab on the pad: search, filters, listings,
--             buyout or bid
--   Sell      what Satchel says is worth more here than at a vendor, priced
--             from Auctionator's scans; hold A to post
--   Auctions  your own: undercut ones first, cancel, relist what came back
--   Crafting  what your professions make, at today's prices: reagents'
--             cost against the sale price, the most profit first
-- Prices come from Auctionator when it's installed (its scans, never a scan
-- of ours competing with them for the server's limit) and from the live
-- searches the tabs make. Gear is scored by the core (IMF.Items); what's
-- worth selling is the core's "verdict" source: Satchel's when installed,
-- else the core's simple one. Needs only the core.
local IMF = ImmersedForever
local Items = IMF.Items

local SG = IMF.Component({ key = "signet", title = "Signet", addon = "ImmersedForever_Signet",
    icon = 133785, about = "The auction house: buying, selling, crafting.",   -- (INV_Misc_Coin_02)
    notes = "The auction house with the controller: upgrades within your budget, selling priced from Auctionator." })
IMF.Signet = SG

IMF.RegisterDefaults({
    signet = {
        enabled = true, openWithAH = true, place = "tab", side = "auto",
        -- (the game's pad pointer while the pad drives Signet: "hide" or "keep")
        padPointer = "hide",
        -- budget: "carry" (what you carry, less a reserve), "limit", "none"
        budget = "carry", limit = 10, reserve = 0,
        -- upgrades
        profile = "me", view = "slots", sort = "gain", perSlot = 3, beyond = false, hideEmpty = false,
        levelsBelow = 15, autoScan = true,
        -- filters: the least gain shown (%), Best deal by "price" or "cost"
        -- (what it costs you), a Pawn scale for each character ("" built in)
        minGain = 0, valueBy = "price", pawnScales = {}, trees = {},
        customName = "Another character", customClass = "WARRIOR", customTree = 0, customLevel = 20,
        -- selling
        -- (worth selling here: the usual price, after the cut and the
        -- deposit, beats a vendor by this many copper)
        undercut = 1, duration = 3, noPrice = true, sellMinGain = 100,
        -- selling: how far under the lowest ("1c", "1s", "1%", "5%", "0"),
        -- the price it starts from, how many, never under a vendor's, more
        undercutBy = "1%", pricing = "undercut", sellQty = "all", vendorFloor = true, sellOthers = true,
        tooltip = true, lastPrices = {}, autoFullScan = true,
        chars = {},
    },
})

-- (1.6.0: only what you can afford and no empty slots by default, once
-- for settings saved before)
IMF.OnLogin(function()
    local s = _G.ImmersedForeverDB and _G.ImmersedForeverDB.signet
    if not s or s.filters16 then return end
    s.beyond, s.hideEmpty, s.filters16 = false, true, true
end)
-- (1.8.1: every slot shown again, those you wear nothing in too: what was
-- wrong was what lay beyond the budget, not the slots; once)
IMF.OnLogin(function()
    local s = _G.ImmersedForeverDB and _G.ImmersedForeverDB.signet
    if not s or s.slots181 then return end
    s.hideEmpty, s.slots181 = false, true
end)
-- (1.9.0: Sell lists everything you can sell, once)
IMF.OnLogin(function()
    local s = _G.ImmersedForeverDB and _G.ImmersedForeverDB.signet
    if not s or s.sell19 then return end
    s.sellOthers, s.sell19 = true, true
end)
-- (1.8.0: auctions last the longest by default, once)
IMF.OnLogin(function()
    local s = _G.ImmersedForeverDB and _G.ImmersedForeverDB.signet
    if not s or s.sell18 then return end
    s.duration, s.sell18 = 3, true
end)

---------------------------------------------------------------------------
-- Money
---------------------------------------------------------------------------
SG.Money = IMF.Money
local GOLD = 10000

-- The budget in copper, nil for none; its words
function SG.Budget()
    local s = IMF.DB("signet")
    if s.budget == "none" then return nil, "No limit" end
    if s.budget == "limit" then
        local c = math.floor((s.limit or 0) * GOLD)
        return c, "A limit you set"
    end
    local c = math.max(0, (GetMoney() or 0) - math.floor((s.reserve or 0) * GOLD))
    return c, (s.reserve or 0) > 0 and "What you carry, less your reserve" or "What you carry"
end

local MODES = { "carry", "limit", "none" }
function SG.NextBudget()
    local s = IMF.DB("signet")
    local i = 1
    for n, m in ipairs(MODES) do if m == s.budget then i = n end end
    s.budget = MODES[i % #MODES + 1]
end

-- The auction house price of an item from the prices source (Auctionator
-- when installed: the core's Sources page), or nil
-- (a price, and whose it is: "auctionator", "own"...)
function SG.AuctionPrice(link)
    local p = IMF.Use("prices")
    local v = p and link and p.Auction(link) or nil
    if v then return v, p.key end
    -- (the chosen source doesn't know it: our own book might)
    if p and p.key ~= "own" and IMF.Prices then
        local own = IMF.Prices.Get(link)
        if own then return own, "own" end
    end
end

---------------------------------------------------------------------------
-- Profiles: whom Upgrades shops for
--   me            the character you play (its talents and gear, live)
--   char:<name>   another of yours: its class, level, talents and gear as
--                 of its last login (kept for every character that logs in)
--   custom        a character you describe in the settings (a friend's):
--                 class, talent tree, level; no gear known, so every slot
--                 counts as empty and the best item wins
---------------------------------------------------------------------------
local CLASS_NAMES = {
    WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
    SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid",
}
SG.CLASS_NAMES = CLASS_NAMES
SG.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
-- (the talent trees, in the game's order)
SG.TREES = {
    WARRIOR = { "Arms", "Fury", "Protection" }, PALADIN = { "Holy", "Protection", "Retribution" },
    HUNTER = { "Beast Mastery", "Marksmanship", "Survival" }, ROGUE = { "Assassination", "Combat", "Subtlety" },
    PRIEST = { "Discipline", "Holy", "Shadow" }, SHAMAN = { "Elemental", "Enhancement", "Restoration" },
    MAGE = { "Arcane", "Fire", "Frost" }, WARLOCK = { "Affliction", "Demonology", "Destruction" },
    DRUID = { "Balance", "Feral Combat", "Restoration" },
}

local function Me()
    local name, realm = UnitName("player"), GetRealmName and GetRealmName() or ""
    return (name or "?") .. "-" .. (realm or "")
end
SG.MyKey = Me

-- (this character, kept for when another of yours shops for it)
local function Snapshot()
    local s = IMF.DB("signet")
    local p = Items.Me()
    if not p.class then return end
    local gear = {}
    for slot = 1, 18 do gear[slot] = GetInventoryItemLink("player", slot) end
    s.chars = s.chars or {}
    s.chars[Me()] = { name = UnitName("player"), class = p.class, level = p.level, tree = p.tree, gear = gear,
        time = time and time() or 0 }
end
SG.Snapshot = Snapshot

local function TreeName(class, tree)
    local t = SG.TREES[class]
    return t and tree and t[tree] or nil
end

-- Every profile: { key, label, profile (Satchel's) }
function SG.Profiles()
    local s = IMF.DB("signet")
    local list = {}
    local me = Items.Me()
    local tree = TreeName(me.class, me.tree)
    list[1] = { key = "me", label = "You" .. (tree and (" (" .. tree .. ")") or ""), profile = me }
    local others = {}
    for key, c in pairs(s.chars or {}) do
        if key ~= Me() and c.class then others[#others + 1] = { key = key, c = c } end
    end
    table.sort(others, function(a, b) return a.key < b.key end)
    for _, o in ipairs(others) do
        local c = o.c
        local t = TreeName(c.class, c.tree)
        list[#list + 1] = { key = "char:" .. o.key,
            label = ("%s (%s %d%s)"):format(c.name or o.key, CLASS_NAMES[c.class] or c.class, c.level or 1,
                t and (", " .. t) or ""),
            profile = { key = "char:" .. o.key, class = c.class, level = c.level, tree = c.tree, gear = c.gear } }
    end
    local cu = { name = s.customName, class = s.customClass, tree = s.customTree, level = s.customLevel }
    if cu.class then
        local t = TreeName(cu.class, (cu.tree or 0) > 0 and cu.tree or nil)
        list[#list + 1] = { key = "custom",
            label = ("%s (%s %d%s)"):format(cu.name or "Custom", CLASS_NAMES[cu.class] or cu.class, cu.level or 1,
                t and (", " .. t) or ""),
            profile = { key = "custom:" .. cu.class .. (cu.tree or 0) .. (cu.level or 1), class = cu.class,
                level = cu.level or 1, tree = (cu.tree or 0) > 0 and cu.tree or nil, gear = {} } }
    end
    return list
end

-- (with the Pawn scale chosen for it, on a copy: the shared profile, which
-- Satchel's arrows use too, is never changed)
-- (Pawn installed and nothing chosen for this character: Pawn's scale for
-- its class and talent tree, else its first for the class; "" chosen: the
-- built-in weights)
local function AutoPawn(pr)
    local scales = IMF.Items.PawnScales and IMF.Items.PawnScales() or {}
    if #scales == 0 or not pr.profile then return nil end
    local class = (pr.profile.class or ""):upper()
    local tree = TreeName and TreeName(pr.profile.class, pr.profile.tree)
    local forClass = {}
    for _, sc in ipairs(scales) do
        if class ~= "" and tostring(sc.name):upper():find(class, 1, true) then forClass[#forClass + 1] = sc end
    end
    local pool = #forClass > 0 and forClass or scales
    if tree then
        for _, sc in ipairs(pool) do
            if tostring(sc.label):lower():find(tree:lower(), 1, true) then return sc.name end
        end
    end
    return #forClass > 0 and forClass[1].name or (#scales == 1 and scales[1].name) or nil
end
SG.AutoPawn = AutoPawn

-- (a talent tree chosen for a profile in the filters: over the one found)
function SG.TreeOf(pr)
    local t = (IMF.DB("signet").trees or {})[pr.key]
    if t and t > 0 then return t, true end
    return pr.profile and pr.profile.tree, false
end
SG.TreeName = TreeName

local function WithScale(pr)
    if not pr then return pr end
    local s = IMF.DB("signet")
    local tree, chosen = SG.TreeOf(pr)
    local base = pr
    if chosen and tree ~= pr.profile.tree then
        base = { key = pr.key, label = pr.label, profile = {} }
        for k, v in pairs(pr.profile) do base.profile[k] = v end
        base.profile.tree = tree
        local name = TreeName(pr.profile.class, tree)
        if name and pr.key == "me" then base.label = "You (" .. name .. ")" end
    end
    pr = base
    local scale = (s.pawnScales or {})[pr.key]
    if scale == nil then scale = AutoPawn(pr) end
    if not scale or scale == "" then return pr end
    local copy, prof = {}, {}
    for k, v in pairs(pr) do copy[k] = v end
    for k, v in pairs(pr.profile) do prof[k] = v end
    prof.pawn = scale
    copy.profile = prof
    return copy
end

function SG.Profile()
    local list = SG.Profiles()
    local want = IMF.DB("signet").profile
    for _, p in ipairs(list) do if p.key == want then return WithScale(p) end end
    return WithScale(list[1])
end

function SG.NextProfile()
    local list = SG.Profiles()
    local s = IMF.DB("signet")
    local i = 1
    for n, p in ipairs(list) do if p.key == s.profile then i = n end end
    s.profile = list[i % #list + 1].key
end

local snap = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "CHARACTER_POINTS_CHANGED",
    "PLAYER_LOGOUT" }) do
    snap:RegisterEvent(e)
end
snap:SetScript("OnEvent", function() pcall(Snapshot) end)

local m = IMF.Module("SignetBase")
function m.Apply() end
