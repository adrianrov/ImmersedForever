-- Creel's settings: fishing mode and its buttons on the main page, then
-- what it shows, the calmer screen and sound, and where each piece sits
local IMF = ImmersedForever
local C = IMF.Creel
local O = IMF.Options
local Checkbox, Slider, Dropdown = O.Checkbox, O.Slider, O.Dropdown
local Header, Position = O.Header, O.Position
local Page = O.Page or function(root, name) return Settings.RegisterVerticalLayoutSubcategory(root, name) end

function C.Options(root, rootLayout)
    Header(rootLayout, "Cast Fishing (or pick Fishing in the quick menu, L3 + R3) and Creel takes over: one button casts, the same button hooks the bobber when it splashes, Y puts your best lure on, B stops. Your pole goes in your hands and your weapons come back after.")
    if C.rival then
        Header(rootLayout, C.rival .. " is loaded and runs fishing: Creel steps aside while it is.")
    end
    Checkbox(root, "creel", "enabled", "Creel", "Off: fishing is the game's own again.")
    Dropdown(root, "creel", "castKey", "Cast and hook with", C.KEYS,
        "R2 is the crossbar's right page elsewhere; while fishing it casts. X is the game's own Interact, which hooks the bobber too.")
    Checkbox(root, "creel", "poleSwap", "Put my pole in my hands",
        "Starting from the quick menu or the binding equips the best fishing pole in your bags, and stopping puts back what you held.")
    Checkbox(root, "creel", "weaponsBack", "Weapons back when I fight",
        "Targeting an enemy ends fishing and puts your weapons back. In a fight the cast button puts them back (the game won't let an addon do it by itself there).")
    Checkbox(root, "creel", "autoLoot", "Auto loot while fishing", "No loot window over the water. Your own setting comes back after.")
    Slider(root, "creel", "idleStop", "Stop after no cast for (seconds)", 0, 600, 10, "0: only B, mounting or putting the pole away stops it.")
    Header(rootLayout, "Bind \"Start or stop fishing\" (Keybindings > AddOns > Immersed Forever: Creel), or /imf fish. /imf fish probe says what the game has for fishing, for a bug report.")

    -- What it shows
    local cat, layout = Page(root, "What it shows")
    Header(layout, "The game tells addons nothing when a fish bites: watch the bobber for the splash. These help you find it and keep everything else quiet.")
    Checkbox(cat, "creel", "marker", "Marker over the bobber", "A small gold chevron over your bobber while the line is out. It never covers the bobber itself.")
    Slider(cat, "creel", "markerSize", "Marker size", 0.5, 2.5, 0.1, nil, 1)
    Slider(cat, "creel", "markerY", "Marker height", -40, 80, 2, "Pixels over the bobber's interact sign.")
    Checkbox(cat, "creel", "strip", "Fishing strip", "Your skill, the lure's time and the cast's time on a thin rule over the gamepad bar.")
    Checkbox(cat, "creel", "hint", "What the buttons do", "A line under the strip, with your glyphs.")
    Checkbox(cat, "creelrope", "enabled", "Stringer", "What you caught this session on a short rope beside the minimap.")
    Slider(cat, "creelrope", "rows", "Stringer: most shown", 2, 10, 1, "The rest fold into \"+3 more\".")
    Checkbox(cat, "creelrope", "names", "Stringer: names", "Off: the pictures and counts only, narrower.")
    Slider(cat, "creelrope", "linger", "Stringer stays after you stop (seconds)", 0, 60, 1)
    Checkbox(cat, "creel", "rareBanner", "Banner for a rare catch", "Blue quality or better. Needs Lens.")
    Checkbox(cat, "creel", "lureBanner", "Banner when the lure runs out", "Needs Lens.")
    Checkbox(cat, "creel", "summary", "Banner with the session when you stop", "Caught, casts and time. Needs Lens.")

    -- Calm and sound
    cat, layout = Page(root, "Calmer screen and sound")
    Checkbox(cat, "creel", "calm", "Calmer screen while fishing",
        "Your frame, party, quest cards, spell tracker and Quill's chat step back while you fish. A fight, or stopping, brings them straight back.")
    Slider(cat, "creel", "calmAlpha", "Stepped back to", 0, 0.9, 0.05, "0: out of sight until you stop.", 2)
    Checkbox(cat, "creel", "sound", "Louder splash",
        "While fishing: effects up, music and ambience down, so the bobber's splash stands out. Your volumes come back after (also after a /reload).")
    Slider(cat, "creel", "sfx", "Effects volume", 0, 1, 0.05, nil, 2)
    Slider(cat, "creel", "music", "Music volume", 0, 1, 0.05, nil, 2)
    Slider(cat, "creel", "ambience", "Ambience volume", 0, 1, 0.05, nil, 2)

    -- Where they sit
    cat, layout = Page(root, "Position")
    Checkbox(cat, "creel", "dock", "Strip over the gamepad bar", "Off, or moved in Edit layout: it stays where you put it.")
    Position(cat, layout, "creel")
    Checkbox(cat, "creelrope", "dock", "Stringer beside the minimap", "Beside Sextant's map. Off, or moved in Edit layout: it stays where you put it.")
    Position(cat, layout, "creelrope")
end
