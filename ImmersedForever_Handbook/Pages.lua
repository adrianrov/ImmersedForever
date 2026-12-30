-- The pages' rows, as words and pictures: the window (Window.lua) only
-- draws them. A row:
--   { kind = "head", text, icon, right, fold = its fold's name, folded }
--   { kind = "row", key, icon, title, sub, right, rightSub, color, dim,
--     place = function() -> where X leads, go = { page, line }, spell, item,
--     step, line, hide = the spell Y hides }
local IMF = ImmersedForever
local A = IMF.Handbook
local G = {}
A.Pages = G

local GREEN, ORANGE, YELLOW = { 0.35, 1, 0.45 }, { 1, 0.62, 0.27 }, { 1, 0.88, 0.3 }
G.GREEN, G.ORANGE, G.YELLOW = GREEN, ORANGE, YELLOW

-- The tabs down the window's side: what to do now, your class, then each
-- profession by its own icon: { page, line, name, icon }
function G.Tabs()
    local out = { { page = "now", name = "What to do now", icon = A.ICON } }
    local class, token = A.Call(UnitClass, "player")
    out[2] = { page = "class", name = A.Words(class) or "Class", icon = G.ClassIcon(token) }
    for _, p in ipairs(A.Professions()) do
        out[#out + 1] = { page = "professions", line = p.line, name = p.name, icon = p.icon or A.LineIcon(p.line) }
    end
    return out
end
function G.ClassIcon(token)
    if type(token) ~= "string" then return A.ICON end
    return "Interface\\Icons\\ClassIcon_" .. token:sub(1, 1) .. token:sub(2):lower()
end
-- (which of them the window is on)
function G.TabIndex(page)
    local line = page == "professions" and G.Line() and G.Line().line
    for i, t in ipairs(G.Tabs()) do if t.page == page and (not line or t.line == line) then return i end end
    return 1
end
-- A page's lists (L2 / R2): a profession's two; your class's spells, the
-- weapon skills, and what your pet or demons learn
G.VIEWS = { { "level", "Level it up" }, { "recipes", "Recipes to learn" } }
local SPELLS, WEAPONS = { "spells", "Class spells" }, { "weapons", "Weapon skills" }
function G.Views(page)
    if page == "class" then
        local _, token = A.Call(UnitClass, "player")
        return { SPELLS, WEAPONS, A.HasPetSkills() and { "pet", token == "WARLOCK" and "Grimoires" or "Pet training" } or nil }
    end
    local p = page == "professions" and G.Line()
    return p and next(A.Recipes[p.line] or {}) and G.VIEWS or nil
end

local function Plural(n, one, many) return n .. " " .. (n == 1 and one or many or one .. "s") end
local function Join(...)
    local t = {}
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if v and v ~= "" then t[#t + 1] = v end
    end
    return table.concat(t, ", ")
end
local function Purse()
    local m = A.Call(GetMoney)
    return IMF.Number(m) and m or 0
end
local function Yards(place)
    if not (place and place.yards) then return nil end
    if IMF.Distance then return IMF.Distance(place.yards) end
    return math.floor(place.yards + 0.5) .. " yd"
end
local function Where(place)
    if not place then return nil end
    return Join(A.Way.Text(place), Yards(place))
end
G.Where = Where

-- (folds last until you log out)
G.folds = { hidden = true, later = true, other = true, weaponsknown = true }
local function Head(rows, text, right, fold, icon)
    local folded = fold and G.folds[fold] or false
    rows[#rows + 1] = { kind = "head", key = "h:" .. (fold or text), text = text, right = right, fold = fold, folded = folded, icon = icon }
    return not folded
end
-- (the open trainer's, all at once: first, when you're at one)
local function TrainRow(rows, page, view) rows[#rows + 1] = A.Train.Row(page, view) end
local function Note(rows, text) rows[#rows + 1] = { kind = "note", key = "n:" .. text, text = text } end

---------------------------------------------------------------------------
-- Ranks and recipes to learn
---------------------------------------------------------------------------
local BOOK = "a book a merchant sells"
local function RankRow(p, r)
    local need = {}
    if p.rank < r.skill then need[#need + 1] = ("%d skill (you have %d)"):format(r.skill, p.rank) end
    if A.Level() < r.level then need[#need + 1] = "level " .. r.level end
    local place = r.trainers ~= 0 and A.Way.Near(r.trainers) or r.vendors ~= 0 and A.Way.Near(r.vendors) or nil
    local how
    if r.trainers == 0 then how = r.vendors ~= 0 and BOOK or "from a quest" end
    local row = { kind = "row", key = "rank" .. p.line .. ":" .. r.cap, icon = p.icon or A.SpellIcon(r.spell),
        title = ("Learn %s: skill up to %d"):format(r.name, r.cap), place = function() return place end,
        spell = r.spell, line = p.line, step = r }
    if #need > 0 then
        row.sub = "needs " .. table.concat(need, " and ")
        row.right = p.rank < r.skill and (r.skill - p.rank) .. " to go" or "level " .. r.level
        row.color, row.dim = ORANGE, true
        if how then row.sub = Join(row.sub, how) end
    else
        row.sub = Join(how, Where(place))
        if row.sub == "" then row.sub = "at a trainer" end
        row.right = r.cost > 0 and IMF.Money(r.cost) or "ready"
        row.color = r.cost > Purse() and ORANGE or GREEN
    end
    return row
end
G.RankRow = RankRow

---------------------------------------------------------------------------
-- Now
---------------------------------------------------------------------------
-- (one line for all the recipes a trainer would teach you now)
local function RecipesRow(p)
    local all = A.Route.Learnable(p.line)
    if #all.ready == 0 then return nil end
    local place = A.Way.Near(all.ready[1].row[6])
    return { kind = "row", key = "recipes" .. p.line, icon = A.SpellIcon(all.ready[1].spell), line = p.line,
        go = { "professions", p.line, "recipes" }, title = Plural(#all.ready, "recipe") .. " ready to learn",
        sub = place and Where(place) or "at a trainer", right = IMF.Money(all.cost),
        color = all.cost > Purse() and ORANGE or GREEN, place = function() return place end }
end

function G.Now()
    local rows = {}
    local cls = A.ClassSpells()
    local class, token = A.Call(UnitClass, "player")
    Head(rows, A.Words(class) or "Class", "level " .. A.Level(), nil, G.ClassIcon(token))
    local place = A.Way.ClassTrainer()
    if #cls.ready > 0 then
        rows[#rows + 1] = { kind = "row", key = "class", icon = A.SpellIcon(cls.ready[1].spell), go = { "class" },
            title = Plural(#cls.ready, "spell") .. " ready to train",
            sub = place and Where(place) or "I'll remember your trainer when you visit one",
            right = IMF.Money(cls.cost), color = cls.cost > Purse() and ORANGE or GREEN, place = function() return place end }
    else
        local nextUp = cls.later[1]
        rows[#rows + 1] = { kind = "row", key = "class", icon = A.ICON, go = { "class" }, title = "No spells to train yet",
            sub = nextUp and ("next at level %d: %s, %s"):format(nextUp.level, Plural(#nextUp.rows, "spell"), IMF.Money(nextUp.cost))
                or "you know them all", dim = true }
    end
    local w = A.Weapons()
    if #w.ready > 0 then
        local m = w.masters[1]
        rows[#rows + 1] = { kind = "row", key = "weapons", icon = A.SpellIcon(w.ready[1].spell), go = { "class", nil, "weapons" },
            title = Plural(#w.ready, "weapon skill") .. " to learn", sub = #m.teaches .. " from " .. Where(m),
            right = IMF.Money(w.cost), color = w.cost > Purse() and ORANGE or GREEN, place = function() return m end }
    end
    for _, e in ipairs(cls.quests) do
        local st = e.level <= A.Level() and A.Quest.Next(e.spell)
        if st then
            rows[#rows + 1] = { kind = "row", key = "quest" .. e.spell, icon = A.SpellIcon(e.spell), go = { "class" }, quest = e.spell,
                title = "Quest for " .. A.SpellName(e.spell), sub = st.title .. ": " .. st.text,
                right = st.count > 1 and ("quest %d of %d"):format(st.index, st.count) or nil }
        end
    end
    local profs = A.Professions()
    if #profs == 0 then
        Head(rows, "Professions")
        Note(rows, "None yet: a trainer in any city teaches them.")
    end
    for _, p in ipairs(profs) do
        Head(rows, p.name, ("%d / %d"):format(p.rank, p.max), nil, p.icon or A.LineIcon(p.line))
        local start = #rows
        local r = A.NextRank(p)
        local full = p.rank >= p.max
        if r and (r.ready or full) then
            local row = RankRow(p, r)
            row.go = { "professions", p.line, "level" }
            rows[#rows + 1] = row
        end
        rows[#rows + 1] = RecipesRow(p)
        local st = not A.GATHER[p.line] and not full and A.Route.Next(p.line)
        if st then
            local row = G.MakeRow(p, st)
            row.title = "Make " .. row.title
            row.key, row.go = "make" .. p.line, { "professions", p.line, "level" }
            rows[#rows + 1] = row
        end
        if #rows == start then
            rows[#rows + 1] = { kind = "row", key = "none" .. p.line, icon = p.icon or A.LineIcon(p.line), dim = true,
                go = { "professions", p.line, "level" }, title = full and "At the top" or "Nothing to learn yet",
                sub = r and ("%s at %d skill%s"):format(r.name, r.skill, A.Level() < r.level and ", level " .. r.level or "") or nil }
        end
    end
    return rows
end

---------------------------------------------------------------------------
-- Class
---------------------------------------------------------------------------
local function SpellRow(e, trainer)
    local rank = A.SpellRank(e.spell)
    return { kind = "row", key = "s" .. e.spell, icon = A.SpellIcon(e.spell), spell = e.spell, hide = e.spell, hidden = e.hidden,
        title = A.SpellName(e.spell), sub = Join(rank, e.why), right = e.cost and IMF.Money(e.cost) or nil,
        place = function() return trainer end }
end
-- (a quest teaches it: what to do next, and under it every quest on the way)
local MARK = { done = "Interface\\RaidFrame\\ReadyCheck-Ready", start = "Interface\\GossipFrame\\AvailableQuestIcon",
    doing = "Interface\\GossipFrame\\ActiveQuestIcon", turnin = "Interface\\GossipFrame\\ActiveQuestIcon",
    later = "Interface\\GossipFrame\\AvailableQuestIcon" }
local function QuestRow(e)
    local row = SpellRow(e)
    local st = A.Quest.Next(e.spell)
    row.quest, row.place = e.spell, nil
    if st then
        row.sub = st.title .. ": " .. st.text
        row.right = st.count > 1 and ("quest %d of %d"):format(st.index, st.count) or "a quest"
    end
    if e.level > A.Level() then row.dim = true end
    return row
end
local function QuestRows(rows, e)
    local row, fold = QuestRow(e), "quest" .. e.spell
    if G.folds[fold] == nil then G.folds[fold] = true end
    row.fold, row.folded = fold, G.folds[fold]
    rows[#rows + 1] = row
    if row.folded then return end
    for _, st in ipairs(A.Quest.Steps(e.spell)) do
        local now = st.state ~= "done" and st.state ~= "later"
        rows[#rows + 1] = { kind = "row", key = "q" .. st.quest .. ":" .. e.spell, icon = MARK[st.state], title = st.index .. ". " .. st.title,
            sub = st.text, dim = not now, quest = now and e.spell or nil,
            place = function() return st.place end }
    end
end
function G.Class()
    local rows = {}
    local cls = A.ClassSpells()
    local trainer = A.Way.ClassTrainer()
    TrainRow(rows, "class", "spells")
    if #cls.ready > 0 then
        Head(rows, "Ready to train", ("%s in all, you have %s"):format(IMF.Money(cls.cost), IMF.Money(Purse())))
        for _, e in ipairs(cls.ready) do
            local row = SpellRow(e, trainer)
            row.color = e.cost > Purse() and ORANGE or GREEN
            rows[#rows + 1] = row
        end
        local cheaper = A.CheaperIn()
        if #cheaper > 0 then Note(rows, "10% less at a trainer in " .. table.concat(cheaper, " or ") .. ": you're Honored there.") end
    else
        Head(rows, "Ready to train")
        Note(rows, "Nothing right now.")
    end
    if #cls.quests > 0 and Head(rows, "From quests", nil, "quests") then
        for _, e in ipairs(cls.quests) do QuestRows(rows, e) end
    end
    if #cls.waiting > 0 and Head(rows, "Waiting on something", nil, "waiting") then
        for _, e in ipairs(cls.waiting) do
            local row = SpellRow(e, trainer)
            row.dim = true
            rows[#rows + 1] = row
        end
    end
    local ahead, beyond = A.Level() + (IMF.DB("handbook").ahead or 10), 0
    for _, g in ipairs(cls.later) do
        if g.level <= ahead then
            if Head(rows, "Level " .. g.level, IMF.Money(g.cost), "level" .. g.level) then
                for _, e in ipairs(g.rows) do
                    local row = SpellRow(e, trainer)
                    row.dim = true
                    rows[#rows + 1] = row
                end
            end
        else
            beyond = beyond + #g.rows
        end
    end
    if beyond > 0 then Note(rows, ("And %s after level %d."):format(Plural(beyond, "spell"), ahead)) end
    if #cls.hidden > 0 and Head(rows, "Hidden", tostring(#cls.hidden), "hidden") then
        for _, e in ipairs(cls.hidden) do
            local row = SpellRow(e, trainer)
            row.dim = true
            rows[#rows + 1] = row
        end
    end
    return rows
end

-- The weapon skills: what you could learn, and which master teaches the
-- most of it
local function WeaponRow(e)
    local near = A.Way.Nearest(e.places)
    return { kind = "row", key = "w" .. e.spell, icon = A.SpellIcon(e.spell), spell = e.spell, hide = e.spell, hidden = e.hidden,
        title = A.SpellName(e.spell), sub = near and Where(near) or nil, right = IMF.Money(e.cost), place = function() return near end }
end
function G.Weapons()
    local rows, w = {}, A.Weapons()
    TrainRow(rows, "class", "weapons")
    if #w.ready > 0 then
        Head(rows, "To learn", ("%s in all, you have %s"):format(IMF.Money(w.cost), IMF.Money(Purse())))
        for _, e in ipairs(w.ready) do
            local row = WeaponRow(e)
            row.color = e.cost > Purse() and ORANGE or GREEN
            rows[#rows + 1] = row
        end
        Head(rows, "Weapon masters")
        for _, m in ipairs(w.masters) do
            local names = {}
            for _, spell in ipairs(m.teaches) do names[#names + 1] = A.SpellName(spell) end
            rows[#rows + 1] = { kind = "row", key = "m" .. m.name, icon = A.SpellIcon(m.teaches[1]), title = Where(m), sub = table.concat(names, ", "),
                right = #m.teaches .. " to learn", rightSub = m.honored and "10% less, Honored" or nil, place = function() return m end }
        end
    else
        Head(rows, "To learn")
        Note(rows, #w.later > 0 and "Nothing more at your level." or "You know every weapon your class can use.")
    end
    for _, e in ipairs(w.later) do
        Head(rows, "Level " .. e.level)
        local row = WeaponRow(e)
        row.dim = true
        rows[#rows + 1] = row
    end
    if #w.known > 0 and Head(rows, "You know", tostring(#w.known), "weaponsknown") then
        for _, e in ipairs(w.known) do
            rows[#rows + 1] = { kind = "row", key = "w" .. e.spell, icon = A.SpellIcon(e.spell), spell = e.spell, title = A.SpellName(e.spell), dim = true }
        end
    end
    if #w.hidden > 0 and Head(rows, "Hidden", tostring(#w.hidden), "hidden") then
        for _, e in ipairs(w.hidden) do
            local row = WeaponRow(e)
            row.dim = true
            rows[#rows + 1] = row
        end
    end
    return rows
end

-- What a hunter's pet learns, or the grimoires for a warlock's demons
function G.Pet()
    local rows, p = {}, A.PetSkills()
    local tomes = p.kind == "tomes"
    local trainer = A.Way.ClassTrainer()
    local function Row(e, dim)
        return { kind = "row", key = "p" .. e.spell, icon = e.item and A.ItemIcon(e.item) or A.SpellIcon(e.spell), spell = e.spell,
            hide = e.spell, hidden = e.hidden, title = A.SpellName(e.spell), dim = dim,
            sub = Join(A.SpellRank(e.spell), e.demon == "Succubus" and "Succubus or Incubus" or e.demon), right = IMF.Money(e.cost),
            place = function() return trainer end }
    end
    TrainRow(rows, "class", "pet")
    if #p.ready > 0 then
        Head(rows, tomes and "To buy at a demon trainer" or "Ready at a pet trainer", ("%s in all, you have %s"):format(IMF.Money(p.cost), IMF.Money(Purse())))
        Note(rows, tomes and "They stand near the warlock trainers. A demon's own are seen when it's out." or "They stand near the hunter trainers.")
        for _, e in ipairs(p.ready) do
            local row = Row(e)
            row.color = e.cost > Purse() and ORANGE or GREEN
            rows[#rows + 1] = row
        end
    else
        Head(rows, tomes and "To buy at a demon trainer" or "Ready at a pet trainer")
        Note(rows, "Nothing right now.")
    end
    local ahead, beyond = A.Level() + (IMF.DB("handbook").ahead or 10), 0
    for _, g in ipairs(p.later) do
        if g.level > ahead then beyond = beyond + #g.rows
        elseif Head(rows, "Level " .. g.level, IMF.Money(g.cost), "pet" .. g.level) then
            for _, e in ipairs(g.rows) do rows[#rows + 1] = Row(e, true) end
        end
    end
    if beyond > 0 then Note(rows, ("And %d more after level %d."):format(beyond, ahead)) end
    if #p.hidden > 0 and Head(rows, "Hidden", tostring(#p.hidden), "hidden") then
        for _, e in ipairs(p.hidden) do rows[#rows + 1] = Row(e, true) end
    end
    return rows
end

---------------------------------------------------------------------------
-- A profession: the way to level it, or every recipe you could learn, on the
-- left; the picked one on the right
---------------------------------------------------------------------------
function G.Line()
    local c = A.Char()
    if c.line and A.Profession(c.line) then return A.Profession(c.line) end
    return A.Professions()[1]
end
function G.SetLine(line) A.Char().line = line end
-- (what a "make" step says of itself; Now shows it too)
function G.MakeRow(p, st)
    local needs, can = A.Route.Needs(st)
    local sub = ("about %d, to %d"):format(st.n, st.to)
    if can >= st.n then sub = sub .. ", you have it all"
    elseif can > 0 then sub = sub .. ", you can make " .. can end
    local price = A.Route.Price(st)
    return { kind = "row", key = "m" .. st.spell .. ":" .. st.from, icon = A.SpellIcon(st.spell), title = A.SpellName(st.spell),
        sub = sub, spell = st.spell, step = st, line = p.line, right = price and IMF.Money(price) or nil,
        rightSub = not price and #needs > 0 and "price unknown" or nil,
        color = can >= st.n and GREEN or nil }
end

local function StepRow(p, st, first)
    if st.kind == "rank" then return RankRow(p, st) end
    if st.kind == "gap" then
        return { kind = "note", key = "g" .. st.from, text = ("%d to %d: only rare recipes raise it here"):format(st.from, st.to) }
    end
    if st.kind == "learn" then
        local row = { kind = "row", key = "l" .. st.spell, icon = A.SpellIcon(st.spell), spell = st.spell, step = st, line = p.line,
            title = (st.ready and "Learn now: " or "Learn: ") .. A.SpellName(st.spell),
            place = function() return A.Way.Near(st.how == "vendor" and st.vendors or st.trainers) end,
            right = st.price > 0 and IMF.Money(st.price) or nil, dim = not st.ready,
            sub = ("asks %d skill%s"):format(st.skill, st.how == "vendor" and ", a recipe a merchant sells" or "") }
        if st.ready then row.color = st.price > Purse() and ORANGE or GREEN end
        return row
    end
    local row = G.MakeRow(p, st)
    row.title = ("%d to %d: %s"):format(st.from, st.to, row.title)
    if st.pick then row.sub = row.sub .. ", your pick" end
    if not first then row.dim = true end
    return row
end

function G.Level()
    local rows = {}
    local p = G.Line()
    if not p then
        Note(rows, "No professions yet: a trainer in any city teaches them.")
        return rows
    end
    if A.GATHER[p.line] then
        Head(rows, "Ranks")
        local r = A.NextRank(p)
        if r then rows[#rows + 1] = RankRow(p, r) else Note(rows, "You have the top rank.") end
        Note(rows, "It goes up as you gather. Where to gather isn't in the Handbook yet.")
        return rows
    end
    local plan = A.Route.Plan(p.line)
    if #plan.bands == 0 then Note(rows, "Nothing left to level: you're at the top.") end
    local first = true
    for i, band in ipairs(plan.bands) do
        local fold = "band" .. p.line .. ":" .. band.cap
        -- (the parts after this one start folded)
        if G.folds[fold] == nil then G.folds[fold] = i > 1 end
        if Head(rows, (i == 1 and "The way to " or "Then to ") .. band.cap, nil, fold) then
            for _, st in ipairs(band.steps) do
                rows[#rows + 1] = StepRow(p, st, first)
                if st.kind == "make" then first = false end
            end
        end
    end
    return rows
end

-- Every recipe you don't know
local FROM = { q = "from a quest", d = "dropped by enemies", f = "from fishing", o = "found in the world" }
local function LearnRow(p, e)
    local row = e.row
    local grey = row[3] <= p.rank
    local from = e.how == "vendor" and "a merchant sells it" or nil
    local spot
    if e.how == "other" then
        from, spot = A.Origin.Short(e.spell)
        from = from or FROM[row[5]:match("[qdfo]")]
    end
    local up = grey and "won't raise your skill any more" or row[1] <= p.rank and "raises your skill to " .. row[3] or nil
    local out = { kind = "row", key = "r" .. e.spell, icon = A.SpellIcon(e.spell), spell = e.spell, line = p.line, title = A.SpellName(e.spell),
        sub = Join(row[1] > p.rank and "skill " .. row[1] or nil, e.why, from, up),
        right = e.how == "trainer" and row[4] > 0 and IMF.Money(row[4]) or nil, dim = grey or row[1] > p.rank or e.why ~= nil,
        step = { kind = "recipe", spell = e.spell, row = row, how = e.how, why = e.why, trainers = row[6], vendors = row[7],
            from = from },
        place = function()
            if e.how == "other" then return spot end
            return A.Way.Near(e.how == "vendor" and row[7] or row[6])
        end }
    if out.right and row[1] <= p.rank and not e.why then out.color = row[4] > Purse() and ORANGE or GREEN end
    return out
end
function G.Recipes()
    local rows = {}
    local p = G.Line()
    if not p then return G.Level() end
    local all = A.Route.Learnable(p.line)
    if (A.Ways.At() or {}).line == p.line then TrainRow(rows, "professions", "recipes") end
    local function List(text, list, fold, right)
        if #list > 0 and Head(rows, text, right or tostring(#list), fold) then
            for _, e in ipairs(list) do rows[#rows + 1] = LearnRow(p, e) end
        end
    end
    if #all.ready == 0 then
        Head(rows, "At a trainer now")
        Note(rows, "Nothing new for your skill right now.")
    end
    List("At a trainer now", all.ready, nil, ("%d for %s, you have %s"):format(#all.ready, IMF.Money(all.cost), IMF.Money(Purse())))
    List("Soon, up to skill " .. p.rank + A.Route.SOON, all.soon, "soon")
    List("From a merchant now", all.sold, "sold")
    List("Waiting on something else", all.missing, "missing")
    List("Later", all.later, "later")
    List("From quests, enemies and chests", all.other, "other")
    if all.count == 0 then Note(rows, "You know every recipe there is for your skill.") end
    return rows
end

-- The right side for a row: { title, sub, lines = { { kind = "head", text }
-- | { kind = "need", item, text, sub, right, color } | { kind = "alt",
-- spell, text, sub, right, color, e } | { kind = "text", text } } }
local HOW = { known = "you know it", trainer = "a trainer teaches it", vendor = "from a recipe a merchant sells" }
function G.Detail(row)
    local st, p = row and row.step, row and row.line and A.Profession(row.line)
    if not (st and p) then return nil end
    local d = { title = row.spell and A.SpellName(row.spell) or row.title, lines = {} }
    local function Add(l) d.lines[#d.lines + 1] = l end
    if st.kind == "make" then
        d.sub = ("%s, about %d to make"):format(HOW[st.how] or "", st.n)
        Add({ kind = "head", text = "Needs" })
        for _, n in ipairs((A.Route.Needs(st))) do
            local sub
            if n.from == "make" then sub = "cheaper to make it yourself"
            elseif n.from == "merchant" then sub = "a merchant sells it"
            elseif not n.each then sub = "price unknown" end
            Add({ kind = "need", item = n.id, text = A.ItemName(n.id), sub = sub, right = ("%d / %d"):format(n.have, n.need),
                color = n.have >= n.need and GREEN or n.have > 0 and YELLOW or ORANGE })
        end
        local alts = A.Route.Instead(p.line, st)
        if #alts > 0 then
            Add({ kind = "head", text = "Or make instead" })
            for _, e in ipairs(alts) do
                local right, color
                if e.diff then
                    right = e.diff <= 0 and IMF.Money(-e.diff) .. " less" or IMF.Money(e.diff) .. " more"
                    color = e.diff <= 0 and GREEN or nil
                    if e.diff == 0 then right = "the same" end
                elseif e.price then right = IMF.Money(e.price)
                else right = "price unknown" end
                Add({ kind = "alt", spell = e.spell, e = e, text = A.SpellName(e.spell), right = right, color = color,
                    sub = ("about %d%s, %s"):format(e.n, e.to < st.to and (", only to " .. e.to) or "",
                        e.from == "known" and HOW.known or e.from == "vendor" and "a merchant sells the recipe"
                            or "learn it for " .. IMF.Money(e.learn)) })
            end
        end
    elseif st.kind == "recipe" then
        local row = st.row
        d.sub = row[1] <= p.rank and not st.why and "your skill is enough" or ("asks %d skill, you have %d"):format(row[1], p.rank)
        if st.why then Add({ kind = "text", text = st.why:sub(1, 1):upper() .. st.why:sub(2) }) end
        if row[3] > 0 and row[3] > row[1] then
            Add({ kind = "text", text = ("Raises your skill until %d"):format(row[3]) })
        end
        local cost = A.Route.Cost(p.line, st.spell)
        if cost and #cost.parts > 0 then
            Add({ kind = "head", text = "One takes" })
            for _, part in ipairs(cost.parts) do
                local have = A.Have(part.id)
                Add({ kind = "need", item = part.id, text = A.ItemName(part.id), right = ("%d / %d"):format(have, part.count),
                    color = have >= part.count and GREEN or have > 0 and YELLOW or ORANGE })
            end
        end
        if st.how == "other" then
            local lines = A.Origin.Lines(st.spell)
            for _, l in ipairs(lines) do Add(l) end
            if #lines == 0 then Add({ kind = "text", text = "The recipe: " .. (st.from or "not known") }) end
        else
            Add({ kind = "head", text = st.how == "vendor" and "Who sells it" or "Who teaches it" })
            for _, pl in ipairs(G.Closest(st.how == "vendor" and st.vendors or st.trainers, 3)) do
                Add({ kind = "place", text = pl.name, sub = Join(A.Way.Zone(pl.map), Yards(pl)), place = pl })
            end
        end
    else
        local vendor = st.kind == "rank" and st.trainers == 0 or st.how == "vendor"
        local set = vendor and st.vendors or st.trainers
        local ready = st.ready and A.Level() >= (st.level or 0)
        local price = st.price or st.cost
        d.sub = ready and "ready to learn" or ("at %d skill%s"):format(st.skill, (st.level or 0) > 0 and ", level " .. st.level or "")
        if (price or 0) > 0 then Add({ kind = "text", text = "Costs " .. IMF.Money(price) .. " before any discount" }) end
        if set == 0 then
            Add({ kind = "text", text = "Learned from a quest, not a trainer." })
        else
            Add({ kind = "head", text = vendor and "Who sells it" or "Who teaches it" })
            for _, pl in ipairs(G.Closest(set, 4)) do
                Add({ kind = "place", text = pl.name, sub = Join(A.Way.Zone(pl.map), Yards(pl)), place = pl })
            end
        end
    end
    return d
end

-- (the n nearest of a set, the nearest first; one line a person)
function G.Closest(set, n)
    local left, out, seen = (A.Way.Set(set)), {}, {}
    while #out < n and #left > 0 do
        local best = A.Way.Nearest(left)
        for i, pl in ipairs(left) do if pl == best then table.remove(left, i) break end end
        if not seen[best.name] then
            seen[best.name] = true
            out[#out + 1] = best
        end
    end
    return out
end

function G.Rows(page, view)
    if page == "class" then return view == "weapons" and G.Weapons() or view == "pet" and G.Pet() or G.Class() end
    if page == "professions" then
        return view == "recipes" and G.Views(page) and G.Recipes() or G.Level()
    end
    return G.Now()
end

-- The top of the window, so it's plain whose page this is: { name, sub,
-- icon, rank, max }
local RANKS = { [75] = "Apprentice", [150] = "Journeyman", [225] = "Expert", [300] = "Artisan" }
function G.Header(page, view)
    local class, token = A.Call(UnitClass, "player")
    class = A.Words(class) or "Class"
    if page == "professions" then
        local p = G.Line()
        if p then
            return { name = p.name, sub = RANKS[p.max] or "Your skill", icon = p.icon or A.LineIcon(p.line), rank = p.rank, max = p.max }
        end
        return { name = "Professions", sub = "None yet", icon = A.ICON }
    elseif page == "class" then
        local name = view == "weapons" and "Weapon skills" or view == "pet" and (token == "WARLOCK" and "Grimoires for your demons" or "Pet training")
        return { name = name or class .. " spells", sub = ("Level %d, you have %s"):format(A.Level(), IMF.Money(Purse())), icon = G.ClassIcon(token) }
    end
    return { name = "What to do now", sub = ("Level %d %s, you have %s"):format(A.Level(), class, IMF.Money(Purse())), icon = A.ICON }
end
