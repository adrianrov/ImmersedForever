-- The target frame's backing: the player frame's plate, over its words
local T = ...
local IMF = T.IMF
local TF = IMF.TargetFrame

T.test("target plate: on by default, the player frame's look and numbers", function()
    local s = IMF.DB("target")
    T.eq(s.plate, "band", "plate")
    T.eq(s.plateAlpha, 0.8, "plateAlpha")
    T.eq(s.numberSize, 13, "numberSize")
end)

T.test("target plate (stacked): from over the health line to under the name and kind", function()
    local s = { nameSize = 15, showToT = true, layout = "stacked" }
    local across = 30 * 1.2 * math.sqrt(2)
    local top, lh = 4, 5
    local under = -(lh / 2 + 6)
    local plateTop, plateBottom = TF.PlateSpan(s, top, lh, under, 13, 10)
    local axisY = top + across / 2
    T.near(plateTop, axisY - 9.5, 1e-6, "7 over the health line")
    local kindBottom = axisY + across / 2 + 12 + 15 + 4 + 10
    T.near(plateBottom, kindBottom + 5, 1e-6, "under the kind line")
end)

T.test("target plate (stacked): big numbers reach lower than the name", function()
    local s = { nameSize = 10, showToT = true, layout = "stacked" }
    local under = -(2.5 + 6)
    local _, plateBottom = TF.PlateSpan(s, 0, 5, under, 20, 9)
    local across = 30 * 1.2 * math.sqrt(2)
    local columns = across / 2 - under + 20 + 2 + 19 + 2 + 9
    T.near(plateBottom, columns + 5, 1e-6, "under who it's targeting")
end)

T.test("target frame: wide by default, and wider", function()
    local s = IMF.DB("target")
    T.eq(s.layout, "wide", "layout")
    T.eq(s.width, 460, "width")
end)

T.test("target plate (wide): over the name's row, under one row of numbers", function()
    local s = { nameSize = 15, showToT = true, layout = "wide" }
    local across = 30 * 1.2 * math.sqrt(2)
    local lh, top = 5, 4
    local above = TF.Above(s, lh)
    T.near(above, math.max(across / 2, 2.5 + 3 + 15 + 5), 1e-6, "the diamond or the name row, higher")
    local under = -(lh / 2 + 6)
    local plateTop, plateBottom = TF.PlateSpan(s, top, lh, under, 13, 10)
    local axisY = top + above
    T.near(plateTop, axisY - (2.5 + 3 + 15 + 4), 1e-6, "over the name")
    T.near(plateBottom, axisY + 8.5 + 13 + 5, 1e-6, "under the numbers")
    local _, stackedBottom = TF.PlateSpan({ nameSize = 15, showToT = true, layout = "stacked" }, top, lh, under, 13, 10)
    T.ok(plateBottom - plateTop < stackedBottom - (axisY - 9.5) - 20, "a good deal shorter than stacked")
end)

T.test("target plate (wide): a big name lifts the axis", function()
    local s = { nameSize = 24, layout = "wide" }
    T.near(TF.Above(s, 5), 2.5 + 3 + 24 + 5, 1e-6, "the name's row")
end)

T.test("quest arrow: steps out for a target by default", function()
    T.eq(IMF.DB("arrow").withTarget, false, "withTarget")
end)

local P = IMF.UnitPlate
T.test("readable colours: every word on the target frame reaches Lc 75 over snow", function()
    T.ok(P.Contrast(1, 0, 0) < 45, "plain red does not read")
    for what, c in pairs({ hostile = { 1, 0, 0 }, aggro = { 1, 0.1, 0.1 }, neutral = { 1, 1, 0 }, friendly = { 0, 1, 0 },
        player = { 0, 0, 1 }, shaman = { 0, 0.44, 0.87 }, mana = { 0.25, 0.55, 1 }, rage = { 1, 0.2, 0.2 },
        dead = { 0.5, 0.5, 0.5 }, threat = { 1, 0.6, 0.1 } }) do
        T.ok(P.Contrast(P.Readable(c[1], c[2], c[3])) >= P.LC, what)
    end
    T.ok(P.Contrast(0.88, 0.88, 0.88) >= P.LC, "the kind line")
    T.ok(P.Contrast(1, 0.82, 0.45) >= P.LC, "Target: YOU")
end)

T.test("readable colours: keep their hue, and stay put when they already read", function()
    local r, g, b = P.Readable(1, 0, 0)
    T.eq(r, 1, "red stays full")
    T.ok(g < 0.85 and b < 0.85, "still red, not white")
    r, g, b = P.Readable(1, 1, 0)
    T.ok(r == 1 and g == 1 and b == 0, "yellow untouched")
end)

T.test("target frame: names white by default, tinted on request", function()
    T.eq(select(2, TF.WordColor("white", 1, 0, 0)), 1, "white")
    T.ok(select(2, TF.WordColor("tint", 1, 0, 0)) < 0.85, "tint")
end)

T.test("target frame: old defaults move up once, hand-set ones stay", function()
    local s = { width = 420, nameSize = 20, plateAlpha = 0.6, outline = "" }
    TF.Upgrade(s)
    T.eq(s.width, 460, "width")
    T.eq(s.nameSize, 20, "nameSize set by hand")
    T.eq(s.plateAlpha, 0.8, "plateAlpha")
    T.eq(s.outline, "OUTLINE", "outline")
    s.width = 420
    TF.Upgrade(s)
    T.eq(s.width, 420, "not moved twice")
end)
