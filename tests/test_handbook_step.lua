-- The Handbook's next step on screen: which comes first, what's followed,
-- the arrow, and the card on Lens's sidebar
local T = ...
local W, IMF = T.W, T.IMF
local A = IMF.Handbook
local M, R, P, Geo, Card = A.Step, A.Route, A.Way, IMF.Geo, IMF.Card

local cls, profs, rank, plan, needs, can, purse, yards, resting, fight, instance
local PLACE = { name = "Thuwd", map = 85, x = 40, y = 60 }
local MAKE = { kind = "make", spell = 2, from = 63, to = 75, n = 12 }

local function Test(name, fn)
    T.test(name, function()
        local s = IMF.DB("handbook")
        local old = { A.ClassSpells, A.Professions, A.NextRank, R.Plan, R.Needs, R.Row, P.ClassTrainer, P.Near, P.Yards, A.SpellName,
            A.ItemName, IMF.InCombat }
        local g = { GetMoney = GetMoney, IsResting = IsResting, IsInInstance = IsInInstance }
        cls = { ready = {}, later = {}, cost = 0 }
        profs = { { line = 129, name = "First Aid", rank = 63, max = 75 } }
        rank, plan, needs, can, purse, yards = nil, { bands = { { steps = { MAKE } } } }, {}, 0, 10000, 90
        resting, fight, instance = false, false, false
        A.ClassSpells = function() return cls end
        A.Professions = function() return profs end
        A.NextRank = function() return rank end
        R.Plan, R.Needs, R.Row = function() return plan end, function() return needs, can end, function() return {} end
        P.ClassTrainer, P.Near = function() return PLACE end, function() return PLACE end
        P.Yards = function() return yards end
        A.SpellName, A.ItemName = function(id) return "spell" .. id end, function(id) return "item" .. id end
        IMF.InCombat = function() return fight end
        _G.GetMoney, _G.IsResting = function() return purse end, function() return resting end
        _G.IsInInstance = function() return instance, instance and "party" or "none" end
        s.chars, s.step, s.stepArrow = {}, true, "town"
        local ok, err = pcall(fn, s)
        A.ClassSpells, A.Professions, A.NextRank, R.Plan, R.Needs, R.Row, P.ClassTrainer, P.Near, P.Yards, A.SpellName,
            A.ItemName, IMF.InCombat = unpack(old, 1, 12)
        for _, v in ipairs({ "GetMoney", "IsResting", "IsInInstance" }) do _G[v] = g[v] end
        s.chars, s.step, s.stepArrow = {}, true, "town"
        M.Update()
        if not ok then error(err, 0) end
    end)
end
local function Now() M.Update() return IMF.NextStep() end
local function Ready(cost)
    cls.ready = { { spell = 1, cost = cost }, { spell = 3, cost = cost } }
    cls.cost = cost * 2
end

Test("first: what you can learn and pay for, then making, then saving up, then a level", function()
    cls.later = { { level = 24, cost = 500, rows = { { spell = 5 } } } }
    T.eq(Now().title, "Materials for 12 spell2", "nothing in the bags")
    can = 3
    T.eq(Now().title, "Make 12 more spell2", "some")
    Ready(100)
    T.eq(Now().title, "Train 2 spells", "the trainer")
    T.eq(IMF.NextStep().yards, 90, "how far")
    purse = 10
    T.eq(Now().title, "Make 12 more spell2", "too dear: making comes first")
    profs = {}
    T.eq(Now().title, "Save up for 2 spells", "nothing else to do")
    cls.ready = {}
    T.eq(Now().title, "Train at level 24", "the next ones")
    cls.later = {}
    T.eq(Now(), nil, "nothing: no card")
end)

Test("a rank can wait while there's something to make, but not near its end or in town", function()
    rank = { cap = 150, name = "Journeyman", cost = 500, trainers = 1, vendors = 0, ready = true }
    can = 2
    T.eq(Now().title, "Learn Journeyman First Aid", "12 points left")
    profs[1].rank = 50
    T.eq(Now().title, "Make 12 more spell2", "25 left")
    resting = true
    T.eq(Now().title, "Learn Journeyman First Aid", "in town")
end)

Test("following one thing, from the quick menu", function(s)
    can = 3
    Ready(100)
    M.Turn(1) M.Turn(1)
    T.eq(M.Following(), "First Aid", "the profession")
    T.eq(IMF.NextStep().title, "Make 12 more spell2", "its step")
    plan = { bands = {} }
    T.eq(Now().title, "Train 2 spells", "nothing left there: the first of all")
    M.Turn(1)
    T.eq(M.Following(), "Off", "off")
    T.eq(s.step, false, "the setting too")
    T.eq(IMF.NextStep(), nil, "no card")
    M.Turn(1)
    T.eq(M.Following(), "Whatever's first", "round again")
    T.eq(s.step, true, "on")
end)

Test("your class's spells left off the card", function(s)
    can = 3
    Ready(100)
    cls.quests = { { spell = 8, level = 1 } }
    A.Char().follow = "class"
    T.eq(Now().title, "Train 2 spells", "on")
    s.stepSpells = false
    local ok, err = pcall(function()
        T.eq(Now().title, "Make 12 more spell2", "professions still show")
        T.eq(M.Following(), "Whatever's first", "the class can't be followed")
        profs = {}
        T.eq(Now(), nil, "no profession: no card")
        T.eq(IMF.StepWay(), nil, "nor the arrow")
    end)
    s.stepSpells = true
    if not ok then error(err, 0) end
end)

Test("the arrow: in town or close by, never for what you can't learn", function(s)
    Ready(100)
    Now()
    T.eq(IMF.StepWay().text, "Train 2 spells", "90 yards off")
    yards = 180
    M.Point()
    T.ok(IMF.StepWay(), "still, a little past")
    yards = 900
    M.Point()
    T.eq(IMF.StepWay(), nil, "far, on the road")
    resting = true
    M.Point()
    T.ok(IMF.StepWay(), "in town")
    s.stepArrow = "ask"
    M.Point()
    T.eq(IMF.StepWay(), nil, "only when asked")
    s.stepArrow, resting = "always", false
    M.Point()
    T.ok(IMF.StepWay(), "always")
    purse = 10
    Now()
    T.eq(IMF.StepWay(), nil, "can't pay")
end)

Test("gone in a fight and in a dungeon", function(s)
    Ready(100)
    T.ok(Now(), "there")
    fight = true
    T.eq(IMF.NextStep(), nil, "a fight")
    s.stepFight = false
    T.ok(IMF.NextStep(), "kept")
    s.stepFight, fight, instance = true, false, true
    T.eq(IMF.NextStep(), nil, "a dungeon")
end)

Test("Lens: the arrow takes the step, your quest stays on the compass", function()
    local map, log, super, vec = C_Map, C_QuestLog, C_SuperTrack, CreateVector2D
    local function Point(x, y) return { x = x, y = y, GetXY = function() return x, y end } end
    _G.CreateVector2D = Point
    _G.C_Map = { GetBestMapForUnit = function() return 85 end, GetPlayerMapPosition = function() return Point(0.5, 0.5) end,
        GetWorldPosFromMapPos = function(_, v) return 1, Point(v.x * 1000, v.y * 1000) end }
    _G.C_SuperTrack = { GetSuperTrackedQuestID = function() return 7 end, IsSuperTrackingUserWaypoint = function() return false end }
    _G.C_QuestLog = { GetNumQuestWatches = function() return 0 end, GetTitleForQuestID = function() return "Quest" end,
        GetNextWaypoint = function() return 85, 0.1, 0.1 end, GetNextWaypointForMap = function() return 0.1, 0.1 end,
        GetQuestsOnMap = function() return { { questID = 7, x = 0.1, y = 0.1 } } end }
    local ok, err = pcall(function()
        Ready(100)
        Now()
        Geo.Refresh()
        Geo.Update()
        local focus, others = Geo.Quests()
        T.eq(focus.name, "Thuwd", "the trainer")
        T.eq(others[1] and others[1].quest, 7, "the quest beside it")
        yards = 900
        M.Point()
        focus, others = Geo.Quests()
        T.eq(focus.quest, 7, "back to the quest")
        T.eq(#others, 0, "once")
    end)
    _G.C_Map, _G.C_QuestLog, _G.C_SuperTrack, _G.CreateVector2D = map, log, super, vec
    Geo.Refresh()
    if not ok then error(err, 0) end
end)

Test("Lens: the card's lines", function()
    can = 1
    needs = { { id = 9, have = 7, need = 24 }, { id = 10, have = 4, need = 4 } }
    Now()
    local update, got = Card.Update, nil
    Card.Update = function(card, _, content) if card.panel == _G.ImmersedForeverStepCard then got = content end end
    local anchor = _G.ImmersedForeverSidebar
    local log = C_QuestLog
    _G.C_QuestLog = { GetNumQuestWatches = function() return 0 end }
    IMF.Sidebar.Apply()
    local ok, err = pcall(anchor:GetScript("OnUpdate"), anchor, 1)
    Card.Update, _G.C_QuestLog = update, log
    T.ok(ok, tostring(err))
    T.eq(got.lines[1].lt, "Make 12 more spell2", "the step")
    T.eq(got.lines[2].lt, "First Aid 63, about 12 to reach 75", "the skill")
    T.eq(got.lines[3].lt .. got.lines[3].rt, "item97 / 24", "what's missing")
    T.eq(#got.lines, 4, "every material")
end)

Test("a quest that teaches a spell, when the Handbook knows its way", function()
    local quest = A.Quest
    cls.quests = { { spell = 8, level = 1 } }
    local shown
    A.Quest = { Next = function() return { quest = 5, title = "Poison", index = 2, count = 5, state = "start", text = "Talk to Zando", place = PLACE } end,
        Show = function(spell) shown = spell end }
    local ok, err = pcall(function()
        local step = Now()
        T.eq(step.title, "Poison", "before getting materials")
        T.eq(step.words[2], "For spell8, quest 2 of 5", "which part")
        M.Way()
        T.eq(shown, 8, "its own way there")
        can = 1
        T.eq(Now().title, "Make 12 more spell2", "after what you can make now")
        A.Quest.Next = function() return nil end
        can = 0
        T.eq(Now().title, "Materials for 12 spell2", "no way known")
    end)
    A.Quest = quest
    if not ok then error(err, 0) end
end)

T.test("the real data gives a step for every class", function()
    local lvl, class = UnitLevel, UnitClass
    _G.UnitLevel = function() return 20 end
    for _, token in ipairs({ "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }) do
        _G.UnitClass = function() return token, token, 1 end
        local ok, list = pcall(M.List)
        T.ok(ok and #list > 0, token .. " " .. tostring(list))
    end
    _G.UnitLevel, _G.UnitClass = lvl, class
    M.Update()
end)
