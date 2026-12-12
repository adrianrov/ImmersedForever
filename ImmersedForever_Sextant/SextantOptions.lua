-- Sextant's settings: the map on its main page, then the words on it, its
-- buttons and zoom, and where it sits
local IMF = ImmersedForever
local O = IMF.Options
local Checkbox, Slider, Dropdown = O.Checkbox, O.Slider, O.Dropdown
local Colors, FontList, Header, Position = O.Colors, O.FontList, O.Header, O.Position
local Page = O.Page or function(root, name) return Settings.RegisterVerticalLayoutSubcategory(root, name) end

function IMF.Sextant.Options(root, rootLayout)
    Header(rootLayout, "Sextant is the game's own minimap, made bigger and easier to read on the Deck, in the bottom-right corner.")
    Checkbox(root, "sextant", "enabled", "Sextant",
        "Off: the game's minimap goes back exactly where it was. Also off while another minimap addon (SexyMap, ElvUI's...) runs the minimap.")
    Dropdown(root, "sextant", "shape", "Shape", { { "square", "Square" }, { "round", "Round" } })
    Slider(root, "sextant", "size", "Map size", 140, 320, 10, "The map itself, without the bar or the buttons. Edit layout sizes the whole piece.")
    Dropdown(root, "sextant", "border", "Border colour", Colors("sextant", "border"))

    -- The words: the zone, the clock, the coordinates
    local cat = Page(root, "Zone, clock and coordinates")
    Checkbox(cat, "sextant", "zone", "The zone over the map", "Coloured as the game colours it: green friendly, red hostile, orange contested, blue a sanctuary. Click it for the world map.")
    Slider(cat, "sextant", "zoneSize", "Zone text size", 10, 24, 1)
    Checkbox(cat, "sextant", "clock", "The clock", "At the map's foot. Click it for the game's clock and stopwatch.")
    Dropdown(cat, "sextant", "clockMode", "Time", { { "local", "Your own (the Deck's)" }, { "realm", "The realm's" } })
    Checkbox(cat, "sextant", "clock24", "24-hour clock")
    Slider(cat, "sextant", "clockSize", "Clock size", 10, 26, 1)
    Checkbox(cat, "sextant", "coords", "Your coordinates", "Bottom left. None inside dungeons, where the game hides them.")
    Slider(cat, "sextant", "coordsDecimals", "Decimals", 0, 2, 1)
    Slider(cat, "sextant", "coordsSize", "Coordinates size", 9, 20, 1)
    Dropdown(cat, "sextant", "font", "Font", FontList())

    -- Buttons and zoom
    local layout
    cat, layout = Page(root, "Buttons and zoom")
    Checkbox(cat, "sextant", "buttons", "The game's buttons in a column",
        "Tracking, the calendar, new mail and the queue (dungeon finder, battlegrounds), each shown only when the game shows it.")
    Dropdown(cat, "sextant", "buttonSide", "Column side", { { "left", "Left of the map" }, { "right", "Right of the map" } })
    Slider(cat, "sextant", "buttonSize", "Button size", 20, 40, 2)
    Header(layout, "Zoom with the pad: bind \"Zoom the minimap in / out\" (Options > Keybindings > AddOns > Immersed Forever: Sextant). The game's own Minimap Zoom bindings work too.")
    Checkbox(cat, "sextant", "zoomButtons", "+ and - on the map", "For the touchpad.")
    Checkbox(cat, "sextant", "wheel", "Zoom with the mouse wheel")
    Slider(cat, "sextant", "autoZoomOut", "Zoom back out after (seconds)", 0, 60, 5, "0: stays zoomed in.")
    Header(layout, "/imf sextant shows or hides the map (also a binding). /imf sextant probe lists what the game's minimap has, for a bug report.")

    -- Where it sits
    cat, layout = Page(root, "Position")
    Position(cat, layout, "sextant")
end
