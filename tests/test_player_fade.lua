-- The player frame: its idle fade, and the experience's words (a second
-- line for rested and what's left, shorter texts when the long ones don't fit)
local T = ...
local IMF = T.IMF
local P = IMF.PlayerFrame

local W = T.W
local start = W.now
local function At(t) W.now = t end

T.test("player fade: on by default, 8 seconds, to 0.4, never in a fight", function()
    local s = IMF.DB("player")
    T.eq(s.idleFade, true, "idleFade")
    T.eq(s.idleDelay, 8, "idleDelay")
    T.eq(s.idleAlpha, 0.4, "idleAlpha")
    T.eq(s.idleCombat, true, "idleCombat")
    T.eq(s.xpToGo, true, "xpToGo")
    T.eq(s.idlePress, true, "idlePress")
end)

T.test("player fade: any gamepad button counts as a press", function()
    local saved = _G.IsKeyDown
    _G.IsKeyDown = function(k) return k == "PADRSTICK" end
    T.eq(IMF.PadPressed(), true, "a stick click")
    T.eq(IMF.PadPressed({ "PAD1" }, nil), false, "not in the list")
    _G.IsKeyDown = function() return false end
    T.eq(IMF.PadPressed(), false, "nothing held")
    _G.IsKeyDown = saved
end)

T.test("player fade: full until the delay, then eased down; a change brings it back", function()
    local s = { idleFade = true, idleDelay = 8, idleAlpha = 0.4 }
    At(100) P.Wake()
    At(107.9)
    T.eq(P.IdleAlpha(s, 0.1, false), 1, "before the delay")
    At(110)
    T.eq(P.IdleAlpha(s, 5, false), 0.4, "faded")
    T.eq(P.IdleAlpha(s, 0.2, true), 1, "full after a change")
    At(115)
    T.eq(P.IdleAlpha(s, 0.1, false), 1, "still full 5 seconds later")
    W.now = start
end)

T.test("player fade: off, or the layout unlocked, it stays full", function()
    At(200) P.Wake()
    At(1000)
    T.eq(P.IdleAlpha({ idleFade = false, idleDelay = 8, idleAlpha = 0.4 }, 5, false), 1, "off")
    local was = IMF.unlocked
    IMF.unlocked = true
    T.eq(P.IdleAlpha({ idleFade = true, idleDelay = 2, idleAlpha = 0 }, 5, false), 1, "unlocked")
    IMF.unlocked = was
    W.now = start
end)

T.test("player fade: in a fight it stays full (an option)", function()
    local saved = IMF.InCombat
    IMF.InCombat = function() return true end
    local s = { idleFade = true, idleDelay = 8, idleAlpha = 0.4, idleCombat = true }
    At(300) P.Wake()
    At(400)
    T.eq(P.IdleAlpha(s, 5, false), 1, "full in a fight")
    s.idleCombat = false
    At(500)
    T.eq(P.IdleAlpha(s, 5, false), 0.4, "the option off: it fades")
    IMF.InCombat = saved
    W.now = start
end)

T.test("player fade: a snapshot of what it shows, nil when any is secret", function()
    local s = { showPet = false }
    local snap = P.Snapshot(s)
    T.ok(type(snap) == "string" and snap ~= "", "a snapshot")
    T.eq(P.Snapshot(s), snap, "the same while nothing changes")
end)

-- (numbers as they are: the stubs' AbbreviateLargeNumbers answers a table)
local savedAbbr = AbbreviateLargeNumbers
AbbreviateLargeNumbers = function(v) return tostring(v) end

T.test("experience: the long text first, shorter ones after", function()
    local list = P.XPTexts({ xpText = "both" }, 10431, 23200)
    T.eq(list[1], "XP 10431 / 23200 (44%)", "both")
    T.eq(list[#list], "XP 44%", "percent last")
    T.eq(#P.XPTexts({ xpText = "percent" }, 10431, 23200), 1, "percent only")
end)

T.test("experience's second line: rested with its share, and what's left", function()
    local s = { showRested = true, xpToGo = true }
    local list = P.MoreTexts(s, 10431, 23200, 2320)
    T.eq(list[1], "+2320 rested (10%)  \194\183  12769 to level", "both parts")
    T.eq(list[#list], "+2320 rested", "rested alone, shortest")
    T.eq(P.MoreTexts(s, 10431, 23200, 0)[1], "12769 to level", "not rested")
    T.eq(P.MoreTexts({ showRested = false, xpToGo = false }, 1, 2, 5)[1], "", "both off")
end)

AbbreviateLargeNumbers = savedAbbr
