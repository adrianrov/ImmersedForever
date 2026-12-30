-- The Handbook: the class's spells, the way to level a profession, the
-- places, the window's buttons
local T = ...
local W, IMF = T.W, T.IMF
local A = IMF.Handbook
local R, G, P = A.Route, A.Pages, A.Way

local KEEP = { "UnitLevel", "UnitClass", "UnitRace", "UnitFactionGroup", "IsPlayerSpell", "C_SpellBook", "C_SkillInfo", "GetProfessions",
    "GetProfessionInfo", "C_TradeSkillUI", "C_Item", "C_Spell", "C_Map", "C_SuperTrack", "UiMapPoint", "GetMoney", "TomTom",
    "GetNumTrainerServices", "GetTrainerServiceInfo", "GetTrainerServiceCost", "GetTrainerServiceStepIndex", "BuyTrainerService", "C_TooltipInfo",
    "C_Trainer", "C_Reputation", "GetRealZoneText", "ClassTrainerFrame", "IsTradeskillTrainer", "UnitName", "CreateVector2D", "C_QuestLog", "GetLibQuestieDB" }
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
    T.ok(#G.Level() > 0, "the page says so")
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
    T.eq(A.view, "recipes", "R2: its recipes")
    T.eq(A.Focused().step.kind, "recipe", "on the first of them")
    T.ok(#G.Detail(A.Focused()).lines > 1, "and what it takes beside it")
    A.Press("GROUPPREV")
    T.eq(A.view, "level", "L2: back to leveling")
    A.Press("TABNEXT")
    T.eq(G.Line().line, 393, "R1: the next profession")
    T.eq(G.Header(A.page).name, "Skinning", "named on top")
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
    for _, page in ipairs({ "now", "class", "professions" }) do
        T.ok(#G.Rows(page, "recipes") > 0, page)
        T.ok(G.Header(page).name, "a name for " .. page)
    end
    T.eq(#G.Tabs(), 2, "a tab for each page there is")
end)

Test("recipes to learn: every one a trainer has, not only the cheapest way", function()
    local all = R.Learnable(165)
    local want = 0
    for spell, r in pairs(A.Recipes[165]) do
        if r[5]:find("t") and r[1] <= 72 and P.Usable(r[6]) and (r.level or 0) <= 20 and not R.Barred(r) then
            want = want + 1
            T.ok(Find(all.ready, spell), "listed: " .. spell)
        end
    end
    T.ok(want > 5, "some to list")
    T.eq(#all.ready, want, "and nothing else")
    local icon = _G.C_Item.GetItemIconByID
    _G.C_Item.GetItemIconByID = function(id) return id end
    T.eq(A.SpellIcon(2149), 2302, "pictured by what it makes")
    _G.C_Item.GetItemIconByID = icon
    local e = all.ready[1]
    known[e.spell] = true
    A.Forget()
    T.eq(Find(R.Learnable(165).ready, e.spell), nil, "learned: gone")
    for _, s in ipairs(all.soon) do T.ok(s.row[1] > 72 and s.row[1] <= 72 + R.SOON, "soon") end
    for _, s in ipairs(all.later) do T.ok(s.row[1] > 72 + R.SOON, "later") end
end)

Test("a specialization's recipe waits for it, and isn't on the way", function()
    prof[1][3], prof[1][4] = 300, 300
    _G.UnitLevel = function() return 60 end
    A.Forget()
    local spell, row
    for s, r in pairs(A.Recipes[165]) do if r.spec and r[5]:find("t") and P.Usable(r[6]) then spell, row = s, r break end end
    T.ok(spell, "there is one")
    T.eq(R.From(165, spell), nil, "not a way to level")
    local e = Find(R.Learnable(165).missing, spell)
    T.ok(e and e.why:find("spell" .. row.spec), "says which one it asks for")
    known[row.spec] = true
    A.Forget()
    T.eq(Find(R.Learnable(165).missing, spell), nil, "with it: learnable")
end)

-- (a window of the game's, as far as the Handbook looks at one)
local function Book(w, h, right)
    local f = { alpha = 1 }
    function f:IsVisible() return true end
    function f:IsShown() return true end
    function f:GetWidth() return w end
    function f:GetHeight() return h end
    function f:GetRight() return right or 700 end
    function f:GetEffectiveScale() return 1 end
    function f:GetFrameStrata() return "MEDIUM" end
    function f:GetFrameLevel() return 1 end
    function f:SetAlpha(a) self.alpha = a end
    return f
end

Test("in the professions window's place, and that window back after", function()
    local M, was, nav = A.Ways, rawget(_G, "ProfessionsFrame"), rawget(_G, "SmartNavigation")
    local book = Book(673, 594)
    _G.ProfessionsFrame, _G.SmartNavigation = book, { Pointer = Book(20, 20) }
    _G.C_TradeSkillUI = { GetBaseProfessionInfo = function() return { professionID = 165 } end }
    M.OnProfession(true)
    T.eq(M.At().page, "professions", "its page")
    local frame = _G.ImmersedForeverHandbook
    local w, h, scale
    rawset(frame, "SetSize", function(_, a, b) w, h = a, b end)
    rawset(frame, "SetScale", function(_, s) scale = s end)
    T.ok(A.Open(M.At().page, M.At().line), "opens")
    rawset(frame, "SetSize", nil)
    rawset(frame, "SetScale", nil)
    T.eq(("%dx%d at %d"):format(w, h, scale), "673x594 at 1", "its size")
    T.eq(A.dock, book, "stands in for it")
    T.eq(book.alpha, 0, "see-through")
    T.eq(_G.SmartNavigation.Pointer.alpha, 0, "and the pad cursor")
    T.eq(G.Line().line, 165, "the same profession")
    frame:GetScript("OnHide")(frame)
    T.eq(book.alpha, 1, "back")
    T.eq(_G.SmartNavigation.Pointer.alpha, 1, "the pad cursor")
    T.eq(A.dock, nil, "let go")
    M.OnProfession(false)
    T.eq(M.At(), nil, "the window closed: no place")
    _G.ProfessionsFrame, _G.SmartNavigation = was, nav
end)

Test("R1 past the professions window's last tab, on the button's way up", function()
    local M, was, open, opened = A.Ways, rawget(_G, "ProfessionsFrame"), A.Open, 0
    local book = Book(673, 594)
    book.TabIndicators = Book(100, 20)
    book.TabIndicators.visibleTabs, book.TabIndicators.currentIndex = { 1, 2, 3 }, 2
    _G.ProfessionsFrame = book
    A.Open = function() opened = opened + 1 end
    M.OnProfession(true)
    M.PastLast(false)
    M.PastLast(true)
    book.TabIndicators.currentIndex = 3           -- (the game moves to the last tab)
    M.PastLast(true)
    M.PastLast(false)
    T.eq(opened, 0, "the press that got to the last tab isn't ours")
    M.PastLast(false)
    M.PastLast(true)
    T.eq(opened, 0, "held")
    M.PastLast(false)
    T.eq(opened, 1, "let go: opens")
    A.Open = open
    M.OnProfession(false)
    _G.ProfessionsFrame = was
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


---------------------------------------------------------------------------
-- Quests that teach a spell
---------------------------------------------------------------------------
local QQ = A.Quest
local POISONS = 2842
local function Rogue(done, taken, complete)
    _G.UnitClass = function() return "Rogue", "ROGUE", 4 end
    _G.GetLibQuestieDB = nil
    local tracked = {}
    _G.C_QuestLog = { GetNumQuestWatches = function() return 0 end, GetTitleForQuestID = function(id) return "Quest " .. id end,
        IsOnQuest = function(id) return taken[id] == true end, IsComplete = function(id) return complete[id] == true end,
        IsQuestFlaggedCompleted = function(id) return done[id] == true end,
        GetQuestObjectives = function() return { { text = "Salute", finished = true }, { text = "Fire the flare", finished = false } } end,
        GetNextWaypoint = function(id) if tracked.known then return 1413, 0.5, 0.5 end end,
        GetQuestsOnMap = function() return {} end }
    return tracked
end

T.test("quest data: every quest and person in it is there", function()
    local D = A.QuestData
    for last, way in pairs(D.before) do T.eq(way[#way], last, "ends with the one that teaches it") end
    for _, list in ipairs({ D.starts, D.ends }) do
        for id, who in pairs(list) do T.ok(D.who[who], id .. ": " .. who) end
    end
    for _, w in pairs(D.who) do
        T.ok(w[2] > 1400 and w[3] > 0 and w[3] < 100 and w[4] > 0 and w[4] < 100, w[1])
    end
end)

Test("the poison quest: who starts it, each step, and on to the next", function()
    local done, taken, complete = {}, {}, {}
    local game = Rogue(done, taken, complete)
    local print, said = IMF.Print, nil
    IMF.Print = function(words) said = words end
    local ok, err = pcall(function()
        local st = QQ.Next(POISONS)
        T.eq(st.quest, 2460, "the first")
        T.eq(("%s %d/%d"):format(st.state, st.index, st.count), "start 1/5", "of five")
        T.eq(st.place.name, "Shenthul", "from")
        T.ok(st.text:find("Shenthul, Zone 1454", 1, true), "and where: " .. st.text)
        T.ok(QQ.Show(POISONS), "shown")
        T.eq(IMF.WayName(), "Shenthul", "a pin on them")
        done[2460], taken[2458] = true, true
        game.known = true
        QQ.OnQuest(2458)
        T.eq(IMF.WayName(), nil, "the pin's off")
        T.eq(_G.C_SuperTrack.GetSuperTrackedQuestID(), 2458, "the game follows the quest")
        T.ok(said and said:find("Fire the flare", 1, true), "and what it asks")
        complete[2458], game.known = true, false
        T.eq(QQ.Next(POISONS).state, "turnin", "all done")
        QQ.OnQuest(2458)
        T.eq(IMF.WayName(), "Taskmaster Fizzule", "to whoever takes it, when the game has no marker")
        taken[2458], done[2458] = nil, true
        QQ.OnQuest(2458)
        T.eq(QQ.Next(POISONS).quest, 2478, "the third")
        T.eq(QQ.Steps(POISONS)[1].state, "done", "the first behind you")
        T.eq(QQ.Steps(POISONS)[5].state, "later", "the last to come")
        known[POISONS] = true
        QQ.OnQuest(2478)
        T.eq(A.Char().quest, nil, "learned: not followed any more")
    end)
    IMF.Print = print
    if not ok then error(err, 0) end
end)

Test("the poison quest on the class page and among what to do now", function()
    Rogue({}, {}, {})
    local function Row(rows, key) for _, r in ipairs(rows) do if r.key == key then return r end end end
    local row = Row(G.Now(), "quest" .. POISONS)
    T.ok(row and row.sub:find("Shenthul"), "in what to do now")
    G.folds["quest" .. POISONS] = nil
    row = Row(G.Class(), "s" .. POISONS)
    T.eq(row.folded, true, "its steps folded")
    T.eq(row.right, "quest 1 of 5", "how far")
    G.folds["quest" .. POISONS] = false
    local n = 0
    for _, r in ipairs(G.Class()) do if r.key:find("^q%d+:" .. POISONS) then n = n + 1 end end
    T.eq(n, 5, "each step under it")
    G.folds["quest" .. POISONS] = nil
    _G.UnitLevel = function() return 18 end
    T.ok(QQ.Next(POISONS).text:find("^From level 20"), "too early: says so")
end)

Test("QuestieDB's order and places come first, when it's there", function()
    Rogue({}, {}, {})
    local area, map = next(A.Places.areas)
    local before = { [2480] = { 900 } }
    IMF.Game.Questie = function()
        return { Quest = { name = function(id) return "q" .. id end, preQuestSingle = function(id) return before[id] end,
            startedBy = function() return { { 5 } } end },
            Npc = { name = function() return "Someone" end, friendlyToFaction = function() return "H" end,
                spawns = function() return { [area] = { { 10, 20 } } } end } }
    end
    local st = QQ.Next(POISONS)
    T.eq(st.quest, 900, "its first quest")
    T.eq(st.place.name .. st.place.map, "Someone" .. map, "its place")
end)

---------------------------------------------------------------------------
-- Weapon skills, pets, where recipes come from, learning it all at once
---------------------------------------------------------------------------
local function Key(rows, key) for _, r in ipairs(rows) do if r.key == key then return r end end end

T.test("weapon and source data: everyone in it is there", function()
    local S = A.Spells
    for _, w in ipairs(S.weapons) do
        T.ok(w[3] > 0 and #w[5] > 0, "cost and masters of " .. w[2])
        for _, i in ipairs(w[5]) do T.ok(S.masters[i], "master " .. i) end
    end
    for spell, e in pairs(A.Sources) do
        for _, k in ipairs({ "drop", "pick", "chest", "inside" }) do
            for _, i in ipairs(e[k] or {}) do T.ok(A.From[i], spell .. ": " .. i) end
        end
        for _, q in ipairs(e.quests or {}) do T.ok(q[5] == 0 or A.From[q[5]], spell .. ": who gives it") end
    end
end)

Test("weapon skills: your class's, your side's masters, the level, known and hidden", function()
    known[198] = true
    local w = A.Weapons()
    T.eq(Find(w.ready, 198), nil, "maces known")
    T.ok(Find(w.known, 198), "and listed so")
    T.ok(Find(w.ready, 196), "axes to learn")
    T.eq(Find(w.ready, 264), nil, "no bows for a shaman")
    for _, m in ipairs(w.masters) do T.ok(m.name ~= "Woo Ping", "not the Alliance's") end
    T.ok(#w.masters[1].teaches >= #w.masters[#w.masters].teaches, "the one who teaches the most first")
    A.SetHidden(196, true)
    local after = A.Weapons()
    T.eq(after.cost, w.cost - 1000, "hidden: out of the total")
    T.eq(#after.hidden, 1, "but kept")
    _G.UnitClass = function() return "Warrior", "WARRIOR", 1 end
    _G.UnitLevel = function() return 19 end
    T.eq(A.Weapons().later[1].spell, 200, "polearms wait for 20")
    T.ok(Key(G.Now(), "weapons"), "among what to do now")
end)

Test("the class page's lists: L2 and R2, and a third for a pet", function()
    local frame = A.Open("class") and _G.ImmersedForeverHandbook
    T.eq(#G.Views("class"), 2, "a shaman has two")
    A.Press("GROUPNEXT")
    T.eq(A.classView, "weapons", "R2: weapon skills")
    T.ok(Key(A.rows, "w196"), "its rows")
    A.Press("GROUPNEXT")
    T.eq(A.classView, "weapons", "no further")
    A.Press("GROUPPREV")
    T.eq(A.classView, "spells", "L2: back")
    _G.UnitClass = function() return "Hunter", "HUNTER", 3 end
    T.eq(#G.Views("class"), 3, "a hunter's pet")
    _G.C_SpellBook = { IsSpellInSpellBook = function(spell, bank) return bank == 1 and spell == 4189 end }
    A.SeePet()
    _G.C_SpellBook = {}
    _G.C_Spell = { GetSpellName = function(s) return (s == 4187 or s == 4188 or s == 4189) and "Armor" or "spell" .. s end }
    local p = A.PetSkills()
    T.eq(p.known, 3, "the third rank known, and the two before it")
    T.ok(Find(p.ready, 24545), "another skill still to train")
    A.Close()
    A.classView = "spells"
    frame:GetScript("OnHide")(frame)
end)

Test("a recipe from a quest or an enemy says which, and where", function()
    local quest, drop
    for spell, e in pairs(A.Sources) do
        local q = e.quests and e.quests[1]
        if q and q[4] ~= "A" and q[5] ~= 0 and A.From[q[5]][4] and A.From[q[5]][2] ~= "A" then quest = quest or spell end
        if not e.quests and e.drop and #e.drop == 1 and A.From[e.drop[1]][4] then drop = drop or spell end
    end
    local words, place = A.Origin.Short(quest)
    T.ok(words:find("^quest: "), words)
    T.ok(place and place.map, "who gives it, on the map")
    T.eq(A.Origin.Lines(quest)[1].text, "From a quest", "the right side")
    words = A.Origin.Short(drop)
    T.ok(words:find("^dropped by "), words)
    T.eq(A.Origin.Lines(drop)[2].kind, "place", "X can lead there")
end)

Test("everything a trainer teaches, on the second A, hidden ones left out", function()
    local bought, money = {}, 500
    _G.GetMoney = function() return money end
    local list = { { "spell1", "available", 100 }, { "spell2", "unavailable", 100 }, { "spell3", "available", 200 }, { "Mining", "available", 10, true }, { "spell5", "available", 50 } }
    _G.GetNumTrainerServices = function() return #list end
    _G.GetTrainerServiceInfo = function(i) return list[i][1], list[i][2] end
    _G.GetTrainerServiceCost = function(i) return list[i][3], list[i][4] end
    _G.GetTrainerServiceStepIndex = function() return nil end
    _G.C_TooltipInfo = { GetTrainerService = function(i) return { id = i } end }
    _G.BuyTrainerService = function(i) bought[#bought + 1] = i end
    _G.ClassTrainerFrame = Book(338, 424)
    local visit = P.Visit
    P.Visit = function() return "class", nil, "spells" end
    A.Ways.OnTrainer(true)
    P.Visit = visit
    A.SetHidden(5, true)
    local ok, err = pcall(function()
        local row = A.Train.Row("class", "spells")
        T.ok(row.title:find("all 2"), row.title)
        T.eq(A.Train.Row("class", "weapons"), nil, "only on their page")
        A.Train.Press()
        T.eq(#bought, 0, "the first A asks")
        list[1][3] = 150
        A.Train.Press()
        T.eq(#bought, 0, "the price changed: asks again")
        A.Train.Press()
        T.eq(table.concat(bought, " "), "3 1", "both, from the last; no profession, nothing hidden")
        money = 10
        T.ok(A.Train.Press():find("more than you have"), "too dear: says so")
        T.eq(#bought, 2, "and buys nothing")
    end)
    A.Ways.OnTrainer(false)
    if not ok then error(err, 0) end
end)

Test("the way in shows over the game's window, wherever it ends up", function()
    local M, was, wt = A.Ways, rawget(_G, "ProfessionsFrame"), rawget(_G, "WhatsTrainingCraftingTab")
    local book = Book(673, 594)
    book.CloseButton = Book(24, 24)
    function book.CloseButton:GetLeft() return 676 end
    _G.ProfessionsFrame, _G.WhatsTrainingCraftingTab = book, nil
    M.OnProfession(true)
    local tab, at, side = _G.ImmersedForeverHandbookDoorprofessions, nil, nil
    rawset(tab, "SetPoint", function(_, _, to) at = to end)
    rawset(M.plate, "SetPoint", function(_, _, _, _, x) side = x end)
    local strata, shown
    rawset(M.plate, "Show", function() shown = true end)
    rawset(M.plate, "Hide", function() shown = false end)
    rawset(tab, "SetFrameStrata", function(_, s) strata = s end)
    M.Follow()
    T.eq(at, book, "in the corner")
    T.eq(strata, "HIGH", "over the window's own pieces")
    T.eq(side, -26, "the button left of the close button")
    T.eq(shown, true, "shown")
    _G.WhatsTrainingCraftingTab = Book(45, 55)
    M.Follow()
    T.eq(at, _G.WhatsTrainingCraftingTab, "What's Training?'s tab came after: ours over it")
    M.OnProfession(false)
    T.eq(shown, false, "gone with the window")
    for _, k in ipairs({ "SetPoint", "SetFrameStrata", "Show", "Hide" }) do rawset(tab, k, nil) rawset(M.plate, k, nil) end
    _G.ProfessionsFrame, _G.WhatsTrainingCraftingTab = was, wt
end)
