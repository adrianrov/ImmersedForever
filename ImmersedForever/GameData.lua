-- Game data every component may read (IMF.Game):
--   professions  the character's (skill lines), from the game's profession
--                list or its skill lines
--   recipes      the game's recipe tables (Data/Recipes.lua): what an item is
--                a reagent for, the recipe an item teaches, the tools
--   quests       QuestieDB, when installed (the Questie team's data addon,
--                read through its contract API, GetLibQuestieDB; never copied
--                into this addon): the quests an item is needed for that the
--                character can still do, where an item drops or is sold
-- Each answer is nil (or empty) when its source isn't there.
local IMF = ImmersedForever
local G = {}
IMF.Game = G

local R = function() return IMF.Data and IMF.Data.Recipes or {} end

---------------------------------------------------------------------------
-- Professions: { [skill line] = rank }
---------------------------------------------------------------------------
local mine
function G.Professions()
    if mine then return mine end
    mine = {}
    local skills = R().skills or {}
    local byName = {}
    for id, english in pairs(skills) do
        byName[english:lower()] = id
        local get = C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName
        if get then
            local ok, name = pcall(get, id)
            if ok and type(name) == "string" and name ~= "" then byName[name:lower()] = id end
        end
    end
    local function add(id, rank)
        if id then mine[id] = math.max(mine[id] or 0, tonumber(rank) or 1) end
    end
    if GetProfessions and GetProfessionInfo then
        local list = { pcall(GetProfessions) }
        for i = 2, #list do
            if list[i] then
                local ok, name, _, rank, _, _, _, line = pcall(GetProfessionInfo, list[i])
                if ok then add(skills[line] and line or (type(name) == "string" and byName[name:lower()]), rank) end
            end
        end
    end
    if GetNumSkillLines and GetSkillLineInfo then
        local ok, n = pcall(GetNumSkillLines)
        for i = 1, (ok and type(n) == "number") and n or 0 do
            local okL, name, header, _, rank = pcall(GetSkillLineInfo, i)
            if okL and not header and type(name) == "string" then add(byName[name:lower()], rank) end
        end
    end
    return mine
end
function G.SkillName(line) return (R().skills or {})[line] end

---------------------------------------------------------------------------
-- Recipes
---------------------------------------------------------------------------
local index
local function Index()
    if index then return index end
    index = { uses = {}, teaches = {}, makes = {} }
    for spell, row in pairs(R().recipes or {}) do
        local line, makes, _, taughtBy = row[1], row[2], row[3], row[4]
        if taughtBy and taughtBy ~= 0 then index.teaches[taughtBy] = spell end
        if makes and makes ~= 0 then index.makes[makes] = index.makes[makes] or spell end
        for i = 5, #row, 2 do
            local reagent = row[i]
            local list = index.uses[reagent]
            if not list then list = {}; index.uses[reagent] = list end
            list[#list + 1] = spell
        end
    end
    return index
end
G.RecipeIndex = Index

-- The skill line of one of the character's professions that uses the item
-- as a reagent, or nil (known: another character's professions)
function G.ReagentFor(itemID, known)
    local idx = Index()
    known = known or G.Professions()
    for _, spell in ipairs(idx.uses[itemID] or {}) do
        local row = R().recipes[spell]
        if row and known[row[1]] then return row[1] end
    end
end

-- The recipe an item teaches: skill line, whether the character has that
-- profession, the recipe spell; nil when it teaches none
function G.Teaches(itemID)
    local spell = Index().teaches[itemID]
    local row = spell and R().recipes[spell]
    if not row then return nil end
    return row[1], G.Professions()[row[1]] ~= nil, spell
end

-- The tools: item -> skill lines; class tools: item -> a bit per class id
function G.Tools() return R().tools or {} end
function G.ClassTools() return R().classTools or {} end

---------------------------------------------------------------------------
-- QuestieDB (when installed): read live, through its contract
---------------------------------------------------------------------------
local lib, asked = nil, false
function G.Questie()
    if asked then return lib end
    asked = true
    local get = _G.GetLibQuestieDB
    if type(get) == "function" then
        local ok, l = pcall(get, 6, "ImmersedForever")
        if ok and type(l) == "table" then lib = l end
    end
    return lib
end
function G.HasQuestie() return G.Questie() ~= nil end

local function Done(questID)
    local log = C_QuestLog
    if log and log.IsQuestFlaggedCompleted then
        local ok, v = pcall(log.IsQuestFlaggedCompleted, questID)
        return ok and v == true
    end
    return false
end
G.QuestDone = Done

-- (a QuestieDB mask holding a bit: plain arithmetic, the masks pass 32 bits)
local function HasBit(mask, bit)
    if type(mask) ~= "number" or mask == 0 then return true end
    if type(bit) ~= "number" or bit <= 0 then return true end
    return math.floor(mask / bit) % 2 == 1
end

local function Get(entity, field, id)
    local fn = entity and entity[field]
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, id)
    if ok then return v end
end

-- Whether the character can still do a quest: not done, its race and class,
-- not shut out by a quest it's exclusive with, not past a level cap
function G.CanStillDo(questID)
    local q = G.Questie()
    if not q or Done(questID) then return false end
    local Q = q.Quest
    if Get(Q, "Exists", questID) == false then return false end
    local enum = q.Enum or {}
    local _, _, raceID = UnitRace("player")
    local races = Get(Q, "requiredRaces", questID)
    local raceBit = enum.raceMaskById and raceID and enum.raceMaskById[raceID]
    if races and races ~= 0 and raceBit and not HasBit(races, raceBit) then return false end
    local _, class = UnitClass("player")
    local classes = Get(Q, "requiredClasses", questID)
    local classBit = enum.classKeys and class and enum.classKeys[class]
    if classes and classes ~= 0 and classBit and not HasBit(classes, classBit) then return false end
    local maxLevel = Get(Q, "requiredMaxLevel", questID)
    local level = UnitLevel("player")
    if type(maxLevel) == "number" and maxLevel > 0 and IMF.Number(level) and level > maxLevel then return false end
    for _, other in ipairs(Get(Q, "exclusiveTo", questID) or {}) do
        if Done(other) then return false end
    end
    return true
end

-- The quests (ids) that ask for an item as an objective and that the
-- character can still do; cached until a quest is done or the level changes
local needCache = {}
function G.QuestsNeeding(itemID)
    if not itemID then return {} end
    local cached = needCache[itemID]
    if cached then return cached end
    local out = {}
    local q = G.Questie()
    if q then
        for _, questID in ipairs(Get(q.Item, "relatedQuests", itemID) or {}) do
            local objectives = Get(q.Quest, "objectives", questID)
            local items = type(objectives) == "table" and objectives[3]
            local asks = false
            for _, o in ipairs(type(items) == "table" and items or {}) do
                if type(o) == "table" and o[1] == itemID then asks = true end
            end
            if asks and G.CanStillDo(questID) then out[#out + 1] = questID end
        end
    end
    needCache[itemID] = out
    return out
end

function G.QuestName(questID)
    local q = G.Questie()
    return q and Get(q.Quest, "name", questID) or nil
end

-- Where an item comes from: { drops = n creatures, vendors = n, quests = n }
function G.Sources(itemID)
    local q = G.Questie()
    if not q then return nil end
    local function n(t) return type(t) == "table" and #t or 0 end
    return { drops = n(Get(q.Item, "npcDrops", itemID)), objects = n(Get(q.Item, "objectDrops", itemID)),
        vendors = n(Get(q.Item, "vendors", itemID)), quests = n(Get(q.Item, "questRewards", itemID)) }
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "SKILL_LINES_CHANGED", "TRADE_SKILL_LIST_UPDATE", "LEARNED_SPELL_IN_TAB", "QUEST_TURNED_IN",
    "PLAYER_LEVEL_UP", "QUEST_ACCEPTED", "QUEST_REMOVED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
    if event == "SKILL_LINES_CHANGED" or event == "TRADE_SKILL_LIST_UPDATE" or event == "LEARNED_SPELL_IN_TAB" then
        mine = nil
    else
        wipe(needCache)
    end
end)
