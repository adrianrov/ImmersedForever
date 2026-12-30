-- The class's trainer spells, in groups: ready now, waiting on something,
-- by level to come, and the ones you've hidden
local IMF = ImmersedForever
local A = IMF.Handbook

local function Race()
    local _, _, id = A.Call(UnitRace, "player")
    return IMF.Number(id) and id or nil
end
local function Class()
    local _, token = A.Call(UnitClass, "player")
    return token
end
local function Holds(list, v)
    for _, x in ipairs(list) do if x == v then return true end end
    return false
end
local function ForMe(e)
    if e.races and not Holds(e.races, Race()) then return false end
    if e.side and e.side:sub(1, 1) ~= A.Side() then return false end
    return true
end

-- { ready = { rows }, cost, waiting = { rows }, later = { { level, rows,
-- cost } }, hidden = { rows }, quests = { rows } }; a row: { spell, level,
-- cost, why }
function A.ClassSpells()
    local class = Class()
    local out = { ready = {}, cost = 0, waiting = {}, later = {}, hidden = {}, quests = {} }
    local list = class and A.Spells[class]
    if type(list) ~= "table" or class == "over" or class == "quest" then return out end
    local mine, byId, level = {}, {}, A.Level()
    for _, e in ipairs(list) do
        if ForMe(e) then
            mine[#mine + 1] = e
            byId[e[2]] = e
        end
    end
    -- known: what the game says, what those needed first, and the earlier
    -- spells that a later one took the place of
    local known = {}
    local function Known(id)
        if known[id] then return end
        known[id] = true
        for _, r in ipairs(byId[id] and byId[id].req or {}) do Known(r) end
    end
    for _, e in ipairs(mine) do if A.Knows(e[2]) then Known(e[2]) end end
    for _, group in ipairs(A.Spells.over[class] or {}) do
        local top = 0
        for i, id in ipairs(group) do if known[id] or A.Knows(id) then top = i end end
        for i = 1, top do Known(group[i]) end
    end
    local hidden = A.Char().hidden

    -- what still stands in the way of a spell, in words, or nil (one that's
    -- trained on the same visit doesn't count)
    local function Blocked(e, seen)
        if e[1] > level then return "level " .. e[1] end
        if e.talent and not A.Knows(e.talent) then return "needs the talent " .. A.SpellName(e.talent) end
        for _, s in ipairs(e.skills or {}) do
            if (A.SkillLine(s[1]) or 0) < s[2] then return ("needs %d in its skill"):format(s[2]) end
        end
        for _, id in ipairs(e.req or {}) do
            if not (known[id] or A.Knows(id)) then
                local r = byId[id]
                if not r or seen[id] or hidden[id] then return "needs " .. A.SpellName(id) .. " first" end
                seen[id] = true
                if Blocked(r, seen) then return "needs " .. A.SpellName(id) .. " first" end
            end
        end
    end
    local byLevel = {}
    for _, e in ipairs(mine) do
        local id = e[2]
        if not known[id] then
            local row = { spell = id, level = e[1], cost = e[3] }
            if hidden[id] then
                row.hidden = true
                out.hidden[#out.hidden + 1] = row
            elseif e[1] > level then
                local g = byLevel[e[1]]
                if not g then
                    g = { level = e[1], rows = {}, cost = 0 }
                    byLevel[e[1]] = g
                    out.later[#out.later + 1] = g
                end
                g.rows[#g.rows + 1], g.cost = row, g.cost + e[3]
            else
                row.why = Blocked(e, {})
                if row.why then
                    out.waiting[#out.waiting + 1] = row
                else
                    out.ready[#out.ready + 1], out.cost = row, out.cost + e[3]
                end
            end
        end
    end
    table.sort(out.later, function(a, b) return a.level < b.level end)
    -- (what a quest teaches; not trained, so never in the cost)
    local done = {}
    for _, q in ipairs(A.Spells.quest[class] or {}) do
        if not done[q[2]] and not known[q[2]] and q[1] <= level + 2 and ForMe(q) and not A.Knows(q[2]) then
            done[q[2]] = true
            local row = { spell = q[2], level = q[1], quest = true, why = "from a quest",
                hidden = hidden[q[2]] }
            local to = row.hidden and out.hidden or out.quests
            to[#to + 1] = row
        end
    end
    return out
end

-- The row of a spell a quest teaches you: { level, spell, area, quests }
function A.QuestRow(spell)
    for _, q in ipairs(A.Spells.quest[Class() or ""] or {}) do if q[2] == spell and ForMe(q) then return q end end
end

function A.SetHidden(spell, on) A.Char().hidden[spell] = on and true or nil end
