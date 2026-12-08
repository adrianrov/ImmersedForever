-- The arrow's gem: a cut diamond lying on its side, seen from low behind,
-- turning to point the way, its faces lit, its edges glowing. Drawn from
-- triangles (textures whose corners are moved with SetVertexOffset).
-- Ported from Improved Forever's QuestArrow.lua (MIT, markgravity), made into
-- a reusable object so any frame can carry one.
local IMF = ImmersedForever

local Gem = {}
IMF.Gem = Gem

-- (its girdle's reach ahead and behind its middle, its half width, its top's
-- height over the girdle and its bottom's depth under it; how high it hovers
-- over the ground, how far it bobs)
local AHEAD, BEHIND, HALF, UP, DOWN = 44, 16, 18, 11, 15
local HOVER = DOWN + 6
Gem.BOB = 1.5
-- (seen from low behind: the tilt down and the view's distance)
local TILT, VIEW = math.rad(28), 110
local LIGHT = { -0.35, 0.85, -0.4 }
local EDGE, EDGE_GLOW = 2.5, 4
local WHITE = IMF.WHITE

local SIN_T, COS_T = math.sin(TILT), math.cos(TILT)
local function Project(x, y, z)
    local depth = VIEW + z * COS_T - y * SIN_T
    local k = VIEW / math.max(depth, 1)
    return x * k, (y * COS_T + z * SIN_T) * k
end
local CAM_Y, CAM_Z = VIEW * SIN_T, -VIEW * COS_T
local _, GROUND_Y = Project(0, -HOVER, 0)
local RAISE = -GROUND_Y
Gem.RAISE = RAISE

local function Normalize(x, y, z)
    local len = math.sqrt(x * x + y * y + z * z)
    if len == 0 then return 0, 1, 0 end
    return x / len, y / len, z / len
end
local LX, LY, LZ = Normalize(LIGHT[1], LIGHT[2], LIGHT[3])

local GIRDLE = { { 0, AHEAD }, { HALF, 0 }, { 0, -BEHIND }, { -HALF, 0 } }
local TOP, BOTTOM = 5, 6

local VERTEX = Enum and Enum.VertexIndex or {}
local UL, LL, UR, LR = VERTEX.UpperLeft or 1, VERTEX.LowerLeft or 2, VERTEX.UpperRight or 3, VERTEX.LowerRight or 4

local Mixin = {}

-- `region` moved onto four points (from the frame's middle, y up)
function Mixin:Corners(region, ulx, uly, urx, ury, lrx, lry, llx, lly)
    local l, r = math.min(ulx, urx, lrx, llx), math.max(ulx, urx, lrx, llx)
    local b, t = math.min(uly, ury, lry, lly), math.max(uly, ury, lry, lly)
    local w, h = math.max(r - l, 1), math.max(t - b, 1)
    local mx, my = (l + r) / 2, (b + t) / 2
    region:ClearAllPoints()
    region:SetPoint("CENTER", self.frame, "CENTER", mx, my)
    region:SetSize(w, h)
    region:SetVertexOffset(UL, ulx - (mx - w / 2), uly - (my + h / 2))
    region:SetVertexOffset(UR, urx - (mx + w / 2), ury - (my + h / 2))
    region:SetVertexOffset(LR, lrx - (mx + w / 2), lry - (my - h / 2))
    region:SetVertexOffset(LL, llx - (mx - w / 2), lly - (my - h / 2))
end

-- Turned `angle` (clockwise from straight ahead), `bob` up, `bright` 0 to 1,
-- in colour r, g, b, `size` times as big, `plain` 0 to 1 (faces only)
function Mixin:Draw(angle, bob, bright, cr, cg, cb, size, plain)
    local world, screen, frame = self.world, self.screen, self.frame
    local c, s = math.cos(angle), math.sin(angle)
    for i, p in ipairs(GIRDLE) do
        local w = world[i]
        w[1], w[2], w[3] = p[1] * c + p[2] * s, 0, -p[1] * s + p[2] * c
    end
    world[TOP][1], world[TOP][2], world[TOP][3] = 0, UP, 0
    world[BOTTOM][1], world[BOTTOM][2], world[BOTTOM][3] = 0, -DOWN, 0
    local up = RAISE + bob
    for i = 1, 6 do
        local x, y = Project(world[i][1], world[i][2], world[i][3])
        screen[i][1], screen[i][2] = x * size, (y + up) * size
    end
    local facing = self.facing
    for f = 1, 8 do
        local i = (f - 1) % 4 + 1
        local tip = f <= 4 and TOP or BOTTOM
        local a, b, t = world[i], world[i % 4 + 1], world[tip]
        local ux, uy, uz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
        local vx, vy, vz = t[1] - a[1], t[2] - a[2], t[3] - a[3]
        local nx, ny, nz = Normalize(uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx)
        local ox, oy, oz = (a[1] + b[1] + t[1]) / 3, (a[2] + b[2] + t[2]) / 3, (a[3] + b[3] + t[3]) / 3
        if nx * ox + ny * oy + nz * oz < 0 then nx, ny, nz = -nx, -ny, -nz end
        local shown = nx * (0 - ox) + ny * (CAM_Y - oy) + nz * (CAM_Z - oz) > 0
        facing[f] = shown
        local face = self.faces[f]
        if self.canBend and shown then
            local lit = math.max(0, nx * LX + ny * LY + nz * LZ)
            local shade = (0.25 + 0.75 * lit) * (0.8 + 0.2 * bright)
            local sa, sb, st = screen[i], screen[i % 4 + 1], screen[tip]
            self:Corners(face, sa[1], sa[2], sb[1], sb[2], st[1], st[2], st[1], st[2])
            face:SetVertexColor(cr * shade, cg * shade, cb * shade, 0.95)
            face:Show()
        else
            face:Hide()
        end
    end
    if self.canBend then
        local sp = self.sp
        for i = 1, 4 do
            local x, y = Project(world[i][1] * 1.1, -HOVER, world[i][3] * 1.1)
            sp[i][1], sp[i][2] = x * size, (y + RAISE) * size
        end
        self:Corners(self.shadow, sp[1][1], sp[1][2], sp[2][1], sp[2][2], sp[3][1], sp[3][2], sp[4][1], sp[4][2])
        self.shadow:SetAlpha(0.4 * (1 - (bob + Gem.BOB) / (4 * Gem.BOB)) * (1 - plain))
    end
    local glowA = (0.3 + 0.35 * bright) * (1 - plain)
    for i = 1, 4 do
        local a, b = screen[i], screen[i % 4 + 1]
        for _, l in ipairs({ self.girdle[i], self.glows[i] }) do
            l:SetStartPoint("CENTER", frame, a[1], a[2])
            l:SetEndPoint("CENTER", frame, b[1], b[2])
        end
        self.girdle[i]:SetVertexColor(cr, cg, cb, 1 - plain)
        self.glows[i]:SetVertexColor(cr, cg, cb, glowA)
    end
    for r = 1, 8 do
        local i = (r - 1) % 4 + 1
        local top = r <= 4
        local base = top and 0 or 4
        local before = (i + 2) % 4 + 1
        local ridge = self.ridges[r]
        if facing[base + i] or facing[base + before] then
            local a, t = screen[i], screen[top and TOP or BOTTOM]
            ridge:SetStartPoint("CENTER", frame, t[1], t[2])
            ridge:SetEndPoint("CENTER", frame, a[1], a[2])
            local alpha = (top and 0.55 or 0.3) * (i == 1 and (1 + bright) / 1.4 or 0.7)
            ridge:SetVertexColor((1 + cr) / 2, (1 + cg) / 2, (1 + cb) / 2, math.min(1, alpha) * (1 - plain))
            ridge:Show()
        else
            ridge:Hide()
        end
    end
end

-- A new gem drawn about the middle of `frame`
function Gem.New(frame)
    local g = setmetatable({ frame = frame, world = {}, screen = {}, facing = {}, faces = {},
        girdle = {}, glows = {}, ridges = {}, sp = {} }, { __index = Mixin })
    for i = 1, 6 do g.world[i], g.screen[i] = {}, {} end
    for i = 1, 4 do g.sp[i] = {} end
    local function Plane(layer, sub)
        local t = frame:CreateTexture(nil, layer, nil, sub)
        t:SetTexture(WHITE)
        return t
    end
    g.shadow = Plane("BACKGROUND", 0)
    g.shadow:SetVertexColor(0, 0, 0, 0.45)
    for i = 1, 8 do g.faces[i] = Plane("ARTWORK", 1) end
    g.canBend = g.shadow.SetVertexOffset ~= nil
    if not g.canBend then g.shadow:Hide() end
    local function Line(sub, thickness)
        local l = frame:CreateLine(nil, "OVERLAY", nil, sub)
        l:SetThickness(thickness)
        l:SetTexture(WHITE)
        l:SetBlendMode("ADD")
        return l
    end
    for i = 1, 4 do
        g.glows[i] = Line(1, EDGE_GLOW)
        g.girdle[i] = Line(2, EDGE)
    end
    for i = 1, 8 do g.ridges[i] = Line(2, 1.2) end
    return g
end
