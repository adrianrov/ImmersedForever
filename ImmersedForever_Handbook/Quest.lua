-- The spells a quest teaches: every quest on the way, which one is next,
-- who starts it, and the way there, step by step. A quest you haven't taken
-- gets a map pin on who starts it; one in your log is followed in the game,
-- so its own markers (and Lens's arrow) lead on. Once you've asked for the
-- way it moves on by itself as you take and hand in each quest.
--   The orders and places: QuestieDB when it's installed, read live, else
-- Data/Quests.lua. What's done and what a quest asks: the game.
local IMF = ImmersedForever
local A = IMF.Handbook
local Q = {}
A.Quest = Q

local Data = A.QuestData
local function Log(method, ...)
    local log = C_QuestLog
    return log and A.Call(log[method], ...)
end
local function Done(id) return IMF.Game.QuestDone(id) end
local function Taken(id) return Log("IsOnQuest", id) == true end

function Q.Title(id)
    local title = A.Words(Log("GetTitleForQuestID", id)) or A.Words(IMF.Game.QuestName(id))
    if not title then Log("RequestLoadQuestByID", id) end
    return title or "..."
end

---------------------------------------------------------------------------
-- QuestieDB, when it's there
---------------------------------------------------------------------------
local function Ask(entity, field, id)
    local lib = IMF.Game.Questie()
    local e = lib and lib[entity]
    return e and A.Call(e[field], id) or nil
end
-- (of some quests that would each do: the one done, or taken, or that you can do)
local function OneOf(ids)
    for _, id in ipairs(ids) do if Done(id) then return id end end
    for _, id in ipairs(ids) do if Taken(id) then return id end end
    for _, id in ipairs(ids) do if IMF.Game.CanStillDo(id) then return id end end
end
local function Live(last)
    if not Ask("Quest", "name", last) then return nil end
    local out, seen, id = {}, {}, last
    while id and not seen[id] and #out < 20 do
        seen[id] = true
        table.insert(out, 1, id)
        local before = {}
        for _, field in ipairs({ "preQuestSingle", "preQuestGroup" }) do
            local ids = Ask("Quest", field, id)
            for _, v in ipairs(type(ids) == "table" and ids or {}) do
                if IMF.Number(v) then before[#before + 1] = math.abs(v) end
            end
            if #before > 0 then break end
        end
        id = OneOf(before)
    end
    return out
end
local function LivePlace(field, id)
    local by = Ask("Quest", field, id)
    if type(by) ~= "table" then return nil end
    local all, side = {}, A.Side()
    for i, entity in ipairs({ "Npc", "Object" }) do
        for _, who in ipairs(type(by[i]) == "table" and by[i] or {}) do
            local to = entity == "Npc" and Ask("Npc", "friendlyToFaction", who)
            if type(to) ~= "string" or not side or to:find(side, 1, true) then
                for area, points in pairs(Ask(entity, "spawns", who) or {}) do
                    local map, at = A.Places.areas[area], type(points) == "table" and points[1]
                    if map and type(at) == "table" and tonumber(at[1]) and tonumber(at[2]) then
                        all[#all + 1] = { name = A.Words(Ask(entity, "name", who)) or "the quest", map = map, x = at[1], y = at[2] }
                    end
                end
            end
        end
    end
    return A.Way.Nearest(all)
end

---------------------------------------------------------------------------
-- The quests on the way
---------------------------------------------------------------------------
local function Place(field, id)
    local live = LivePlace(field == "starts" and "startedBy" or "finishedBy", id)
    if live then return live end
    local w = Data.who[Data[field][id]]
    if not w or (w.side and w.side ~= A.Side()) then return nil end
    return { name = w[1], map = w[2], x = w[3], y = w[4] }
end

-- The quests (ids) that lead to a spell, in order; nil when it isn't one a
-- quest teaches your class
function Q.Way(spell)
    local row = A.QuestRow(spell)
    if not (row and row.quests) then return nil end
    local last = OneOf(row.quests) or row.quests[1]
    local way = Live(last)
    if way then return way, row end
    way = {}
    for i, id in ipairs(Data.before[last] or { last }) do way[i] = type(id) == "table" and (id[A.Side() or "A"] or OneOf(id) or id[1]) or id end
    return way, row
end

local function Objective(id)
    local list = Log("GetQuestObjectives", id)
    for _, o in ipairs(type(list) == "table" and list or {}) do
        if type(o) == "table" and o.finished ~= true and A.Words(o.text) then return o.text end
    end
end
local function At(place) return place.name .. (A.Way.Zone(place.map) and ", " .. A.Way.Zone(place.map) or "") end

-- Every quest on the way: { quest, title, state = "done" | "start" (the one
-- to take now) | "doing" | "turnin" | "later", place, text, index, count }
function Q.Steps(spell)
    local way, row = Q.Way(spell)
    if not way then return {} end
    -- (one further on taken or done: the ones before it are behind you)
    local now = 1
    for i, id in ipairs(way) do
        if Taken(id) then now = i elseif Done(id) then now = i + 1 end
    end
    local out = {}
    for i, id in ipairs(way) do
        local st = { quest = id, title = Q.Title(id), index = i, count = #way }
        if i < now then st.state, st.text = "done", "done"
        elseif i == now and Taken(id) then
            if Log("IsComplete", id) == true then
                st.state, st.place = "turnin", Place("ends", id)
                st.text = st.place and "Hand it in to " .. At(st.place) or "Hand it in"
            else
                st.state, st.text = "doing", Objective(id) or "It's in your quest log"
            end
        else
            st.state, st.place = i == now and "start" or "later", Place("starts", id)
            local trainer = i == 1 and not st.place and A.Way.ClassTrainer()
            if trainer and trainer.map == A.Places.areas[row[3]] then st.place = trainer end
            local area = C_Map and A.Words(A.Call(C_Map.GetAreaInfo, row[3]))
            st.text = st.place and "Take it from " .. At(st.place)
                or i > 1 and "Ask whoever took the last one"
                or "Ask your class trainer" .. (area and " in " .. area or "")
            if i == now and row[1] > A.Level() then st.text = ("From level %d: %s%s"):format(row[1], st.text:sub(1, 1):lower(), st.text:sub(2)) end
        end
        out[i] = st
    end
    return out
end

-- The one to do now, or nil
function Q.Next(spell)
    for _, st in ipairs(Q.Steps(spell)) do
        if st.state ~= "done" and st.state ~= "later" then return st end
    end
end

---------------------------------------------------------------------------
-- The way there
---------------------------------------------------------------------------
local ready = {}       -- (quest in your log -> you've been told to hand it in)
-- (whether the game has somewhere to point for a quest in your log)
local function GameKnows(id)
    local map = Log("GetNextWaypoint", id)
    if IMF.Number(map) then return true end
    local here = C_Map and A.Call(C_Map.GetBestMapForUnit, "player")
    for _, m in ipairs({ here or 0, A.Call(GetQuestUiMapID, id) or 0 }) do
        if IMF.Number(m) and m ~= 0 then
            for _, info in ipairs(Log("GetQuestsOnMap", m) or {}) do
                if type(info) == "table" and IMF.Number(info.questID) and info.questID == id then return true end
            end
        end
    end
    return false
end

-- True and the words to say, or false and why
function Q.Show(spell)
    local st = Q.Next(spell)
    if not st then return false, "Nothing left to do for that." end
    A.Char().quest = spell
    if st.state == "start" then
        if not st.place then return false, st.title .. ": " .. st.text .. "." end
        return A.Way.Show(st.place)
    end
    if st.state == "turnin" then ready[st.quest] = true end
    local known = GameKnows(st.quest)
    if not known and st.place then return A.Way.Show(st.place) end
    A.Way.Stop()
    if C_SuperTrack then A.Call(C_SuperTrack.SetSuperTrackedQuestID, st.quest) end
    return true, (known and "Following %s on your map: %s" or "Following %s: %s"):format(st.title, st.text)
end
-- (the way isn't wanted any more)
function Q.Stop()
    A.Char().quest = nil
    A.Way.Stop()
end

-- A quest on the way taken, finished or handed in: on to what's next
function Q.OnQuest(id)
    if A.Step then A.Step.Soon() end
    if A.Redraw then A.Redraw() end
    local spell = A.Char().quest
    if not spell then return end
    if A.Knows(spell) then A.Char().quest = nil return end
    for _, step in ipairs(Q.Way(spell) or {}) do
        if step == id then
            local st = Q.Next(spell)
            if not st then A.Char().quest = nil return end
            local _, words = Q.Show(spell)
            IMF.Print(words)
            return
        end
    end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_LOG_UPDATE" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, id)
    if event == "QUEST_LOG_UPDATE" then
        -- (only the followed one's last objective matters)
        local spell = A.On() and A.Char().quest
        local st = spell and Q.Next(spell)
        if st and st.state == "turnin" and not ready[st.quest] then
            ready[st.quest] = true
            Q.OnQuest(st.quest)
        end
        return
    end
    if not (A.On() and IMF.Number(id)) then return end
    ready[id] = nil
    -- (the log knows a moment later)
    if event ~= "QUEST_REMOVED" then C_Timer.After(0.5, function() Q.OnQuest(id) end) end
end)
