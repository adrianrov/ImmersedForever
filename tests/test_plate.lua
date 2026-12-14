-- The player frame's backing: where the band, its rules and the box go
local T = ...
local IMF = T.IMF
local Plate = IMF.UnitPlate

-- (a parent whose textures remember where they were put and whether shown)
local function Parent()
    local p = { made = {} }
    function p:CreateTexture()
        local t = { shown = true }
        function t.SetTexture() end
        function t.ClearAllPoints() end
        function t.SetVertexColor() end
        function t.SetGradient() end
        function t:SetPoint(_, _, _, x, y) self.x, self.y = x, y end
        function t:SetSize(w, h) self.w, self.h = w, h end
        function t:Show() self.shown = true end
        function t:Hide() self.shown = false end
        p.made[#p.made + 1] = t
        return t
    end
    return p
end

local function Shown(p)
    local list = {}
    for _, t in ipairs(p.made) do if t.shown then list[#list + 1] = t end end
    return list
end

T.test("plate: the band in the middle fades out past both ends", function()
    local p = Parent()
    local plate = Plate.New(p)
    T.eq(#Shown(p), 0, "hidden until placed")
    plate:Place("band", 0.6, 0, 300, 20, 70, true, true)
    local fill = plate.fill
    T.eq(fill[1].x, -36, "fades in from 36 before the lines")
    T.eq(fill[3].x + fill[3].w, 336, "fades out 36 past them")
    T.eq(fill[2].y, -20, "from its top")
    T.eq(fill[2].h, 50, "to its bottom")
    T.eq(plate.rules[4].y, -68.5, "the rule under it on its bottom edge")
    T.eq(#Shown(p), 9, "fill and two rules")
end)

T.test("plate: at the left the diamond's end is square", function()
    local p = Parent()
    local plate = Plate.New(p)
    plate:Place("band", 0.6, 25, 300, 20, 70, false, true)
    T.eq(plate.fill[1].shown, false, "no fade in by the diamond")
    T.eq(plate.fill[2].x, 25, "starts under the diamond")
    T.eq(plate.rules[1].shown, true, "the rule still fades out from under it")
end)

T.test("plate: the box has an edge; none hides everything", function()
    local p = Parent()
    local plate = Plate.New(p)
    plate:Place("box", 0.8, 0, 300, 20, 70, true, true)
    T.eq(plate.rules[1].shown, false, "no rules")
    T.eq(plate.edges[1].shown and plate.edges[4].shown, true, "four edges")
    T.eq(plate.edges[1].w, 316, "padded both sides")
    plate:Place("none", 0.8, 0, 300, 20, 70, true, true)
    T.eq(#Shown(p), 0, "none")
end)

T.test("plate: on by default, band, numbers bigger", function()
    local s = IMF.DB("player")
    T.eq(s.plate, "band", "plate")
    T.eq(s.numberSize, 13, "numberSize")
end)
