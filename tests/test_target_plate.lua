-- The target frame's backing: the player frame's plate, over its words
local T = ...
local IMF = T.IMF
local TF = IMF.TargetFrame

T.test("target plate: on by default, the player frame's look and numbers", function()
    local s = IMF.DB("target")
    T.eq(s.plate, "band", "plate")
    T.eq(s.plateAlpha, 0.6, "plateAlpha")
    T.eq(s.numberSize, 11, "numberSize (smaller than the player's, so the Wide row fits)")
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
    T.eq(s.width, 420, "width")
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
