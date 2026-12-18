-- Creel's bobber marker: a small gold chevron over your bobber while the
-- line is out, so it's quick to find on the Deck's screen, even with the
-- sound off. It rides the nameplate the game gives the bobber as your soft
-- interact target, bobbing gently (a few pixels, slowly), and goes when the
-- cast ends. It sits above the bobber, never on it: the splash stays in
-- plain sight. The game says nothing to addons when a fish bites, so the
-- marker shows where to look, not when.
local IMF = ImmersedForever
local C = IMF.Creel

local MK = { seen = {} }
C.Marker = MK

local GOLD = { 1, 0.82, 0.45 }
local UNIT = "softinteract"

local function S() return IMF.DB("creel") end

local frame = CreateFrame("Frame", "ImmersedForeverCreelMarker", UIParent)
frame:SetSize(24, 30)
frame:SetFrameStrata("BACKGROUND")
frame:EnableMouse(false)
frame:Hide()
MK.frame = frame

-- A chevron of two bars, each with its shadow; a small diamond over it
local function Bar(layer, sub, r, g, b, a)
    local t = frame:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(IMF.WHITE)
    t:SetVertexColor(r, g, b, a)
    return t
end
local parts = {}
for i, side in ipairs({ -1, 1 }) do
    parts[i] = { shadow = Bar("ARTWORK", 0, 0, 0, 0, 0.7), bar = Bar("ARTWORK", 1, GOLD[1], GOLD[2], GOLD[3], 1), side = side }
end
local pip = frame:CreateTexture(nil, "ARTWORK", nil, 1)
pip:SetTexture(IMF.DIAMOND)
pip:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
local pipShadow = frame:CreateTexture(nil, "ARTWORK", nil, 0)
pipShadow:SetTexture(IMF.DIAMOND)
pipShadow:SetVertexColor(0, 0, 0, 0.7)

local size
local function Build(scale)
    if size == scale then return end
    size = scale
    local len, thick = 13 * scale, 3 * scale
    frame:SetSize(24 * scale, 32 * scale)
    for _, p in ipairs(parts) do
        local x = p.side * 3.6 * scale
        for _, t in ipairs({ p.shadow, p.bar }) do
            t:SetSize(thick, len)
            t:ClearAllPoints()
            local dx, dy = (t == p.shadow) and 1 or 0, (t == p.shadow) and -1 or 0
            t:SetPoint("CENTER", frame, "BOTTOM", x + dx, 6 * scale + dy)
            pcall(t.SetRotation, t, p.side < 0 and math.pi / 4 or -math.pi / 4)
        end
    end
    pip:SetSize(9 * scale, 9 * scale)
    pip:ClearAllPoints()
    pip:SetPoint("CENTER", frame, "BOTTOM", 0, 20 * scale)
    pipShadow:SetSize(11 * scale, 11 * scale)
    pipShadow:SetPoint("CENTER", pip, "CENTER", 1, -1)
end

-- The bobber's plate now, or nil (and what was seen, for the probe)
function MK.Plate()
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
    if not IMF.Flag(UnitExists, UNIT) then return nil end
    if UnitIsGameObject and not IMF.Flag(UnitIsGameObject, UNIT) then return nil end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, UNIT)
    if not ok or type(plate) ~= "table" then return nil end
    if plate.IsForbidden and IMF.Flag(plate.IsForbidden, plate) then return nil end
    local name = UnitName and C.Call(UnitName, UNIT)
    if type(name) == "string" and not IMF.Secret(name) then MK.seen.name = name end
    MK.seen.plate = true
    return plate
end

local anchoredTo
function MK.Step(now)
    local s = S()
    local plate = (C.on and C.line and s.marker and C.Usable()) and MK.Plate() or nil
    if not plate then
        if frame:IsShown() then frame:Hide() end
        anchoredTo = nil
        return
    end
    Build(math.max(0.5, math.min(2.5, s.markerSize or 1)))
    -- (a slow bob, three pixels)
    local bob = math.sin(now * 2 * math.pi * 0.6) * 3
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOM", plate, "TOP", 0, (s.markerY or 2) + bob)
    anchoredTo = plate
    frame:SetAlpha(0.85 + 0.15 * math.sin(now * 2 * math.pi * 0.6 + 1))
    if not frame:IsShown() then frame:Show() end
end

C.Listen(function(what, a, b)
    if what == "cast" then
        MK.seen = { duration = b }
    end
end)

local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function()
    if not (C.on or frame:IsShown()) then return end
    MK.Step(GetTime())
end)
