-- The pages' rows, as words and pictures: the window (Window.lua) only
-- draws them. A row:
--   { kind = "head", text, right, fold = its fold's name, folded }
--   { kind = "row", key, icon, title, sub, right, rightSub, color, dim,
--     place = function() -> where X leads, go = { page, line }, spell, item,
--     step, line, hide = the spell Y hides }
local IMF = ImmersedForever
local A = IMF.Handbook
local G = {}
A.Pages = G

local GREEN, ORANGE, YELLOW = { 0.35, 1, 0.45 }, { 1, 0.62, 0.27 }, { 1, 0.88, 0.3 }
G.GREEN, G.ORANGE, G.YELLOW = GREEN, ORANGE, YELLOW
G.LIST = { { "now", "Now" }, { "class", "Class" }, { "professions", "Professions" } }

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
G.folds = { hidden = true }
local function Head(rows, text, right, fold)
    local folded = fold and G.folds[fold] or false
    rows[#rows + 1] = { kind = "head", key = "h:" .. (fold or text), text = text, right = right, fold = fold, folded = folded }
    return not folded
end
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
        title = ("%s: %s (to %d)"):format(p.name, r.name, r.cap), place = function() return place end,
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
function G.Now()
    local rows = {}
    local cls = A.ClassSpells()
    Head(rows, "Train now")
    local place = A.Way.ClassTrainer()
    if #cls.ready > 0 then
        rows[#rows + 1] = { kind = "row", key = "class", icon = A.SpellIcon(cls.ready[1].spell), go = { "class" },
            title = Plural(#cls.ready, "class spell") .. " ready at your trainer",
            sub = place and Where(place) or "I'll remember your trainer when you visit one",
            right = IMF.Money(cls.cost), rightSub = "you have " .. IMF.Money(Purse()),
            color = cls.cost > Purse() and ORANGE or GREEN, place = function() return place end }
    else
        local nextUp = cls.later[1]
        rows[#rows + 1] = { kind = "row", key = "class", icon = A.ICON, go = { "class" }, title = "Class spells: nothing to train",
            sub = nextUp and ("next at level %d: %s, %s"):format(nextUp.level, Plural(#nextUp.rows, "spell"), IMF.Money(nextUp.cost))
                or "you know them all", dim = true }
    end
    local profs = A.Professions()
    local soon = {}
    for _, p in ipairs(profs) do
        local r = A.NextRank(p)
        if r then
            local row = RankRow(p, r)
            row.go = not A.GATHER[p.line] and { "professions", p.line } or nil
            if r.ready then rows[#rows + 1] = row else soon[#soon + 1] = row end
        end
    end
    Head(rows, "Next for your professions")
    if #profs == 0 then Note(rows, "No professions yet: a trainer in any city teaches them.") end
    for _, p in ipairs(profs) do
        if not A.GATHER[p.line] then
            local st = A.Route.Next(p.line)
            if st and p.rank < p.max then
                local row = G.MakeRow(p, st)
                row.title = ("%s %d: make %s"):format(p.name, p.rank, A.SpellName(st.spell))
                row.key, row.go, row.step = "make" .. p.line, { "professions", p.line }, st
                rows[#rows + 1] = row
            elseif p.rank >= p.max and A.NextRank(p) then
                local r = A.NextRank(p)
                rows[#rows + 1] = { kind = "row", key = "full" .. p.line, icon = p.icon, go = { "professions", p.line },
                    title = ("%s %d: full until you learn %s"):format(p.name, p.rank, r.name), dim = true,
                    sub = A.Level() < r.level and ("at level " .. r.level) or nil }
            end
        end
    end
    if #soon > 0 then
        Head(rows, "Ranks to come")
        for _, row in ipairs(soon) do rows[#rows + 1] = row end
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
function G.Class()
    local rows = {}
    local cls = A.ClassSpells()
    local trainer = A.Way.ClassTrainer()
    if #cls.ready > 0 then
        Head(rows, "Ready to train", ("%s in all, you have %s"):format(IMF.Money(cls.cost), IMF.Money(Purse())))
        for _, e in ipairs(cls.ready) do
            local row = SpellRow(e, trainer)
            row.color = e.cost > Purse() and ORANGE or GREEN
            rows[#rows + 1] = row
        end
    else
        Head(rows, "Ready to train")
        Note(rows, "Nothing right now.")
    end
    if #cls.quests > 0 and Head(rows, "From quests", nil, "quests") then
        for _, e in ipairs(cls.quests) do rows[#rows + 1] = SpellRow(e) end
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

---------------------------------------------------------------------------
-- Professions: the way on the left, the picked step on the right
---------------------------------------------------------------------------
function G.Line()
    local c = A.Char()
    if c.line and A.Profession(c.line) then return A.Profession(c.line) end
    return A.Professions()[1]
end
function G.SetLine(line) A.Char().line = line end
function G.NextLine(dir)
    local list, now = A.Professions(), G.Line()
    if #list < 2 then return false end
    local i = 1
    for n, p in ipairs(list) do if p == now then i = n end end
    G.SetLine(list[(i - 1 + dir) % #list + 1].line)
    return true
end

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

function G.Professions()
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

function G.Rows(page)
    if page == "class" then return G.Class() end
    if page == "professions" then return G.Professions() end
    return G.Now()
end
function G.Title(page)
    if page == "professions" then
        local p = G.Line()
        if p then return ("Handbook: %s %d / %d"):format(p.name, p.rank, p.max) end
    elseif page == "class" then
        return ("Handbook: %s, level %d"):format((A.Call(UnitClass, "player")) or "Class", A.Level())
    end
    return "Handbook"
end
