-- What isn't learned from your class trainer: the weapon skills (a weapon
-- master in a city teaches them), and what your pet or demons learn (a pet
-- trainer; the grimoires a demon trainer sells). The game keeps no list of
-- what a pet that isn't out knows, so what's seen of it is remembered.
local IMF = ImmersedForever
local A = IMF.Handbook
local D = A.Spells

local function Token() return (select(2, A.Call(UnitClass, "player"))) or "" end

-- A faction as { name, honored }: their trainers take 10% off from Honored
-- (What's Training? measured it on this game; above that isn't confirmed)
local function Standing(faction)
    local d = C_Reputation and A.Call(C_Reputation.GetFactionDataByID, faction)
    if type(d) ~= "table" or not IMF.Number(d.reaction) then return nil end
    return { name = A.Words(d.name) or "?", honored = d.reaction >= 6 }
end
-- (the cities where your class trains for less, by name)
function A.CheaperIn()
    local out = {}
    for _, faction in ipairs((D.cities[Token()] or {})[A.Side() or "A"] or {}) do
        local st = Standing(faction)
        if st and st.honored then out[#out + 1] = st.name end
    end
    return out
end

-- { ready = { rows }, cost, later = { rows }, known = { rows }, hidden,
-- masters = { { name, map, x, y, honored, teaches = { spells } } } }; a row:
-- { spell, level, cost, places }
function A.Weapons()
    local out = { ready = {}, cost = 0, later = {}, known = {}, hidden = {}, masters = {} }
    local class, side, level, hidden = Token(), A.Side(), A.Level(), A.Char().hidden
    local at = {}
    for i, m in ipairs(D.masters) do
        if m[2] == side then
            at[i] = { name = m[1], map = m[3], x = m[4], y = m[5], teaches = {}, faction = m[6] }
        end
    end
    for _, w in ipairs(D.weapons) do
        if w[4][class] then
            local row = { spell = w[2], level = w[1], cost = w[3], places = {} }
            for _, i in ipairs(w[5]) do row.places[#row.places + 1] = at[i] end
            if A.Knows(w[2]) then out.known[#out.known + 1] = row
            elseif #row.places > 0 then
                if hidden[w[2]] then
                    row.hidden = true
                    out.hidden[#out.hidden + 1] = row
                elseif w[1] > level then out.later[#out.later + 1] = row
                else
                    out.ready[#out.ready + 1], out.cost = row, out.cost + w[3]
                    for _, m in ipairs(row.places) do m.teaches[#m.teaches + 1] = w[2] end
                end
            end
        end
    end
    for i = 1, #D.masters do
        local m = at[i]
        if m and #m.teaches > 0 then
            local st = Standing(m.faction)
            m.honored = st and st.honored or false
            m.yards = A.Way.Yards(m)
            out.masters[#out.masters + 1] = m
        end
    end
    -- (the one who teaches the most first, of those the nearest)
    table.sort(out.masters, function(a, b)
        if #a.teaches ~= #b.teaches then return #a.teaches > #b.teaches end
        if (a.yards or 1e9) ~= (b.yards or 1e9) then return (a.yards or 1e9) < (b.yards or 1e9) end
        return a.name < b.name
    end)
    return out
end

---------------------------------------------------------------------------
-- A hunter's pet, a warlock's demons
---------------------------------------------------------------------------
local PET = Enum and type(Enum.SpellBookSpellBank) == "table" and rawget(Enum.SpellBookSpellBank, "Pet") or 1
local function Learned()
    local c = A.Char()
    c.pet = c.pet or {}
    return c.pet
end
-- the class's list as { level, spell, cost, item, demon }, or nil
local function PetList()
    local class = Token()
    if class == "WARLOCK" then return D.tomes, "tomes" end
    return D.pet[class], "pet"
end
function A.HasPetSkills() return PetList() ~= nil end

-- (what the pet that's out knows: the game answers for it alone)
function A.SeePet()
    local list, book = PetList(), C_SpellBook
    if not (list and book and book.IsSpellInSpellBook) then return end
    local seen, new = Learned(), false
    for _, e in ipairs(list) do
        if not seen[e[2]] and A.Call(book.IsSpellInSpellBook, e[2], PET, false) == true then seen[e[2]], new = true, true end
    end
    if new and A.Redraw then A.Redraw() end
end

-- { kind = "pet" | "tomes", ready, cost, later = { { level, rows, cost } },
-- known = how many, hidden }; a row: { spell, level, cost, item, demon }
function A.PetSkills()
    local list, kind = PetList()
    local out = { kind = kind, ready = {}, cost = 0, later = {}, known = 0, hidden = {} }
    local seen, hidden, level = Learned(), A.Char().hidden, A.Level()
    -- (a later rank takes the earlier ones' place: known with it)
    local top = {}
    for i, e in ipairs(list or {}) do
        if seen[e[2]] or A.Knows(e[2]) then
            local name = A.SpellName(e[2])
            if name ~= "..." then top[name .. (e[5] or "")] = i end
        end
    end
    local byLevel = {}
    for i, e in ipairs(list or {}) do
        local row = { spell = e[2], level = e[1], cost = e[3], item = kind == "tomes" and e[4] or nil,
            demon = kind == "tomes" and e[5] or nil }
        if seen[e[2]] or A.Knows(e[2]) or i <= (top[A.SpellName(e[2]) .. (e[5] or "")] or 0) then out.known = out.known + 1
        elseif hidden[e[2]] then
            row.hidden = true
            out.hidden[#out.hidden + 1] = row
        elseif e[1] <= level then out.ready[#out.ready + 1], out.cost = row, out.cost + e[3]
        else
            local g = byLevel[e[1]]
            if not g then
                g = { level = e[1], rows = {}, cost = 0 }
                byLevel[e[1]] = g
                out.later[#out.later + 1] = g
            end
            g.rows[#g.rows + 1], g.cost = row, g.cost + e[3]
        end
    end
    return out
end

-- The trainer's window lists what the pet knows when it's the pet's own
-- (Beast Training); a chat line says what was just learned
local PET_TRAINER = Enum and type(Enum.TrainerType) == "table" and rawget(Enum.TrainerType, "Pet") or nil
function A.SeeTraining()
    local kind = C_Trainer and A.Call(C_Trainer.GetTrainerType)
    if not (PET_TRAINER and kind == PET_TRAINER and A.HasPetSkills() and C_TooltipInfo) then return end
    local seen = Learned()
    for i = 1, A.Call(GetNumTrainerServices) or 0 do
        local tip = A.Call(C_TooltipInfo.GetTrainerService, i)
        if type(tip) == "table" and IMF.Number(tip.id) then seen[tip.id] = true end
    end
end
function A.SeeChat(words)
    if not (A.Words(words) and A.HasPetSkills()) then return end
    local spell = tonumber(words:match("|Hspell:(%d+)"))
    for _, e in ipairs(spell and PetList() or {}) do
        if e[2] == spell then
            Learned()[spell] = true
            if A.Redraw then A.Redraw() end
            return
        end
    end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UNIT_PET", "TRAINER_SHOW", "TRAINER_UPDATE", "CHAT_MSG_SYSTEM" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, arg)
    if not A.On() then return end
    if event == "CHAT_MSG_SYSTEM" then A.SeeChat(arg)
    elseif event == "TRAINER_SHOW" or event == "TRAINER_UPDATE" then A.SeeTraining()
    elseif event ~= "UNIT_PET" or arg == "player" then C_Timer.After(1, A.SeePet) end
end)
