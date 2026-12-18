-- Creel: your pole and lures. Starting to fish from the quick menu or the
-- binding puts the best pole in your bags in your hands and remembers what
-- you held (kept per character, so a /reload or a logout still gives it
-- back); ending it puts those back. In a fight the game won't let an addon
-- swap gear by itself: the cast button does it with a /equipslot macro
-- (Buttons.lua), and anything left over is put back when the fight ends.
local IMF = ImmersedForever
local C = IMF.Creel

local G = {}
C.Gear = G

local MAIN, OFF = 16, 17
local POLE_CLASS, POLE_SUBCLASS = 2, 20
-- (fishing bonus of the poles we know; any other pole counts by quality and level)
G.POLES = {
    [6256] = 0, [12225] = 3, [6365] = 5, [6366] = 15, [6367] = 20, [25978] = 20, [19022] = 25,
    [45858] = 25, [44050] = 30, [19970] = 35, [45991] = 30, [45992] = 30,
}
-- (lures, the strongest first)
G.LURES = { 6533, 34861, 46006, 7307, 6532, 6811, 6530, 6529 }

local function Num(v) return IMF.Number(v) and v or nil end

local function Instant(item)
    if not (C_Item and C_Item.GetItemInfoInstant) then return nil end
    local ok, id, _, _, _, _, class, subclass = pcall(C_Item.GetItemInfoInstant, item)
    if ok then return id, class, subclass end
end

function G.IsPole(item)
    if not item then return false end
    local id, class, subclass = Instant(item)
    if id and G.POLES[id] then return true end
    return class == POLE_CLASS and subclass == POLE_SUBCLASS
end

function G.PoleInHand()
    local id = GetInventoryItemID and C.Call(GetInventoryItemID, "player", MAIN)
    return Num(id) and G.IsPole(id) or false
end

function G.ItemName(item)
    if type(item) == "string" then
        local name = item:match("|h%[(.-)%]|h")
        if name then return name end
    end
    local get = C_Item and C_Item.GetItemNameByID
    local name = get and C.Call(get, type(item) == "string" and tonumber(item:match("item:(%d+)")) or item)
    if type(name) == "string" and not IMF.Secret(name) then return name end
end

-- How good a pole is: its fishing bonus first, then quality and level
local function Score(id, link)
    local bonus = G.POLES[id] or 0
    local quality, level = 1, 0
    if C_Item and C_Item.GetItemInfo then
        local ok, _, _, q, l = pcall(C_Item.GetItemInfo, link or id)
        if ok then quality, level = Num(q) or 1, Num(l) or 0 end
    end
    return bonus * 10000 + quality * 1000 + level
end

-- Every item in your bags: fn(id, link, bag, slot)
local function EachBagItem(fn)
    local bags = IMF.BagIDs and IMF.BagIDs() or { 0, 1, 2, 3, 4 }
    local count = C_Container and C_Container.GetContainerNumSlots
    local info = C_Container and C_Container.GetContainerItemInfo
    if not (count and info) then return end
    for _, bag in ipairs(bags) do
        local ok, n = pcall(count, bag)
        for slot = 1, (ok and Num(n)) or 0 do
            local okI, it = pcall(info, bag, slot)
            if okI and type(it) == "table" and Num(it.itemID) then
                if fn(it.itemID, it.hyperlink, bag, slot) then return end
            end
        end
    end
end

-- The best pole in your bags: its link (or id), or nil
function G.BestPole()
    local best, bestScore
    EachBagItem(function(id, link)
        if G.IsPole(id) then
            local sc = Score(id, link)
            if not bestScore or sc > bestScore then best, bestScore = link or id, sc end
        end
    end)
    return best
end

-- The best lure in your bags: its id, or nil
function G.BestLure()
    local count = C_Item and C_Item.GetItemCount or _G.GetItemCount
    if not count then return nil end
    for _, id in ipairs(G.LURES) do
        local ok, n = pcall(count, id)
        if ok and Num(n) and n > 0 then return id end
    end
end

---------------------------------------------------------------------------
-- Swapping
---------------------------------------------------------------------------
local busyUntil = 0
function G.Busy() return GetTime() < busyUntil end

local function Equip(item, slot)
    local equip = (C_Item and C_Item.EquipItemByName) or _G.EquipItemByName
    if not (equip and item) then return false end
    busyUntil = GetTime() + 1.5
    return pcall(equip, item, slot)
end

-- What you held, kept until it's back in your hands
function G.Held() return C.Char().hands end

-- The pole in your hands (what you held kept first). False: none to put on
function G.EquipPole()
    if IMF.InCombat() then return false end
    if G.PoleInHand() then return true end
    local pole = G.BestPole()
    if not pole then return false end
    local mh = GetInventoryItemLink and C.Call(GetInventoryItemLink, "player", MAIN)
    local oh = GetInventoryItemLink and C.Call(GetInventoryItemLink, "player", OFF)
    if mh or oh then
        C.Char().hands = { main = type(mh) == "string" and mh or nil, off = type(oh) == "string" and oh or nil }
    else
        C.Char().hands = nil
    end
    Equip(pole, MAIN)
    if C.Buttons then C.Buttons.Update() end
    return true
end

-- What you held back in your hands (out of a fight; in one, after it)
local offLater
function G.Restore()
    local held = G.Held()
    if not held then return end
    if IMF.InCombat() then
        G.pending = true
        return
    end
    G.pending = nil
    if held.main and G.PoleInHand() then Equip(held.main, MAIN) end
    if held.off then
        -- (the off hand once the main hand's in: a two-handed pole goes first)
        offLater = held.off
        C_Timer.After(0.4, function()
            if offLater and not IMF.InCombat() then Equip(offLater, OFF) end
            offLater = nil
        end)
    end
    C.Char().hands = nil
    if C.Buttons then C.Buttons.Update() end
end

-- A fight's over: the cast button may have put them back already
function G.AfterFight()
    local held = G.Held()
    if not held then return end
    if not G.PoleInHand() then
        -- (back in your hands, by the button or by you)
        C.Char().hands = nil
        return
    end
    if G.pending and not C.on then G.Restore() end
end

-- The /equipslot lines the cast button runs in a fight, or nil
function G.WeaponsMacro()
    local held = G.Held()
    if not held then return nil end
    local lines = {}
    local main, off = held.main and G.ItemName(held.main), held.off and G.ItemName(held.off)
    if main then lines[#lines + 1] = "/equipslot " .. MAIN .. " " .. main end
    if off then lines[#lines + 1] = "/equipslot " .. OFF .. " " .. off end
    return #lines > 0 and table.concat(lines, "\n") or nil
end

-- The lure's macro: on the pole in your main hand
function G.LureMacro()
    local lure = G.BestLure()
    if not lure then return nil end
    return "/stopcasting\n/use item:" .. lure .. "\n/use " .. MAIN
end
