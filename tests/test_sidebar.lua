-- Lens's sidebar: the other quests' order, their icons and levels
local T = ...
local IMF, W = T.IMF, T.W
local S, Geo, Card = IMF.Sidebar, IMF.Geo, IMF.Card

-- id -> what the quest log and the map say of it, in the game's order
local QUESTS = {
    [11] = { title = "Far", level = 9, yards = 400, zone = "Westfall", have = 0 },
    [12] = { title = "Lead", level = 12, yards = 300, zone = "Westfall", have = 0 },
    [13] = { title = "Near", level = 14, yards = 50, zone = "Elwynn Forest", have = 2, elite = true },
    [14] = { title = "Nowhere", level = 7, zone = "Duskwood", have = 9 },
    [15] = { title = "Handin", level = 10, yards = 100, zone = "Elwynn Forest", have = 10, done = true },
}
local WATCH = { 11, 12, 13, 14, 15 }

local function With(settings, fn)
    local s = IMF.DB("sidebar")
    local old, log, super, yards, quests, update = {}, C_QuestLog, C_SuperTrack, Geo.Yards, Geo.Quests, Geo.Update
    local color = GetQuestDifficultyColor
    local contents, cardUpdate = {}, Card.Update
    for k, v in pairs(settings) do old[k], s[k] = s[k], v end
    _G.C_SuperTrack = { GetSuperTrackedQuestID = function() return 0 end }
    _G.GetQuestDifficultyColor = function() return { r = 1, g = 1, b = 0 } end
    _G.C_QuestLog = {
        GetNumQuestWatches = function() return #WATCH end,
        GetQuestIDForQuestWatchIndex = function(i) return WATCH[i] end,
        GetLogIndexForQuestID = function(id) return QUESTS[id] and id end,
        GetHeaderIndexForQuest = function(id) return id + 100 end,
        GetInfo = function(i)
            if i > 100 then return { title = QUESTS[i - 100].zone, isHeader = true } end
            return { title = QUESTS[i].title, level = QUESTS[i].level, difficultyLevel = QUESTS[i].level }
        end,
        IsComplete = function(id) return QUESTS[id].done or false end,
        IsEliteQuest = function(id) return QUESTS[id].elite or false end,
        GetQuestObjectives = function(id)
            return { { text = "Thing: " .. QUESTS[id].have .. "/10", numFulfilled = QUESTS[id].have,
                numRequired = 10, finished = QUESTS[id].done or false } }
        end,
    }
    Geo.Yards = function(id) return QUESTS[id].yards end
    Geo.Quests = function() return { quest = 12 }, {} end
    Geo.Update = function() return false end
    Card.Update = function(card, _, content) contents[card.panel] = content or false end
    local ready = rawget(_G, "QUEST_WATCH_QUEST_READY")
    _G.QUEST_WATCH_QUEST_READY = "Ready to turn in"
    local ok, err = pcall(function()
        W.now = W.now + 10
        S.Apply()
        local anchor = _G.ImmersedForeverSidebar
        anchor:GetScript("OnUpdate")(anchor, 1)
        fn(contents[_G.ImmersedForeverQuestCard], contents[_G.ImmersedForeverQuestGroup])
    end)
    for k in pairs(settings) do s[k] = old[k] end
    _G.QUEST_WATCH_QUEST_READY = ready
    _G.C_QuestLog, _G.C_SuperTrack, _G.GetQuestDifficultyColor = log, super, color
    Geo.Yards, Geo.Quests, Geo.Update, Card.Update = yards, quests, update, cardUpdate
    if not ok then error(err, 0) end
end

local function Order(key) return table.concat((S.Sort({ 11, 13, 14, 15 }, key)), " ") end

-- (the icon a portrait paints)
local function Icon(paint)
    local got
    paint({ SetTexture = function(_, t) got = t end, SetTexCoord = function() end })
    return got
end

T.test("sidebar: each order", function()
    With({}, function()
        T.eq(Order("near"), "13 15 11 14", "nearest first, no place last")
        T.eq(Order("level"), "14 11 15 13", "lowest level first")
        T.eq(Order("progress"), "15 14 13 11", "closest to done first")
        T.eq(Order("zone"), "13 15 14 11", "your zone, then by name")
        T.eq(Order("game"), "11 13 14 15", "the game's")
    end)
end)

T.test("sidebar: the list says its order, with levels, yards and icons", function()
    With({ order = "near", maxLines = 40 }, function(focus, group)
        T.eq(focus.key, "q12", "the arrow's quest leads")
        T.ok(Icon(focus.portrait):find("Note"), "under way: a note")
        local l = group.lines
        T.eq(l[1].lt, "Other quests, nearest first")
        T.eq(l[2].lt, "|cffffff00[14+]|r Near")
        T.eq(l[2].rt, "50 yds")
        T.ok(Icon(l[2].node):find("Note"), "under way: a note")
        T.eq(l[3].lt, "Thing: 2/10")
        T.eq(l[5].lt, "|cffffff00[10]|r Handin")
        T.ok(Icon(l[5].node):find("ActiveQuestIcon"), "ready: the ?")
        T.eq(group.level, nil, "no count where a level goes")
    end)
end)

T.test("sidebar: by zone names each zone once", function()
    With({ order = "zone", maxLines = 40, questLevels = false }, function(_, group)
        local seen = {}
        for _, l in ipairs(group.lines) do if l.lt ~= " " and not l.lt:find("^Thing") then seen[#seen + 1] = l.lt end end
        T.eq(table.concat(seen, ","), "Other quests, by zone,Elwynn Forest,Near,Handin,"
            .. "Ready to turn in,Duskwood,Nowhere,Westfall,Far")
    end)
end)

T.test("sidebar: no distance known, no claim of nearest", function()
    local old = {}
    for id, q in pairs(QUESTS) do old[id], q.yards = q.yards, nil end
    local ok, err = pcall(With, { order = "near" }, function(_, group) T.eq(group.lines[1].lt, "Other quests") end)
    for id, q in pairs(QUESTS) do q.yards = old[id] end
    if not ok then error(err, 0) end
end)

T.test("sidebar: a list card draws its small diamonds", function()
    local card = Card.New(nil, { list = true })
    local painted = 0
    local content = { key = "k", sig = "s", lines = { { lt = "Head" }, { lt = "A", node = function() painted = painted + 1 end } } }
    for _ = 1, 10 do card:Update(0.2, content) end
    T.eq(painted, 1)
    T.ok(card.rows[2].node and not card.rows[1].node, "only on its line")
    card:SetSide("none")
    card:Update(0.2, content)
end)
