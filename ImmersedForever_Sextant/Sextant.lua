-- Immersed Forever: Sextant. The game's own minimap, made for the Steam
-- Deck, in Immersed Forever's look: square (or round) and bigger in the
-- bottom-right corner, the zone over it on a band with a gold rule and a
-- diamond (as Lens's banners have), the day or night, the clock and your
-- coordinates in a row under it, and a rail of diamond tiles beside it
-- (Rail.lua): tracking, the calendar, mail, the queue and every add-on's
-- minimap button gathered in one tray (Addons.lua, Lists.lua).
--
-- It moves the game's Minimap rather than drawing one, so the dots, quest
-- areas and tracking keep working. What it takes (the map, add-on buttons)
-- and what it puts away (everything else the game had round the map) is
-- remembered, and turning it off puts every piece back where it was.
--
-- Forever's minimap mixes Classic and retail pieces: every name is looked
-- for, never assumed (/imf sextant probe says which exist). Put-away pieces
-- go under a hidden frame, never destroyed: Improved Forever's wheel still
-- clicks the game's tracking, calendar and clock buttons.
local IMF = ImmersedForever

local X = IMF.Component({ key = "sextant", title = "Sextant", addon = "ImmersedForever_Sextant",
    icon = 8197094, about = "The minimap: zone, clock, coordinates, tiles.",   -- (INV_SideTab_FullMap_c60)
    notes = "The minimap for the Deck: square, bigger, the zone, clock and coordinates in large text, a rail of tiles, zoom on the pad." })
IMF.Sextant = X

IMF.RegisterDefaults({
    sextant = {
        enabled = true, x = 0, y = 0, placed = false, scale = 1.0,
        shape = "square", size = 220, border = "gold",
        zone = true, zoneSize = 20, font = "morpheus",
        clock = true, clockMode = "local", clock24 = false, clockSize = 24, dayNight = true,
        coords = true, coordsDecimals = 1, coordsSize = 17, textFont = "friz",
        zoomButtons = true, wheel = true, autoZoomOut = 10,
        -- the rail of tiles (its old name: the column of the game's buttons)
        buttons = true, buttonSide = "left", buttonSize = 34,
        tray = true, listSize = 17,
    },
})
IMF.ColorSettings({ "sextant.border" })

local M = IMF.Module("SextantMap")

local HEAD = 34         -- the zone's band
local FOOT = 34         -- the clock's row (always one line)
local EDGE = 2          -- the gold edge round the map
local GAP = 10          -- between the map and the rail
local MARGIN = 8        -- from the screen's edges, where it starts
local SQUARE_MASK = "Interface\\BUTTONS\\WHITE8X8"
local ROUND_MASK = "Textures\\MinimapMask"
local DIAMOND_MASK = "progress-bar-diamond-pip-mask"
local GOLD = { 1, 0.82, 0.45 }
X.GOLD = GOLD

local function Num(v, default)
    if IMF.Number(v) then return v end
    return default
end
X.Num = Num

-- A global by its path ("MinimapCluster.Tracking"), or nil
local function Find(path)
    local v = _G
    for part in path:gmatch("[^%.]+") do
        if type(v) ~= "table" then return nil end
        v = v[part]
        if v == nil then return nil end
    end
    if type(v) == "table" and v ~= _G then return v end
end
X.Find = Find

local function S() return IMF.DB("sextant") end
X.S = S

---------------------------------------------------------------------------
-- Another minimap addon: Sextant steps aside rather than fight it
---------------------------------------------------------------------------
local RIVALS = { "SexyMap", "BasicMinimap", "MinimapForeverStyle", "SenMinimap", "NiceMap" }

function X.Rival()
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded
    if loaded then
        for _, name in ipairs(RIVALS) do
            if loaded(name) then return name end
        end
        if loaded("ElvUI") then
            local E = _G.ElvUI and _G.ElvUI[1]
            local mm = E and E.private and E.private.general and E.private.general.minimap
            if not (mm and mm.enable == false) then return "ElvUI" end
        end
    end
    local lea = _G.LeaPlusDB
    if type(lea) == "table" and lea.MinimapModder == "On" then return "Leatrix Plus (its minimap)" end
end

---------------------------------------------------------------------------
-- Words: the clock, the coordinates, the zone's colour, day or night
---------------------------------------------------------------------------
-- "8:45 AM", or "20:45"
function X.FormatTime(h, m, h24)
    if h24 then return ("%02d:%02d"):format(h, m) end
    local suffix = h < 12 and "AM" or "PM"
    h = h % 12
    if h == 0 then h = 12 end
    return ("%d:%02d %s"):format(h, m, suffix)
end

-- Hours and minutes: your own clock, or the realm's
function X.Now(mode)
    if mode == "realm" and GetGameTime then
        local h, m = GetGameTime()
        if IMF.Number(h) and IMF.Number(m) then return h, m end
    end
    local t = date("*t")
    return t.hour, t.min
end

-- Day or night in the game's world (the realm's hour: what the sky shows)
function X.IsDay(h)
    return h >= 6 and h < 18
end

-- "45.2, 61.8" from 0..1 map coordinates; nil where there are none
function X.FormatCoords(x, y, decimals)
    if not (IMF.Number(x) and IMF.Number(y)) or (x == 0 and y == 0) then return nil end
    local d = math.max(0, math.min(2, decimals or 1))
    local f = "%." .. d .. "f"
    return (f .. ", " .. f):format(x * 100, y * 100)
end

function X.Coords()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
    if not ok or not IMF.Number(map) then return nil end
    local ok2, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not (ok2 and pos and pos.GetXY) then return nil end
    return pos:GetXY()
end

-- The game's colours for a zone's PvP status
local ZONE_COLORS = {
    sanctuary = { 0.41, 0.8, 0.94 }, arena = { 1, 0.1, 0.1 }, hostile = { 1, 0.1, 0.1 },
    friendly = { 0.1, 1, 0.1 }, contested = { 1, 0.7, 0 },
}
local ZONE_DEFAULT = { 1, 0.82, 0 }
function X.ZoneColor(pvp)
    return ZONE_COLORS[pvp] or ZONE_DEFAULT
end

-- The clock's row is always one line: the coordinates, then the day or
-- night and the clock at the far end. Its padding and gaps (edge 6, icon 4, between
-- the clock and the coordinates 12, edge 6)
local FOOT_FIXED = 28
function X.FootFits(clockW, coordsW, width, icon)
    return (icon or 0) + clockW + coordsW + FOOT_FIXED <= width
end

-- How much the words shrink so the row holds them (1: they fit as set)
function X.FootScale(clockW, coordsW, width, icon)
    local words = (icon or 0) + clockW + coordsW
    if words <= 0 or X.FootFits(clockW, coordsW, width, icon) then return 1 end
    return math.max(0, (width - FOOT_FIXED) / words)
end

-- The widest the words get: the row's fit is worked out once, from these,
-- so the size doesn't change as you walk
function X.FootSamples(s)
    return X.FormatTime(s.clock24 and 23 or 22, 58, s.clock24), X.FormatCoords(0.888, 0.888, s.coordsDecimals)
end

-- The day or night: a sun or a crescent moon, in their colours
X.SKY = {
    day = { tex = "Interface\\AddOns\\ImmersedForever_Sextant\\Media\\Sun", color = { 1, 0.8, 0.3 } },
    night = { tex = "Interface\\AddOns\\ImmersedForever_Sextant\\Media\\Moon", color = { 0.78, 0.85, 1 } },
}

---------------------------------------------------------------------------
-- Drawing helpers: a diamond like the gamepad bar's tiles
---------------------------------------------------------------------------
-- A diamond of side `side` (rotated square): a dark face and a gold edge
function X.Diamond(parent, side, layer)
    local d = {}
    d.edge = parent:CreateTexture(nil, layer or "ARTWORK")
    d.edge:SetTexture(IMF.WHITE)
    d.edge:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
    d.edge:SetSize(side, side)
    d.edge:SetRotation(math.pi / 4)
    d.face = parent:CreateTexture(nil, layer or "ARTWORK", nil, 1)
    d.face:SetTexture(IMF.WHITE)
    d.face:SetVertexColor(0.07, 0.06, 0.04, 1)
    d.face:SetSize(side - 3, side - 3)
    d.face:SetRotation(math.pi / 4)
    function d:SetPoint(...)
        self.edge:ClearAllPoints()
        self.edge:SetPoint(...)
        self.face:ClearAllPoints()
        self.face:SetPoint("CENTER", self.edge, "CENTER")
    end
    function d:SetShown(on) self.edge:SetShown(on) self.face:SetShown(on) end
    function d:SetSide(n) self.edge:SetSize(n, n) self.face:SetSize(n - 3, n - 3) end
    return d
end

-- An icon cut to a diamond as the gamepad bar's are: the square icon under
-- a diamond mask half as big again, so only its corners go and most of the
-- picture shows (a mask the icon's own size left a small diamond of it)
local MASK_REACH = 1.45
function X.Masked(parent, texture, size, layer)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, 2)
    t:SetSize(size, size)
    t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    if texture then t:SetTexture(texture) end
    pcall(function()
        local mask = parent:CreateMaskTexture()
        mask:SetAtlas(DIAMOND_MASK)
        mask:SetPoint("CENTER", t, "CENTER")
        mask:SetSize(size * MASK_REACH, size * MASK_REACH)
        t:AddMaskTexture(mask)
        t.mask = mask
    end)
    return t
end

-- A masked icon resized, its mask with it
function X.SizeMasked(t, size)
    t:SetSize(size, size)
    if t.mask then t.mask:SetSize(size * MASK_REACH, size * MASK_REACH) end
end
X.MASK_REACH = MASK_REACH

-- A gold rule fading at both ends (the banners' rule)
local function Rule(parent)
    local r = {}
    for i = 1, 3 do
        r[i] = parent:CreateTexture(nil, "BORDER")
        r[i]:SetTexture(IMF.WHITE)
        r[i]:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
        r[i]:SetHeight(1.5)
    end
    pcall(function()
        r[1]:SetGradient("HORIZONTAL", CreateColor(GOLD[1], GOLD[2], GOLD[3], 0), CreateColor(GOLD[1], GOLD[2], GOLD[3], 1))
        r[3]:SetGradient("HORIZONTAL", CreateColor(GOLD[1], GOLD[2], GOLD[3], 1), CreateColor(GOLD[1], GOLD[2], GOLD[3], 0))
    end)
    function r:Place(left, right, y, fade)
        self[1]:ClearAllPoints() self[2]:ClearAllPoints() self[3]:ClearAllPoints()
        self[1]:SetPoint("TOPLEFT", left, "TOPLEFT", -fade, y)
        self[1]:SetWidth(fade)
        self[2]:SetPoint("TOPLEFT", self[1], "TOPRIGHT")
        self[2]:SetPoint("TOPRIGHT", right, "TOPRIGHT", 0, y)
        self[3]:SetPoint("TOPLEFT", self[2], "TOPRIGHT")
        self[3]:SetWidth(fade)
    end
    function r:SetColor(cr, cg, cb)
        for i = 1, 3 do self[i]:SetVertexColor(cr, cg, cb, 1) end
    end
    return r
end

---------------------------------------------------------------------------
-- Our frames: the holder (what the layout editor moves), the zone's band,
-- the map's edge, the clock's row; the rail is Rail.lua's
---------------------------------------------------------------------------
local holder = CreateFrame("Frame", "ImmersedForeverSextant", UIParent)
holder:SetFrameStrata("LOW")
holder:SetSize(270, 300)
holder:Hide()
X.holder = holder

local hider = CreateFrame("Frame", nil, UIParent)
hider:Hide()
X.hider = hider

local box = CreateFrame("Frame", nil, holder)          -- the map and its edge
local head = CreateFrame("Button", nil, holder)        -- the zone
local foot = CreateFrame("Frame", nil, holder)         -- day / night, clock, coordinates
X.box, X.head, X.foot = box, head, foot

box.shade = box:CreateTexture(nil, "BACKGROUND")
box.shade:SetTexture(IMF.WHITE)
box.shade:SetVertexColor(0, 0, 0, 0.6)
box.shade:SetPoint("TOPLEFT", -2, 2)
box.shade:SetPoint("BOTTOMRIGHT", 2, -2)
box.edges = {}
for i = 1, 4 do
    local e = box:CreateTexture(nil, "BORDER")
    e:SetTexture(IMF.WHITE)
    e:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
    box.edges[i] = e
end
box.edges[1]:SetPoint("TOPLEFT") box.edges[1]:SetPoint("TOPRIGHT") box.edges[1]:SetHeight(EDGE)
box.edges[2]:SetPoint("BOTTOMLEFT") box.edges[2]:SetPoint("BOTTOMRIGHT") box.edges[2]:SetHeight(EDGE)
box.edges[3]:SetPoint("TOPLEFT") box.edges[3]:SetPoint("BOTTOMLEFT") box.edges[3]:SetWidth(EDGE)
box.edges[4]:SetPoint("TOPRIGHT") box.edges[4]:SetPoint("BOTTOMRIGHT") box.edges[4]:SetWidth(EDGE)

-- (the map's corners at its foot, and the diamond on the rule over it: drawn
-- over the map)
local over = CreateFrame("Frame", nil, box)
X.over = over
local corners = { X.Diamond(over, 9, "OVERLAY"), X.Diamond(over, 9, "OVERLAY") }
corners[1]:SetPoint("CENTER", box, "BOTTOMLEFT", 0, 0)
corners[2]:SetPoint("CENTER", box, "BOTTOMRIGHT", 0, 0)
for _, c in ipairs(corners) do c.face:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1) end
local gem = X.Diamond(over, 13, "OVERLAY")
gem:SetPoint("CENTER", box, "TOP", 0, -EDGE / 2)

-- The zone: a band fading at its ends, the name in Morpheus, a gold rule
-- along the map's top edge (Lens's banners)
head.band = IMF.Band(head)
head.band:SetAllPoints()
head.text = IMF.Text(head, IMF.FONT, 20, "OUTLINE")
head.text:SetPoint("LEFT", 8, 1)
head.text:SetPoint("RIGHT", -8, 1)
head.rule = Rule(head)
head:RegisterForClicks("AnyUp")
head:SetScript("OnClick", function()
    if ToggleWorldMap then ToggleWorldMap() end
end)

-- The clock's row: below the map, never on it
foot.band = IMF.Band(foot)
foot.band:SetAllPoints()
foot.sky = foot:CreateTexture(nil, "ARTWORK")
foot.sky:SetSize(20, 20)
foot.coords = IMF.Text(foot, IMF.FONT_PLAIN, 17, "OUTLINE")
-- (never shown: measures the widest words, for the row's fit)
foot.measure = IMF.Text(foot, IMF.FONT_PLAIN, 17, "OUTLINE")
foot.measure:SetAlpha(0)

-- The clock: a button, so a click (or the touchpad) opens the game's clock
local clock = CreateFrame("Button", nil, foot)
clock:SetSize(120, 28)
clock.text = IMF.Text(clock, IMF.FONT, 24, "OUTLINE")
clock.text:SetPoint("RIGHT")
clock:RegisterForClicks("AnyUp")
clock:SetScript("OnClick", function()
    if _G.ToggleTimeManager then _G.ToggleTimeManager()
    else
        local b = Find("TimeManagerClockButton")
        if b and b.Click then b:Click() end
    end
end)
X.clock = clock

-- + and -, for the touchpad, in the map's bottom-right corner
local function ZoomButton(label, dir)
    local b = CreateFrame("Button", nil, over)
    b:SetSize(24, 24)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetTexture(IMF.WHITE)
    b.bg:SetVertexColor(0, 0, 0, 0.6)
    b.bg:SetAllPoints()
    b.text = IMF.Text(b, IMF.FONT_PLAIN, 20, "OUTLINE")
    b.text:SetPoint("CENTER", 0, 1)
    b.text:SetText(label)
    b.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    b:RegisterForClicks("AnyUp")
    b:SetScript("OnClick", function() X.Zoom(dir) end)
    return b
end
local zoomIn, zoomOut = ZoomButton("+", 1), ZoomButton("-", -1)
zoomOut:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -8, 8)
zoomIn:SetPoint("BOTTOM", zoomOut, "TOP", 0, 3)
X.zoomIn, X.zoomOut = zoomIn, zoomOut

---------------------------------------------------------------------------
-- Taking pieces from the game, and giving them back
---------------------------------------------------------------------------
local saved = {}        -- frame -> how the game had it
local order = {}        -- in the order taken (given back the other way)
local placing = false   -- (our own SetPoint calls: not the game moving a piece)

local function Save(f)
    if saved[f] then return end
    local s = { parent = f.GetParent and f:GetParent(), points = {}, alpha = f.GetAlpha and f:GetAlpha() }
    if f.GetScale then s.scale = Num(f:GetScale(), 1) end
    if f.GetSize then
        local w, h = f:GetSize()
        s.w, s.h = Num(w, 0), Num(h, 0)
    end
    if f.IsShown then s.shown = f:IsShown() end
    if f.IsMouseEnabled then s.mouse = f:IsMouseEnabled() end
    for i = 1, Num(f.GetNumPoints and f:GetNumPoints(), 0) do s.points[i] = { f:GetPoint(i) } end
    saved[f] = s
    order[#order + 1] = f
end
X.Save = Save
function X.Saved(f) return saved[f] end

local function Restore(f)
    local s = saved[f]
    if not s then return end
    saved[f] = nil
    placing = true
    if s.parent and f.SetParent then f:SetParent(s.parent) end
    if s.scale and f.SetScale then f:SetScale(s.scale) end
    if s.alpha and f.SetAlpha then f:SetAlpha(s.alpha) end
    if f.ClearAllPoints then
        f:ClearAllPoints()
        for _, p in ipairs(s.points) do f:SetPoint(unpack(p)) end
    end
    if s.w and s.w > 0 and f.SetSize then f:SetSize(s.w, s.h) end
    if s.mouse ~= nil and f.EnableMouse then f:EnableMouse(s.mouse) end
    placing = false
end

-- (the map moved back by the game while we hold it: put it back again)
local hooked = {}
local Relayout
local function Guard(f)
    if hooked[f] or not f.SetPoint then return end
    hooked[f] = true
    hooksecurefunc(f, "SetPoint", function()
        if placing or not saved[f] then return end
        C_Timer.After(0, function() if Relayout then Relayout() end end)
    end)
end

-- Put away: under a hidden frame (kept, still clickable by a binding)
local function PutAway(f)
    Save(f)
    if f.SetParent then f:SetParent(hider) end
    if f.EnableMouse then f:EnableMouse(false) end
end
X.PutAway = PutAway

-- What we put away by name: the ring and its art, the old zoom buttons, the
-- zone text, the game's clock (ours opens it), the world map button, and
-- the game's own buttons (the rail does their work): tracking, the
-- calendar (the day / night button), mail, the queue, the add-on counter
local CLUTTER = {
    "MinimapBorder", "MinimapBorderTop", "MinimapNorthTag", "MinimapCompassTexture",
    "MinimapZoomIn", "MinimapZoomOut", "Minimap.ZoomIn", "Minimap.ZoomOut", "Minimap.ZoomHitArea",
    "MiniMapWorldMapButton", "MinimapZoneTextButton", "MinimapToggleButton", "TimeManagerClockButton",
    "MinimapCluster.BorderTop", "MinimapCluster.ZoneTextButton", "MinimapCluster.InstanceDifficulty",
    "GameTimeFrame", "MiniMapTracking", "MiniMapTrackingFrame", "MiniMapTrackingButton", "MinimapCluster.Tracking",
    "MiniMapMailFrame", "MinimapCluster.IndicatorFrame", "MinimapCluster.MailFrame",
    "QueueStatusMinimapButton", "MiniMapLFGFrame", "MiniMapBattlefieldFrame",
    "AddonCompartmentFrame", "MinimapBackdrop",
}
X.CLUTTER = CLUTTER

---------------------------------------------------------------------------
-- The layout
---------------------------------------------------------------------------
local taken = false
local oldShape, wheelSet

local function MapSize(s) return math.max(140, math.min(400, s.size or 220)) end

-- The rail's width, beside the map (Rail.lua's tiles are diamonds of side
-- buttonSize, turned: as wide as its diagonal)
function X.RailWidth(s)
    s = s or S()
    if not s.buttons then return 0 end
    return math.floor((s.buttonSize or 34) * 1.42 + 0.5)
end

-- The whole piece's size: the rail, the map, the band over it, the row under
function X.Size(s)
    s = s or S()
    local size = MapSize(s)
    local w = size + 2 * EDGE
    local rail = X.RailWidth(s)
    if rail > 0 then w = w + GAP + rail end
    local h = size + 2 * EDGE + (s.zone and HEAD or 0) + ((s.clock or s.coords) and FOOT or 0)
    return w, h
end

-- Where it starts: the bottom-right corner
function X.DefaultPlace(s)
    s = s or S()
    local w, h = X.Size(s)
    local scale = s.scale or 1
    local uw, uh = Num(UIParent:GetWidth(), 1280), Num(UIParent:GetHeight(), 800)
    s.x = math.floor(uw / 2 - w * scale / 2 - MARGIN)
    s.y = math.floor(-uh / 2 + h * scale / 2 + MARGIN)
    s.placed = true
end

-- How far up from the screen's foot it reaches (Lens's sidebar sits above)
function X.Top()
    local s = S()
    if not (s.enabled and taken) then return 0 end
    local _, h = X.Size(s)
    local uh = Num(UIParent:GetHeight(), 800)
    return math.floor(uh / 2 + (s.y or 0) + h * (s.scale or 1) / 2)
end

-- Whatever the game left in its cluster (the day / night button on some
-- clients, an add-on counter...): put away with the rest
local function Sweep()
    local cluster = Find("MinimapCluster")
    if not (cluster and cluster.GetChildren) then return end
    for _, child in ipairs({ cluster:GetChildren() }) do
        if child ~= Minimap and not saved[child] then PutAway(child) end
    end
end

local function Take()
    if taken then return end
    taken = true
    Save(Minimap)
    Guard(Minimap)
    for _, name in ipairs(CLUTTER) do
        local f = Find(name)
        if f and f ~= Minimap then PutAway(f) end
    end
    Sweep()
    local cluster = Find("MinimapCluster")
    if cluster then
        Save(cluster)
        if cluster.EnableMouse then cluster:EnableMouse(false) end
    end
    -- (LibDBIcon and the like place their buttons by the map's shape)
    oldShape = rawget(_G, "GetMinimapShape")
    _G.GetMinimapShape = function() return S().shape == "round" and "ROUND" or "SQUARE" end
    -- (the mouse wheel zooms, unless the game already does)
    if Minimap.GetScript and not Minimap:GetScript("OnMouseWheel") then
        wheelSet = true
        Minimap:SetScript("OnMouseWheel", function(_, delta) if S().wheel then X.Zoom(delta > 0 and 1 or -1) end end)
    end
    if X.Addons and X.Addons.Take then X.Addons.Take() end
end

local function Give()
    if X.Lists and X.Lists.Close then X.Lists.Close() end
    if not taken then return end
    taken = false
    if X.Addons and X.Addons.Give then X.Addons.Give() end
    for i = #order, 1, -1 do Restore(order[i]) end
    order = {}
    _G.GetMinimapShape = oldShape
    oldShape = nil
    if wheelSet then
        Minimap:SetScript("OnMouseWheel", nil)
        wheelSet = nil
    end
    pcall(Minimap.SetMaskTexture, Minimap, ROUND_MASK)
    pcall(Minimap.SetArchBlobRingScalar, Minimap, 1)
    pcall(Minimap.SetQuestBlobRingScalar, Minimap, 1)
    holder:Hide()
end
X.Give = Give

-- (a new size: the game redraws the dots at the next zoom change)
local function Nudge()
    local z = Num(Minimap:GetZoom(), 0)
    local levels = Num(Minimap.GetZoomLevels and Minimap:GetZoomLevels(), 1)
    if levels > 1 then
        Minimap:SetZoom(z > 0 and z - 1 or z + 1)
        Minimap:SetZoom(z)
    end
end

-- The clock's row: one line, always. The words keep their set sizes where
-- they fit, else both shrink just enough (from the widest they get)
local function Measure(font, size, text)
    if not text or text == "" then return 0 end
    IMF.SetFont(foot.measure, font, size, "OUTLINE")
    foot.measure:SetText(text)
    return Num(foot.measure:GetStringWidth(), 0)
end

local footSizes = {}
local function FitFoot(s, width)
    local cs, ks = s.clockSize or 24, s.coordsSize or 17
    local clockFont, coordsFont = IMF.FontFile(s.font), IMF.FontFile(s.textFont)
    local clockSample, coordsSample = X.FootSamples(s)
    local icon = (s.clock and s.dayNight) and math.floor(cs * 0.85 + 0.5) or 0
    local cw = s.clock and Measure(clockFont, cs, clockSample) or 0
    local kw = s.coords and Measure(coordsFont, ks, coordsSample) or 0
    local f = X.FootScale(cw, kw, width, icon)
    if f < 1 then
        cs = math.max(10, math.floor(cs * f))
        ks = math.max(9, math.floor(ks * f))
    end
    footSizes.clock, footSizes.coords = cs, ks
    footSizes.icon = (s.clock and s.dayNight) and math.floor(cs * 0.85 + 0.5) or 0
    IMF.SetFont(clock.text, clockFont, cs, "OUTLINE")
    IMF.SetFont(foot.coords, coordsFont, ks, "OUTLINE")
    foot.sky:SetSize(footSizes.icon, footSizes.icon)
end
function X.FootSizes() return footSizes end

local function LayoutFoot()
    local s = S()
    local icon = footSizes.icon or 0
    local cw = s.clock and Num(clock.text:GetStringWidth(), 0) or 0
    foot:SetHeight(FOOT)
    foot.sky:ClearAllPoints()
    clock:ClearAllPoints()
    foot.coords:ClearAllPoints()
    -- (the coordinates on the left, the day or night and the clock on the right)
    foot.coords:SetPoint("LEFT", foot, "LEFT", 6, 0)
    clock:SetPoint("RIGHT", foot, "RIGHT", -6, 0)
    foot.sky:SetPoint("RIGHT", clock, "LEFT", -4, 0)
    clock:SetWidth(math.max(40, cw + 4))
    clock:SetHeight((footSizes.clock or s.clockSize or 24) + 4)
end
X.LayoutFoot = LayoutFoot

-- How far the row reaches past the map's side under the rail: the rail's
-- width where its tiles end above the row (they're laid out from the map's
-- top down), else nothing
function X.FootUnder(s, tiles)
    local rail = X.RailWidth(s)
    if rail <= 0 or not tiles then return 0 end
    local bottom = tiles * (rail + 4)
    if bottom > MapSize(s) + 2 * EDGE then return 0 end
    return GAP + rail
end

-- The row's place and its words' sizes (again when the rail's tiles change)
local footKey
function X.PlaceFoot()
    if not taken then return end
    local s = S()
    local tiles = (s.buttons and X.Rail and X.Rail.Visible) and #X.Rail.Visible() or 0
    local under = X.FootUnder(s, tiles)
    local left = s.buttonSide ~= "right"
    local key = table.concat({ under, tostring(left), MapSize(s), s.clockSize or 24, s.coordsSize or 17,
        tostring(s.font), tostring(s.textFont), tostring(s.clock), tostring(s.coords), tostring(s.dayNight),
        tostring(s.clock24), s.coordsDecimals or 1 }, "|")
    if key == footKey then return end
    footKey = key
    foot:ClearAllPoints()
    foot:SetPoint("TOPLEFT", box, "BOTTOMLEFT", left and -under or 0, -2)
    foot:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", left and 0 or under, -2)
    FitFoot(s, MapSize(s) + 2 * EDGE + under)
    LayoutFoot()
end

function Relayout()
    if not taken then return end
    local s = S()
    local size = MapSize(s)
    local w, h = X.Size(s)
    local rail = X.RailWidth(s)
    local left = rail > 0 and s.buttonSide ~= "right"
    local round = s.shape == "round"
    local r, g, b = IMF.Color(s.border, "gold")
    -- (the map's box: under the band, over the row, beside the rail)
    box:ClearAllPoints()
    box:SetSize(size + 2 * EDGE, size + 2 * EDGE)
    local y = -(s.zone and HEAD or 0)
    if left then box:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, y)
    else box:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, y) end
    for _, e in ipairs(box.edges) do
        e:SetVertexColor(r, g, b, 1)
        e:SetShown(not round)
    end
    box.shade:SetShown(not round)
    for _, c in ipairs(corners) do
        c:SetShown(not round)
        c.edge:SetVertexColor(r, g, b, 1)
        c.face:SetVertexColor(r, g, b, 1)
    end
    gem.edge:SetVertexColor(r, g, b, 1)
    gem:SetShown(s.zone and true or false)
    -- (the map in it)
    placing = true
    Minimap:SetParent(box)
    Minimap:ClearAllPoints()
    Minimap:SetPoint("CENTER", box, "CENTER")
    Minimap:SetScale(1)
    Minimap:SetSize(size, size)
    if Minimap.SetFrameLevel then Minimap:SetFrameLevel(box:GetFrameLevel() + 1) end
    placing = false
    pcall(Minimap.SetMaskTexture, Minimap, round and ROUND_MASK or SQUARE_MASK)
    pcall(Minimap.SetArchBlobRingScalar, Minimap, round and 1 or 0)
    pcall(Minimap.SetQuestBlobRingScalar, Minimap, round and 1 or 0)
    over:SetAllPoints(box)
    over:SetFrameLevel(Num(Minimap:GetFrameLevel(), 1) + 5)
    -- (the zone's band over it, its rule along the map's top edge)
    head:ClearAllPoints()
    head:SetPoint("BOTTOMLEFT", box, "TOPLEFT", -24, 0)
    head:SetPoint("BOTTOMRIGHT", box, "TOPRIGHT", 24, 0)
    head:SetHeight(HEAD)
    head:SetShown(s.zone and true or false)
    head.rule:Place(box, box, 1, 30)
    head.rule:SetColor(r, g, b)
    -- (the words)
    IMF.SetFont(head.text, IMF.FontFile(s.font), s.zoneSize or 20, "OUTLINE")
    clock:SetShown(s.clock and true or false)
    foot.sky:SetShown((s.clock and s.dayNight) and true or false)
    foot.coords:SetShown(s.coords and true or false)
    zoomIn:SetShown(s.zoomButtons and true or false)
    zoomOut:SetShown(s.zoomButtons and true or false)
    foot:SetShown((s.clock or s.coords) and true or false)
    holder:SetSize(w, h)
    -- (the rail, then the row: under the rail too when the rail ends above it)
    if X.Rail and X.Rail.Layout then X.Rail.Layout(left) end
    footKey = nil
    X.PlaceFoot()
    IMF.Place(holder, "sextant")
end
X.Relayout = function() if Relayout then Relayout() end end

---------------------------------------------------------------------------
-- Zoom: the bindings, + and -, the wheel; back out after a while
---------------------------------------------------------------------------
local zoomedAt = 0

function X.Zoom(dir)
    if not Minimap then return end
    local z = Num(Minimap:GetZoom(), 0)
    local levels = Num(Minimap.GetZoomLevels and Minimap:GetZoomLevels(), 6)
    local want = math.max(0, math.min(levels - 1, z + (dir or 0)))
    if want ~= z then Minimap:SetZoom(want) end
    zoomedAt = GetTime()
    return want
end

-- (any zoom, the game's own bindings too, starts the wait again)
if Minimap and Minimap.SetZoom then
    hooksecurefunc(Minimap, "SetZoom", function() zoomedAt = GetTime() end)
end

-- Seconds zoomed in before it goes back out; nil when it shouldn't
function X.ZoomOutDue(now)
    local s = S()
    local wait = s.autoZoomOut or 0
    if wait <= 0 or not taken then return nil end
    if Num(Minimap:GetZoom(), 0) == 0 then return nil end
    return zoomedAt + wait - now
end

---------------------------------------------------------------------------
-- Updates: the zone on its events; the clock, coordinates, day or night
-- and the rail a few times a second; the zoom-out
---------------------------------------------------------------------------
local function UpdateZone()
    local s = S()
    if not (taken and s.zone) then return end
    local text = GetMinimapZoneText and GetMinimapZoneText() or GetZoneText and GetZoneText() or ""
    local pvp = GetZonePVPInfo and GetZonePVPInfo()
    local c = X.ZoneColor(pvp)
    head.text:SetText(text)
    head.text:SetTextColor(c[1], c[2], c[3])
end
X.UpdateZone = UpdateZone

local lastClock, lastCoords, lastSky
local function UpdateWords()
    local s = S()
    local changed = false
    if s.clock then
        local h, m = X.Now(s.clockMode)
        local t = X.FormatTime(h, m, s.clock24)
        if t ~= lastClock then clock.text:SetText(t) lastClock = t changed = true end
        if s.dayNight then
            local rh = X.Now("realm")
            local sky = X.IsDay(rh) and X.SKY.day or X.SKY.night
            if sky ~= lastSky then
                foot.sky:SetTexture(sky.tex)
                foot.sky:SetVertexColor(sky.color[1], sky.color[2], sky.color[3], 1)
                lastSky = sky
            end
        end
    end
    if s.coords then
        local x, y = X.Coords()
        local t = X.FormatCoords(x, y, s.coordsDecimals) or ""
        if t ~= lastCoords then foot.coords:SetText(t) lastCoords = t changed = true end
    end
    -- (the clock's width moves with its text)
    if changed and taken then
        LayoutFoot()
    end
end
X.UpdateWords = UpdateWords

local guard = IMF.Guard("Sextant")
local since, railSince = 0, 0
holder:SetScript("OnUpdate", function(_, elapsed)
    since = since + elapsed
    if since < 0.2 then return end
    railSince = railSince + since
    since = 0
    guard(function()
        UpdateWords()
        -- (the rail once a second: mail, the queue, invitations, add-ons)
        if railSince >= 1 and X.Rail and X.Rail.Update then
            railSince = 0
            X.Rail.Update()
        end
        local due = X.ZoomOutDue(GetTime())
        if due and due <= 0 then Minimap:SetZoom(0) end
    end)
end)

holder:RegisterEvent("ZONE_CHANGED")
holder:RegisterEvent("ZONE_CHANGED_INDOORS")
holder:RegisterEvent("ZONE_CHANGED_NEW_AREA")
holder:RegisterEvent("PLAYER_ENTERING_WORLD")
holder:RegisterEvent("PLAYER_REGEN_ENABLED")
local pending = false
holder:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        if pending then pending = false M.Apply() end
        return
    end
    if event == "PLAYER_ENTERING_WORLD" and taken then
        Sweep()
        Relayout()
    end
    UpdateZone()
end)

---------------------------------------------------------------------------
-- Apply: on, off, or another minimap addon in charge
---------------------------------------------------------------------------
local hiddenByYou = false   -- (the Show / hide binding: for this session)
local warned = false

function M.Apply()
    local s = IMF.DB("sextant")
    if InCombatLockdown() then pending = true return end
    local rival = X.Rival()
    if rival and s.enabled and not warned then
        warned = true
        IMF.Print(("Sextant is off while %s runs the minimap. Turn its minimap off to use Sextant's."):format(rival))
    end
    if not s.enabled or rival or not Minimap then
        Give()
        return
    end
    if not s.placed or (s.x == 0 and s.y == 0) then X.DefaultPlace(s) end
    Take()
    lastClock, lastCoords, lastSky = nil, nil, nil
    UpdateZone()
    UpdateWords()
    Relayout()
    Nudge()
    holder:SetShown(not hiddenByYou)
    if X.Rail and X.Rail.Update then X.Rail.Update(true) end
    if IMF.Sidebar and IMF.Sidebar.MakeRoom then pcall(IMF.Sidebar.MakeRoom) end
end

-- Show / hide (the binding, /imf sextant): a screen to yourself for a while
function X.Toggle()
    if not taken then return end
    hiddenByYou = not hiddenByYou
    holder:SetShown(not hiddenByYou)
    if hiddenByYou and X.Lists then X.Lists.Close() end
end

function X.Taken() return taken end

IMF.Movable(holder, "sextant", "Minimap")

-- (once, after the redesign: text sizes still at the old defaults move up
-- to the new ones; a map still where the old one started, which the
-- redesign made taller, goes back to the corner so it fits on the screen.
-- 1.15.0 marked this done in its defaults, so it never ran: v3 now)
function X.OldPlace(s, uw, uh, buttonSize)
    local size = math.max(120, math.min(400, s.size or 220))
    local w = size + 4 + (s.buttons and (6 + buttonSize) or 0)
    local h = size + 4 + (s.zone and 24 or 0)
    local scale = s.scale or 1
    return math.floor(uw / 2 - w * scale / 2 - 8), math.floor(-uh / 2 + h * scale / 2 + 8)
end

IMF.OnLogin(function()
    local db = _G.ImmersedForeverDB
    local s = db and db.sextant
    if type(s) ~= "table" or s.v3 then return end
    if s.zoneSize == 15 then s.zoneSize = 20 end
    if s.clockSize == 16 then s.clockSize = 24 end
    if s.coordsSize == 13 then s.coordsSize = 17 end
    if s.buttonSize == 28 then s.buttonSize = 34 end
    if s.font == "friz" then s.font = "morpheus" end
    if s.placed then
        local uw, uh = Num(UIParent:GetWidth(), 1280), Num(UIParent:GetHeight(), 800)
        for _, size in ipairs({ 28, s.buttonSize or 34 }) do
            local x, y = X.OldPlace(s, uw, uh, size)
            if s.x == x and s.y == y then s.placed = false end
        end
    end
    s.v2 = nil
    s.v3 = true
end)

---------------------------------------------------------------------------
-- /imf sextant [probe | reset]
---------------------------------------------------------------------------
local PROBE_NAMES = {
    "MinimapCluster", "Minimap", "MinimapBackdrop", "MinimapBorder", "MinimapBorderTop",
    "MinimapZoomIn", "MinimapZoomOut", "Minimap.ZoomIn", "Minimap.ZoomOut", "MiniMapWorldMapButton",
    "MinimapZoneTextButton", "MinimapToggleButton", "TimeManagerClockButton", "GameTimeFrame",
    "MiniMapTracking", "MiniMapTrackingFrame", "MiniMapTrackingButton", "MinimapCluster.Tracking",
    "MiniMapMailFrame", "MinimapCluster.IndicatorFrame", "MinimapCluster.IndicatorFrame.MailFrame",
    "QueueStatusMinimapButton", "QueueStatusButton", "MiniMapLFGFrame", "MiniMapBattlefieldFrame",
    "MinimapCluster.BorderTop", "MinimapCluster.ZoneTextButton", "MinimapCompassTexture", "MinimapNorthTag",
    "AddonCompartmentFrame",
}
local PROBE_API = {
    "GetMinimapZoneText", "GetNumTrackingTypes", "GetTrackingInfo", "SetTracking", "GetTrackingTexture",
    "C_Minimap.GetNumTrackingTypes", "C_Minimap.GetTrackingInfo", "C_Minimap.SetTracking",
    "C_Minimap.GetViewRadius", "C_Calendar.GetNumPendingInvites", "HasNewMail", "ToggleTimeManager",
    "ToggleCalendar", "GetLatestThreeSenders",
    "Minimap.SetUsingSoftCursor", "Minimap.UpdateMouseoverAtPoint", "C_TooltipInfo.GetMinimapMouseover",
    "Minimap.SetArchBlobRingScalar", "Minimap.SetQuestBlobRingScalar",
}

local function Named(f)
    if not f then return "-" end
    local ok, n = pcall(f.GetName, f)
    return ok and n or "(no name)"
end

-- Who the game had a piece under (before Sextant took it)
local function ParentName(f)
    local sv = saved[f]
    return Named(sv and sv.parent or (f.GetParent and f:GetParent()))
end

-- say(line): where the lines go (chat, else the report: /imf report has it)
function X.Probe(say)
    say = say or IMF.Print
    local have, missing = {}, {}
    for _, name in ipairs(PROBE_NAMES) do
        local f = Find(name)
        if f then have[#have + 1] = name .. " (in " .. ParentName(f) .. ")"
        else missing[#missing + 1] = name end
    end
    local api, noApi = {}, {}
    for _, name in ipairs(PROBE_API) do
        local owner, key = name:match("^(.*)%.([^%.]+)$")
        local v
        if owner then
            local t = Find(owner)
            v = t and t[key]
        else
            v = rawget(_G, name)
        end
        if type(v) == "function" then api[#api + 1] = name else noApi[#noApi + 1] = name end
    end
    say("Sextant probe. Frames: " .. table.concat(have, ", "))
    say("Not there: " .. table.concat(missing, ", "))
    say("API: " .. table.concat(api, ", "))
    say("No API: " .. table.concat(noApi, ", "))
    local kids = {}
    for f, sv in pairs(saved) do
        if Named(sv.parent) == "MinimapCluster" then kids[#kids + 1] = Named(f) end
    end
    say("Put away from MinimapCluster: " .. (#kids > 0 and table.concat(kids, ", ") or "nothing"))
    if X.Addons and X.Addons.List then
        local names = {}
        for _, a in ipairs(X.Addons.List()) do names[#names + 1] = a.label .. " (" .. a.kind .. ")" end
        say("Add-ons in the tray: " .. (#names > 0 and table.concat(names, ", ") or "none"))
    end
    local rival = X.Rival()
    if rival then say("Another minimap addon: " .. rival) end
    return have, missing, api, noApi
end

IMF.Command("sextant", function(rest)
    if rest == "probe" then X.Probe()
    elseif rest == "reset" then
        local s = S()
        s.placed = false
        M.Apply()
    else
        X.Toggle()
    end
end, "/imf sextant [probe | reset] - show / hide the minimap; probe: what the game's minimap has; reset: back to the corner")

-- The probe in /imf report, and Show / hide in the quick menu
if IMF.ReportPart then IMF.ReportPart("Sextant probe", function(say) X.Probe(say) end) end
if IMF.QuickAction then
    IMF.QuickAction({ key = "minimap", order = 30, label = "Minimap",
        shown = function() return X.Taken() and true or false end,
        state = function() return hiddenByYou and "Hidden" or "Shown" end,
        run = function() X.Toggle() end })
end

BINDING_HEADER_IMMERSEDFOREVER_SEXTANT = "Immersed Forever: Sextant"
BINDING_NAME_IMMERSEDFOREVER_SEXTANT_ZOOMIN = "Zoom the minimap in"
BINDING_NAME_IMMERSEDFOREVER_SEXTANT_ZOOMOUT = "Zoom the minimap out"
BINDING_NAME_IMMERSEDFOREVER_SEXTANT_TOGGLE = "Show / hide the minimap"
BINDING_NAME_IMMERSEDFOREVER_SEXTANT_RAIL = "Pick on the minimap's rail (tracking, add-ons...)"
