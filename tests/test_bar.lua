-- The gamepad bar's idle fade: full while pressed and for the delay after,
-- then eased down to the faded opacity; the next press brings it back fast
local T = ...
local IMF = T.IMF
local B = IMF.GamepadBar

local W = T.W
local start = W.now
local function At(t) W.now = t end

T.test("the idle fade is off by default", function()
    T.eq(IMF.DB("bar").idleFade, false, "idleFade")
end)

T.test("off: the bar stays full however long it's idle", function()
    local s = { idleFade = false, idleDelay = 8, idleAlpha = 0.35 }
    At(100) B.Wake()
    At(1000)
    T.eq(B.IdleAlpha(s, 5, false), 1, "alpha")
end)

T.test("on: full until the delay, then eased to the faded opacity", function()
    local s = { idleFade = true, idleDelay = 8, idleAlpha = 0.35 }
    At(100) B.Wake()
    At(107.9)
    T.eq(B.IdleAlpha(s, 0.1, false), 1, "before the delay")
    At(108.2)
    local a = B.IdleAlpha(s, 0.2, false)
    T.ok(a < 1 and a > 0.35, "easing down, got " .. a)
    At(110)
    T.eq(B.IdleAlpha(s, 2, false), 0.35, "faded")
end)

T.test("a press brings it back and restarts the wait", function()
    local s = { idleFade = true, idleDelay = 8, idleAlpha = 0.35 }
    At(200) B.Wake()
    At(220)
    B.IdleAlpha(s, 5, false)
    T.eq(B.alpha, 0.35, "faded first")
    T.eq(B.IdleAlpha(s, 0.2, true), 1, "full after a press")
    At(225)
    T.eq(B.IdleAlpha(s, 0.1, false), 1, "still full 5 seconds later")
end)

T.test("never fades while the layout is unlocked", function()
    local s = { idleFade = true, idleDelay = 2, idleAlpha = 0 }
    At(300) B.Wake()
    local was = IMF.unlocked
    IMF.unlocked = true
    At(400)
    local a = B.IdleAlpha(s, 5, false)
    IMF.unlocked = was
    T.eq(a, 1, "alpha")
end)

W.now = start

T.test("in a fight it stays full (an option), and the wait starts when it ends", function()
    local saved = IMF.InCombat
    local fight = true
    IMF.InCombat = function() return fight end
    local s = { idleFade = true, idleDelay = 8, idleAlpha = 0.35, idleCombat = true }
    At(500) B.Wake()
    At(560)
    T.eq(B.IdleAlpha(s, 5, false), 1, "full in a fight")
    fight = false
    At(565)
    T.eq(B.IdleAlpha(s, 0.1, false), 1, "5 seconds after the fight")
    At(570)
    T.eq(B.IdleAlpha(s, 5, false), 0.35, "faded 10 seconds after")
    s.idleCombat, fight = false, true
    At(600)
    T.eq(B.IdleAlpha(s, 5, false), 0.35, "the option off: fades in a fight too")
    IMF.InCombat = saved
    W.now = start
end)
