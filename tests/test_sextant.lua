-- Sextant: the clock and coordinates' words, the corner it starts in, zoom
-- and the zoom-out, stepping aside for another minimap addon, giving the
-- game's minimap back, and Lens's sidebar making room over it
local T = ...
local IMF = T.IMF
local W = T.W
local X = IMF.Sextant
local M = IMF.SextantMap

local function Screen(w, h, fn)
    local gw, gh = rawget(UIParent, "GetWidth"), rawget(UIParent, "GetHeight")
    rawset(UIParent, "GetWidth", function() return w end)
    rawset(UIParent, "GetHeight", function() return h end)
    local ok, err = pcall(fn)
    rawset(UIParent, "GetWidth", gw)
    rawset(UIParent, "GetHeight", gh)
    if not ok then error(err, 0) end
end

-- A minimap that keeps its zoom
local function FakeMap(fn)
    local old = rawget(_G, "Minimap")
    local map = setmetatable({ zoom = 0, levels = 6 }, { __index = old })
    map.GetZoom = function(self) return self.zoom end
    map.GetZoomLevels = function(self) return self.levels end
    map.SetZoom = function(self, z) self.zoom = z end
    rawset(_G, "Minimap", map)
    local ok, err = pcall(fn, map)
    rawset(_G, "Minimap", old)
    if not ok then error(err, 0) end
end

T.test("Sextant: the clock, 12 and 24 hours", function()
    T.eq(X.FormatTime(8, 45, false), "8:45 AM", "morning")
    T.eq(X.FormatTime(20, 45, false), "8:45 PM", "evening")
    T.eq(X.FormatTime(12, 0, false), "12:00 PM", "noon")
    T.eq(X.FormatTime(0, 5, false), "12:05 AM", "just after midnight")
    T.eq(X.FormatTime(20, 5, true), "20:05", "24 hours")
    T.eq(X.FormatTime(7, 5, true), "07:05", "24 hours, morning")
end)

T.test("Sextant: coordinates, none where the game hides them", function()
    T.eq(X.FormatCoords(0.452, 0.618, 1), "45.2, 61.8", "one decimal")
    T.eq(X.FormatCoords(0.452, 0.618, 0), "45, 62", "none")
    T.eq(X.FormatCoords(0.4523, 0.6181, 2), "45.23, 61.81", "two")
    T.eq(X.FormatCoords(0, 0, 1), nil, "0, 0 is no position")
    T.eq(X.FormatCoords(nil, nil, 1), nil, "no position")
end)

T.test("Sextant: the zone's colour by its PvP status", function()
    local g = X.ZoneColor("friendly")
    T.ok(g[2] > g[1], "friendly is green")
    local r = X.ZoneColor("hostile")
    T.ok(r[1] > r[2], "hostile is red")
    local d = X.ZoneColor(nil)
    T.eq(d[1], 1, "no status: the game's gold")
end)

T.test("Sextant: it starts in the bottom-right corner, column and all", function()
    Screen(1280, 800, function()
        local s = { size = 200, zone = true, buttons = true, buttonSize = 28, scale = 1 }
        local w, h = X.Size(s)
        T.eq(w, 200 + 4 + 6 + 28, "map, border, gap, column")
        T.eq(h, 200 + 4 + 24, "map, border, the zone's bar")
        X.DefaultPlace(s)
        T.ok(s.placed, "placed")
        T.eq(s.x + w / 2, 640 - 8, "its right edge 8 in from the screen's")
        T.eq(s.y - h / 2, -400 + 8, "its foot 8 up from the screen's")
        s.buttons, s.zone = false, false
        w, h = X.Size(s)
        T.eq(w, 204, "no column")
        T.eq(h, 204, "no bar")
    end)
end)

T.test("Sextant: zoom stays within the game's levels", function()
    FakeMap(function(map)
        T.eq(X.Zoom(1), 1, "in one")
        map.zoom = 5
        T.eq(X.Zoom(1), 5, "no further than the last level")
        map.zoom = 0
        T.eq(X.Zoom(-1), 0, "no further out than all the way")
    end)
end)

T.test("Sextant: back out after the wait, not before", function()
    local s = IMF.DB("sextant")
    local wait = s.autoZoomOut
    s.autoZoomOut = 10
    FakeMap(function(map)
        T.ok(X.Taken(), "Sextant has the map")
        X.Zoom(1)
        X.Zoom(1)
        T.eq(X.ZoomOutDue(W.now), 10, "ten seconds to go")
        T.ok(X.ZoomOutDue(W.now + 11) < 0, "due once they've passed")
        map.zoom = 0
        T.eq(X.ZoomOutDue(W.now + 11), nil, "nothing to do all the way out")
        map.zoom = 2
        s.autoZoomOut = 0
        T.eq(X.ZoomOutDue(W.now + 11), nil, "0: stays zoomed in")
    end)
    s.autoZoomOut = wait
end)

T.test("Sextant: off gives the game's minimap back, on takes it again", function()
    local s = IMF.DB("sextant")
    T.ok(X.Taken(), "on by default")
    local shape = rawget(_G, "GetMinimapShape")
    T.eq(type(shape), "function", "tells LibDBIcon the shape")
    T.eq(shape(), "SQUARE", "square by default")
    s.enabled = false
    M.Apply()
    T.ok(not X.Taken(), "given back")
    T.eq(rawget(_G, "GetMinimapShape"), nil, "the shape question left to the game again")
    s.enabled = true
    M.Apply()
    T.ok(X.Taken(), "taken again")
end)

T.test("Sextant: steps aside for another minimap addon", function()
    local addons = _G.C_AddOns
    local loaded = addons.IsAddOnLoaded
    addons.IsAddOnLoaded = function(name) return name == "SexyMap" end
    T.eq(X.Rival(), "SexyMap", "SexyMap seen")
    M.Apply()
    T.ok(not X.Taken(), "the game's minimap left to SexyMap")
    addons.IsAddOnLoaded = function(name) return name == "ElvUI" end
    rawset(_G, "ElvUI", { { private = { general = { minimap = { enable = false } } } } })
    T.eq(X.Rival(), nil, "ElvUI with its minimap off isn't one")
    rawset(_G, "ElvUI", nil)
    addons.IsAddOnLoaded = loaded
    M.Apply()
    T.ok(X.Taken(), "taken once it's gone")
end)

T.test("Sextant: the column keeps the game's order", function()
    local roles = {}
    for _, b in ipairs(X.Buttons()) do roles[#roles + 1] = b.role end
    T.eq(roles[1], "tracking", "tracking first")
    T.eq(roles[2], "calendar", "then the calendar")
    T.eq(roles[3], "mail", "then mail")
    T.eq(roles[4], "queue", "then the queue")
end)

T.test("Sextant: a box in the layout editor, a section in profiles", function()
    local found
    for _, m in ipairs(IMF.movers) do if m.section == "sextant" then found = m end end
    T.ok(found, "the minimap has a box")
    local listed = false
    for _, k in ipairs(IMF.Profiles.Sections()) do if k == "sextant" then listed = true end end
    T.ok(listed, "profiles and export carry its settings")
end)

T.test("Sextant: Lens's sidebar moves up over the map, unless you moved it", function()
    Screen(1280, 800, function()
        local s, sb = IMF.DB("sextant"), IMF.DB("sidebar")
        local keep = { s.x, s.y, s.placed, sb.x, sb.y, sb.placed }
        s.placed = false
        M.Apply()
        -- (the sidebar where it used to start: the corner, 200 up)
        sb.placed, sb.x, sb.y = true, math.floor(640 - 40 - 50), math.floor(-400 + 200)
        IMF.Sidebar.MakeRoom()
        T.eq(sb.y, math.floor(-400 + X.Top() + 30), "over the map")
        T.ok(X.Top() > 200, "the map reaches past where it was")
        sb.x, sb.y = 100, 100
        IMF.Sidebar.MakeRoom()
        T.eq(sb.y, 100, "one you moved stays")
        s.x, s.y, s.placed, sb.x, sb.y, sb.placed = keep[1], keep[2], keep[3], keep[4], keep[5], keep[6]
    end)
end)
