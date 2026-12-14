-- Sextant's settings: the map on its main page, then the words round it,
-- the rail and zoom, and where it sits
local IMF = ImmersedForever
local O = IMF.Options
local Checkbox, Slider, Dropdown = O.Checkbox, O.Slider, O.Dropdown
local Colors, FontList, Header, Position = O.Colors, O.FontList, O.Header, O.Position
local Page = O.Page or function(root, name) return Settings.RegisterVerticalLayoutSubcategory(root, name) end

function IMF.Sextant.Options(root, rootLayout)
    Header(rootLayout, "Sextant is the game's own minimap, bigger and easier to read on the Deck, in the bottom-right corner.")
    Checkbox(root, "sextant", "enabled", "Sextant",
        "Off: the game's minimap goes back exactly where it was. Also off while another minimap addon (SexyMap, ElvUI's...) runs the minimap.")
    Dropdown(root, "sextant", "shape", "Shape", { { "square", "Square" }, { "round", "Round" } })
    Slider(root, "sextant", "size", "Map size", 140, 320, 10, "The map itself, without the zone, the clock or the rail. Edit layout sizes the whole piece.")
    Dropdown(root, "sextant", "border", "Edge colour", Colors("sextant", "border"),
        "The map's edge, the rule under the zone and its diamonds.")

    -- The words: the zone, the clock, the coordinates
    local cat = Page(root, "Zone, clock and coordinates")
    Checkbox(cat, "sextant", "zone", "The zone over the map", "Coloured as the game colours it: green friendly, red hostile, orange contested, blue a sanctuary. Click it for the world map.")
    Slider(cat, "sextant", "zoneSize", "Zone text size", 12, 30, 1)
    Dropdown(cat, "sextant", "font", "Zone and clock font", FontList())
    Checkbox(cat, "sextant", "clock", "The clock", "Under the map. Click it for the game's clock and stopwatch.")
    Dropdown(cat, "sextant", "clockMode", "Time", { { "local", "Your own (the Deck's)" }, { "realm", "The realm's" } })
    Checkbox(cat, "sextant", "clock24", "24-hour clock", "On: 15:45. Off: the 12-hour clock, 3:45 PM.")
    Slider(cat, "sextant", "clockSize", "Clock size", 14, 36, 1)
    Checkbox(cat, "sextant", "dayNight", "Day or night beside the clock", "A sun or a moon, from the realm's time (the sky's).")
    Checkbox(cat, "sextant", "coords", "Your coordinates", "On the left of the row under the map, the clock on the right. None inside dungeons, where the game hides them.")
    Slider(cat, "sextant", "coordsDecimals", "Decimals", 0, 2, 1)
    Slider(cat, "sextant", "coordsSize", "Coordinates size", 11, 26, 1)
    Dropdown(cat, "sextant", "textFont", "Coordinates font", FontList())

    -- The rail and zoom
    local layout
    cat, layout = Page(root, "Rail and zoom")
    Header(layout, "The rail: diamond tiles beside the map for tracking, the calendar, new mail, the queue and every add-on's minimap button. Each shows only when there's something there.")
    Checkbox(cat, "sextant", "buttons", "The rail", "Off: no tiles. The game's own minimap buttons stay put away either way.")
    Dropdown(cat, "sextant", "buttonSide", "Rail side", { { "left", "Left of the map" }, { "right", "Right of the map" } })
    Slider(cat, "sextant", "buttonSize", "Tile size", 24, 48, 2)
    Checkbox(cat, "sextant", "tray", "Add-ons tile",
        "Every add-on's minimap button in one list (A opens, X its options), and none round the map.")
    Slider(cat, "sextant", "listSize", "List text size", 13, 24, 1, "The Tracking and Add-ons lists.")
    Header(layout, "On the pad: bind \"Pick on the minimap's rail\" (Options > Keybindings > AddOns > Immersed Forever: Sextant). Then up / down pick a tile, A opens it, X right-clicks, left / right zoom, B lets go.")
    Header(layout, "Zoom: bind \"Zoom the minimap in / out\" there too; the game's own Minimap Zoom bindings work as well.")
    Checkbox(cat, "sextant", "zoomButtons", "+ and - on the map", "For the touchpad.")
    Checkbox(cat, "sextant", "wheel", "Zoom with the mouse wheel")
    Slider(cat, "sextant", "autoZoomOut", "Zoom back out after (seconds)", 0, 60, 5, "0: stays zoomed in.")
    Header(layout, "/imf sextant shows or hides the map (also a binding). /imf sextant probe lists what the game's minimap has, for a bug report.")

    -- Where it sits
    cat, layout = Page(root, "Position")
    Position(cat, layout, "sextant")
end
