-- What there is to do with a unit: quest kill or drop, loot, taken
local T = ...
local IMF, W = T.IMF, T.W
local S = IMF.Signs

local NAMES = { "C_TooltipInfo", "C_QuestLog", "UnitIsDead", "UnitIsTapDenied", "UnitHasLootInteraction", "UnitCanAttack",
    "UnitIsPVP", "UnitIsPVPFreeForAll", "UnitIsPlayer", "UnitPlayerControlled", "UnitFactionGroup", "UnitLevel", "issecretvalue" }
local OBJECTIVES = {
    [1] = { { text = "3/8 Kobold Vermin slain", type = "monster", numFulfilled = 3, numRequired = 8, finished = false },
        { text = "2/6 Gold Dust", type = "item", numFulfilled = 2, numRequired = 6, finished = false } },
    [2] = { { text = "Speak with Marshal Dughan", type = "event", numFulfilled = 0, numRequired = 1, finished = false } },
}
local function Title(id) return { type = 17, id = id, leftText = "A quest" } end
local function Goal(text, done) return { type = 8, leftText = text, completed = done or false } end
local function Player(name) return { type = 18, leftText = name } end

-- runs fn with a unit that answers as u says (true / false by API name)
local function With(u, fn)
    local saved = {}
    for _, n in ipairs(NAMES) do saved[n] = rawget(_G, n) end
    local reads = { n = 0 }
    _G.C_TooltipInfo = { GetUnit = function() reads.n = reads.n + 1 return { dataInstanceID = 7, lines = u.lines or {} } end }
    _G.C_QuestLog = { GetQuestObjectives = function(id) return OBJECTIVES[id] end,
        UnitIsRelatedToActiveQuest = function() return u.related or false end }
    for _, n in ipairs({ "UnitIsDead", "UnitIsTapDenied", "UnitHasLootInteraction", "UnitIsPVP", "UnitIsPVPFreeForAll",
        "UnitIsPlayer", "UnitPlayerControlled" }) do
        _G[n] = function() return u[n] or false end
    end
    _G.UnitCanAttack = function() return u.foe ~= false end
    _G.UnitLevel = function() return u.level or 12 end
    _G.UnitFactionGroup = function() return "Horde" end
    _G.issecretvalue = function(v) return v == "SECRET" end
    S.Forget()
    local ok, err = pcall(fn, reads)
    for _, n in ipairs(NAMES) do _G[n] = saved[n] end
    S.Forget()
    if not ok then error(err, 0) end
end
local function Say(list)
    local out = {}
    for _, s in ipairs(list) do out[#out + 1] = s.kind .. (s.text and (" " .. s.text) or "") end
    return table.concat(out, ", ")
end
local function Expect(u, want, what, pvp)
    With(u, function() T.eq(Say(S.Read("target", pvp)), want, what) end)
end

T.test("signs: a quest kill and a quest drop, with how many", function()
    Expect({ lines = { Title(1), Goal("- 3/8 Kobold Vermin slain"), Goal("- 2/6 Gold Dust") } }, "kill 3/8, loot 2/6", "both")
    Expect({ lines = { Title(1), Goal("3/8 Kobold Vermin slain") } }, "kill 3/8", "kill only")
    Expect({ lines = { Title(1), Goal("2/6 Gold Dust") } }, "loot 2/6", "drop only")
end)

T.test("signs: nothing for a done objective, or a creature no quest wants", function()
    Expect({ lines = { Title(1), Goal("8/8 Kobold Vermin slain", true) } }, "", "done")
    Expect({ lines = { { type = 2, leftText = "Kobold" } } }, "", "no quest")
end)

T.test("signs: a friend is never a kill, and talking is a plain mark", function()
    Expect({ foe = false, lines = { Title(2), Goal("Speak with Marshal Dughan") } }, "quest", "talk")
    Expect({ foe = false, lines = { Title(1), Goal("3/8 Kobold Vermin slain") } }, "quest 3/8", "friend")
end)

T.test("signs: in a group, only your own objectives", function()
    Expect({ lines = { Title(1), Player("Tester"), Goal("8/8 Kobold Vermin slain", true), Player("Friend"),
        Goal("1/8 Kobold Vermin slain") } }, "", "the friend's still open, yours done")
    Expect({ lines = { Title(1), Player("Friend"), Goal("8/8 Kobold Vermin slain", true), Player("Tester"),
        Goal("3/8 Kobold Vermin slain") } }, "kill 3/8", "yours open")
end)

T.test("signs: dead says loot or nothing; taken says only that", function()
    local lines = { Title(1), Goal("3/8 Kobold Vermin slain") }
    Expect({ lines = lines, UnitIsDead = true, UnitHasLootInteraction = true }, "loot Loot", "loot on it")
    Expect({ lines = lines, UnitIsDead = true }, "", "empty")
    Expect({ lines = lines, UnitIsTapDenied = true }, "taken Taken", "someone else's")
end)

T.test("signs: a skull only for an enemy far above your level, before its quest", function()
    local lines = { Title(1), Goal("3/8 Kobold Vermin slain") }
    Expect({ lines = lines, level = -1 }, "danger, kill 3/8", "too high")
    Expect({ level = -1, UnitIsTapDenied = true }, "danger, taken Taken", "too high, someone else's")
    Expect({ level = -1, foe = false }, "", "a friend")
    Expect({ level = -1, UnitIsDead = true }, "", "dead")
    Expect({ level = 20 }, "", "a known level")
end)

T.test("signs: the PvP shield comes last, only when asked, not on a guard of yours", function()
    local lines = { Title(1), Goal("3/8 Kobold Vermin slain") }
    Expect({ lines = lines, UnitIsPVP = true }, "kill 3/8, horde", "flagged", true)
    Expect({ lines = lines, UnitIsPVP = true }, "kill 3/8", "not asked for")
    Expect({ foe = false, UnitIsPVP = true }, "", "a friendly guard", true)
end)

T.test("signs: hidden in a fight: what was known stays, else a plain mark", function()
    local u = { lines = { Title(1), Goal("3/8 Kobold Vermin slain") }, related = true }
    With(u, function()
        T.eq(Say(S.Read("target")), "kill 3/8", "before")
        u.lines = { { type = "SECRET" } }
        W.Fire("QUEST_LOG_UPDATE")
        W.now = W.now + 5
        T.eq(Say(S.Read("target")), "kill 3/8", "kept")
        W.Fire("PLAYER_TARGET_CHANGED")
        T.eq(Say(S.Read("target")), "quest", "someone new")
    end)
end)

T.test("signs: the tooltip is read once until the quest log changes", function()
    local u = { lines = { Title(1), Goal("3/8 Kobold Vermin slain") } }
    With(u, function(reads)
        for _ = 1, 20 do S.Read("nameplate1") W.now = W.now + 1 end
        T.eq(reads.n, 1, "kept")
        u.lines = { Title(1), Goal("2/6 Gold Dust") }
        W.Fire("QUEST_LOG_UPDATE")
        T.eq(Say(S.Read("nameplate1")), "loot 2/6", "read again")
        T.eq(reads.n, 2, "once")
        W.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
        S.Read("nameplate1")
        T.eq(reads.n, 3, "someone else's plate")
    end)
end)

T.test("signs: on by default on the target frame, stacked makes room under the threat", function()
    local s = IMF.DB("target")
    T.eq(s.signs, true, "signs")
    local with = { nameSize = 10, signs = true, layout = "stacked" }
    local without = { nameSize = 10, layout = "stacked" }
    local _, a = IMF.TargetFrame.PlateSpan(with, 0, 5, -8.5, 20, 11)
    local _, b = IMF.TargetFrame.PlateSpan(without, 0, 5, -8.5, 20, 11)
    T.ok(a > b, "taller")
end)
