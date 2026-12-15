-- The target frame's backing: the player frame's plate, over its words
local T = ...
local IMF = T.IMF
local TF = IMF.TargetFrame

T.test("target plate: on by default, the player frame's look and numbers", function()
    local s = IMF.DB("target")
    T.eq(s.plate, "band", "plate")
    T.eq(s.plateAlpha, 0.6, "plateAlpha")
    T.eq(s.numberSize, 13, "numberSize")
end)

T.test("target plate: from over the health line to under the name and kind", function()
    local s = { nameSize = 15, showToT = true }
    local across = 30 * 1.2 * math.sqrt(2)
    local top, lh = 4, 5
    local under = -(lh / 2 + 6)
    local plateTop, plateBottom = TF.PlateSpan(s, top, lh, under, 13, 10)
    local axisY = top + across / 2
    T.near(plateTop, axisY - 9.5, 1e-6, "7 over the health line")
    local kindBottom = axisY + across / 2 + 12 + 15 + 4 + 10
    T.near(plateBottom, kindBottom + 5, 1e-6, "under the kind line")
end)

T.test("target plate: big numbers reach lower than the name", function()
    local s = { nameSize = 10, showToT = true }
    local under = -(2.5 + 6)
    local _, plateBottom = TF.PlateSpan(s, 0, 5, under, 20, 9)
    local across = 30 * 1.2 * math.sqrt(2)
    local columns = across / 2 - under + 20 + 2 + 19 + 2 + 9
    T.near(plateBottom, columns + 5, 1e-6, "under who it's targeting")
end)
