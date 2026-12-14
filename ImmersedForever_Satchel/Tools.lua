-- Satchel: profession and class tools (a skinning knife, a mining pick, a
-- fishing pole, a blacksmith hammer, an enchanting rod, Thieves' Tools, a
-- shaman's totems). Junk.lua asks T.Verdict before anything else:
--   kept     a tool for a profession you have (or your class's own), unless
--            another item you carry replaces it
--   spare    replaced: another copy of the same tool; for gathering
--            (skinning, mining, fishing), another tool of that profession
--            that's at least as good; or a multi-tool that covers it
--   other's  a tool for a profession you don't have, or another class's
-- Spare and other's tools are then judged like any item (worth more at the
-- auction house, else junk).
-- The tool list (item -> professions, class tools by class) is the core's
-- game data (Data/Recipes.lua).
local IMF = ImmersedForever
local S = IMF.Satchel
local T = IMF.Module("SatchelTools")
S.Tools = T

local GATHERING = { [186] = true, [356] = true, [393] = true }
local FISHING_POLE, FISHING = 20, 356
local EQUIPPED = { 16, 17, 18 }
local Game = IMF.Game
local function SkillName(line) return Game.SkillName(line) end

-- The character's professions (the core's game data)
local function Mine() return Game.Professions() end
T.Mine = Mine

-- The professions a tool is for (a list), or nil: not a tool
local function LinesOf(itemID, link)
    if not itemID then return nil end
    local tools = Game.Tools()
    if tools[itemID] then return tools[itemID] end
    local it = link and S.ItemInfo(link)
    if it and it.classID == 2 and it.subclassID == FISHING_POLE then return { FISHING } end
end
T.LinesOf = LinesOf

local function MyClassTool(itemID)
    local mask = Game.ClassTools()[itemID]
    if not mask then return nil end
    local ok, _, _, class = pcall(UnitClass, "player")
    if not ok or type(class) ~= "number" then return true end
    return math.floor(mask / 2 ^ (class - 1)) % 2 == 1
end

---------------------------------------------------------------------------
-- Every tool you carry (bags and hands), to see what replaces what
---------------------------------------------------------------------------
local carried
local function ItemIDOf(link)
    local id = type(link) == "string" and link:match("item:(%d+)")
    return id and tonumber(id)
end

local function Rank(link)
    local it = S.ItemInfo(link) or {}
    local ok, ilvl = pcall(C_Item.GetDetailedItemLevelInfo, link)
    return (it.quality or 1) * 1000 + ((ok and IMF.Number(ilvl)) and ilvl or 0)
end

local function Carried()
    if carried then return carried end
    carried = {}
    local function add(link, bag, slot)
        local id = ItemIDOf(link)
        local lines = LinesOf(id, link)
        if lines then
            carried[#carried + 1] = { id = id, link = link, lines = lines, bag = bag, slot = slot,
                rank = Rank(link), order = #carried + 1, worn = bag == nil }
        end
    end
    for _, s in ipairs(EQUIPPED) do
        local link = GetInventoryItemLink("player", s)
        if link then add(link) end
    end
    for _, bag in ipairs(IMF.BagIDs()) do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.hyperlink then add(info.hyperlink, bag, slot) end
        end
    end
    return carried
end

local function Covers(a, b)  -- every profession of b is one of a's
    for _, line in ipairs(b) do
        local found = false
        for _, l in ipairs(a) do if l == line then found = true end end
        if not found then return false end
    end
    return true
end

-- The tool that makes this one spare, or nil
local function ReplacedBy(me)
    for _, o in ipairs(Carried()) do
        if o ~= me and Covers(o.lines, me.lines) then
            local same = o.id == me.id
            local gathering = true
            for _, line in ipairs(me.lines) do if not GATHERING[line] then gathering = false end end
            local multi = #o.lines > 1 and #o.lines > #me.lines
            if same or gathering or multi then
                -- (two that replace each other: the better one stays; even, the one in
                -- hand, then the first found)
                local better = o.rank > me.rank or (o.rank == me.rank and (o.worn or o.order < me.order))
                local oneWay = not Covers(me.lines, o.lines)
                if better or (multi and oneWay) then return o end
            end
        end
    end
end

---------------------------------------------------------------------------
-- The answer for Junk.lua: nil (not a tool), "keep", why; or "spare" /
-- "other", why (judged as any item after)
---------------------------------------------------------------------------
function T.Verdict(bag, slot, itemID, link)
    local mineClass = MyClassTool(itemID)
    if mineClass ~= nil then
        if mineClass then return "keep", "your class's tool" end
        return "other", "another class's tool"
    end
    local lines = LinesOf(itemID, link)
    if not lines then return nil end
    local known, name = Mine(), nil
    for _, line in ipairs(lines) do
        if known[line] then name = SkillName(line) end
    end
    if not name then
        local names = {}
        for _, line in ipairs(lines) do names[#names + 1] = SkillName(line) or "a profession" end
        return "other", "a tool for " .. table.concat(names, " / ") .. ", a profession you don't have"
    end
    local me
    for _, c in ipairs(Carried()) do
        if c.bag == bag and c.slot == slot then me = c end
    end
    local by = me and ReplacedBy(me)
    if by then
        if by.id == me.id then return "spare", "a spare: you carry another" end
        local it = S.ItemInfo(by.link)
        return "spare", "replaced by your " .. (it and it.name or "other tool")
    end
    return "keep", "your " .. name .. " tool"
end

local function Changed()
    carried = nil
end
T.Changed = Changed

local ev = CreateFrame("Frame")
for _, e in ipairs({ "SKILL_LINES_CHANGED", "TRADE_SKILL_LIST_UPDATE", "LEARNED_SPELL_IN_TAB",
    "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function()
    carried = nil
    if S.Junk then S.Junk.Changed() end
end)

function T.Apply() carried = nil end
