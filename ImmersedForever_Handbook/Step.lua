-- The next step on screen: the one thing the Handbook would have you do now,
-- as a card on Lens's sidebar (Lens draws it: IMF.NextStep), with Lens's
-- arrow on the trainer when you're in town or close by (IMF.StepWay). In
-- order: what you can learn and pay for (your class's spells, a profession's
-- next rank, the recipe the way to level it wants), what you can make with
-- what you carry, a quest that teaches a spell, what to get materials for, what to save up for, and the
-- level your next spells come at. Or one thing you follow: your class, or a
-- profession, for as long as it has something.
--   The arrow is lent to the step without touching the quest you follow in
-- the game. It's worked out when something changed, never in a fight.
local IMF = ImmersedForever
local A = IMF.Handbook
local M = {}
A.Step = M

M.NEAR, M.LEAVE = 150, 200     -- (yards: the arrow turns to the trainer within, and back past)
M.CLOSE = 15                   -- (skill points left in a rank when learning the next comes first)
local NEEDS = 4                -- (materials named on the card)
local G = A.Pages

local function S() return IMF.DB("handbook") end
local function Purse()
    local m = A.Call(GetMoney)
    return IMF.Number(m) and m or 0
end
local function Many(n, one) return n .. " " .. one .. (n == 1 and "" or "s") end

---------------------------------------------------------------------------
-- What there is to do: { rank (lowest first), who = "class" or a skill
-- line, key, icon, title, place, words = { }, needs = { { text, right,
-- color } }, ready (can be learned now, at the place) }
---------------------------------------------------------------------------
local LEARN, MAKE, QUEST, GET, SAVE, LATER = 1, 2, 3, 4, 5, 6

local function Price(cost, purse)
    if cost <= 0 then return nil end
    return cost > purse and ("Costs %s, you have %s"):format(IMF.Money(cost), IMF.Money(purse)) or "Costs " .. IMF.Money(cost)
end

local function ClassStep(purse)
    local cls = A.ClassSpells()
    local n = #cls.ready
    local step = { who = "class", words = {} }
    if n > 0 then
        local least
        for _, e in ipairs(cls.ready) do least = math.min(least or e.cost, e.cost) end
        step.ready = least <= purse
        step.rank = step.ready and LEARN or SAVE
        step.key = "class" .. (step.ready and "" or "save")
        step.icon = A.SpellIcon(cls.ready[1].spell)
        step.title = (step.ready and "Train " or "Save up for ")
            .. (n == 1 and A.SpellName(cls.ready[1].spell) or Many(n, "spell"))
        step.place = A.Way.ClassTrainer()
        if not step.place then step.words[1] = "At your class trainer" end
        step.words[#step.words + 1] = Price(cls.cost, purse)
        return step
    end
    local soon = cls.later[1]
    if not soon then return nil end
    step.rank, step.key, step.icon = LATER, "level" .. soon.level, A.SpellIcon(soon.rows[1].spell)
    step.title = "Train at level " .. soon.level
    step.words[1] = Many(#soon.rows, "new spell") .. (soon.cost > 0 and ", " .. IMF.Money(soon.cost) or "")
    return step
end

-- (a spell a quest teaches: the quest's next part, as Handbook.Quest tells it)
local function QuestStep()
    local Q = A.Quest
    if not (Q and Q.Next) then return nil end
    for _, e in ipairs(A.ClassSpells().quests or {}) do
        local q = e.level <= A.Level() and A.Call(Q.Next, e.spell)
        if type(q) == "table" and q.title then
            return { who = "class", rank = QUEST, key = "quest" .. (q.quest or q.title), icon = A.SpellIcon(e.spell), title = q.title,
                spell = e.spell, place = q.place, ready = q.place ~= nil and q.state == "start",
                words = { q.text, "For " .. A.SpellName(e.spell)
                    .. ((q.count or 1) > 1 and (", quest %d of %d"):format(q.index or 1, q.count) or "") } }
        end
    end
end

local function RankStep(p, purse, town)
    local r = A.NextRank(p)
    if not (r and r.ready) then return nil end
    local step = { who = p.line, key = "rank" .. p.line .. ":" .. r.cap, icon = p.icon or A.LineIcon(p.line),
        title = ("Learn %s %s"):format(r.name, p.name), words = {} }
    step.ready = r.cost <= purse
    -- (with points left in this rank, making something can come first)
    step.rank = not step.ready and SAVE or (town or p.max - p.rank <= M.CLOSE) and LEARN or GET
    if r.trainers ~= 0 then step.place = A.Way.Near(r.trainers)
    elseif r.vendors ~= 0 then
        step.place = A.Way.Near(r.vendors)
        step.words[1] = "From a book a merchant sells"
    else step.words[1] = "From a quest" end
    step.words[#step.words + 1] = "Skill up to " .. r.cap
    step.words[#step.words + 1] = Price(r.cost, purse)
    return step
end

-- (the way's first step: the recipe to learn, or what to make)
local function WayStep(p, purse)
    if A.GATHER[p.line] or p.rank >= p.max then return nil end
    local plan = A.Route.Plan(p.line)
    for _, st in ipairs(plan and plan.bands[1] and plan.bands[1].steps or {}) do
        if st.kind == "gap" then return nil end
        if st.kind == "learn" then
            local row = A.Route.Row(p.line, st.spell)
            if (row.level or 0) > A.Level() then return nil end
            local sold = st.how == "vendor"
            local step = { who = p.line, key = "learn" .. st.spell, icon = A.SpellIcon(st.spell),
                title = "Learn " .. A.SpellName(st.spell), words = { p.name .. (sold and ", a recipe a merchant sells" or "") } }
            step.ready = st.price <= purse
            step.rank = step.ready and LEARN or SAVE
            step.place = A.Way.Near(sold and st.vendors or st.trainers)
            step.words[2] = Price(st.price, purse)
            return step
        elseif st.kind == "make" then
            local needs, can = A.Route.Needs(st)
            local step = { who = p.line, key = "make" .. st.spell, icon = A.SpellIcon(st.spell),
                rank = can > 0 and MAKE or GET, needs = {},
                title = (can > 0 and "Make %d more %s" or "Materials for %d %s"):format(st.n, A.SpellName(st.spell)),
                words = { ("%s %d, about %d to reach %d"):format(p.name, p.rank, st.n, st.to) } }
            for i, n in ipairs(needs) do
                if i > NEEDS then break end
                step.needs[i] = { text = A.ItemName(n.id), right = ("%d / %d"):format(n.have, n.need),
                    color = n.have >= n.need and G.GREEN or n.have > 0 and G.YELLOW or G.ORANGE }
            end
            return step
        end
    end
end

-- Every step there is, the first to do on top
function M.List()
    local list, purse = {}, Purse()
    local town = IMF.Flag(IsResting)
    local function Add(step)
        if step then
            list[#list + 1] = step
            step.at = #list
        end
    end
    if S().stepSpells then
        Add(ClassStep(purse))
        Add(QuestStep())
    end
    for _, p in ipairs(A.Professions()) do
        Add(RankStep(p, purse, town))
        Add(WayStep(p, purse))
    end
    table.sort(list, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        return a.at < b.at
    end)
    return list
end

-- The one to show: the first of what you follow, else the first of all
function M.Pick(list)
    local who = A.Char().follow
    for _, step in ipairs(who and list or {}) do if step.who == who then return step end end
    return list[1]
end

---------------------------------------------------------------------------
-- What to follow, from the quick menu and the window's options: the first
-- thing there is, your class, each profession, or no card at all
---------------------------------------------------------------------------
function M.Choices()
    local out = { { who = nil, name = "Whatever's first" } }
    if S().stepSpells then out[2] = { who = "class", name = A.Words((A.Call(UnitClass, "player"))) or "Class" } end
    for _, p in ipairs(A.Professions()) do out[#out + 1] = { who = p.line, name = p.name } end
    out[#out + 1] = { off = true, name = "Off" }
    return out
end
local function Chosen(list)
    if not S().step then return #list end
    for i, c in ipairs(list) do if not c.off and c.who == A.Char().follow then return i end end
    return 1
end
function M.Following()
    local list = M.Choices()
    return list[Chosen(list)].name
end
function M.Turn(dir)
    local list = M.Choices()
    local c = list[(Chosen(list) - 1 + (dir == -1 and -1 or 1)) % #list + 1]
    S().step = not c.off
    if not c.off then A.Char().follow = c.who end
    M.Update()
end

---------------------------------------------------------------------------
-- Now
---------------------------------------------------------------------------
local now, leads
local dirty, due = true, 0

local function Wanted() return A.On() and S().step and IMF.Sidebar ~= nil end

-- What Lens's sidebar shows: the step, with the yards to its place; nil for
-- nothing (off, in a dungeon, in a fight unless kept)
function IMF.NextStep()
    if not (now and Wanted()) then return nil end
    if S().stepFight and IMF.InCombat() then return nil end
    if IMF.Flag(IsInInstance) then return nil end
    if now.place then now.yards, now.zone = A.Way.Yards(now.place), A.Way.Zone(now.place.map) end
    return now
end

-- Where Lens's arrow goes while the step has it: { map, x, y (0 to 1),
-- name, text }. (A map pin you follow comes before it.)
function IMF.StepWay()
    if not (leads and now and now.place) then return nil end
    local pl = now.place
    return { map = pl.map, x = pl.x / 100, y = pl.y / 100, name = pl.name, text = now.title }
end

-- Whether the arrow should be on the step's place: it can be learned there
-- now, and you're in town, or close
local function Leads()
    if not (now and now.ready and now.place and Wanted()) then return false end
    local how = S().stepArrow
    if how == "ask" then return false end
    local yards = A.Way.Yards(now.place)
    if not yards then return false end
    return how == "always" or IMF.Flag(IsResting) or yards <= (leads and M.LEAVE or M.NEAR)
end
local pointed
function M.Point()
    leads = Leads()
    local to = leads and now.key .. now.place.map .. ":" .. now.place.x .. ":" .. now.place.y or nil
    if to ~= pointed then
        pointed = to
        if IMF.Geo then IMF.Geo.Refresh() end
    end
end

function M.Update()
    dirty = false
    now = Wanted() and M.Pick(M.List()) or nil
    M.Point()
end

-- Worked out again in a moment
function M.Soon(wait)
    if dirty then return end
    dirty, due = true, GetTime() + (wait or 0.7)
end

-- The way there, asked for: the map pin on, or off again
function M.Way()
    if IMF.WayName() then A.Quest.Stop() return end
    local _, words
    if now and now.spell then _, words = A.Quest.Show(now.spell) else _, words = A.Way.Show(now and now.place) end
    IMF.Print(words)
end

---------------------------------------------------------------------------
-- When something changed: once for a run of events, a moment later
---------------------------------------------------------------------------
-- (the way to level is only worked out again for a new skill, rank or level)
local seen
local function Reread()
    if A.IsOpen and A.IsOpen() then return end    -- (the window does it itself)
    A.Reread()
    local t = { A.Level() }
    for _, p in ipairs(A.Professions()) do t[#t + 1] = p.line .. ":" .. p.rank .. ":" .. p.max end
    local new = table.concat(t, " ")
    if new ~= seen then
        seen = new
        A.Route.Forget()
    end
end

local ev = CreateFrame("Frame", "ImmersedForeverHandbookStep")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "SPELLS_CHANGED", "NEW_RECIPE_LEARNED",
    "BAG_UPDATE_DELAYED", "PLAYER_MONEY", "PLAYER_UPDATE_RESTING", "ZONE_CHANGED_NEW_AREA", "TRAINER_CLOSED",
    "GET_ITEM_INFO_RECEIVED", "SPELL_DATA_LOAD_RESULT" }) do
    pcall(ev.RegisterEvent, ev, e)
end
local function Unnamed()
    if not now then return false end
    if now.title:find("...", 1, true) then return true end
    for _, n in ipairs(now.needs or {}) do if n.text == "..." then return true end end
    return false
end
ev:SetScript("OnEvent", function(_, event)
    -- (names arrive by the thousand while the auction house is read)
    if (event == "GET_ITEM_INFO_RECEIVED" or event == "SPELL_DATA_LOAD_RESULT") and not Unnamed() then return end
    if event == "NEW_RECIPE_LEARNED" then seen = nil end
    M.Soon(event == "PLAYER_ENTERING_WORLD" and 4 or nil)
end)
local since = 0
local guard = IMF.Guard("The Handbook's next step")
local function Tick()
    if dirty and GetTime() >= due and not IMF.InCombat() and Wanted() then
        Reread()
        -- (one profession's way at a time, so no frame waits for them all)
        for _, p in ipairs(A.Professions()) do
            if not A.GATHER[p.line] and not A.Route.Planned(p.line) then
                A.Route.Plan(p.line)
                return
            end
        end
        M.Update()
    end
    M.Point()
end
ev:SetScript("OnUpdate", function(_, elapsed)
    since = since + elapsed
    if since < 0.5 then return end
    since = 0
    guard(Tick)
end)

-- (a setting changed)
IMF.Module("HandbookStep").Apply = function() dirty, due = true, 0 end

IMF.QuickAction({ key = "step", order = 31, label = "Next step on screen",
    shown = function() return A.On() and IMF.Sidebar ~= nil end,
    state = M.Following, run = M.Turn })
IMF.QuickAction({ key = "stepway", order = 32, label = "Show the way there",
    shown = function() return IMF.NextStep() ~= nil and (now.place or now.spell) ~= nil end,
    state = function() return IMF.WayName() and "On your map" or now.place and now.place.name or now.title end, run = M.Way })
