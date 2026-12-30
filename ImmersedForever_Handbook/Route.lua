-- What to make to level a profession, worked out from the game's recipes
-- and today's prices: at every skill point, the recipe whose reagents cost
-- least for a point, counting what learning it costs and not hopping
-- between recipes for a few coppers. What it may use: recipes you know, and
-- those a trainer of your side teaches; one from a recipe a merchant sells
-- (often a few at a time, at a price not known here) only where nothing else
-- raises it, or by your pick. Never one with a long cooldown.
--
-- How often a craft raises your skill, by the recipe's colour: orange
-- always, yellow 3 in 4, green 1 in 4, grey never. Those chances are what
-- players measured in Classic; the game doesn't say them, so every count is
-- "about".
--
-- A reagent's price is IMF.ReagentPrice's (auction house or merchant), or
-- what making it costs when you can and it's less. One with no price known
-- counts by a guess (four times what a merchant pays for it) to compare
-- recipes only: the window never shows a guess as a price.
local IMF = ImmersedForever
local A = IMF.Handbook
local R = {}
A.Route = R

R.TOP = 300
local YELLOW, GREEN = 1 / 0.75, 1 / 0.25
local HUGE = 1e15
local SHELF = 1e6      -- (coppers a merchant's recipe counts as, to be the last resort)

-- [spell] = { skill, yellow, grey, cost, source, trainers, vendors, slow, level, spec, rep }
local function Row(line, spell) return A.Recipes[line] and A.Recipes[line][spell] end
R.Row = Row

-- Crafts for one point at a skill, or nil (not learnable yet, or grey)
function R.Tries(row, skill)
    if skill < row[1] or skill >= row[3] then return nil end
    if skill < row[2] then return 1 end
    if skill < (row[2] + row[3]) / 2 then return YELLOW end
    return GREEN
end
-- Crafts from one skill to another, and the skill it stops giving points at
function R.Count(row, from, to)
    local n, s = 0, from
    while s < to do
        local t = R.Tries(row, s)
        if not t then break end
        n, s = n + t, s + 1
    end
    return math.ceil(n - 1e-6), s
end

-- What a recipe asks beside skill and level, in words, while you lack it: a
-- specialization, a standing. Nil when nothing's in the way
function R.Barred(row)
    if row.spec and not A.Knows(row.spec) then return "asks for " .. A.SpellName(row.spec) end
    if not row.rep then return nil end
    local words
    for i = 1, #row.rep, 2 do
        local f = C_Reputation and A.Call(C_Reputation.GetFactionDataByID, row.rep[i])
        if type(f) == "table" then
            if IMF.Number(f.reaction) and f.reaction >= row.rep[i + 1] then return nil end
            local standing = A.Words(rawget(_G, "FACTION_STANDING_LABEL" .. row.rep[i + 1])) or "a better standing"
            words = (words and words .. " or " or "asks for ") .. standing .. " with " .. (A.Words(f.name) or "a faction")
        end
    end
    return words or "asks for a standing you don't have"
end

-- How a recipe can be had: "known", "trainer", "vendor", or nil
function R.From(line, spell)
    local row = Row(line, spell)
    if not row then return nil end
    if A.Knows(spell) then return "known" end
    if R.Barred(row) then return nil end
    if A.Way.Usable(row[6]) then return "trainer" end
    if A.Way.Usable(row[7]) then return "vendor" end
end

---------------------------------------------------------------------------
-- Every recipe you could learn, not only the ones on the way
---------------------------------------------------------------------------
R.SOON = 25       -- (skill points ahead that count as soon)
-- { ready = from a trainer now, cost = their total, sold = from a merchant
-- now, soon, later = by skill, other = from quests, enemies and the like
-- (what your skill reaches), missing = held up by something else, count };
-- an entry: { spell, row, how = "trainer" | "vendor" | "other", why }
function R.Learnable(line)
    local out = { ready = {}, cost = 0, sold = {}, soon = {}, later = {}, other = {}, missing = {}, count = 0 }
    local p = A.Profession(line)
    if not p then return out end
    local level = A.Level()
    for spell, row in pairs(A.Recipes[line] or {}) do
        if not A.Knows(spell) then
            -- (sides: a trainer or merchant only the other one can use isn't a way)
            local how = row[5]:find("t") and (row[6] == 0 or A.Way.Usable(row[6])) and "trainer"
                or row[5]:find("v") and (row[7] == 0 or A.Way.Usable(row[7])) and "vendor"
                or row[5]:find("[qdfo]") and "other" or nil
            local e = how and { spell = spell, row = row, how = how }
            local to
            if not e then to = nil
            elseif row[1] > p.rank then
                to = how ~= "other" and (row[1] <= p.rank + R.SOON and out.soon or out.later) or nil
                e.why = R.Barred(row)
            else
                e.why = (row.level or 0) > level and "asks for level " .. row.level or R.Barred(row)
                to = how == "other" and out.other or e.why and out.missing or how == "trainer" and out.ready or out.sold
                if to == out.ready then out.cost = out.cost + row[4] end
            end
            if to then
                to[#to + 1] = e
                out.count = out.count + 1
            end
        end
    end
    local function Order(a, b)
        if a.row[1] ~= b.row[1] then return a.row[1] < b.row[1] end
        return a.spell < b.spell
    end
    -- (what still raises your skill first, the lowest skill first for what's to come)
    local function Useful(a, b)
        local ua, ub = a.row[3] > p.rank, b.row[3] > p.rank
        if ua ~= ub then return ua end
        if a.row[1] ~= b.row[1] then return a.row[1] > b.row[1] end
        return a.spell < b.spell
    end
    for _, k in ipairs({ "soon", "later" }) do table.sort(out[k], Order) end
    for _, k in ipairs({ "ready", "sold", "other", "missing" }) do table.sort(out[k], Useful) end
    return out
end

---------------------------------------------------------------------------
-- What a craft costs. A cost: { each = known coppers a craft, guess = the
-- same with a guess for what has no price, priced = all of it known, parts
-- = { { id, count, each, from = "auction" | "merchant" | "make", spell } } }
---------------------------------------------------------------------------
local units, costs = {}, {}
local function Guess(id)
    local sell = C_Item and select(11, A.Call(C_Item.GetItemInfo, id))
    return IMF.Number(sell) and sell > 0 and sell * 4 or 100
end

local Unit
local function CostOf(line, spell, skill, depth)
    if depth == 0 and costs[spell] ~= nil then return costs[spell] or nil end
    -- (by the time it's made you can make what its own skill lets you)
    local own = Row(line, spell)
    if depth == 0 and own then skill = math.max(skill, own[1]) end
    local c = IMF.CraftingRecipe(spell)
    local out
    if c then
        out = { each = 0, guess = 0, priced = true, made = c.made, parts = {} }
        for _, part in ipairs(c.parts) do
            local u = Unit(line, part.id, part.each, part.from, skill, depth + 1)
            out.parts[#out.parts + 1] = { id = part.id, count = part.count, each = u.each, from = u.from, spell = u.spell, made = u.made }
            if u.each then out.each = out.each + u.each * part.count else out.priced = false end
            out.guess = out.guess + u.guess * part.count
        end
    end
    if depth == 0 then costs[spell] = out or false end
    return out
end
function Unit(line, id, each, from, skill, depth)
    -- (made from cheaper things by the same profession: bolts from cloth,
    -- cured hides; two makings deep at most)
    local spell = depth <= 2 and IMF.Game.RecipeIndex().makes[id]
    local row = spell and Row(line, spell)
    local can = row and not row.slow and row[1] <= skill and (A.Knows(spell) or A.Way.Usable(row[6])) or false
    local key = can and id or -id
    local u = units[key]
    if u then return u end
    u = { each = each, from = from, guess = each or Guess(id) }
    if can then
        local c = CostOf(line, spell, skill, depth)
        if c then
            local a = c.guess / math.max(1, c.made)
            if c.priced and (not each or a < each) then
                u = { each = a, from = "make", guess = a, spell = spell, made = math.max(1, c.made) }
            elseif not each then u.guess = math.min(u.guess, a) end
        end
    end
    if depth <= 1 then units[key] = u end
    return u
end
function R.Cost(line, spell)
    local p = A.Profession(line)
    return CostOf(line, spell, p and p.rank or R.TOP, 0)
end

---------------------------------------------------------------------------
-- The route
---------------------------------------------------------------------------
-- The recipe for each skill point from rank up to the top: { [skill] =
-- spell }. Worked backwards: from the top down, the least it can cost to
-- finish from here holding each recipe, and with a free choice.
function R.Choose(line, rank, picks)
    local list = {}
    for spell, row in pairs(A.Recipes[line] or {}) do
        if row[3] > rank and row[3] > 0 and not row.slow then
            local from = R.From(line, spell)
            if from then
                local c = CostOf(line, spell, rank, 0)
                if c then
                    list[#list + 1] = { spell = spell, row = row, cost = math.max(1, c.guess), pick = picks[spell],
                        learn = from == "known" and 0 or row[4] + (from == "vendor" and SHELF or 0) }
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.spell < b.spell end)
    local hold, stays, best = {}, {}, {}
    local least = 0      -- (from the skill above, with a free choice)
    for i = 1, #list do hold[i] = 0 end
    for s = R.TOP - 1, rank, -1 do
        local low, at = HUGE, nil
        local stay = {}
        for i, e in ipairs(list) do
            local tries = R.Tries(e.row, s)
            if tries then
                -- (your pick wins wherever it isn't green yet)
                local picked = e.pick and tries < GREEN
                local go = tries * e.cost * (picked and 0.0001 or 1)
                if hold[i] <= least then go, stay[i] = go + hold[i], true else go = go + least end
                hold[i] = go
                local enter = go + (picked and 0 or e.learn + e.cost)
                if enter < low then low, at = enter, i end
            else
                hold[i] = HUGE
            end
        end
        stays[s], best[s] = stay, at
        -- (nothing to make at this skill: the gap costs nothing to cross here)
        if at then least = low end
    end
    local out, now = {}, nil
    for s = rank, R.TOP - 1 do
        if not (now and stays[s - 1] and stays[s - 1][now]) then now = best[s] end
        out[s] = now and list[now].spell or nil
    end
    return out
end

local plans = {}
-- The whole way: { bands = { { cap, steps } }, rank, max }. A step:
--   { kind = "make", spell, from, to, n, cost (a R.Cost), known, how }
--   { kind = "learn", spell, skill, price, trainers, vendors, ready }
--   { kind = "rank", ... A.NextRank's fields }
--   { kind = "gap", from, to }: nothing you could learn raises it there
function R.Planned(line) return plans[line] ~= nil end
function R.Plan(line)
    if plans[line] then return plans[line] end
    local p = A.Profession(line)
    if not p or A.GATHER[line] then return nil end
    local picks = A.Char().picks[line] or {}
    local chosen = R.Choose(line, p.rank, picks)
    local plan = { bands = {}, rank = p.rank, max = p.max, line = line }
    local learned = {}
    local from = p.rank
    local function Band(cap, first)
        local band = { cap = cap, steps = {} }
        plan.bands[#plan.bands + 1] = band
        if first then band.steps[1] = first end
        local s = from
        while s < cap do
            local spell, to = chosen[s], s + 1
            while to < cap and chosen[to] == spell do to = to + 1 end
            if spell then
                local row = Row(line, spell)
                local how = R.From(line, spell)
                if how ~= "known" and not learned[spell] then
                    learned[spell] = true
                    band.steps[#band.steps + 1] = { kind = "learn", spell = spell, skill = row[1], price = row[4],
                        trainers = row[6], vendors = row[7], ready = p.rank >= row[1], how = how }
                end
                band.steps[#band.steps + 1] = { kind = "make", spell = spell, from = s, to = to,
                    n = (R.Count(row, s, to)), cost = CostOf(line, spell, p.rank, 0), known = how == "known", how = how,
                    pick = picks[spell] }
            else
                band.steps[#band.steps + 1] = { kind = "gap", from = s, to = to }
            end
            s = to
        end
        from = math.max(from, cap)
    end
    local cap = p.max
    -- (the next rank can be learned before this one's full: atop the list
    -- once your skill is there, else where the next part starts)
    local nextRank = A.NextRank(p)
    local early = nextRank and nextRank.ready
    if early then nextRank.kind = "rank" end
    if from < cap or early then Band(math.min(cap, R.TOP), early and nextRank or nil) end
    for _, k in ipairs(A.Ranks[line]) do
        if k[1] > cap then
            local r = A.NextRank({ line = line, rank = p.rank, max = k[1] - 1 })
            r.kind = "rank"
            Band(k[1], not (early and k[1] == nextRank.cap) and r or nil)
        end
    end
    plans[line] = plan
    return plan
end

-- The next thing to make: the first of the rank you are in
function R.Next(line)
    local plan = R.Plan(line)
    local band = plan and plan.bands[1]
    for _, st in ipairs(band and band.steps or {}) do if st.kind == "make" then return st end end
end

-- What a step needs: { { id, need, have, each, from, spell, made } }, and
-- how many crafts what you carry covers
function R.Needs(step)
    local out, can = {}, nil
    for _, part in ipairs(step.cost and step.cost.parts or {}) do
        local have = A.Have(part.id)
        out[#out + 1] = { id = part.id, need = math.ceil(part.count * step.n), have = have, each = part.each,
            from = part.from, spell = part.spell, made = part.made }
        local n = math.floor(have / math.max(1, part.count))
        if not can or n < can then can = n end
    end
    return out, math.min(can or 0, step.n)
end

-- What it costs to make them all, or nil when a price isn't known
function R.Price(step)
    local c = step.cost
    return c and c.priced and math.floor(c.each * step.n + 0.5) or nil
end

-- What else would raise the skill from where the step starts: { { spell,
-- from (how it's had), n, to, cost, learn, price, diff } }, the cheapest
-- first. diff: against the step for the same points, only when both are priced
R.MORE = 4
function R.Instead(line, step)
    local out = {}
    for spell, row in pairs(A.Recipes[line] or {}) do
        if spell ~= step.spell and not row.slow and R.Tries(row, step.from) then
            local how = R.From(line, spell)
            local cost = how and R.Cost(line, spell)
            if cost then
                local n, to = R.Count(row, step.from, step.to)
                local points = to - step.from
                local learn = how == "known" and 0 or row[4]
                local e = { spell = spell, from = how, n = n, to = to, cost = cost, learn = learn,
                    trainers = row[6], vendors = row[7] }
                if points > 0 then
                    e.rate = (cost.guess * n + learn) / points
                    if cost.priced then e.price = math.floor(cost.each * n + 0.5) end
                    if e.price and to == step.to and R.Price(step) and not (how == "vendor" and learn == 0) then
                        e.diff = e.price + learn - R.Price(step)
                    end
                    out[#out + 1] = e
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.rate ~= b.rate then return a.rate < b.rate end
        return a.spell < b.spell
    end)
    while #out > R.MORE do table.remove(out) end
    return out
end

-- Your pick from a skill on, in place of any other there; or (off) back to
-- the cheapest
function R.Pick(line, spell, on, skill)
    local c = A.Char()
    c.picks[line] = c.picks[line] or {}
    for other in pairs(c.picks[line]) do
        local row = Row(line, other)
        if not row or (skill and R.Tries(row, skill)) then c.picks[line][other] = nil end
    end
    c.picks[line][spell] = on and true or nil
    plans[line] = nil
end
function R.ClearPicks(line)
    A.Char().picks[line] = nil
    plans[line] = nil
end
function R.HasPicks(line) return next(A.Char().picks[line] or {}) ~= nil end

-- What's missing for a step onto Signet's shopping list: how many kinds,
-- or nil without Signet
function R.ToSignet(step)
    local list = IMF.Signet and IMF.Signet.List
    if not (list and list.For) then return nil end
    local key, name, n = "r" .. step.spell, A.SpellName(step.spell), 0
    local want = {}
    for _, need in ipairs((R.Needs(step))) do
        if need.need > need.have then
            local parts = need.from == "make" and IMF.CraftingRecipe(need.spell)
            if parts then
                -- (cheaper made: what it's made of instead)
                local times = math.ceil((need.need - need.have) / need.made)
                for _, part in ipairs(parts.parts) do want[part.id] = (want[part.id] or 0) + part.count * times end
            else
                want[need.id] = (want[need.id] or 0) + need.need
            end
        end
    end
    for id, count in pairs(want) do
        if count > A.Have(id) then
            local item = A.ItemName(id)
            list.For(key, name, id, count, item ~= "..." and item or nil)
            n = n + 1
        end
    end
    return n
end

function R.Forget()
    wipe(plans)
    wipe(units)
    wipe(costs)
end
