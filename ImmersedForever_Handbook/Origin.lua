-- Where the recipes nobody teaches or sells come from: which quest and who
-- starts it, which enemies drop it and where (Data/Sources.lua)
local IMF = ImmersedForever
local A = IMF.Handbook
local O = {}
A.Origin = O

local function Dungeon(id)
    local name = id ~= 0 and A.Words(A.Call(GetRealZoneText, id))
    return name or nil
end
local function Area(id) return C_Map and A.Words(A.Call(C_Map.GetAreaInfo, id)) or nil end

-- (a person or thing of A.From: { name, where, map, x, y, yards })
local function Who(i)
    local f = A.From[i]
    if not f or (f[2] ~= 0 and A.Side() and f[2] ~= A.Side()) then return nil end
    local w = { name = f[1], where = Dungeon(f[3]), map = f[4], x = f[5], y = f[6] }
    if w.map then
        w.where = w.where or A.Way.Zone(w.map)
        w.yards = A.Way.Yards(w)
    end
    return w
end
local function All(list)
    local out, seen = {}, {}
    for _, i in ipairs(list or {}) do
        local w = Who(i)
        if w and not seen[w.name .. (w.where or "")] then
            seen[w.name .. (w.where or "")] = true
            out[#out + 1] = w
        end
    end
    -- (the nearest first; the ones with no place on a map last)
    table.sort(out, function(a, b)
        local x, y = a.yards or a.map and 1e8 or 1e9, b.yards or b.map and 1e8 or 1e9
        if x ~= y then return x < y end
        return a.name < b.name
    end)
    return out
end
local function Quests(e)
    local out, seen = {}, {}
    for _, q in ipairs(e.quests or {}) do
        if (q[4] == 0 or q[4] == A.Side()) and not seen[q[1]] then
            seen[q[1]] = true
            local log = C_QuestLog
            out[#out + 1] = { quest = q[1], name = log and A.Words(A.Call(log.GetTitleForQuestID, q[1])) or q[2], level = q[3],
                by = Who(q[5]), done = IMF.Game.QuestDone(q[1]) == true }
        end
    end
    return out
end

local KINDS = { { "drop", "Dropped by", "dropped by " }, { "pick", "Pickpocketed from", "pickpocketed from " },
    { "chest", "Found in", "found in " }, { "inside", "Inside", "inside " } }

-- In a few words, for a row: "dropped by Hydrospawn, Dire Maul"; and the
-- nearest place to go for it, or nil
function O.Short(spell)
    local e = A.Sources[spell]
    if not e then return nil end
    local q = Quests(e)[1]
    if q then return "quest: " .. q.name, q.by and q.by.map and q.by or nil end
    for _, k in ipairs(KINDS) do
        local list = All(e[k[1]])
        if #list > 0 then
            return k[3] .. list[1].name .. (list[1].where and ", " .. list[1].where or "") .. (#list > 1 and " and others" or ""),
                list[1].map and list[1] or nil
        end
    end
    -- (many a rare drop can be fished up in a crate too: said only when that's the way)
    if e.zone then return "dropped in " .. (Area(e.zone[1]) or "one zone") end
    if e.world then return ("a rare drop, enemies level %d to %d"):format(e.world[1], e.world[2]) end
    if e.fish then return "fished in " .. (Area(e.fish[1]) or "some waters") end
end

-- All of it, as lines of the window's right side
function O.Lines(spell)
    local e, out = A.Sources[spell], {}
    if not e then return out end
    local function Add(l) out[#out + 1] = l end
    local function Person(w, sub)
        -- (one with a place can be picked, and X leads there)
        Add({ kind = w.map and "place" or "from", text = w.name, place = w.map and w or nil,
            sub = sub or w.where and (w.where .. (w.yards and IMF.Distance and ", " .. IMF.Distance(w.yards) or "")) or nil })
    end
    local quests = Quests(e)
    if #quests > 0 then Add({ kind = "head", text = "From a quest" }) end
    for _, q in ipairs(quests) do
        local by = q.by
        Add({ kind = by and by.map and "place" or "from", text = q.name, place = by and by.map and by or nil, dim = q.done,
            right = q.done and "done" or nil,
            sub = (q.level > 0 and "level " .. q.level or "") .. (by and (q.level > 0 and ", " or "") .. "from " .. by.name
                .. (by.where and ", " .. by.where or "") or "") })
    end
    for _, k in ipairs(KINDS) do
        local list = All(e[k[1]])
        if #list > 0 then Add({ kind = "head", text = k[2] }) end
        for i, w in ipairs(list) do if i <= 5 then Person(w) end end
        if #list > 5 then Add({ kind = "text", text = ("and %d more"):format(#list - 5) }) end
    end
    for _, k in ipairs({ { "fish", "Fished in" }, { "zone", "Any enemy in" } }) do
        local names, seen = {}, {}
        for _, area in ipairs(e[k[1]] or {}) do
            local name = Area(area)
            if name and not seen[name] then
                seen[name] = true
                names[#names + 1] = name
            end
        end
        if #names > 0 then Add({ kind = "head", text = k[2] }) end
        for i, name in ipairs(names) do if i <= 4 then Add({ kind = "from", text = name }) end end
        if #names > 4 then Add({ kind = "text", text = ("and %d more"):format(#names - 4) }) end
    end
    if e.world then
        Add({ kind = "head", text = "A rare drop" })
        Add({ kind = "from", text = ("Any enemy from level %d to %d"):format(e.world[1], e.world[2]), sub = "often easier to find at the auction house" })
    end
    return out
end
