-- Immersed Forever: Sextant. The game's own minimap, made for the Steam
-- Deck: square (or round) and bigger, in the bottom-right corner, the zone
-- over it in a title bar, the clock and your coordinates on it in large
-- text, its buttons (tracking, calendar, mail, the queue) in a column beside
-- it, zoom from the pad (or the touchpad's + and -) and an auto zoom-out.
--
-- It moves the game's Minimap rather than drawing one, so the dots, quest
-- areas, tracking and other addons' minimap buttons all keep working. What
-- it takes (the map, the buttons) and what it puts away (the ring, the old
-- zoom buttons, the zone text, the game's clock) is remembered, and turning
-- it off puts every piece back where the game had it.
--
-- Forever's minimap mixes Classic and retail pieces: every name is looked
-- for, never assumed (/imf sextant probe says which exist). Put-away pieces
-- go under a hidden frame, never destroyed: Improved Forever's wheel still
-- clicks the game's tracking, calendar and clock buttons.
local IMF = ImmersedForever

local X = IMF.Component({ key = "sextant", title = "Sextant", addon = "ImmersedForever_Sextant",
    notes = "The minimap for the Deck: square, bigger, the zone, clock and coordinates in large text, zoom on the pad." })
IMF.Sextant = X

IMF.RegisterDefaults({
    sextant = {
        enabled = true, x = 0, y = 0, placed = false, scale = 1.0,
        shape = "square", size = 220, border = "gold",
        zone = true, zoneSize = 15, font = "friz",
        clock = true, clockMode = "local", clock24 = false, clockSize = 16,
        coords = true, coordsDecimals = 1, coordsSize = 13,
        zoomButtons = true, wheel = true, autoZoomOut = 10,
        buttons = true, buttonSide = "left", buttonSize = 28,
    },
})
IMF.ColorSettings({ "sextant.border" })

local M = IMF.Module("SextantMap")

local BAR = 24          -- the zone's title bar
local EDGE = 2          -- the border round the map
local GAP = 6           -- between the map and the button column
local MARGIN = 8        -- from the screen's edges, where it starts
local SQUARE_MASK = "Interface\\BUTTONS\\WHITE8X8"
local ROUND_MASK = "Textures\\MinimapMask"

local function Num(v, default)
    if IMF.Number(v) then return v end
    return default
end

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
-- Words on the map: the clock, the coordinates, the zone's colour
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

---------------------------------------------------------------------------
-- Our frames: the holder (what the layout editor moves), the title bar, the
-- map's border, the band at its foot and the button column
---------------------------------------------------------------------------
local holder = CreateFrame("Frame", "ImmersedForeverSextant", UIParent)
holder:SetFrameStrata("LOW")
holder:SetSize(250, 260)
holder:Hide()
X.holder = holder

local hider = CreateFrame("Frame", nil, UIParent)
hider:Hide()

local box = CreateFrame("Frame", nil, holder)          -- the map and its border
local bar = CreateFrame("Button", nil, holder)         -- the zone
local column = CreateFrame("Frame", nil, holder)       -- the game's buttons
X.box, X.bar, X.column = box, bar, column

local function Solid(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer)
    t:SetTexture(IMF.WHITE)
    t:SetVertexColor(r, g, b, a)
    return t
end

box.bg = Solid(box, "BACKGROUND", 0, 0, 0, 0.85)
box.bg:SetAllPoints()
box.edges = {}
for i = 1, 4 do box.edges[i] = Solid(box, "BORDER", 1, 0.82, 0.45, 1) end
box.edges[1]:SetPoint("TOPLEFT") box.edges[1]:SetPoint("TOPRIGHT") box.edges[1]:SetHeight(EDGE)
box.edges[2]:SetPoint("BOTTOMLEFT") box.edges[2]:SetPoint("BOTTOMRIGHT") box.edges[2]:SetHeight(EDGE)
box.edges[3]:SetPoint("TOPLEFT") box.edges[3]:SetPoint("BOTTOMLEFT") box.edges[3]:SetWidth(EDGE)
box.edges[4]:SetPoint("TOPRIGHT") box.edges[4]:SetPoint("BOTTOMRIGHT") box.edges[4]:SetWidth(EDGE)

bar.bg = Solid(bar, "BACKGROUND", 0, 0, 0, 0.8)
bar.bg:SetAllPoints()
bar.rule = Solid(bar, "BORDER", 1, 0.82, 0.45, 1)
bar.rule:SetPoint("TOPLEFT")
bar.rule:SetPoint("TOPRIGHT")
bar.rule:SetHeight(EDGE)
bar.text = IMF.Text(bar, IMF.FONT_PLAIN, 15, "OUTLINE")
bar.text:SetPoint("LEFT", 6, 0)
bar.text:SetPoint("RIGHT", -6, 0)
bar:RegisterForClicks("AnyUp")
bar:SetScript("OnClick", function()
    if ToggleWorldMap then ToggleWorldMap() end
end)

-- (the band at the map's foot: dark, fading upward, over the map)
local foot = CreateFrame("Frame", nil, box)
foot:SetHeight(30)
foot.bg = Solid(foot, "BACKGROUND", 0, 0, 0, 0.7)
foot.bg:SetAllPoints()
pcall(function() foot.bg:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.75), CreateColor(0, 0, 0, 0)) end)
foot.coords = IMF.Text(foot, IMF.FONT_PLAIN, 13, "OUTLINE")
foot.coords:SetPoint("BOTTOMLEFT", 6, 5)
X.foot = foot

-- The clock: a button, so a click (or the touchpad) opens the game's clock
local clock = CreateFrame("Button", nil, foot)
clock:SetSize(110, 24)
clock:SetPoint("BOTTOM", 0, 2)
clock.text = IMF.Text(clock, IMF.FONT_PLAIN, 16, "OUTLINE")
clock.text:SetPoint("CENTER")
clock:RegisterForClicks("AnyUp")
clock:SetScript("OnClick", function()
    local b = Find("TimeManagerClockButton")
    if b and b.Click then b:Click() elseif _G.ToggleTimeManager then _G.ToggleTimeManager() end
end)
X.clock = clock

-- + and -, for the touchpad (the pad zooms with the bindings)
local function ZoomButton(label, dir)
    local b = CreateFrame("Button", nil, foot)
    b:SetSize(24, 22)
    b.text = IMF.Text(b, IMF.FONT_PLAIN, 20, "OUTLINE")
    b.text:SetPoint("CENTER")
    b.text:SetText(label)
    b:RegisterForClicks("AnyUp")
    b:SetScript("OnClick", function() X.Zoom(dir) end)
    return b
end
local zoomIn, zoomOut = ZoomButton("+", 1), ZoomButton("-", -1)
zoomOut:SetPoint("BOTTOMRIGHT", -4, 2)
zoomIn:SetPoint("BOTTOM", zoomOut, "TOP", 0, -2)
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

-- (a piece the game moves back while we hold it: put where we want it again)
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

-- What we put away: the ring and its art, the old zoom buttons, the zone
-- text, the game's clock (ours opens it), the world map button
local CLUTTER = {
    "MinimapBorder", "MinimapBorderTop", "MinimapNorthTag", "MinimapCompassTexture",
    "MinimapZoomIn", "MinimapZoomOut", "Minimap.ZoomIn", "Minimap.ZoomOut", "Minimap.ZoomHitArea",
    "MiniMapWorldMapButton", "MinimapZoneTextButton", "MinimapToggleButton", "TimeManagerClockButton",
    "MinimapCluster.BorderTop", "MinimapCluster.ZoneTextButton", "MinimapCluster.InstanceDifficulty",
    "MinimapBackdrop",
}
X.CLUTTER = CLUTTER

-- The buttons we keep, top to bottom in the column; each role takes the
-- first name that exists (the queue: every one, a Classic client has two)
local ROLES = {
    { key = "tracking", names = { "MiniMapTracking", "MiniMapTrackingFrame", "MinimapCluster.Tracking", "MiniMapTrackingButton" } },
    { key = "calendar", names = { "GameTimeFrame" } },
    { key = "mail", names = { "MiniMapMailFrame", "MinimapCluster.IndicatorFrame.MailFrame", "MinimapCluster.MailFrame" } },
    { key = "queue", all = true, names = { "QueueStatusMinimapButton", "MiniMapLFGFrame", "MiniMapBattlefieldFrame" } },
}
X.ROLES = ROLES

-- The buttons there are, in the column's order
function X.Buttons()
    local list, seen = {}, {}
    for _, role in ipairs(ROLES) do
        for _, name in ipairs(role.names) do
            local f = Find(name)
            if f and not seen[f] and f.SetPoint then
                seen[f] = true
                list[#list + 1] = { frame = f, role = role.key, name = name }
                if not role.all then break end
            end
        end
    end
    return list
end

---------------------------------------------------------------------------
-- The layout
---------------------------------------------------------------------------
local taken = false
local buttons = {}
local oldShape, wheelSet

local function S() return IMF.DB("sextant") end

-- The whole piece's size: the column, the map, the bar over it
function X.Size(s)
    s = s or S()
    local size = math.max(120, math.min(400, s.size or 220))
    local w = size + 2 * EDGE
    if s.buttons then w = w + GAP + (s.buttonSize or 28) end
    local h = size + 2 * EDGE + (s.zone and BAR or 0)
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

-- The column: the buttons shown, each scaled to the same size
local function LayoutColumn(s)
    local size = s.buttonSize or 28
    local y = 0
    for _, b in ipairs(buttons) do
        local f, sv = b.frame, saved[b.frame]
        local w, h = sv and sv.w or 0, sv and sv.h or 0
        local scale = (w > 0 and h > 0) and size / math.max(w, h) or 1
        placing = true
        f:SetParent(column)
        f:SetScale(scale)
        f:ClearAllPoints()
        if f:IsShown() then
            f:SetPoint("TOP", column, "TOP", 0, -y / scale)
            y = y + size + 4
        else
            f:SetPoint("TOP", column, "TOP", 0, 0)
        end
        if f.SetFrameLevel then f:SetFrameLevel(column:GetFrameLevel() + 2) end
        placing = false
    end
end

local watched = {}
local function TakeButtons()
    buttons = X.Buttons()
    for _, b in ipairs(buttons) do
        Save(b.frame)
        Guard(b.frame)
        if not watched[b.frame] and b.frame.HookScript then
            watched[b.frame] = true
            b.frame:HookScript("OnShow", function() if taken and Relayout then Relayout() end end)
            b.frame:HookScript("OnHide", function() if taken and Relayout then Relayout() end end)
        end
    end
end

local function Take()
    if taken then return end
    taken = true
    -- (the buttons first: some live inside the ring that's put away)
    TakeButtons()
    Save(Minimap)
    Guard(Minimap)
    for _, name in ipairs(CLUTTER) do
        local f = Find(name)
        if f and f ~= Minimap then PutAway(f) end
    end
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
end

local function Give()
    if not taken then return end
    taken = false
    for i = #order, 1, -1 do Restore(order[i]) end
    order = {}
    buttons = {}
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

function Relayout()
    if not taken then return end
    local s = S()
    local size = math.max(120, math.min(400, s.size or 220))
    local w, h = X.Size(s)
    holder:SetSize(w, h)
    local left = s.buttons and s.buttonSide ~= "right"
    -- (the map's box: below the bar, beside the column)
    box:ClearAllPoints()
    box:SetSize(size + 2 * EDGE, size + 2 * EDGE)
    box:SetPoint("BOTTOM" .. (left and "RIGHT" or "LEFT"), holder, "BOTTOM" .. (left and "RIGHT" or "LEFT"))
    local round = s.shape == "round"
    local r, g, b = IMF.Color(s.border, "gold")
    for _, e in ipairs(box.edges) do
        e:SetVertexColor(r, g, b, 1)
        e:SetShown(not round)
    end
    box.bg:SetShown(not round)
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
    foot:ClearAllPoints()
    foot:SetPoint("BOTTOMLEFT", Minimap, "BOTTOMLEFT")
    foot:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMRIGHT")
    foot:SetFrameLevel(Num(Minimap:GetFrameLevel(), 1) + 5)
    -- (the zone's bar over it)
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOMLEFT", box, "TOPLEFT")
    bar:SetPoint("BOTTOMRIGHT", box, "TOPRIGHT")
    bar:SetHeight(BAR)
    bar:SetShown(s.zone and true or false)
    bar.rule:SetVertexColor(r, g, b, 1)
    -- (the words)
    local font = IMF.FontFile(s.font)
    IMF.SetFont(bar.text, font, s.zoneSize or 15, "OUTLINE")
    IMF.SetFont(clock.text, font, s.clockSize or 16, "OUTLINE")
    IMF.SetFont(foot.coords, font, s.coordsSize or 13, "OUTLINE")
    clock:SetShown(s.clock and true or false)
    foot.coords:SetShown(s.coords and true or false)
    zoomIn:SetShown(s.zoomButtons and true or false)
    zoomOut:SetShown(s.zoomButtons and true or false)
    foot:SetShown((s.clock or s.coords or s.zoomButtons) and true or false)
    -- (the column)
    column:ClearAllPoints()
    column:SetSize(s.buttonSize or 28, size)
    if left then
        column:SetPoint("TOPRIGHT", box, "TOPLEFT", -GAP, -EDGE)
    else
        column:SetPoint("TOPLEFT", box, "TOPRIGHT", GAP, -EDGE)
    end
    if s.buttons then
        column:Show()
        LayoutColumn(s)
    else
        column:Hide()
        for _, b in ipairs(buttons) do
            placing = true
            b.frame:SetParent(column)
            placing = false
        end
    end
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
-- Updates: the zone on its events, the clock and coordinates a few times a
-- second, the zoom-out
---------------------------------------------------------------------------
local function UpdateZone()
    local s = S()
    if not (taken and s.zone) then return end
    local text = GetMinimapZoneText and GetMinimapZoneText() or GetZoneText and GetZoneText() or ""
    local pvp = GetZonePVPInfo and GetZonePVPInfo()
    local c = X.ZoneColor(pvp)
    bar.text:SetText(text)
    bar.text:SetTextColor(c[1], c[2], c[3])
end
X.UpdateZone = UpdateZone

local lastClock, lastCoords
local function UpdateWords()
    local s = S()
    if s.clock then
        local h, m = X.Now(s.clockMode)
        local t = X.FormatTime(h, m, s.clock24)
        if t ~= lastClock then clock.text:SetText(t) lastClock = t end
    end
    if s.coords then
        local x, y = X.Coords()
        local t = X.FormatCoords(x, y, s.coordsDecimals) or ""
        if t ~= lastCoords then foot.coords:SetText(t) lastCoords = t end
    end
end
X.UpdateWords = UpdateWords

local guard = IMF.Guard("Sextant")
local since = 0
holder:SetScript("OnUpdate", function(_, elapsed)
    since = since + elapsed
    if since < 0.2 then return end
    since = 0
    guard(function()
        UpdateWords()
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
    if event == "PLAYER_ENTERING_WORLD" and taken then Relayout() end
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
    Relayout()
    Nudge()
    holder:SetShown(not hiddenByYou)
    lastClock, lastCoords = nil, nil
    UpdateZone()
    UpdateWords()
    if IMF.Sidebar and IMF.Sidebar.MakeRoom then pcall(IMF.Sidebar.MakeRoom) end
end

-- Show / hide (the binding, /imf sextant): a screen to yourself for a while
function X.Toggle()
    if not taken then return end
    hiddenByYou = not hiddenByYou
    holder:SetShown(not hiddenByYou)
end

function X.Taken() return taken end

IMF.Movable(holder, "sextant", "Minimap")

---------------------------------------------------------------------------
-- /imf sextant [probe]
---------------------------------------------------------------------------
local PROBE_NAMES = {
    "MinimapCluster", "Minimap", "MinimapBackdrop", "MinimapBorder", "MinimapBorderTop",
    "MinimapZoomIn", "MinimapZoomOut", "Minimap.ZoomIn", "Minimap.ZoomOut", "MiniMapWorldMapButton",
    "MinimapZoneTextButton", "MinimapToggleButton", "TimeManagerClockButton", "GameTimeFrame",
    "MiniMapTracking", "MiniMapTrackingFrame", "MiniMapTrackingButton", "MinimapCluster.Tracking",
    "MiniMapMailFrame", "MinimapCluster.IndicatorFrame", "MinimapCluster.IndicatorFrame.MailFrame",
    "QueueStatusMinimapButton", "QueueStatusButton", "MiniMapLFGFrame", "MiniMapBattlefieldFrame",
    "MinimapCluster.BorderTop", "MinimapCluster.ZoneTextButton", "MinimapCompassTexture", "MinimapNorthTag",
}
local PROBE_API = {
    "GetMinimapZoneText", "GetNumTrackingTypes", "GetTrackingInfo", "SetTracking", "GetTrackingTexture",
    "C_Minimap.GetNumTrackingTypes", "C_Minimap.GetTrackingInfo", "C_Minimap.SetTracking",
    "C_Minimap.GetViewRadius", "C_Calendar.GetNumPendingInvites", "HasNewMail", "ToggleTimeManager",
    "Minimap.SetUsingSoftCursor", "Minimap.UpdateMouseoverAtPoint", "C_TooltipInfo.GetMinimapMouseover",
    "Minimap.SetArchBlobRingScalar", "Minimap.SetQuestBlobRingScalar",
}

local function Named(f)
    if not f then return "-" end
    local ok, n = pcall(f.GetName, f)
    return ok and n or "(no name)"
end

-- say(line): where the lines go (chat, else the report: /imf report has it)
function X.Probe(say)
    say = say or IMF.Print
    local have, missing = {}, {}
    for _, name in ipairs(PROBE_NAMES) do
        local f = Find(name)
        if f then
            local parent = f.GetParent and f:GetParent()
            have[#have + 1] = name .. " (in " .. Named(parent) .. ")"
        else
            missing[#missing + 1] = name
        end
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
    local cluster = Find("MinimapCluster")
    if cluster and cluster.GetChildren then
        for _, c in ipairs({ cluster:GetChildren() }) do kids[#kids + 1] = Named(c) end
    end
    say("MinimapCluster holds: " .. (#kids > 0 and table.concat(kids, ", ") or "nothing"))
    local column = {}
    for _, b in ipairs(X.Buttons()) do column[#column + 1] = b.role .. "=" .. b.name end
    say("Column: " .. (#column > 0 and table.concat(column, ", ") or "nothing found"))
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
