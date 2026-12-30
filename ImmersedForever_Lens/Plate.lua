-- The backing for the unit frames (the player's and the target's): a dark
-- plate behind the lines and their words, so they read over any ground.
-- "band" is the banners' and Sextant's look (dark, fading out at the free
-- ends, a gold rule over and under it); "box" a dark box in a thin gold edge;
-- "none" nothing. Drawn on the frame it's given, in its BACKGROUND layer,
-- under the lines and the words; the diamond sits over it.
local IMF = ImmersedForever

local GOLD = { 1, 0.82, 0.45 }
local FADE = 36          -- (how far the band runs past the lines, fading)
local BOX_PAD = 8
local Plate = {}
Plate.__index = Plate

local function Gradient(t, r, g, b, a, fromA, toA)
    if not pcall(t.SetGradient, t, "HORIZONTAL", CreateColor(r, g, b, a * fromA), CreateColor(r, g, b, a * toA)) then
        t:SetVertexColor(r, g, b, a * 0.5)
    end
end

function Plate.New(parent)
    local p = setmetatable({ parent = parent, fill = {}, rules = {}, edges = {} }, Plate)
    local function Tex(sub)
        local t = parent:CreateTexture(nil, "BACKGROUND", nil, sub)
        t:SetTexture(IMF.WHITE)
        t:Hide()
        return t
    end
    for i = 1, 3 do p.fill[i] = Tex(-8) end
    for i = 1, 6 do p.rules[i] = Tex(-6) end   -- (over: 1-3, under: 4-6)
    for i = 1, 4 do p.edges[i] = Tex(-6) end
    return p
end

function Plate:Hide()
    for _, list in ipairs({ self.fill, self.rules, self.edges }) do
        for _, t in ipairs(list) do t:Hide() end
    end
end

-- (one strip from x1 to x2 at y (down from the top), h high, in three
-- pieces: a fade in where fadeL, the middle, a fade out where fadeR)
local function Strip(parent, list, first, x1, x2, y, h, fl, fr, c, a)
    local pieces = { { x1, x1 + fl, 0, 1 }, { x1 + fl, x2 - fr, 1, 1 }, { x2 - fr, x2, 1, 0 } }
    for i, piece in ipairs(pieces) do
        local t = list[first + i - 1]
        local w = piece[2] - piece[1]
        if w <= 0.5 then t:Hide() else
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", parent, "TOPLEFT", piece[1], y)
            t:SetSize(w, h)
            t:SetVertexColor(c[1], c[2], c[3], a)
            if piece[3] ~= piece[4] then Gradient(t, c[1], c[2], c[3], a, piece[3], piece[4]) end
            t:Show()
        end
    end
end

-- x1 / x2: the lines' ends; fadeL / fadeR: whether that end is free (no
-- diamond there) and fades; top / bottom: down from the block's top
function Plate:Place(style, alpha, x1, x2, top, bottom, fadeL, fadeR)
    self:Hide()
    if style ~= "band" and style ~= "box" then return end
    local h = bottom - top
    local dark = { 0.02, 0.02, 0.03 }
    if style == "band" then
        x1, x2 = x1 - (fadeL and FADE or 0), x2 + (fadeR and FADE or 0)
        Strip(self.parent, self.fill, 1, x1, x2, -top, h, fadeL and FADE or 0, fadeR and FADE or 0, dark, alpha)
        -- (the rules fade at both ends: at the diamond's end they come out
        -- from under it)
        local fl, fr = fadeL and FADE or 24, fadeR and FADE or 24
        Strip(self.parent, self.rules, 1, x1, x2, -top, 1.5, fl, fr, GOLD, 0.9)
        Strip(self.parent, self.rules, 4, x1, x2, -bottom + 1.5, 1.5, fl, fr, GOLD, 0.9)
        return
    end
    x1, x2 = x1 - (fadeL and BOX_PAD or 0), x2 + (fadeR and BOX_PAD or 0)
    local face = { 0.06, 0.05, 0.04 }
    Strip(self.parent, self.fill, 1, x1, x2, -top, h, 0, 0, face, alpha)
    local e, edge = self.edges, { GOLD[1] * 0.75, GOLD[2] * 0.75, GOLD[3] * 0.75 }
    local function Edge(t, x, y, w, hh)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", self.parent, "TOPLEFT", x, y)
        t:SetSize(w, hh)
        t:SetVertexColor(edge[1], edge[2], edge[3], 0.9)
        t:Show()
    end
    Edge(e[1], x1, -top, x2 - x1, 1)
    Edge(e[2], x1, -bottom + 1, x2 - x1, 1)
    Edge(e[3], x1, -top, 1, h)
    Edge(e[4], x2 - 1, -top, 1, h)
end
IMF.UnitPlate = Plate

---------------------------------------------------------------------------
-- Readable colours for words on the plate. Contrast is APCA's lightness
-- contrast (Lc, github.com/Myndex/SAPC-APCA): unlike WCAG 2's ratio it holds
-- for light words on dark. Pure red on the plate is Lc 31-37 and nearly gone
-- for a red-blind player; Lc 75 is its level for text you read.
---------------------------------------------------------------------------
Plate.LC = 75
-- the lightest the plate gets: 0.8 dark over snow
local GROUND = { 0.2, 0.2, 0.224 }

local function Luminance(r, g, b)
    local y = 0.2126729 * r ^ 2.4 + 0.7151522 * g ^ 2.4 + 0.0721750 * b ^ 2.4
    return y < 0.022 and y + (0.022 - y) ^ 1.414 or y
end

-- (light words on a darker ground only: 0 for the other way round)
function Plate.Contrast(r, g, b, ground)
    ground = ground or GROUND
    local text, back = Luminance(r, g, b), Luminance(ground[1], ground[2], ground[3])
    local c = (text ^ 0.62 - back ^ 0.65) * 1.14
    return c > 0.1 and (c - 0.027) * 100 or 0
end

-- r, g, b mixed with just enough white to read on the plate (its hue kept;
-- a colour that already reads comes back as it is)
local readable = {}
function Plate.Readable(r, g, b)
    local key = ("%.3f %.3f %.3f"):format(r, g, b)
    local c = readable[key]
    if not c then
        local mix = 0
        while mix < 1 and Plate.Contrast(r + (1 - r) * mix, g + (1 - g) * mix, b + (1 - b) * mix) < Plate.LC do
            mix = math.min(1, mix + 0.02)
        end
        c = { r + (1 - r) * mix, g + (1 - g) * mix, b + (1 - b) * mix }
        readable[key] = c
    end
    return c[1], c[2], c[3]
end
