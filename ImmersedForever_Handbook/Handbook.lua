-- Immersed Forever: Handbook. A guide on the pad, a tab in the game's own
-- professions window and spellbook, or a window of its own. Its tabs, down
-- the right side (L1 / R1):
--   What to do now    spells and recipes ready to learn, what to make next
--   your class        every spell your class trains, by level, with its cost;
--                     the weapon skills; what your pet or demons learn
--   each profession   the way to level it (what to make, about how many,
--                     what it needs, what else would do, where to learn it)
--                     and every recipe you could learn (L2 / R2 between them)
-- X on anything with a place shows the way (your map pin, which Lens's arrow
-- and compass follow); Y on something to make puts what's missing on
-- Signet's shopping list.
--   Handbook.lua   what the character has: professions, known spells, items
--   Spells.lua    the class's spells        Places.lua  trainers, the way
--   Weapons.lua   weapon skills, pets       Origin.lua  where recipes drop
--   Train.lua     learn it all at a trainer
--   Route.lua     what to make to level     Pages.lua   the pages' rows
--   Step.lua      the next step, for Lens's sidebar
--   Window.lua    the window                Ways.lua    opening it, its tab in the game's windows
-- The class spells, the recipes' skills and costs and the trainers' places
-- come from What's Training? (MIT, fusionpit and contributors); where a
-- recipe turns yellow and grey, from the game's own tables. The route is
-- worked out here from those and from prices, never copied from a guide.
local IMF = ImmersedForever

local A = IMF.Component({ key = "handbook", title = "Handbook", addon = "ImmersedForever_Handbook",
    icon = 133741, about = "The guide: what to train, what to make, where trainers are.",   -- (INV_Misc_Book_09)
    notes = "A guide on the pad: spells to train, what to make to level a profession, and where the trainers are." })
IMF.Handbook = A

IMF.RegisterDefaults({
    handbook = { enabled = true, professions = true, trainers = true, spellbook = true, hint = true, tip = true, page = "now", view = "level", ahead = 10,
        -- the next step on Lens's sidebar; when the arrow turns to its trainer:
        -- "town" (or close by), "always", "ask" (from the quick menu)
        step = true, stepArrow = "town", stepFight = true,
        -- (your class's spells on it: ready to train, to save up for, to come)
        stepSpells = true,
        chars = {} },
})
-- (each character's picks and trainers are data, not settings)
if IMF.Profiles and IMF.Profiles.KeepOut then IMF.Profiles.KeepOut("handbook", { "chars", "page", "view" }) end

A.ICON = "Interface\\Icons\\INV_Misc_Book_09"

function A.On() return IMF.DB("handbook").enabled end

-- This character's own: hidden = { [spell] = true }, picks = { [line] = {
-- [spell] = true } }, trainers = { { name, map, x, y } }, line, follow =
-- what the step on screen is of ("class", a skill line, nil: the first)
function A.Char()
    local s = IMF.DB("handbook")
    s.chars = s.chars or {}
    local key = IMF.Profiles and IMF.Profiles.CharKey and IMF.Profiles.CharKey()
        or (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
    local c = s.chars[key] or {}
    s.chars[key] = c
    c.hidden, c.picks, c.trainers = c.hidden or {}, c.picks or {}, c.trainers or {}
    return c
end

-- A game function's answers, or nothing when it's missing or errors
local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local r = { pcall(fn, ...) }
    if r[1] then return unpack(r, 2, table.maxn(r)) end
end
A.Call = Call
local function Words(v) return type(v) == "string" and not IMF.Secret(v) and v ~= "" and v or nil end
A.Words = Words

function A.Level()
    local n = Call(UnitLevel, "player")
    return IMF.Number(n) and n or 1
end
-- "A", "H", or nil before the character has a side
function A.Side()
    local f = Call(UnitFactionGroup, "player")
    return f == "Alliance" and "A" or f == "Horde" and "H" or nil
end

---------------------------------------------------------------------------
-- Known spells (recipes too: the game keeps both in the spell book)
---------------------------------------------------------------------------
local PLAYER = Enum and type(Enum.SpellBookSpellBank) == "table" and rawget(Enum.SpellBookSpellBank, "Player") or 0
function A.Knows(spell)
    if not spell then return false end
    local book = C_SpellBook
    if book then
        if Call(book.IsSpellKnown, spell, PLAYER) == true then return true end
        if Call(book.IsSpellInSpellBook, spell, PLAYER, false) == true then return true end
    end
    return Call(IsPlayerSpell, spell) == true
end

---------------------------------------------------------------------------
-- Names and icons: the game loads them as they're asked for, and the window
-- draws again when they arrive
---------------------------------------------------------------------------
function A.SpellName(spell)
    local name = C_Spell and Words(Call(C_Spell.GetSpellName, spell))
    if not name and C_Spell then Call(C_Spell.RequestLoadSpellData, spell) end
    return name or "..."
end
function A.SpellRank(spell)
    return C_Spell and Words(Call(C_Spell.GetSpellSubtext, spell)) or nil
end
-- (a recipe by what it makes: the game gives every recipe of a profession
-- the same picture)
function A.SpellIcon(spell)
    local recipe = IMF.Data.Recipes.recipes[spell]
    if recipe and (recipe[2] or 0) > 0 then return A.ItemIcon(recipe[2]) end
    return C_Spell and Call(C_Spell.GetSpellTexture, spell) or 134400
end
function A.ItemName(id)
    local name = C_Item and (Words(Call(C_Item.GetItemNameByID, id)) or Words((Call(C_Item.GetItemInfo, id))))
    if not name and C_Item then Call(C_Item.RequestLoadItemDataByID, id) end
    return name or "..."
end
function A.ItemIcon(id) return C_Item and Call(C_Item.GetItemIconByID, id) or 134400 end
-- (what you carry, not what's in the bank)
function A.Have(id)
    local n = C_Item and Call(C_Item.GetItemCount, id)
    return IMF.Number(n) and n or 0
end

---------------------------------------------------------------------------
-- Professions: { { line, name, icon, rank, max } }, the ones you level by
-- making things first
---------------------------------------------------------------------------
A.GATHER = { [182] = true, [186] = true, [356] = true, [393] = true }   -- herbs, ore, fish, skins
local ORDER = { [185] = 2, [129] = 2 }                                 -- (cooking, first aid: after the main ones)

-- (a profession's picture, when its list didn't come with one)
function A.LineIcon(line)
    local ui = C_TradeSkillUI
    local t = ui and A.Call(ui.GetTradeSkillTexture, line)
    return (IMF.Number(t) or type(t) == "string") and t or A.ICON
end

function A.SkillLine(line)
    local info = C_SkillInfo and Call(C_SkillInfo.GetSkillLineInfoByID, line)
    if type(info) == "table" and IMF.Number(info.rank) then return info.rank, IMF.Number(info.maxRank) and info.maxRank or nil, Words(info.name) end
end

local profs
function A.Professions()
    if profs then return profs end
    local by = {}
    local function Add(line, name, icon, rank, max)
        if not (A.Ranks[line] and IMF.Number(rank) and rank > 0) then return end
        by[line] = { line = line, name = Words(name) or IMF.Game.SkillName(line) or "?", icon = icon,
            rank = rank, max = IMF.Number(max) and max > 0 and max or 75 }
    end
    if GetProfessions and GetProfessionInfo then
        local list = { Call(GetProfessions) }
        for i = 1, table.maxn(list) do
            if list[i] then
                local name, icon, rank, max, _, _, line = Call(GetProfessionInfo, list[i])
                if IMF.Number(line) then Add(line, name, icon, rank, max) end
            end
        end
    end
    for line in pairs(A.Ranks) do
        if not by[line] then
            local rank, max, name = A.SkillLine(line)
            if rank then Add(line, name, nil, rank, max) end
        end
    end
    profs = {}
    for _, p in pairs(by) do profs[#profs + 1] = p end
    local function Key(p) return A.GATHER[p.line] and 3 or ORDER[p.line] or 1 end
    table.sort(profs, function(a, b)
        if Key(a) ~= Key(b) then return Key(a) < Key(b) end
        return a.name < b.name
    end)
    return profs
end
function A.Profession(line)
    for _, p in ipairs(A.Professions()) do if p.line == line then return p end end
end

-- The next rank of a profession: its row in A.Ranks as { cap, name, spell,
-- skill, cost, level, trainers, vendors, book }, or nil at the top one
function A.NextRank(p)
    for _, k in ipairs(A.Ranks[p.line] or {}) do
        if k[1] > p.max then
            return { cap = k[1], name = k[2], spell = k[3], skill = k[4], cost = k[5], level = k[6],
                trainers = k[7], vendors = k[8], book = k[9] ~= 0 and k[9] or nil,
                ready = p.rank >= k[4] and A.Level() >= k[6] }
        end
    end
end

-- (the game told us something changed: worked out again when next asked)
function A.Reread() profs = nil end
function A.Forget()
    profs = nil
    if A.Route then A.Route.Forget() end
end
