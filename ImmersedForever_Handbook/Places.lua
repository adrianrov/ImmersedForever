-- Where the trainers are, which is the nearest, and the way there.
-- Profession trainers and the merchants who sell recipes: Data/Recipes.lua.
-- Class trainers aren't in that data: the ones you've visited are
-- remembered, and QuestieDB is asked when it's installed.
local IMF = ImmersedForever
local A = IMF.Handbook
local P = {}
A.Way = P

local function World(map, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local ok, continent, pos = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
    if not (ok and pos and IMF.Number(continent)) then return nil end
    local wx, wy = pos:GetXY()
    if IMF.Number(wx) and IMF.Number(wy) then return continent, wx, wy end
end

-- You: { map, x, y (0 to 1), continent, wx, wy }, or nil in an instance
function P.Me()
    local map = C_Map and A.Call(C_Map.GetBestMapForUnit, "player")
    if not IMF.Number(map) then return nil end
    local pos = A.Call(C_Map.GetPlayerMapPosition, map, "player")
    if type(pos) ~= "table" then return { map = map } end
    local x, y = pos:GetXY()
    if not (IMF.Number(x) and IMF.Number(y)) then return { map = map } end
    local c, wx, wy = World(map, x, y)
    return { map = map, x = x, y = y, continent = c, wx = wx, wy = wy }
end

function P.Yards(place, me)
    me = me or P.Me()
    if not (me and me.continent and place) then return nil end
    local c, wx, wy = World(place.map, place.x / 100, place.y / 100)
    if c ~= me.continent then return nil end
    return math.sqrt((wx - me.wx) ^ 2 + (wy - me.wy) ^ 2)
end

function P.Zone(map)
    local info = C_Map and A.Call(C_Map.GetMapInfo, map)
    return type(info) == "table" and A.Words(info.name) or nil
end
-- "Thuwd, Orgrimmar"
function P.Text(place)
    if not place then return nil end
    local zone = P.Zone(place.map)
    return place.name .. (zone and (", " .. zone) or "")
end

-- The nearest of some places: by yards on your continent, else on your map,
-- else the first
function P.Nearest(places)
    local me = P.Me()
    local best, bestD
    for _, pl in ipairs(places) do
        local d = P.Yards(pl, me)
        if not d then d = (me and pl.map == me.map) and 1e6 or 1e7 end
        if not bestD or d < bestD then best, bestD = pl, d end
    end
    if best then best.yards = bestD < 1e6 and bestD or nil end
    return best
end

-- A set of Data/Recipes.lua: every place in it your side can use; and
-- whether anyone in it is (a trainer can be known without a place)
function P.Set(n)
    local out, any = {}, false
    local side = A.Side()
    for _, i in ipairs(A.Places.sets[n] or {}) do
        local npc = A.Places.npcs[i]
        if npc and (npc[2] == 0 or not side or npc[2] == side) then
            any = true
            for k = 3, #npc, 3 do
                out[#out + 1] = { name = npc[1], map = npc[k], x = npc[k + 1], y = npc[k + 2] }
            end
        end
    end
    return out, any
end
function P.Near(n)
    if not n or n == 0 then return nil end
    return P.Nearest((P.Set(n)))
end
local usable = {}
function P.Usable(n)
    if not n or n == 0 then return false end
    local key = n .. (A.Side() or "")
    if usable[key] == nil then usable[key] = select(2, P.Set(n)) end
    return usable[key]
end

---------------------------------------------------------------------------
-- Your class trainer
---------------------------------------------------------------------------
local fromQuestie = nil   -- (nil: not asked yet)
local scan
-- QuestieDB's people with your class's trainer title (English clients: the
-- title is a phrase it translates). Thousands of names, so a few at a time.
local function AskQuestie()
    fromQuestie = {}
    local q = IMF.Game.Questie()
    local token = select(2, A.Call(UnitClass, "player"))
    local npc = q and q.Npc
    if not (npc and type(token) == "string" and (GetLocale() or ""):sub(1, 2) == "en") then return end
    local ids = A.Call(npc.GetAllIds)
    if type(ids) ~= "table" then return end
    local title = token:sub(1, 1) .. token:sub(2):lower() .. " Trainer"
    local side = A.Side()
    scan = coroutine.wrap(function()
        local n = 0
        for k, v in pairs(ids) do
            local id = type(v) == "number" and v or k
            if A.Call(npc.subName, id) == title then
                local to = A.Call(npc.friendlyToFaction, id)
                if type(to) ~= "string" or not side or to:find(side, 1, true) then
                    for area, points in pairs(A.Call(npc.spawns, id) or {}) do
                        local map, at = A.Places.areas[area], type(points) == "table" and points[1]
                        if map and type(at) == "table" and tonumber(at[1]) then
                            fromQuestie[#fromQuestie + 1] = { name = A.Words(A.Call(npc.name, id)) or title,
                                map = map, x = at[1], y = at[2] }
                        end
                    end
                end
            end
            n = n + 1
            if n % 200 == 0 then coroutine.yield(true) end
        end
        return false
    end)
end
local stepper = CreateFrame("Frame")
stepper:Hide()
function P.Step()
    local ok, more = pcall(scan)
    if ok and more then return true end
    scan = nil
    stepper:Hide()
    if A.Redraw then A.Redraw() end
    if A.Step then A.Step.Soon() end
    return false
end
stepper:SetScript("OnUpdate", function() if scan then P.Step() end end)

function P.ClassTrainer()
    if fromQuestie == nil then
        AskQuestie()
        if scan then stepper:Show() end
    end
    local all = {}
    for _, t in ipairs(A.Char().trainers) do all[#all + 1] = { name = t.name, map = t.map, x = t.x, y = t.y, visited = true } end
    for _, t in ipairs(fromQuestie) do all[#all + 1] = t end
    return P.Nearest(all)
end
function P.ForgetQuestie() fromQuestie = nil end

-- (whether the open trainer teaches any of these: { level, spell }; a
-- weapon master or a riding trainer teaches none of your class's spells)
function P.Teaches(list)
    local n = A.Call(GetNumTrainerServices)
    if not IMF.Number(n) then return false end
    local names = {}
    for _, e in ipairs(list or {}) do names[A.SpellName(e[2])] = true end
    names["..."] = nil
    for i = 1, n do
        local name = A.Words((A.Call(GetTrainerServiceInfo, i)))
        if name and names[name] then return true end
    end
    return false
end

-- (a trainer's window opened: a class trainer is remembered, with where
-- you stand; answers the page they go with, the profession of one who
-- teaches one, and the class page's list)
function P.Visit()
    local name = A.Words(A.Call(UnitName, "npc"))
    if A.Call(IsTradeskillTrainer) == true then
        for _, p in ipairs(A.Professions()) do
            for _, k in ipairs(A.Ranks[p.line]) do
                for _, i in ipairs(A.Places.sets[k[7]] or {}) do
                    if A.Places.npcs[i][1] == name then return "professions", p.line end
                end
            end
        end
        return "professions"
    end
    local me = P.Me()
    local token = select(2, A.Call(UnitClass, "player")) or ""
    local class = P.Teaches(A.Spells[token])
    if class and name and me and me.x then
        local list = A.Char().trainers
        for i = #list, 1, -1 do if list[i].name == name then table.remove(list, i) end end
        table.insert(list, 1, { name = name, map = me.map, x = me.x * 100, y = me.y * 100 })
        while #list > 12 do table.remove(list) end
    end
    if class then return "class", nil, "spells" end
    if P.Teaches(A.Spells.weapons) then return "class", nil, "weapons" end
    if P.Teaches(A.Spells.pet[token]) then return "class", nil, "pet" end
end

---------------------------------------------------------------------------
-- The way: your map pin, tracked, so the game's marker and Lens's arrow and
-- compass lead there. Taken off when you arrive, and the quest you were
-- following is followed again.
---------------------------------------------------------------------------
P.ARRIVED = 10    -- yards
local way
local walk = CreateFrame("Frame")
walk:Hide()

local function Ours()
    local point = way and A.Call(C_Map.GetUserWaypoint)
    if type(point) ~= "table" or point.uiMapID ~= way.map or type(point.position) ~= "table" then return false end
    return math.abs((point.position.x or 0) - way.x / 100) < 0.002 and math.abs((point.position.y or 0) - way.y / 100) < 0.002
end

-- What Lens calls the pin: its name, when it's ours
function IMF.WayName() return way and Ours() and way.name or nil end

function P.Stop()
    if not way then return end
    local quest = way.quest
    if Ours() then
        A.Call(C_Map.ClearUserWaypoint)
        if quest and C_SuperTrack then A.Call(C_SuperTrack.SetSuperTrackedQuestID, quest) end
    end
    way = nil
    walk:Hide()
end

-- True and the words to say, or false and why
function P.Show(place)
    if not place then return false, "No place known for that yet." end
    local text = ("%s (%.0f, %.0f)"):format(P.Text(place), place.x, place.y)
    local map = C_Map
    if map and map.SetUserWaypoint and UiMapPoint and A.Call(map.CanSetUserWaypointOnMap, place.map) == true then
        local quest = C_SuperTrack and A.Call(C_SuperTrack.GetSuperTrackedQuestID)
        local before = way and way.quest
        local point = A.Call(UiMapPoint.CreateFromCoordinates, place.map, place.x / 100, place.y / 100)
        if point and pcall(map.SetUserWaypoint, point) then
            way = { map = place.map, x = place.x, y = place.y, name = place.name,
                quest = IMF.Number(quest) and quest ~= 0 and quest or before }
            if C_SuperTrack then A.Call(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
            walk:Show()
            return true, "On your map: " .. text
        end
    end
    local tomtom = _G.TomTom
    if type(tomtom) == "table" and tomtom.AddWaypoint and pcall(tomtom.AddWaypoint, tomtom, place.map, place.x / 100, place.y / 100,
        { title = place.name, from = "Handbook" }) then
        return true, "TomTom shows the way: " .. text
    end
    return false, "The game won't take a pin on that map. It's at " .. text
end

function P.Walk()
    if not way then walk:Hide() return end
    if not Ours() then way = nil walk:Hide() return end   -- (you moved the pin, or took it off)
    local yards = P.Yards(way)
    if yards and yards <= P.ARRIVED then P.Stop() end
end
local since = 0
walk:SetScript("OnUpdate", function(_, elapsed)
    since = since + elapsed
    if since < 1 then return end
    since = 0
    P.Walk()
end)
