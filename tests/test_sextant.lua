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

T.test("Sextant: it starts in the bottom-right corner, rail and all", function()
    Screen(1280, 800, function()
        local s = { size = 200, zone = true, clock = true, coords = true, buttons = true, buttonSize = 34, scale = 1 }
        local w, h = X.Size(s)
        local rail = X.RailWidth(s)
        T.eq(rail, 48, "a tile turned is as wide as its diagonal")
        T.eq(w, 200 + 4 + 10 + rail, "map, edge, gap, rail")
        T.eq(h, 200 + 4 + 34 + 34, "map, edge, the zone's band, the clock's row")
        X.DefaultPlace(s)
        T.ok(s.placed, "placed")
        T.eq(s.x + w / 2, 640 - 8, "its right edge 8 in from the screen's")
        T.eq(s.y - h / 2, -400 + 8, "its foot 8 up from the screen's")
        s.buttons, s.zone, s.clock, s.coords = false, false, false, false
        w, h = X.Size(s)
        T.eq(w, 204, "no rail")
        T.eq(h, 204, "no band, no row")
    end)
end)

T.test("Sextant: the clock's row is one line, its words shrunk only when they must", function()
    T.ok(X.FootFits(100, 80, 260, 26), "side by side on a wide map")
    T.ok(not X.FootFits(100, 80, 200, 26), "too wide for a narrow one as set")
    T.ok(X.FootFits(100, 0, 140, 0), "the clock alone fits")
    T.eq(X.FootScale(100, 80, 260, 26), 1, "kept at their sizes where they fit")
    local f = X.FootScale(100, 80, 200, 26)
    T.ok(f < 1 and f > 0.8, "a little smaller on a narrow map")
    T.ok(X.FootFits(100 * f, 80 * f, 200, 26 * f), "and then they fit on one line")
    T.eq(X.FootScale(0, 0, 100, 0), 1, "nothing to shrink")
end)

T.test("Sextant: the row is sized from the widest words, not the current ones", function()
    local clock, coords = X.FootSamples({ clock24 = false, coordsDecimals = 1 })
    T.eq(clock, "10:58 PM", "a wide 12-hour time")
    T.eq(coords, "88.8, 88.8", "wide coordinates at one decimal")
    clock, coords = X.FootSamples({ clock24 = true, coordsDecimals = 2 })
    T.eq(clock, "23:58", "a wide 24-hour time")
    T.eq(coords, "88.80, 88.80", "two decimals")
end)

T.test("Sextant: the row runs under the rail only when the rail ends above it", function()
    local s = { size = 220, buttons = true, buttonSize = 34 }
    local rail = X.RailWidth(s)
    T.eq(X.FootUnder(s, 3), 10 + rail, "three tiles end above the row: it takes their width too")
    T.eq(X.FootUnder(s, 5), 0, "five tiles reach the row: it stays under the map")
    s.buttons = false
    T.eq(X.FootUnder(s, 3), 0, "no rail")
end)

T.test("Sextant: a sun by day and a crescent moon by night, our own art", function()
    T.ok(X.SKY.day.tex:find("Media\\Sun$"), "the sun")
    T.ok(X.SKY.night.tex:find("Media\\Moon$"), "the moon")
    T.ok(X.SKY.day.color[1] > X.SKY.day.color[3], "the sun warm")
    T.ok(X.SKY.night.color[3] >= X.SKY.night.color[1], "the moon cool")
end)

T.test("Sextant: day or night by the realm's hour", function()
    T.ok(X.IsDay(6) and X.IsDay(12) and X.IsDay(17), "day from 6 to 18")
    T.ok(not X.IsDay(18) and not X.IsDay(23) and not X.IsDay(0) and not X.IsDay(5), "night otherwise")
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

-- (the game's pieces the rail reads, set for a test, then put back)
local function With(globals, fn)
    local old = {}
    for k, v in pairs(globals) do old[k] = rawget(_G, k) rawset(_G, k, v) end
    local ok, err = pcall(fn)
    for k in pairs(globals) do rawset(_G, k, old[k]) end
    if not ok then error(err, 0) end
end
local HIDDEN = { IsShown = function() return false end }
local function Quiet(extra)
    local g = { QueueStatusButton = HIDDEN, QueueStatusMinimapButton = HIDDEN, MiniMapLFGFrame = HIDDEN,
        MiniMapBattlefieldFrame = HIDDEN, HasNewMail = function() return false end,
        LibStub = false, AddonCompartmentFrame = false,
        C_Minimap = {
            GetNumTrackingTypes = function() return 2 end,
            GetTrackingInfo = function(i)
                if i == 1 then return { name = "Find Herbs", texture = "herb", active = true, type = "spell" } end
                return "Town services", "town", false, "other"
            end,
            SetTracking = function(i, on) rawset(_G, "trackingSet", { i, on }) end,
        } }
    for k, v in pairs(extra or {}) do g[k] = v end
    return g
end

local function Keys()
    local keys = {}
    for _, t in ipairs(X.Rail.Visible()) do keys[#keys + 1] = t.def.key end
    return table.concat(keys, ",")
end

T.test("Sextant: tracking from the game, new API or old", function()
    With(Quiet(), function()
        local list = X.Tracking.List()
        T.eq(#list, 2, "both choices")
        T.eq(list[1].name, "Find Herbs", "a table (new clients)")
        T.ok(list[1].active, "on")
        T.eq(list[2].name, "Town services", "values (old clients)")
        T.ok(not list[2].active, "off")
        T.eq(X.Tracking.Icon(), "herb", "the tile shows what you track")
    end)
end)

T.test("Sextant: the rail shows what's there, mail and queue only when they are", function()
    With(Quiet(), function()
        X.Rail.Update(true)
        T.eq(Keys(), "tracking,calendar", "tracking and the calendar")
    end)
    With(Quiet({ HasNewMail = function() return true end, QueueStatusButton = { IsShown = function() return true end } }), function()
        X.Rail.Update(true)
        T.eq(Keys(), "tracking,calendar,mail,queue", "mail and the queue when they're waiting")
    end)
end)

-- A LibDBIcon with two buttons, and the game's compartment with one of
-- them again and one of its own
local function FakeLDB()
    local function Button(name, label)
        local b = CreateFrame("Button", "LibDBIcon10_" .. name)
        b.dataObject = { label = label, icon = "icon-" .. name }
        return b
    end
    local buttons = { Questie = Button("Questie", "Questie"), Spoken = Button("Spoken", "Spoken Audio") }
    local lib = {
        GetButtonList = function() return { "Spoken", "Questie" } end,
        GetMinimapButton = function(_, name) return buttons[name] end,
        RegisterCallback = function() end,
    }
    return function(_, name) if name == "LibDBIcon-1.0" then return lib end end, buttons
end

T.test("Sextant: every add-on's minimap button in one tray", function()
    local stub, buttons = FakeLDB()
    local comp = { registeredAddons = { { text = "Questie", func = function() end }, { text = "Bagnon", icon = "bag", func = function() end } } }
    With(Quiet({ LibStub = setmetatable({}, { __call = stub }), AddonCompartmentFrame = comp }), function()
        local list = X.Addons.List()
        local labels = {}
        for _, a in ipairs(list) do labels[#labels + 1] = a.label .. ":" .. a.kind end
        T.eq(table.concat(labels, ","), "Bagnon:compartment,Questie:LibDBIcon,Spoken Audio:LibDBIcon",
            "sorted, each once (Questie isn't listed twice)")
        X.Addons.Gather()
        T.ok(X.Saved(buttons.Questie), "its button is off the map, kept to go back")
        X.Rail.Update(true)
        T.eq(Keys(), "tracking,calendar,addons", "the add-ons tile")
        -- (clicking one from the tray: its own OnClick, the mouse button passed on)
        local got
        buttons.Spoken:SetScript("OnClick", function(_, which) got = which end)
        X.Addons.Use(list[3], "RightButton")
        T.eq(got, "RightButton", "X is its right click")
        X.Addons.Back()
    end)
end)

T.test("Sextant: loose minimap buttons by their names", function()
    local function B(name, kind)
        local b = CreateFrame(kind or "Button", name)
        rawset(b, "GetObjectType", function() return kind or "Button" end)
        return b
    end
    T.ok(X.Addons.LooksLoose(B("AtlasLootMinimapButton")), "an add-on's own button")
    T.ok(not X.Addons.LooksLoose(B("LibDBIcon10_Questie")), "LibDBIcon's: listed through LibDBIcon")
    T.ok(not X.Addons.LooksLoose(B("SomeMinimapPin", "Frame")), "a pin isn't a button")
    T.ok(not X.Addons.LooksLoose(B("QuestieFramePool")), "not by its name")
end)

T.test("Sextant: the rail and its lists on the pad", function()
    With(Quiet(), function()
        X.Rail.Update(true)
        local P, L = X.Pad, X.Lists
        rawset(X.holder, "IsShown", function() return true end)
        P.Toggle()
        T.eq(P.mode, "rail", "picking on the rail")
        T.eq(X.Rail.focus, 1, "the first tile")
        P.Press("DOWN")
        T.eq(X.Rail.focus, 2, "down: the next")
        P.Press("DOWN")
        T.eq(X.Rail.focus, 1, "round to the first again")
        P.Press("A")
        T.eq(L.kind, "tracking", "A on tracking opens its list")
        P.Press("DOWN")
        T.eq(L.pick, 2, "down the list")
        P.Press("A")
        T.eq(rawget(_G, "trackingSet")[1], 2, "A turns that one")
        T.eq(rawget(_G, "trackingSet")[2], true, "on")
        P.Press("B")
        T.ok(not L.IsOpen(), "B closes the list")
        T.eq(P.mode, "rail", "back on the rail")
        P.Press("B")
        T.eq(P.mode, nil, "B again lets go")
        T.eq(X.Rail.focus, nil, "nothing lit")
        -- (a list opened by a click: B closes it and lets go)
        L.Open("tracking")
        T.eq(P.mode, "list", "the pad works it too")
        P.Press("B")
        T.eq(P.mode, nil, "let go")
        rawset(X.holder, "IsShown", function() return false end)
        rawset(_G, "trackingSet", nil)
    end)
end)

T.test("Sextant: the bank and the account bank are one tracking choice", function()
    local on = { true, false, true, false, false }
    local names = { "Banker", "Mailbox", "Account banker", "Find Minerals", "Find Minerals" }
    local ids = { 2, 64, 4194304 }
    With(Quiet({
        Enum = { MinimapTrackingFilter = { Banker = 2, Mailbox = 64, AccountBanker = 4194304 } },
        C_Minimap = {
            GetNumTrackingTypes = function() return #names end,
            GetTrackingInfo = function(i) return { name = names[i], active = on[i], type = i > 3 and "spell" or "other" } end,
            GetTrackingFilter = function(i) return { filterID = ids[i] } end,
            SetTracking = function(i, to) on[i] = to end,
        } }), function()
        local L = X.Lists
        L.Open("tracking")
        T.eq(#L.items, 4, "one banker, the mailbox, both spells")
        T.eq(L.items[1].label, "Banker", "the bank's name")
        L.pick = 1
        L.Press("A")
        T.ok(not on[1] and not on[3], "off: both of the game's")
        T.ok(not L.items[1].on, "drawn off")
        on[3] = true
        L.items = L.KINDS.tracking.items()
        T.ok(L.items[1].on, "on when either is")
        L.Press("A")
        T.ok(not on[1] and not on[3], "and off again")
        X.Pad.Stop()
        names[3], ids = "Banker", {}
        T.eq(#X.Tracking.List(), 4, "the same name twice is one, without the game's ids too")
    end)
end)

T.test("Sextant: a click outside a list closes it", function()
    With(Quiet(), function()
        local L, P, A = X.Lists, X.Pad, X.Addons
        local overCard, overTile = false, false
        local tile = CreateFrame("Button")
        rawset(L.card, "IsMouseOver", function() return overCard end)
        rawset(tile, "IsMouseOver", function() return overTile end)
        local function Down(b) W.Fire("GLOBAL_MOUSE_DOWN", b or "LeftButton") end
        L.Open("tracking", tile)
        overCard = true
        Down()
        T.ok(L.IsOpen(), "a click on the card keeps it")
        overCard, overTile = false, true
        Down()
        T.ok(L.IsOpen(), "its tile's own click closes it, not this")
        overTile = false
        Down("MiddleButton")
        T.ok(L.IsOpen(), "left or right only")
        Down()
        T.ok(not L.IsOpen(), "outside: closed")
        T.eq(P.mode, nil, "the pad let go")
        T.ok(not L.card:IsEventRegistered("GLOBAL_MOUSE_DOWN"), "no listening while closed")
        -- (an add-on's menu hanging from its button: its click goes through first)
        local inUse, after, was = A.InUse, nil, C_Timer.After
        A.InUse = function() return true end
        rawset(C_Timer, "After", function(_, fn) after = fn end)
        L.Open("addons", tile)
        Down()
        T.ok(L.IsOpen(), "still there while the button is down")
        W.Fire("GLOBAL_MOUSE_UP", "LeftButton")
        after()
        T.ok(not L.IsOpen(), "closed once the click is done")
        L.Open("addons", tile)
        Down()
        L.Open("tracking", tile)
        W.Fire("GLOBAL_MOUSE_UP", "LeftButton")
        T.ok(L.IsOpen(), "a list that click opened stays")
        A.InUse = inUse
        rawset(C_Timer, "After", was)
        P.Stop()
    end)
end)

-- (the step that runs once at login, run again by hand)
local function Login(s)
    s.v3 = nil
    for _, fn in ipairs(IMF.loginSteps) do pcall(fn) end
end

T.test("Sextant: after the redesign, old default sizes move up, ones you chose stay", function()
    local s = _G.ImmersedForeverDB.sextant
    local keep = {}
    for k, v in pairs(s) do keep[k] = v end
    -- (as 1.15.0 left it: its "done" mark came with the defaults, so nothing moved)
    s.v2, s.zoneSize, s.clockSize, s.coordsSize, s.buttonSize, s.font = true, 15, 18, 13, 28, "friz"
    Login(s)
    T.eq(s.zoneSize, 20, "the old default moves up")
    T.eq(s.clockSize, 18, "one you set stays")
    T.eq(s.coordsSize, 17, "coordinates")
    T.eq(s.buttonSize, 34, "tiles")
    T.eq(s.font, "morpheus", "Morpheus")
    T.ok(s.v3, "once")
    T.eq(s.v2, nil, "the old mark gone")
    T.eq(IMF.DEFAULTS.sextant.v3, nil, "the mark isn't a default (or it would never run)")
    for k in pairs(s) do s[k] = nil end
    for k, v in pairs(keep) do s[k] = v end
end)

T.test("Sextant: a map still where the old one started goes back to the corner", function()
    Screen(1280, 800, function()
        local s = _G.ImmersedForeverDB.sextant
        local keep = {}
        for k, v in pairs(s) do keep[k] = v end
        s.placed, s.size, s.buttons, s.zone, s.scale, s.buttonSize = true, 220, true, true, 1, 28
        s.x, s.y = X.OldPlace(s, 1280, 800, 28)
        Login(s)
        T.ok(not s.placed, "placed again, in the corner, at its new size")
        s.placed, s.x, s.y = true, -300, 100
        Login(s)
        T.ok(s.placed, "one you moved stays where you put it")
        for k in pairs(s) do s[k] = nil end
        for k, v in pairs(keep) do s[k] = v end
    end)
end)

T.test("Sextant: the tiles' icons fill them, a thin edge round", function()
    local side = 34
    local face = side - 3
    local icon = X.Rail.IconSize(side)
    T.ok(icon >= face * 0.9, "the icon as big as the tile's face")
    -- (what shows: the icon's square, its corners cut by the diamond mask)
    local half, reach = icon / 2, icon * X.MASK_REACH / 2
    local cut = math.max(0, 2 * half - reach)
    local shown = icon * icon - 2 * cut * cut
    T.ok(shown >= 0.7 * face * face, "most of the face is picture, not black")
    T.ok(reach <= face * math.sqrt(2) / 2 + 0.5, "never past the face's edge")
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
