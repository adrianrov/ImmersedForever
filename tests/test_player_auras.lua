-- Your buffs and debuffs: how many lines they fill (as the game's own buff
-- frame: icons per line, lines), where each one goes, and the stand-ins that
-- fill every place while the layout is unlocked
local T = ...
local IMF = T.IMF
local P = IMF.PlayerFrame

T.test("player auras: two lines of 8 by default", function()
    local s = IMF.DB("player")
    T.eq(s.auraPerLine, 8, "per line")
    T.eq(s.auraRows, 2, "lines")
    T.eq(P.AuraCount(s), 16, "16 of each kind before any are left out")
    T.eq(P.AuraCount({ auraPerLine = 6, auraRows = 3 }), 18, "6 x 3")
    T.eq(P.AuraCount({ auraPerLine = 16, auraRows = 5 }), 40, "never past 40")
end)

T.test("player auras: a stack's room, rows or columns", function()
    local s = { auraPerLine = 8, auraRows = 2, auraSize = 22, auraSpacing = 3 }
    local w, h = P.AuraExtent(s, "horizontal")
    T.eq(w, 8 * 25 - 3, "8 across")
    T.eq(h, 2 * 25 - 3, "2 lines high")
    w, h = P.AuraExtent(s, "vertical")
    T.eq(w, 2 * 25 - 3, "2 columns wide")
    T.eq(h, 8 * 25 - 3, "8 down")
end)

T.test("player auras: the 9th wraps to a line over the first, growing away", function()
    local x, y = P.AuraSpot(1, "horizontal", "right", "up", 8, 22, 3)
    T.eq(x, 0, "first at the corner") T.eq(y, 0, "on the line")
    x, y = P.AuraSpot(8, "horizontal", "right", "up", 8, 22, 3)
    T.eq(x, 7 * 25, "8th at the end") T.eq(y, 0, "same line")
    x, y = P.AuraSpot(9, "horizontal", "right", "up", 8, 22, 3)
    T.eq(x, 0, "9th back at the start") T.eq(y, 25, "a line up")
    x, y = P.AuraSpot(9, "horizontal", "left", "down", 8, 22, 3)
    T.eq(x, -22, "growing left: its right edge on the corner")
    T.eq(y, -25 - 22, "a line down")
    x, y = P.AuraSpot(3, "vertical", "right", "up", 2, 22, 3)
    T.eq(x, 25, "columns of 2: the 3rd starts the next column") T.eq(y, 0, "at the bottom")
end)

T.test("player auras: unlocked, the stand-ins fill every place; locked, they go", function()
    local s = IMF.DB("player")
    local was = { s.align, s.showName, IMF.unlocked }
    s.align, s.showName = "center", true
    IMF.unlocked = true
    P.Apply()
    P.Refresh()
    local buff = P.previews.buff
    T.ok(buff, "a buff preview")
    T.eq(#buff.icons, 16, "16 stand-in buffs")
    T.ok(P.previews.debuff and #P.previews.debuff.icons == 16, "16 stand-in debuffs")
    T.eq(P.Previewing(), true, "previewing")
    s.auraRows = 1
    P.Apply()
    P.Refresh()
    T.eq(#buff.icons, 16, "made once, the extra ones hidden")
    s.auraRows = nil
    IMF.unlocked = false
    P.Apply()
    P.Refresh()
    T.eq(P.Previewing(), false, "locked: yours show")
    s.align, s.showName, IMF.unlocked = was[1], was[2], was[3]
end)
