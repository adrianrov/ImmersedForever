-- The Handbook: the class's spells, the way to level a profession, the
-- places, the window's buttons
local T = ...
local W, IMF = T.W, T.IMF
local A = IMF.Handbook
local R, G, P = A.Route, A.Pages, A.Way

local KEEP = { "UnitLevel", "UnitClass", "UnitRace", "UnitFactionGroup", "IsPlayerSpell", "C_SpellBook", "C_SkillInfo", "GetProfessions",
    "GetProfessionInfo", "C_TradeSkillUI", "C_Item", "C_Spell", "C_Map", "C_SuperTrack", "UiMapPoint", "GetMoney", "TomTom",
    "GetNumTrainerServices", "GetTrainerServiceInfo", "IsTradeskillTrainer", "UnitName", "CreateVector2D", "C_QuestLog", "GetLibQuestieDB" }
local known, bags, price, prof, saved

local function Point(x, y) return { x = x, y = y, GetXY = function() return x, y end } end
local function Run(fn)
    saved = {}
    for _, k in ipairs(KEEP) do saved[k] = rawget(_G, k) end
    local reagent, recipe, questie = IMF.ReagentPrice, IMF.CraftingRecipe, IMF.Game.Questie
    known, bags, price = {}, {}, {}
    prof = { { "Leatherworking", 1, 72, 75, 0, 0, 165 } }
    _G.UnitLevel = function() return 20 end
    _G.UnitClass = function() return "Shaman", "SHAMAN", 7 end
    _G.UnitRace = function() return "Orc", "Orc", 2 end
    _G.UnitFactionGroup = function() return "Horde" end
    _G.IsPlayerSpell = function(s) return known[s] == true end
    _G.C_SpellBook, _G.C_SkillInfo, _G.C_TradeSkillUI, _G.TomTom = {}, {}, {}, false
    _G.GetProfessions = function() return unpack({ 1, 2, 3 }, 1, #prof) end
    _G.GetProfessionInfo = function(i) return unpack(prof[i]) end
    _G.GetMoney = function() return 10000 end
    _G.C_Item = { GetItemCount = function(id) return bags[id] or 0 end, GetItemNameByID = function(id) return "item" .. id end }
    _G.C_Spell = { GetSpellName = function(s) return "spell" .. s end }
    _G.CreateVector2D = Point
    _G.C_QuestLog = { GetNumQuestWatches = function() return 0 end }
    -- (every map a square of 1,000 yards on one continent, 100 maps apart)
    local pin
    _G.C_Map = { GetBestMapForUnit = function() return 1454 end, GetPlayerMapPosition = function() return Point(0.5, 0.5) end,
        GetWorldPosFromMapPos = function(map, v) return 1, Point(v.x * 1000 + map * 100, v.y * 1000) end,
        GetMapInfo = function(map) return { name = "Zone " .. map } end,
        CanSetUserWaypointOnMap = function() return true end, SetUserWaypoint = function(p) pin = p end,
        GetUserWaypoint = function() return pin end, ClearUserWaypoint = function() pin = nil end }
    _G.UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, position = Point(x, y) } end }
    local tracked, quest = false, 77
    _G.C_SuperTrack = { GetSuperTrackedQuestID = function() return quest end, IsSuperTrackingUserWaypoint = function() return tracked end,
        SetSuperTrackedUserWaypoint = function(on) tracked = on if on then quest = 0 end end,
        SetSuperTrackedQuestID = function(q) quest, tracked = q, false end }
    IMF.CraftingRecipe = function(spell)
        local row = IMF.Data.Recipes.recipes[spell]
        if not row then return nil end
        local c = { made = math.max(1, row[3]), parts = {} }
        for i = 5, #row, 2 do c.parts[#c.parts + 1] = { id = row[i], count = row[i + 1], each = price[row[i]], from = price[row[i]] and "auction" } end
        return c
    end
    IMF.Game.Questie = function() return nil end
    P.ForgetQuestie()
    IMF.DB("handbook").chars = {}
    A.Forget()
    local ok, err = pcall(fn)
    P.Stop()
    IMF.ReagentPrice, IMF.CraftingRecipe, IMF.Game.Questie = reagent, recipe, questie
    for _, k in ipairs(KEEP) do rawset(_G, k, saved[k]) end
    IMF.DB("handbook").chars, IMF.DB("handbook").page = {}, "now"
    P.ForgetQuestie()
    A.Forget()
    if not ok then error(err, 0) end
end
local function Test(name, fn) T.test(name, function() Run(fn) end) end
local function Find(list, spell) for _, e in ipairs(list) do if e.spell == spell then return e end end end

T.test("the data holds together", function()
    local sets, npcs, n = A.Places.sets, A.Places.npcs, 0
    for line, recipes in pairs(A.Recipes) do
        T.ok(A.Ranks[line] and #A.Ranks[line] == 3, "three ranks to learn for " .. line)
        for spell, r in pairs(recipes) do
            n = n + 1
            T.ok(r[6] == 0 or sets[r[6]], "trainers of " .. spell)
            T.ok(r[7] == 0 or sets[r[7]], "merchants of " .. spell)
        end
    end
    T.ok(n > 2000, "recipes")
    for _, set in ipairs(sets) do for _, i in ipairs(set) do T.ok(npcs[i], "person " .. i) end end
    for _, class in ipairs({ "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }) do
        T.ok(#A.Spells[class] > 50, class)
    end
end)

Test("spells: ready, by level, hidden; another side's and race's left out", function()
    local cls = A.ClassSpells()
    T.ok(#cls.ready > 0, "some ready")
    local sum = 0
    for _, e in ipairs(cls.ready) do T.ok(e.level <= 20, "level") sum = sum + e.cost end
    T.eq(cls.cost, sum, "the total")
    local first = cls.ready[#cls.ready].spell
    A.SetHidden(first, true)
    cls = A.ClassSpells()
    T.eq(Find(cls.ready, first), nil, "hidden: not in the list")
    T.ok(Find(cls.hidden, first), "but under Hidden")
    T.eq(cls.cost, sum - cls.hidden[1].cost, "nor in the total")
    _G.UnitClass = function() return "Mage", "MAGE", 8 end
    cls = A.ClassSpells()
    T.eq(Find(cls.ready, 3561), nil, "Teleport: Stormwind isn't the Horde's")
    T.ok(Find(cls.ready, 3567), "Teleport: Orgrimmar is")
end)

Test("spells: a known rank counts the ones before it; a talent is asked for", function()
    _G.UnitClass = function() return "Mage", "MAGE", 8 end
    known[145] = true                      -- (Fireball 3, asks for 2: 143)
    local cls = A.ClassSpells()
    T.eq(Find(cls.ready, 143), nil, "rank 2 known by rank 3")
    _G.UnitClass = function() return "Druid", "DRUID", 11 end
    _G.UnitLevel = function() return 60 end
    cls = A.ClassSpells()
    local e = Find(cls.waiting, 24974)     -- (Insect Swarm 2: the talent's next rank)
    T.ok(e and e.why:find("talent"), "waits on its talent")
end)

T.test("crafts for a point: orange, yellow, green, grey", function()
    local row = { 40, 70, 100 }
    T.eq(R.Tries(row, 39), nil, "not learnable yet")
    T.eq(R.Tries(row, 69), 1, "orange")
    T.near(R.Tries(row, 70), 4 / 3, 1e-9, "yellow")
    T.eq(R.Tries(row, 85), 4, "green")
    T.eq(R.Tries(row, 100), nil, "grey")
    local n, to = R.Count(row, 68, 72)
    T.eq(n, 5, "2 orange and 2 yellow: about 5")
    T.eq(to, 72, "all the way")
    n, to = R.Count(row, 98, 110)
    T.eq(n, 8, "the last two points")
    T.eq(to, 100, "stops at grey")
end)

Test("the way: no hole, no overlap, only what can be learned", function()
    for line in pairs(A.Recipes) do
        if not A.GATHER[line] then
            prof = { { "Prof", 1, 1, 75, 0, 0, line } }
            A.Forget()
            local plan = R.Plan(line)
            local at, ranks, learned = 1, 0, {}
            for _, band in ipairs(plan.bands) do
                for _, st in ipairs(band.steps) do
                    if st.kind == "rank" then ranks = ranks + 1
                    elseif st.kind == "learn" then learned[st.spell] = true
                    else
                        T.eq(st.from, at, "line " .. line .. " from")
                        at = st.to
                        if st.kind == "make" then
                            local row = R.Row(line, st.spell)
                            T.ok(row[1] <= st.from and st.to <= row[3], "makes only what raises it")
                            T.ok(learned[st.spell], "learned first")
                            T.ok(not row.slow, "no long cooldown")
                        end
                    end
                end
                T.eq(at, band.cap, "to the rank's end")
            end
            T.eq(at, 300, "to the top")
            T.eq(ranks, 3, "ranks on the way")
        end
    end
end)

Test("the way follows the prices, and your pick over them", function()
    prof[1][3] = 60
    known[3759], known[3756] = true, true                 -- (Embossed Leather Pants and Gloves)
    for id = 1, 30000 do price[id] = 1000 end
    price[2318], price[2320], price[4231] = 1, 1, 100000  -- (leather and thread cheap, the pants' hide dear)
    A.Forget()
    local st = R.Next(165)
    T.ok(st.spell ~= 3759, "not the pants, with a dear hide")
    local alt = Find(R.Instead(165, st), 3759)
    T.ok(alt == nil or alt.diff > 0, "dearer, if it's offered at all")
    R.Pick(165, 3759, true, 60)
    st = R.Next(165)
    T.eq(st.spell, 3759, "your pick")
    T.eq(st.from, 60, "from here")
    T.eq(st.pick, true, "marked as yours")
    R.ClearPicks(165)
    T.ok(R.Next(165).spell ~= 3759, "back to the cheapest")
end)

Test("needs: have, need, and a price only when all of it is known", function()
    local st = { spell = 3759, n = 8, from = 72, to = 80, cost = nil }
    price[2318], price[2321], price[2320] = 10, 5, 5
    st.cost = R.Cost(165, 3759)
    bags[2318] = 30
    local needs, can = R.Needs(st)
    local leather
    for _, n in ipairs(needs) do if n.id == 2318 then leather = n end end
    T.eq(leather.need, 48, "6 leather each")
    T.eq(leather.have, 30, "carried")
    T.eq(can, 0, "no hides: none yet")
    T.eq(R.Price(st), nil, "a part without a price: no total")
    price[4231] = 100
    A.Forget()
    st.cost = R.Cost(165, 3759)
    T.ok(R.Price(st) and R.Price(st) > 0, "all priced: a total")
end)

Test("what's missing goes to Signet's shopping list, once however often asked", function()
    local L = IMF.Signet.List
    IMF.DB("signet").shopList = {}
    price[2318], price[2320], price[4231] = 10, 5, 100
    bags[2318] = 30
    local st = { spell = 3759, n = 8, from = 72, to = 80, cost = R.Cost(165, 3759) }
    for _, part in ipairs(st.cost.parts) do part.from = "auction" end
    local n = R.ToSignet(st)
    T.eq(n, 3, "leather, thread, hides")
    R.ToSignet(st)
    T.eq(L.Find(2318).by["r3759"].n, 48, "all it needs (the list takes off what you carry)")
    IMF.DB("signet").shopList = {}
end)

Test("ranks: ready, or what's in the way", function()
    local r = A.NextRank(A.Profession(165))
    T.eq(r.name, "Journeyman", "next")
    T.eq(r.ready, true, "72 skill, level 20")
    prof[1][3], prof[1][4] = 100, 150
    A.Forget()
    local row = G.RankRow(A.Profession(165), A.NextRank(A.Profession(165)))
    T.eq(row.right, "25 to go", "Expert at 125")
    prof[1][3], prof[1][4] = 300, 300
    A.Forget()
    T.eq(A.NextRank(A.Profession(165)), nil, "none past the top")
    T.eq(#R.Plan(165).bands, 0, "nothing left")
    T.ok(#G.Professions() > 0, "the page says so")
end)

Test("the nearest trainer is of your side", function()
    local rank = A.Ranks[165][1]
    local all = P.Set(rank[7])
    local side = {}
    for _, i in ipairs(A.Places.sets[rank[7]]) do side[A.Places.npcs[i][1]] = A.Places.npcs[i][2] end
    for _, pl in ipairs(all) do T.ok(side[pl.name] ~= "A", pl.name) end
    local best = P.Near(rank[7])
    for _, pl in ipairs(all) do T.ok(P.Yards(pl) >= best.yards, "none nearer") end
end)

Test("the way: a pin that Lens follows, off on arrival, your quest back", function()
    local ok, words = P.Show({ name = "Thuwd", map = 1454, x = 70, y = 50 })
    T.ok(ok, "set")
    T.ok(words:find("Thuwd, Zone 1454"), "says who and where")
    T.eq(_G.C_SuperTrack.IsSuperTrackingUserWaypoint(), true, "tracked")
    T.eq(IMF.WayName(), "Thuwd", "named for Lens")
    IMF.Geo.Refresh()
    local focus = IMF.Geo.Quests()
    T.ok(focus and focus.pin, "Lens's arrow leads there")
    T.eq(focus.name, "Thuwd", "with the name")
    P.Walk()
    T.ok(_G.C_Map.GetUserWaypoint(), "still 200 yards off")
    _G.C_Map.GetPlayerMapPosition = function() return Point(0.695, 0.5) end
    P.Walk()
    T.eq(_G.C_Map.GetUserWaypoint(), nil, "there: taken off")
    T.eq(_G.C_SuperTrack.GetSuperTrackedQuestID(), 77, "the quest followed again")
    IMF.Geo.Refresh()
end)

Test("a pin you placed yourself is left alone", function()
    P.Show({ name = "Thuwd", map = 1454, x = 70, y = 50 })
    _G.C_Map.SetUserWaypoint(_G.UiMapPoint.CreateFromCoordinates(1454, 0.1, 0.1))
    P.Stop()
    T.ok(_G.C_Map.GetUserWaypoint(), "yours stays")
end)

Test("your class trainer is remembered; a weapon master isn't", function()
    _G.IsTradeskillTrainer = function() return false end
    _G.UnitName = function() return "Kardris" end
    _G.GetNumTrainerServices = function() return 1 end
    _G.GetTrainerServiceInfo = function() return "Swords" end
    T.eq(P.Visit(), nil, "a weapon master")
    T.eq(P.ClassTrainer(), nil, "not remembered")
    _G.GetTrainerServiceInfo = function() return "spell" .. A.Spells.SHAMAN[1][2] end
    T.eq(P.Visit(), "class", "a class trainer")
    P.Visit()
    T.eq(#A.Char().trainers, 1, "once")
    T.eq(P.ClassTrainer().name, "Kardris", "remembered")
    _G.IsTradeskillTrainer = function() return true end
    _G.UnitName = function() return A.Places.npcs[A.Places.sets[A.Ranks[165][1][7]][1]][1] end
    local page, line = P.Visit()
    T.eq(page, "professions", "a leatherworking trainer")
    T.eq(line, 165, "and which profession")
end)

Test("class trainers from QuestieDB, your side's, when it's there", function()
    local area, map = next(A.Places.areas)
    local people = { [1] = { "Shaman Trainer", "H" }, [2] = { "Shaman Trainer", "A" }, [3] = { "Mage Trainer", "H" } }
    IMF.Game.Questie = function()
        return { Npc = { GetAllIds = function() return { 1, 2, 3 } end, subName = function(id) return people[id][1] end,
            friendlyToFaction = function(id) return people[id][2] end, name = function(id) return "npc" .. id end,
            spawns = function() return { [area] = { { 40, 60 } } } end } }
    end
    P.ForgetQuestie()
    P.ClassTrainer()
    for _ = 1, 50 do if not P.Step() then break end end
    local t = P.ClassTrainer()
    T.eq(t and t.name, "npc1", "the Horde's shaman trainer")
    T.eq(t.map, map, "on its map")
end)

Test("the window: pages, folds, what else, your pick, hiding, back out", function()
    prof[2] = { "Skinning", 1, 64, 75, 0, 0, 393 }
    known[3756] = true
    A.Forget()
    T.ok(A.Open("now"), "opens")
    local frame = _G.ImmersedForeverHandbook
    rawset(frame, "IsShown", function() return true end)
    T.ok(#A.rows > 3, "rows")
    T.eq(A.Focused().kind, "row", "not on a heading")
    A.Press("A")
    T.eq(A.page, "class", "the class spells' row opens Class")
    local spell = A.Focused().spell
    A.Press("Y")
    T.eq(A.Char().hidden[spell], true, "Y hides")
    T.ok(A.Focused().spell and A.Focused().spell ~= spell, "the next takes its place")
    A.Press("TABNEXT")
    T.eq(A.page, "professions", "R1")
    T.eq(G.Line().line, 165, "crafting first")
    local st
    for i, r in ipairs(A.rows) do if r.step and r.step.kind == "make" then A.focus, st = i, r.step break end end
    A.Render()
    A.Press("A")
    T.eq(A.alt, 1, "A steps into what else would do")
    local other = A.FocusedAlt().spell
    A.Press("A")
    T.eq(R.Next(165).spell, other, "A there makes it the way")
    T.ok(other ~= st.spell, "another one")
    A.Press("L3")
    T.eq(A.OptionLines()[1].text:match("^Back to the cheapest") ~= nil, true, "L3: the way back")
    A.Press("A")
    T.eq(R.Next(165).spell, st.spell, "the cheapest again")
    -- (the next rank's part starts folded)
    for i, r in ipairs(A.rows) do if r.kind == "head" and r.folded then A.focus = i break end end
    local n = #A.rows
    A.Press("A")
    T.ok(#A.rows > n, "A unfolds")
    A.Press("A")
    T.eq(#A.rows, n, "and folds")
    A.Press("GROUPNEXT")
    T.eq(G.Line().line, 393, "R2: the next profession")
    A.Press("TABNEXT")
    T.eq(A.page, "now", "round to Now")
    local hidden = false
    rawset(frame, "Hide", function() hidden = true end)
    A.Press("B")
    T.eq(hidden, true, "B closes")
    rawset(frame, "Hide", nil)
    rawset(frame, "IsShown", function() return false end)
end)

Test("no professions, no trainer known: the pages still say something", function()
    prof = {}
    A.Forget()
    for _, t in ipairs(G.LIST) do T.ok(#G.Rows(t[1]) > 0, t[2]) end
end)

Test("L3 waits for the window it belongs to, and goes with it", function()
    local bound
    local set, clear = _G.SetOverrideBindingClick, _G.ClearOverrideBindings
    _G.SetOverrideBindingClick = function(_, _, key) bound = key end
    _G.ClearOverrideBindings = function() bound = nil end
    A.Ways.OnProfession(true)
    T.eq(bound, "PADLSTICK", "the professions window: L3")
    A.Ways.OnProfession(false)
    T.eq(bound, nil, "given back")
    IMF.DB("handbook").professions = false
    A.Ways.OnProfession(true)
    T.eq(bound, nil, "the setting off")
    IMF.DB("handbook").professions = true
    _G.SetOverrideBindingClick, _G.ClearOverrideBindings = set, clear
end)

T.test("the settings page's headers fit their one line", function()
    local O = T.IMF.Options
    O.Build()
    local seen = 0
    for _, tab in ipairs(O.tabs) do
        if tab.name:find("Handbook") then
            for _, page in ipairs(tab.pages) do
                for _, item in ipairs(page.items) do
                    if item.kind == "header" then
                        seen = seen + 1
                        -- (about 590 wide, at some 6.5 a letter)
                        T.ok(#item.label <= 85, item.label)
                    end
                end
            end
        end
    end
    T.ok(seen > 0, "headers found")
end)
