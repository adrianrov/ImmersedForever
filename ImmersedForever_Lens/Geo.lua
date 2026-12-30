-- Where things are from you: quests (the focused one and the tracked ones)
-- and your party, as yards east and north and an angle from where you face.
-- The quest lookup and the map-to-world maths follow Improved Forever's
-- quest arrow (MIT, markgravity): the next waypoint, else the quest's place on
-- your zone's map, else on its own zone's.
local IMF = ImmersedForever
local Number, Secret = IMF.Number, IMF.Secret

local Geo = {}
IMF.Geo = Geo

---------------------------------------------------------------------------
-- The map's axes in the world (measured, so no world convention is assumed)
---------------------------------------------------------------------------
local function World(map, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local ok, continent, pos = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
    if not (ok and pos and Number(continent)) then return nil end
    local wx, wy = pos:GetXY()
    if not (Number(wx) and Number(wy)) then return nil end
    return continent, wx, wy
end
Geo.World = World

local axes = {}   -- map -> { ex, ey, sx, sy }
local function Axes(map)
    local a = axes[map]
    if a ~= nil then return a or nil end
    local function Axis(x1, y1, x2, y2)
        local _, ax, ay = World(map, x1, y1)
        local _, bx, by = World(map, x2, y2)
        if not (ax and bx) then return nil end
        local dx, dy = bx - ax, by - ay
        local len = math.sqrt(dx * dx + dy * dy)
        if len == 0 then return nil end
        return dx / len, dy / len
    end
    local ex, ey = Axis(0.4, 0.5, 0.6, 0.5)
    local sx, sy = Axis(0.5, 0.4, 0.5, 0.6)
    a = (ex and sx) and { ex, ey, sx, sy } or false
    axes[map] = a
    return a or nil
end

---------------------------------------------------------------------------
-- You: your map and place, read once per tick (Geo.Update)
---------------------------------------------------------------------------
local me = {}     -- map, continent, wx, wy, facing, axes
Geo.me = me

function Geo.Update()
    me.ok = false
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not Number(map) then return false end
    local pos = C_Map.GetPlayerMapPosition(map, "player")
    if not pos then return false end
    local px, py = pos:GetXY()
    if not (Number(px) and Number(py)) then return false end
    local c, wx, wy = World(map, px, py)
    local a = Axes(map)
    local facing = GetPlayerFacing and GetPlayerFacing()
    if not (c and a and Number(facing)) then return false end
    me.map, me.continent, me.wx, me.wy, me.facing, me.axes = map, c, wx, wy, facing, a
    me.ok = true
    return true
end

-- Yards east and north from you to a world point (same continent), or nil
function Geo.FromMe(continent, wx, wy)
    if not me.ok or continent ~= me.continent then return nil end
    local a = me.axes
    local dx, dy = wx - me.wx, wy - me.wy
    return dx * a[1] + dy * a[2], -(dx * a[3] + dy * a[4])
end

-- The angle to turn to reach it: radians clockwise from straight ahead,
-- -pi to pi (negative: to your left)
function Geo.Turn(east, north)
    -- bearing clockwise from north; GetPlayerFacing turns anticlockwise from north
    local a = math.atan2(east, north) + me.facing
    return (a + math.pi) % (2 * math.pi) - math.pi
end

-- A compass bearing (radians clockwise from north) seen from where you face
function Geo.TurnToBearing(bearing)
    local a = bearing + me.facing
    return (a + math.pi) % (2 * math.pi) - math.pi
end

---------------------------------------------------------------------------
-- Quests
---------------------------------------------------------------------------
local function OnMap(q, map)
    if C_QuestLog.GetNextWaypointForMap then
        local ok, x, y = pcall(C_QuestLog.GetNextWaypointForMap, q, map)
        if ok and Number(x) and Number(y) then return x, y end
    end
    local ok, quests = pcall(C_QuestLog.GetQuestsOnMap, map)
    for _, info in ipairs(ok and type(quests) == "table" and quests or {}) do
        if Number(info.questID) and info.questID == q and Number(info.x) and Number(info.y) then
            return info.x, info.y
        end
    end
end

-- Where a quest leads: { quest, name, continent, wx, wy, text } or nil
local function Locate(q)
    local here = C_Map.GetBestMapForUnit("player")
    if not Number(here) then here = nil end
    local map, x, y
    if C_QuestLog.GetNextWaypoint then
        local ok, m, a, b = pcall(C_QuestLog.GetNextWaypoint, q)
        if ok then map, x, y = m, a, b end
    end
    if not (Number(map) and Number(x) and Number(y)) and here then
        x, y = OnMap(q, here)
        map = here
    end
    local own = GetQuestUiMapID and GetQuestUiMapID(q)
    if not (Number(x) and Number(y)) and Number(own) and own ~= 0 and own ~= here then
        x, y = OnMap(q, own)
        map = own
    end
    if not (Number(map) and Number(x) and Number(y)) then return nil end
    local c, wx, wy = World(map, x, y)
    if not c then return nil end
    local name = C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(q)
    if Secret(name) or type(name) ~= "string" then name = nil end
    local text
    if map ~= here and C_QuestLog.GetNextWaypointText then
        local ok, t = pcall(C_QuestLog.GetNextWaypointText, q)
        if ok and type(t) == "string" and t ~= "" and not Secret(t) then text = t end
    end
    return { quest = q, name = name, continent = c, wx = wx, wy = wy, text = text }
end

-- (inside the quest's area, as the map draws it: nothing more to point at)
function Geo.InQuestArea(q)
    if not q then return false end
    if not (C_Minimap and C_Minimap.IsInsideQuestBlob) then return false end
    local ok, inside = pcall(C_Minimap.IsInsideQuestBlob, q)
    return ok and not Secret(inside) and inside == true
end

-- The focused quest (or your map pin, while you track that: { pin = true, no
-- quest }) and the other tracked ones, located; read again only when
-- the quest log, the focus or the zone changes
local cache = { focus = nil, others = {} }
local dirty = true

-- Your map pin, while you track it (the Handbook's "Show the way" sets one)
local function Pin()
    if not (C_SuperTrack and C_SuperTrack.IsSuperTrackingUserWaypoint and C_Map and C_Map.GetUserWaypoint) then return nil end
    local ok, on = pcall(C_SuperTrack.IsSuperTrackingUserWaypoint)
    if not ok or on ~= true then return nil end
    local okP, point = pcall(C_Map.GetUserWaypoint)
    local at = okP and type(point) == "table" and point.position
    if type(at) ~= "table" or not Number(point.uiMapID) or not Number(at.x) or not Number(at.y) then return nil end
    local c, wx, wy = World(point.uiMapID, at.x, at.y)
    if not c then return nil end
    return { pin = true, name = IMF.WayName and IMF.WayName() or "Your map pin", continent = c, wx = wx, wy = wy }
end

-- The Handbook's next step, while it's the arrow's to show
local function Step()
    local at = IMF.StepWay and IMF.StepWay()
    if not at then return nil end
    local c, wx, wy = World(at.map, at.x, at.y)
    if not c then return nil end
    return { step = true, name = at.name, text = at.text, continent = c, wx = wx, wy = wy }
end

local function Rebuild()
    dirty = false
    cache.focus, cache.others = nil, {}
    if not C_QuestLog then return end
    local focus = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID()
    if not Number(focus) or focus == 0 then focus = nil end
    local watched = {}
    local n = C_QuestLog.GetNumQuestWatches and C_QuestLog.GetNumQuestWatches() or 0
    for i = 1, n do
        local id = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
        if Number(id) and id ~= focus then watched[#watched + 1] = id end
    end
    cache.focus = Pin() or Step()
    local quest = focus and not (cache.focus and cache.focus.pin) and Locate(focus)
    -- (the step has the arrow: your quest stays on the compass)
    if quest then
        if cache.focus then cache.others[1] = quest else cache.focus = quest end
    end
    for _, id in ipairs(watched) do
        local t = Locate(id)
        if t then
            if not cache.focus and IMF.DB("arrow").useTracked then
                -- (no focused quest: the first tracked one with a place leads)
                cache.focus = t
            else
                cache.others[#cache.others + 1] = t
            end
        end
    end
end

function Geo.Quests()
    if dirty then
        local ok, err = pcall(Rebuild)
        if not ok then
            dirty = false
            IMF.Print("quest lookup: " .. tostring(err))
        end
    end
    return cache.focus, cache.others
end

-- The yards from you to a tracked quest, or nil (no place known, another
-- continent, or no place for you: Geo.Update first)
function Geo.Yards(id)
    local focus, others = Geo.Quests()
    local t = focus and focus.quest == id and focus or nil
    for _, o in ipairs(t and {} or others) do
        if o.quest == id then t = o break end
    end
    if t then
        local east, north = Geo.FromMe(t.continent, t.wx, t.wy)
        if east then return math.sqrt(east * east + north * north) end
    end
    -- (the game's own answer, for a quest its map gives us no point for)
    if not (C_QuestLog and C_QuestLog.GetDistanceSqToQuest) then return nil end
    local ok, sq, here = pcall(C_QuestLog.GetDistanceSqToQuest, id)
    if ok and Number(sq) and sq >= 0 and not Secret(here) and here then return math.sqrt(sq) end
end

function Geo.Refresh() dirty = true end

local events = CreateFrame("Frame")
for _, e in ipairs({ "SUPER_TRACKING_CHANGED", "QUEST_LOG_UPDATE", "QUEST_POI_UPDATE", "ZONE_CHANGED_NEW_AREA",
    "ZONE_CHANGED", "PLAYER_ENTERING_WORLD", "QUEST_WATCH_LIST_CHANGED", "QUEST_ACCEPTED", "QUEST_REMOVED",
    "USER_WAYPOINT_UPDATED" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function() dirty = true end)

---------------------------------------------------------------------------
-- Your party: each member you can place on your map
---------------------------------------------------------------------------
local party = {}
function Geo.Party()
    for i = #party, 1, -1 do party[i] = nil end
    if not me.ok then return party end
    local raid = IsInRaid and IsInRaid()
    local count = raid and (GetNumGroupMembers and GetNumGroupMembers() or 0) or 4
    for i = 1, count do
        local unit = raid and ("raid" .. i) or ("party" .. i)
        if IMF.Flag(UnitExists, unit) and not IMF.Flag(UnitIsUnit, unit, "player")
            and IMF.Flag(UnitIsConnected, unit) then
            local ok, pos = pcall(C_Map.GetPlayerMapPosition, me.map, unit)
            if ok and pos then
                local x, y = pos:GetXY()
                if Number(x) and Number(y) and (x ~= 0 or y ~= 0) then
                    local c, wx, wy = World(me.map, x, y)
                    local east, north
                    if c then east, north = Geo.FromMe(c, wx, wy) end
                    if east then
                        local name = UnitName(unit)
                        if Secret(name) or type(name) ~= "string" then name = "?" end
                        party[#party + 1] = { unit = unit, name = name, east = east, north = north,
                            yards = math.sqrt(east * east + north * north),
                            dead = IMF.Flag(UnitIsDeadOrGhost, unit) }
                    end
                end
            end
        end
    end
    return party
end
