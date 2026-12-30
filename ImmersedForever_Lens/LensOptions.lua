-- Lens's settings: its switches on the main Immersed Forever page, a page
-- per piece below it
local IMF = ImmersedForever
local O = IMF.Options
local Checkbox, Slider, Dropdown = O.Checkbox, O.Slider, O.Dropdown
local Colors, FontList, Header, Position = O.Colors, O.FontList, O.Header, O.Position
local NAME_FORMATS = O.NAME_FORMATS
-- (a page: in the game's window and in the core's own window; an older core
-- has only the game's)
local Page = O.Page or function(root, name) return Settings.RegisterVerticalLayoutSubcategory(root, name) end

function IMF.Lens.Options(root, rootLayout)
    Header(rootLayout, "Lens, the HUD: turn pieces on and off here; each has its own page below.")
    -- (the game's window has this button on the page it shares with the core's)
    if O.Button then
        O.Button(root, rootLayout, "Move the pieces on screen", "Edit layout", O.EditLayout(),
            "Every piece as a box: drag with the touchpad, or pick with L1 / R1 and nudge with the D-pad. Also /imf unlock.", true)
    end
    Checkbox(root, "arrow", "enabled", "Quest arrow", "The gem pointing the way to your focused quest.")
    Checkbox(root, "tracker", "enabled", "Spell tracker", "The game's Cooldown Manager in our look, with alerts. Off: the game's own bar comes back, unless the next switch hides it.")
    Checkbox(root, "tracker", "showBar", "Cooldown manager bar",
        "Off: no cooldown bar on screen, ours or the game's. The spell tracker's alerts still show while it's on.")
    Checkbox(root, "notices", "enabled", "Buff and debuff notices", "A card left of your character for each one you gain.")
    Checkbox(root, "reminders", "enabled", "Buff reminders", "A glowing diamond beside your player frame while a buff of your own is missing.")
    Checkbox(root, "party", "enabled", "Party frames", "Your party in the player frame's look, top left.")
    Checkbox(root, "banners", "enabled", "Banners and notices", "Zone, level up, quest progress and more, in the quest arrow's place.")
    Checkbox(root, "timers", "enabled", "Timer bars", "Breath, fatigue and feign death in the banners' look.")
    Checkbox(root, "compass", "enabled", "Compass", "A strip that turns with you, with your quests and party.")
    Checkbox(root, "cast", "enabled", "Cast bar", "Your casts as a line with the spell's icon in a diamond.")
    Checkbox(root, "plates", "enabled", "Nameplates", "Calm while walking, detailed in a fight.")
    Checkbox(root, "target", "enabled", "Target frame", "Your target's health, power, cast, buffs and debuffs.")
    Checkbox(root, "player", "enabled", "Player and pet frame", "You and your pet in the target frame's look.")
    Checkbox(root, "sidebar", "enabled", "Sidebar", "Your quests and the world tooltip as cards, anywhere on screen.")
    Checkbox(root, "loot", "enabled", "Loot and roll card", "The loot window and group rolls on the pad, beside the sidebar.")
    Checkbox(root, "bar", "enabled", "Gamepad action bar", "The game's gamepad bar in diamonds, centred.")
    Checkbox(root, "general", "hideXPBar", "Hide the game's experience and reputation bars",
        "The player frame shows your experience.")
    Checkbox(root, "general", "softTargetGlyph", "Interact prompt in your glyph style",
        "The button the game floats over what you can interact with, drawn in the glyph style picked above. With Lens's nameplates on, their own prompt takes its place.")
    Dropdown(root, "general", "units", "Distances in", { { "yards", "Yards" }, { "meters", "Metres" } })
    Checkbox(root, "general", "auraTooltips", "Buff tooltips while on the controller",
        "Off: a tooltip popped by the hidden cursor over a buff icon stays hidden. The mouse always shows them.")

    -- Quest arrow
    local cat, layout = Page(root, "Quest arrow")
    Dropdown(cat, "arrow", "colorMode", "Gem colour", {
        { "direction", "By direction (green ahead, red behind)" }, { "fixed", "One colour" } })
    Dropdown(cat, "arrow", "color", "Gem colour (one colour)", Colors("arrow", "color"))
    Dropdown(cat, "arrow", "textColor", "Text colour", Colors("arrow", "textColor"))
    Checkbox(cat, "arrow", "showName", "Show the quest's name")
    Checkbox(cat, "arrow", "showYards", "Show the yards left")
    Checkbox(cat, "arrow", "combatSmall", "Small and plain in a fight", "The words hide and the gem shrinks.")
    Checkbox(cat, "arrow", "withTarget", "Show it while you have a target",
        "Off: the arrow steps out while you have a target, so the target frame can sit in its place.")
    Checkbox(cat, "arrow", "useTracked", "Point at a tracked quest when none is focused")
    Header(layout, "Text")
    Dropdown(cat, "arrow", "font", "Font", FontList)
    Slider(cat, "arrow", "nameSize", "Quest name size", 10, 28, 1)
    Slider(cat, "arrow", "yardsSize", "Yards size", 9, 24, 1)
    Checkbox(cat, "arrow", "background", "Dark band behind the text", "As the sidebar's cards have.")
    Checkbox(cat, "arrow", "flourish", "Flare when the quest is done")
    Position(cat, layout, "arrow")

    -- Spell tracker
    cat, layout = Page(root, "Spell tracker")
    Header(layout, "Shows what you pick in the game's Cooldown Manager (its own settings: which spells, their order). /imf tracker to see the alerts.")
    Checkbox(cat, "tracker", "hideGame", "Hide the game's Cooldown Manager", "Ours takes its place; the game's keeps running unseen, its sounds too.")
    Checkbox(cat, "tracker", "essential", "Essential cooldowns")
    Checkbox(cat, "tracker", "utility", "Utility cooldowns")
    Checkbox(cat, "tracker", "buffs", "Tracked buffs")
    Checkbox(cat, "tracker", "bars", "Tracked bars")
    Slider(cat, "tracker", "size", "Diamond size", 18, 48, 1)
    Slider(cat, "tracker", "barWidth", "Bar width", 120, 360, 10)
    Checkbox(cat, "tracker", "dock", "Over the gamepad bar", "Off: placed on its own (Edit layout, or the sliders).")
    Slider(cat, "tracker", "dockGap", "Space over the bar", 0, 80, 1)
    Position(cat, layout, "tracker")
    Header(layout, "Alerts, right of your character")
    Dropdown(cat, "tracker", "alertStyle", "Cooldown alerts", { { "ready", "When ready again" },
        { "until", "From the cast until ready" }, { "off", "None" } })
    Checkbox(cat, "tracker", "alertEssential", "For Essential cooldowns")
    Checkbox(cat, "tracker", "alertUtility", "For Utility cooldowns")
    Slider(cat, "tracker", "alertMin", "Only cooldowns of at least (seconds)", 0, 120, 1)
    Checkbox(cat, "tracker", "alertBuffs", "When a tracked buff wears off")
    Slider(cat, "tracker", "alertHold", "Seconds each shows", 1, 10, 0.5, nil, 1)
    O.Button(cat, layout, "Move the alerts on screen", "Edit layout", O.EditLayout("alerts"),
        "The layout editor, the alerts picked: drag them with the touchpad, or nudge them with the D-pad.")
    Slider(cat, "alerts", "x", "Alerts: left / right", -800, 800, 5)
    Slider(cat, "alerts", "y", "Alerts: down / up", -500, 500, 5)
    Slider(cat, "alerts", "scale", "Alerts: size", 0.5, 2, 0.05, nil, 2)

    -- Buff and debuff notices
    cat, layout = Page(root, "Buff notices")
    Header(layout, "A card left of your character for each buff or debuff you gain (not in a fight: the game keeps them secret then).")
    Checkbox(cat, "notices", "buffs", "Buffs")
    Checkbox(cat, "notices", "debuffs", "Debuffs")
    Slider(cat, "notices", "minDuration", "Skip ones shorter than (seconds)", 0, 60, 1)
    Slider(cat, "notices", "hold", "Seconds each shows", 2, 12, 0.5, nil, 1)
    Slider(cat, "notices", "maxShown", "Most shown at once", 1, 8, 1,
        "The rest wait their turn and show as one before them goes.")
    Dropdown(cat, "notices", "grow", "Stack", { { "down", "Down (new ones under)" }, { "up", "Up (new ones above)" } })
    Dropdown(cat, "notices", "font", "Title font", FontList)
    Slider(cat, "notices", "titleSize", "Title size", 11, 24, 1)
    Slider(cat, "notices", "textSize", "Text size", 9, 18, 1)
    Position(cat, layout, "notices")

    -- Buff reminders (your class's own)
    cat, layout = Page(root, "Buff reminders")
    Header(layout, "A glowing diamond while one of these is missing, until it's on. Never while mounted, flying or dead. /imf reminders tells what they see.")
    for _, g in ipairs(IMF.Reminders.Mine()) do
        Checkbox(cat, "reminders", g.key, g.name, "Only once you've learned it.")
        if g.target then
            Checkbox(cat, "reminders", "markElite", "Hunter's Mark: elites and bosses only")
        end
    end
    Checkbox(cat, "reminders", "resting", "Also in inns and cities")
    Checkbox(cat, "reminders", "showButton", "Show the button it's on", "When the spell is on the gamepad bar's page you're on.")
    Checkbox(cat, "reminders", "dock", "Beside the player frame", "Off, or moved in Edit layout: it stays where you put it.")
    Position(cat, layout, "reminders")

    -- Party frames
    cat, layout = Page(root, "Party frames")
    Header(layout, "/imf party shows them with you in every place, to arrange them. Changes in a fight wait for its end.")
    Dropdown(cat, "party", "orientation", "Orientation", { { "vertical", "One under another" }, { "horizontal", "In a row" } })
    Dropdown(cat, "party", "growY", "Grow (one under another)", { { "down", "Down" }, { "up", "Up" } })
    Dropdown(cat, "party", "growX", "Grow (in a row)", { { "right", "To the right" }, { "left", "To the left" } })
    Dropdown(cat, "party", "portrait", "Portrait", { { "left", "On the left" }, { "right", "On the right" } })
    Slider(cat, "party", "width", "Width", 90, 300, 5, "The game's party frames are 120 wide.")
    Slider(cat, "party", "spacing", "Space between", 0, 40, 1)
    Checkbox(cat, "party", "showPets", "Their pets", "Smaller, under each member.")
    Checkbox(cat, "party", "showPower", "Power line")
    Checkbox(cat, "party", "healthPercent", "Health percent")
    Checkbox(cat, "party", "healthNumbers", "Health numbers")
    Dropdown(cat, "party", "nameFormat", "Names", NAME_FORMATS)
    Dropdown(cat, "party", "font", "Font", FontList)
    Checkbox(cat, "party", "lowHealth", "Low health warning", "Under 30%: the diamond beats red and the portrait reddens, as yours and your pet's do.")
    Checkbox(cat, "party", "rangeFade", "Fade when out of range")
    Checkbox(cat, "party", "roles", "Role icons")
    Dropdown(cat, "party", "debuffs", "Debuffs beside the frame", { { "dispel", "Ones you can dispel" },
        { "all", "All" }, { "none", "None" } })
    Checkbox(cat, "party", "inRaid", "Keep them in a raid", "Off: in a raid the game's raid frames take over.")
    Checkbox(cat, "party", "targetGlow", "Mark your target", "The member you target gets a gold diamond and a band behind their lines.")
    Dropdown(cat, "party", "targetColor", "Target mark colour", Colors("party", "targetColor"))
    Checkbox(cat, "party", "hideGame", "Hide the game's party frames")
    Checkbox(cat, "party", "padTargeting", "L1 + D-pad targets party members", "Turns on the game's party targeting while the game's party frames are hidden: no cursor box over frames you can't see. Off: the game's setting is put back.")
    Checkbox(cat, "party", "gameMenu", "The game's party menu", "The tab on the screen's left edge in a group (markers, ready check, roles). Off: only the quick menu's party rows.")
    Checkbox(cat, "party", "partyMenu", "Party rows in the quick menu", "In a group, L3 + R3: ready check, a marker on your target, your role, make it a raid, leave.")
    Position(cat, layout, "party")

    -- Banners and notices
    cat, layout = Page(root, "Party tags")
    Header(layout, "To tag someone: target them, open the quick menu (L3 + R3) and pick Your own tag. Only you see it.")
    Checkbox(cat, "tags", "enabled", "Your own tags on party members",
        "A heart, star, moon... over someone in your party, in place of the game's marker, which is huge over the head of whoever wears it. For a tag on each other, both of you need Lens.")
    Slider(cat, "tags", "size", "Size", 16, 96, 2, "It stays this big however far they are, up to about 40 yards. Farther, look for it on the compass.")
    Checkbox(cat, "tags", "compass", "On the compass too", "In place of their dot (and of a raid marker on them).")
    Checkbox(cat, "tags", "friendlyPlates", "Turn on friendly nameplates for them",
        "The tag sits on their nameplate, which the game keeps off for friendly players. On while someone you tagged is in your group, back as it was after, and off in dungeons and raids.")
    Checkbox(cat, "tags", "strangers", "Names of players outside your group",
        "Off: while your tags have turned friendly nameplates on, players who aren't in your group show no name nearby. Needs Lens's nameplates.")

    cat, layout = Page(root, "Banners and notices")
    Header(layout, "In the quest arrow's place, one at a time; the arrow steps out while one shows. /imf banner to see them.")
    Checkbox(cat, "banners", "zones", "Zone names", "Ours in place of the game's zone text.")
    Checkbox(cat, "banners", "subzones", "Subzone names too", "Smaller, as you walk into a town or area.")
    Checkbox(cat, "banners", "levels", "Level up", "With what it gave: health, mana, stats, talent points.")
    Checkbox(cat, "banners", "quests", "Quest progress", "\"Raptor Horn: 3/5\", the rule filling to the count.")
    Checkbox(cat, "banners", "questLog", "Quest accepted and turned in", "Turned in: with its experience and money.")
    Checkbox(cat, "banners", "skills", "Skill ups", "\"Cooking: skill increased to 75\".")
    Checkbox(cat, "banners", "repair", "Gear needs repair", "When your most worn piece gets down to the level below, and again when one breaks.")
    Slider(cat, "banners", "repairAt", "Repair warning at (%)", 5, 50, 5)
    Checkbox(cat, "banners", "bags", "Bags almost full", "When your bags get down to the free slots below, and again when they're full. With Satchel, what it would throw away is named.")
    Slider(cat, "banners", "bagsAt", "Bags warning at (free slots)", 1, 10, 1)
    Checkbox(cat, "banners", "upkeep", "Food and elixirs running out", "Well Fed, an elixir or a flask: ahead of time, and again when it runs out, with how many more you have.")
    Slider(cat, "banners", "upkeepWarn", "Warn ahead (seconds, 0 for never)", 0, 300, 30)
    Slider(cat, "banners", "hold", "Seconds each shows", 1.5, 8, 0.5, nil, 1)
    Dropdown(cat, "banners", "font", "Title font", FontList)
    Slider(cat, "banners", "titleSize", "Title size", 14, 34, 1)
    Slider(cat, "banners", "textSize", "Text size", 9, 20, 1)
    Slider(cat, "banners", "scale", "Scale", 0.5, 2, 0.05, nil, 2)
    Checkbox(cat, "banners", "dock", "In the quest arrow's place",
        "Off: where you put them in Edit layout. Moving them there turns this off.")
    O.Button(cat, layout, "Move the banners on screen", "Edit layout", O.EditLayout("banners"),
        "The layout editor, the banners picked. They share the quest arrow's box until you move them.")
    Header(layout, "The game's error and info line")
    Checkbox(cat, "banners", "copyErrors", "Ours, under the banners",
        "The game's red and yellow line (\"Not enough energy\"...) drawn by us, without the quest progress the banners already show.")
    Slider(cat, "banners", "noticeSize", "Its text size", 10, 24, 1)
    Slider(cat, "banners", "noticeOffset", "How far under the banners", 40, 300, 5)
    Checkbox(cat, "errline", "dock", "Under the banners", "Off: where you put it in Edit layout. Moving it there turns this off.")
    O.Button(cat, layout, "Move the line on screen", "Edit layout", O.EditLayout("errline"))
    Header(layout, "Timer bars (breath, fatigue, feign death)")
    Checkbox(cat, "timers", "hideGame", "Hide the game's timer bars")
    Checkbox(cat, "timers", "flight", "Flight path bar", "Where you're flying and the time left, from the path's length the first time and from your own landing after that.")
    Checkbox(cat, "timers", "dock", "Under the banners", "Off: where you put them in Edit layout. Moving them there turns this off.")
    Slider(cat, "timers", "offset", "How far under the banners", 0, 300, 5)
    O.Button(cat, layout, "Move the timer bars on screen", "Edit layout", O.EditLayout("timers"))
    Slider(cat, "timers", "scale", "Scale", 0.5, 2, 0.05, nil, 2)
    Checkbox(cat, "player", "bubbles", "Bubbles on the player frame under water", "Like the z's of rest, while your breath runs down.")

    -- Compass
    cat, layout = Page(root, "Compass")
    Header(layout, "What it shows")
    Checkbox(cat, "compass", "showOtherQuests", "Other tracked quests")
    Checkbox(cat, "compass", "showParty", "Party members")
    Checkbox(cat, "compass", "showPartyNames", "Party members' names")
    Dropdown(cat, "compass", "nameFormat", "Name format", NAME_FORMATS)
    Checkbox(cat, "compass", "raidMarks", "Raid markers on party members", "A star, skull... set on a party member shows on the compass in place of their dot. The game doesn't tell addons where anything else that's marked is.")
    Checkbox(cat, "compass", "showDistance", "Distances")
    Checkbox(cat, "compass", "hideInCombat", "Hide in a fight")
    Checkbox(cat, "compass", "runes", "Rune marks between the letters")
    Checkbox(cat, "compass", "facingGlow", "Glow when facing your quest")
    Header(layout, "Look")
    Slider(cat, "compass", "width", "Width", 200, 1000, 10)
    Slider(cat, "compass", "fov", "Field of view (degrees)", 90, 360, 15,
        "How much of the circle the strip shows. 180: what's in front of you.")
    Slider(cat, "compass", "bgAlpha", "Background", 0, 1, 0.05, nil, 2)
    Dropdown(cat, "compass", "letterColor", "Letters (N, E, S, W)", Colors("compass", "letterColor"))
    Dropdown(cat, "compass", "tickColor", "Ticks", Colors("compass", "tickColor"))
    Dropdown(cat, "compass", "questColor", "Focused quest", Colors("compass", "questColor"))
    Dropdown(cat, "compass", "otherQuestColor", "Other quests", Colors("compass", "otherQuestColor"))
    Dropdown(cat, "compass", "partyColor", "Party members", Colors("compass", "partyColor", true))
    Position(cat, layout, "compass")

    -- Cast bar
    cat, layout = Page(root, "Cast bar")
    Checkbox(cat, "cast", "matchTarget", "Same width as the target frame",
        "At the same size, the cast bar's line and the target's health line are equally long.")
    Slider(cat, "cast", "width", "Width (when not matched)", 200, 1000, 10)
    Dropdown(cat, "cast", "castColor", "Casts", Colors("cast", "castColor"))
    Dropdown(cat, "cast", "channelColor", "Channels", Colors("cast", "channelColor"))
    Dropdown(cat, "cast", "textColor", "Text", Colors("cast", "textColor"))
    Checkbox(cat, "cast", "showName", "Show the spell's name")
    Checkbox(cat, "cast", "showTimer", "Show the time left", "Out of a fight only: the game hides cast times in one.")
    Checkbox(cat, "cast", "hideGame", "Hide the game's cast bar")
    Position(cat, layout, "cast")

    -- Nameplates
    cat, layout = Page(root, "Nameplates")
    Dropdown(cat, "plates", "combatLook", "Health bars on enemies", {
        { "combat", "In a fight, and on your target" }, { "always", "Always" }, { "never", "Never (names only)" } })
    Checkbox(cat, "plates", "friendlyNpcs", "Friendly NPCs too",
        "Vendors, guards, quest givers: turns on the game's nameplates for them, and Always Show Nameplates. Not in dungeons and raids, where the game keeps them to itself.")
    Header(layout, "Size and place")
    Slider(cat, "plates", "scale", "Size", 0.5, 2, 0.05,
        "Everything on them, words too. On a small screen the words stop shrinking where they'd get hard to read.", 2)
    Slider(cat, "plates", "targetSize", "Your target's size", 1, 2, 0.05, "Against the others: 1.25 is a quarter bigger.", 2)
    Slider(cat, "plates", "width", "Width", 110, 300, 5)
    Slider(cat, "plates", "lift", "Height over the head", -40, 80, 2, "0 is where the game puts its own.")
    Checkbox(cat, "plates", "apart", "Keep plates apart", "Tells the game how tall ours are, for when enemies stand together. Off: as the game's own.")
    Header(layout, "Look")
    Slider(cat, "plates", "backing", "Backing", 0, 1, 0.05, "How dark the panel behind the words is.", 2)
    Dropdown(cat, "plates", "palette", "Colours", {
        { "standard", "Standard" }, { "safe", "Colour-blind safe" } })
    Dropdown(cat, "plates", "font", "Name font", function()
        local list = {}
        for _, f in ipairs(IMF.FONTS) do list[#list + 1] = { f.key, f.name } end
        return list
    end)
    Dropdown(cat, "plates", "nameFormat", "Player names", NAME_FORMATS)
    Checkbox(cat, "plates", "nameColors", "Coloured names", "As the game has them: friends green, neutral yellow, enemies red, someone else's grey. Off: white.")
    Checkbox(cat, "plates", "classColors", "Class colours for players")
    Header(layout, "What they show")
    Checkbox(cat, "plates", "prompt", "Interact button and icon", "Over what your interact button would act on, in your glyph style.")
    Checkbox(cat, "plates", "promptWord", "A word for what it does", "Talk, Shop, Loot, Mine... beside the button.")
    Checkbox(cat, "plates", "healthText", "Health percent")
    Checkbox(cat, "plates", "cast", "Cast bar", "Grey with a shield: you can't interrupt it.")
    Checkbox(cat, "plates", "signs", "Quest and loot icons", "The target frame's own: what a quest wants from it, and how many.")
    Checkbox(cat, "plates", "onYou", "\"!\" on what attacks you")
    Checkbox(cat, "plates", "debuffs", "Debuffs on your target")
    Checkbox(cat, "plates", "othersDebuffs", "Debuffs on the others too")
    Checkbox(cat, "plates", "debuffsMineOnly", "Only my debuffs")
    Checkbox(cat, "plates", "crowd", "Crowd control on enemies", "Stuns, fears, sheep... anyone's, beside the plate with the time left.")
    Checkbox(cat, "plates", "shields", "Damage shields", "A pale strip over the health: how much a shield will take first.")
    Checkbox(cat, "plates", "friendlyBars", "Health bars on friends too")
    Slider(cat, "plates", "markSize", "Raid marker size", 12, 64, 2,
        "The game's star, skull... beside the name of whoever has a nameplate (about 40 yards). It stays this big as they get farther. The one over your own head can't be changed: see Party tags.")

    -- Target frame
    cat, layout = Page(root, "Target frame")
    Dropdown(cat, "target", "showFor", "Show for", { { "all", "Every target" }, { "enemies", "Enemies only" } })
    Checkbox(cat, "target", "hideGame", "Hide the game's target frame", "Only while ours shows.")
    Header(layout, "What it shows")
    Dropdown(cat, "target", "textStyle", "Text", { { "short", "Short (1,240, 62%)" }, { "full", "Full (1,240 / 2,000, 62%)" } },
        "The health's numbers. Mana shows what's left either way (MP 540).")
    Checkbox(cat, "target", "healthNumbers", "Health numbers")
    Checkbox(cat, "target", "healthPercent", "Health percent")
    Checkbox(cat, "target", "showPower", "Mana / rage / energy bar")
    Checkbox(cat, "target", "powerNumbers", "Power numbers")
    Checkbox(cat, "target", "showCast", "Cast bar")
    Checkbox(cat, "target", "showToT", "Who it's targeting")
    Checkbox(cat, "target", "showThreat", "Threat (words and the portrait's rim)")
    Checkbox(cat, "target", "signs", "Quest and loot icons", "Sword: a quest wants it killed. Skull: far above your level. Bag: it drops a quest item, or has loot for you once dead. Lock: taken by someone else, no credit.")
    Checkbox(cat, "target", "signWords", "Counts beside the icons", "How many you have of how many, and the words Loot and Taken.")
    Checkbox(cat, "target", "signPvP", "PvP icon", "Its faction's shield while it's flagged for PvP. With the quest and loot icons.")
    Checkbox(cat, "target", "compactInCombat", "Hide its kind line in a fight", "As Improved Forever's header does.")
    Dropdown(cat, "target", "nameFormat", "Player names", NAME_FORMATS)
    Checkbox(cat, "target", "shimmer", "Shimmer on rares, elites and bosses")
    Header(layout, "Buffs and debuffs")
    Checkbox(cat, "target", "debuffs", "Debuffs")
    Checkbox(cat, "target", "debuffsMineOnly", "Only my debuffs")
    Checkbox(cat, "target", "buffs", "Buffs")
    Slider(cat, "target", "auraSize", "Buff and debuff size", 14, 40, 1)
    Slider(cat, "target", "auraMax", "Most icons per side", 2, 12, 1, "Debuffs left of the portrait, buffs right of it.")
    Header(layout, "Look")
    Dropdown(cat, "target", "plate", "Backing", { { "band", "Band (dark, fading out, gold rules)" },
        { "box", "Box (dark, thin gold edge)" }, { "none", "None" } },
        "A dark plate behind the lines and their words, as the player frame's.")
    Slider(cat, "target", "plateAlpha", "Backing darkness", 0.2, 1, 0.05, nil, 2)
    Slider(cat, "target", "numberSize", "Number size", 9, 20, 1, "Health; power and threat a point smaller.")
    Dropdown(cat, "target", "layout", "Layout", { { "wide", "Wide (words beside the portrait, low)" },
        { "stacked", "Stacked (name and kind under the portrait)" } },
        "Wide keeps the frame short and uses the screen's width.")
    Slider(cat, "target", "width", "Width", 200, 600, 10)
    Slider(cat, "target", "lineHeight", "Health line thickness", 2, 12, 1)
    Dropdown(cat, "target", "font", "Font", function()
        local list = {}
        for _, f in ipairs(IMF.FONTS) do list[#list + 1] = { f.key, f.name } end
        return list
    end)
    Dropdown(cat, "target", "outline", "Outline", { { "", "None (shadow only)" }, { "OUTLINE", "Thin" },
        { "THICKOUTLINE", "Thick" } })
    Slider(cat, "target", "nameSize", "Name size", 10, 24, 1)
    Dropdown(cat, "target", "nameColor", "Name colour", { { "white", "White (easiest to read)" },
        { "tint", "Friend or foe, lightened" } },
        "The health line always shows friend or foe. Lightened: the name does too, in a paler shade that still reads.")
    Position(cat, layout, "target")

    -- Player and pet
    cat, layout = Page(root, "Player and pet")
    Dropdown(cat, "player", "align", "Shape", { { "auto", "Auto (from where it sits)" },
        { "left", "For the left side (portrait at the left)" }, { "center", "For the middle (lines both ways)" },
        { "right", "For the right side (portrait at the right)" } })
    Checkbox(cat, "player", "hideGame", "Hide the game's player and pet frames")
    Checkbox(cat, "player", "castInFrame", "Show your casts on this frame",
        "A cast line over your health, the spell's icon rising from your portrait. The separate cast bar steps aside.")
    Header(layout, "Numbers")
    Dropdown(cat, "player", "textStyle", "Text", { { "full", "Full (HP 814 / 814, XP 450 / 9,000)" },
        { "short", "Short (HP 814  100%, MP 620, XP 5%)" } },
        "Short leaves out the most you can have, the rested and the to-level numbers. The lines still show them.")
    Checkbox(cat, "player", "healthNumbers", "Health numbers")
    Checkbox(cat, "player", "healthPercent", "Health percent")
    Dropdown(cat, "player", "hpPctPos", "Health percent goes", { { "numbers", "Beside the health numbers" },
        { "end", "At the line's far end" } })
    Checkbox(cat, "player", "showPower", "Mana / rage / energy line")
    Checkbox(cat, "player", "powerNumbers", "Power numbers")
    Dropdown(cat, "player", "numberLabels", "Labels on the numbers", { { "none", "None (814 / 814)" },
        { "short", "Short (HP 814 / 814, MP 100 / 100)" }, { "long", "Long (Health 814 / 814, Mana 100 / 100)" } })
    Checkbox(cat, "player", "showXP", "Experience line")
    Dropdown(cat, "player", "xpText", "Experience text", { { "percent", "Percent (XP 5%)" },
        { "numbers", "Numbers (XP 450 / 9,000)" }, { "both", "Both (XP 450 / 9,000 (5%))" } })
    Checkbox(cat, "player", "showRested", "Rested experience",
        "A line under the experience says \"+N rested\" while you have some, and how much of the level that is; the line shows it as a paler stretch after your experience.")
    Dropdown(cat, "player", "restedColor", "Rested colour", (function()
        local list = {}
        for _, c in ipairs(IMF.PlayerFrame.RESTED_COLORS) do list[#list + 1] = { c[1], c[2] } end
        return list
    end)())
    Checkbox(cat, "player", "xpToGo", "Experience left to level", "On the same line: \"N to level\".")
    Header(layout, "Name")
    Checkbox(cat, "player", "showName", "Your name")
    Dropdown(cat, "player", "namePos", "Name position", { { "top", "Over the line" }, { "bottom", "Under the numbers" } })
    Dropdown(cat, "player", "nameFormat", "Name format", NAME_FORMATS)
    Header(layout, "Buffs and debuffs")
    Checkbox(cat, "player", "debuffs", "Your debuffs")
    Checkbox(cat, "player", "buffs", "Your buffs")
    Checkbox(cat, "player", "hideGameAuras", "Hide the game's buffs and debuffs", "So they don't show twice.")
    Slider(cat, "player", "auraSize", "Buff and debuff size", 14, 40, 1)
    Dropdown(cat, "player", "auraSides", "In the middle", { { "buffsLeft", "Buffs left, debuffs right" },
        { "debuffsLeft", "Debuffs left, buffs right" } })
    Dropdown(cat, "player", "auraAt", "At a side of the screen", { { "top", "Over the frame" }, { "bottom", "Under the frame" } })
    Dropdown(cat, "player", "auraOrder", "Nearer the frame", { { "debuffsNear", "Debuffs" }, { "buffsNear", "Buffs" } })
    for _, k in ipairs({ { "buff", "Buffs" }, { "debuff", "Debuffs" } }) do
        Dropdown(cat, "player", k[1] .. "Axis", k[2] .. ": orientation", { { "horizontal", "Horizontal (rows)" },
            { "vertical", "Vertical (columns)" } })
        Dropdown(cat, "player", k[1] .. "GrowX", k[2] .. ": grow sideways", { { "auto", "Away from the portrait" },
            { "toward", "Toward the portrait" }, { "left", "To the left" }, { "right", "To the right" } })
        Dropdown(cat, "player", k[1] .. "GrowY", k[2] .. ": grow up or down", { { "auto", "Away from the frame" },
            { "toward", "Toward the frame" }, { "up", "Up" }, { "down", "Down" } })
    end
    Slider(cat, "player", "auraSpacing", "Space between icons", 0, 12, 1)
    Slider(cat, "player", "auraPerLine", "Icons per line", 2, 16, 1,
        "How many sit side by side before they wrap to the next line.")
    Slider(cat, "player", "auraRows", "Lines", 1, 5, 1,
        "How many lines each of buffs and debuffs may fill; past that they're left out. Open Edit layout to see every place filled.")
    Header(layout, "Flair")
    Checkbox(cat, "player", "showPet", "Your pet")
    Dropdown(cat, "player", "petAt", "Your pet goes", { { "corner", "The bottom-left corner" },
        { "side", "Beside you, on your health line" }, { "below", "Under you" }, { "free", "Where you put it (Edit layout)" } },
        "Nothing of yours moves when it's summoned, wherever it goes.")
    Slider(cat, "player", "petScale", "Your pet's size", 0.6, 2.5, 0.1, "Everything in it, larger or smaller.", 1)
    Slider(cat, "player", "petWidth", "Your pet's width", 140, 420, 10, "Its bars' length.")
    Slider(cat, "player", "petX", "In the corner: from the left edge", 0, 900, 10)
    Slider(cat, "player", "petY", "In the corner: from the bottom edge", 0, 700, 10)
    Checkbox(cat, "player", "heartbeat", "Heartbeat on low health", "A soft red glow pulses behind the portrait under 30% health.")
    Checkbox(cat, "player", "zzz", "Drifting z's while resting")
    Header(layout, "Look")
    Dropdown(cat, "player", "plate", "Backing", { { "band", "Band (dark, fading out, gold rules)" },
        { "box", "Box (dark, thin gold edge)" }, { "none", "None" } },
        "A dark plate behind the lines and their words, so they read over any ground.")
    Slider(cat, "player", "plateAlpha", "Backing darkness", 0.2, 1, 0.05, nil, 2)
    Slider(cat, "player", "numberSize", "Number size", 9, 20, 1, "Health; power and experience a point smaller.")
    Checkbox(cat, "player", "idleFade", "Fade the frame when idle",
        "Nothing on it changes for a while (health, power, experience, buffs, a cast) and nobody targets you, and it fades. The next change brings it back.")
    Checkbox(cat, "player", "idlePress", "Wake on a button press",
        "Any gamepad button brings it back to full, as it does the gamepad bar.")
    Slider(cat, "player", "idleDelay", "Fade after (seconds)", 2, 30, 1)
    Checkbox(cat, "player", "idleCombat", "Never in a fight", "Full while you're in combat; the wait starts when the fight ends.")
    Slider(cat, "player", "idleAlpha", "Faded opacity", 0, 0.9, 0.05, "0 hides it until something changes.", 2)
    Slider(cat, "player", "width", "Width", 160, 600, 10)
    Dropdown(cat, "player", "font", "Font", function()
        local list = {}
        for _, f in ipairs(IMF.FONTS) do list[#list + 1] = { f.key, f.name } end
        return list
    end)
    Position(cat, layout, "player")

    -- Gamepad bar
    cat, layout = Page(root, "Gamepad bar")
    Checkbox(cat, "bar", "dock", "Dock over the player frame",
        "Sits centred right over your frame and follows it. Moving it in Edit layout undocks it.")
    Slider(cat, "bar", "dockGap", "Space over the frame", -40, 60, 1)
    Checkbox(cat, "bar", "hideGame", "Hide the game's gamepad bar", "Ours only shows: the game's still does every press.")
    Header(layout, "Look")
    Slider(cat, "bar", "faceSize", "Face button size", 20, 60, 1)
    Slider(cat, "bar", "dpadSize", "D-pad size", 20, 60, 1, "Same as the face buttons by default.")
    Slider(cat, "bar", "spacing", "Space between buttons", 0, 30, 1)
    Slider(cat, "bar", "glyphSize", "Glyph size", 14, 60, 1, "Each glyph sits just outside its button.")
    Slider(cat, "bar", "iconFit", "Icon size in the diamond", 0.45, 0.9, 0.01,
        "Bigger crops more of the icon's corners; smaller shows more of it.", 2)
    Checkbox(cat, "bar", "emptyGlyphs", "Empty-button art", "The game bar's own art where nothing is bound: the D-pad arrows, the face buttons' letters or shapes.")
    Dropdown(cat, "bar", "pressAnim", "When a button is pressed", { { "shrink", "It shrinks a little" },
        { "grow", "It grows a little" }, { "none", "No movement" } })
    Checkbox(cat, "bar", "pressGlow", "Light the border when pressed")
    Dropdown(cat, "bar", "pressColor", "Pressed border colour", Colors("bar", "pressColor"))
    Checkbox(cat, "bar", "pipsFade", "Fade the page dots", "Shown when the page changes, then gone so the character shows.")
    Slider(cat, "bar", "pipsHold", "Page dots stay for (seconds)", 1, 10, 1)
    Checkbox(cat, "bar", "idleFade", "Fade the bar when idle",
        "No D-pad, face button, bumper or trigger press for a while and the bar fades, so you see more of the world. The next press brings it back.")
    Slider(cat, "bar", "idleDelay", "Fade after (seconds)", 2, 30, 1)
    Checkbox(cat, "bar", "idleCombat", "Never in a fight", "Full while you're in combat; the wait starts when the fight ends.")
    Slider(cat, "bar", "idleAlpha", "Faded opacity", 0, 0.9, 0.05, "0 hides it until you press a button.", 2)
    Checkbox(cat, "bar", "previews", "Preview the other sets", "What L2, L2 + R2 and R2 hold, small, over the bar (the game's own bar shows them).")
    Slider(cat, "bar", "previewSize", "Preview size", 8, 20, 1)
    Checkbox(cat, "bar", "bumpers", "Bumper plates (L1, R1)", "The game bar's target plates over the diamonds' outer corners, lit while held.")
    Checkbox(cat, "bar", "triggers", "Trigger icons (L2, R2)", "Under the diamonds' outer corners, lit while held.")
    Slider(cat, "bar", "gap", "Gap in the middle", 0, 300, 2, "Room between the diamonds, where your cast's icon rises.")
    Checkbox(cat, "bar", "glyphs", "Button glyphs")
    Checkbox(cat, "bar", "cooldownText", "Cooldown time on the icons")
    Checkbox(cat, "bar", "classActions", "Class actions (L1 + L2, R1 + R2)")
    Dropdown(cat, "bar", "petMenu", "Your pet's commands and abilities", { { "bar", "On the bar, a button each" },
        { "wheel", "On the game's wheel" } },
        "L1 + L2 opens your pet's commands, R1 + R2 its abilities (hunters and warlocks). On the bar, the D-pad and face buttons run them; the right stick picks too.")
    Header(layout, "Glyph style: at the top of the main Immersed Forever page")
    Position(cat, layout, "bar")

    -- Sidebar
    cat, layout = Page(root, "Sidebar")
    Header(layout, "How it grows")
    Dropdown(cat, "sidebar", "grow", "Grows", { { "up", "Up (from the bottom)" }, { "down", "Down (from the top)" } })
    Dropdown(cat, "sidebar", "align", "Alignment", { { "right", "Right-aligned (cards and tab hug the right)" },
        { "left", "Left-aligned (cards and tab hug the left)" } })
    Slider(cat, "sidebar", "gap", "Space between cards", 0, 60, 2)
    Dropdown(cat, "sidebar", "tooltipAt", "Tooltip card", { { "top", "At the top of the stack" },
        { "bottom", "At the bottom of the stack" } })
    Header(layout, "Cards (the whole sidebar)")
    Checkbox(cat, "sidebar", "sameWidth", "Every card the same width",
        "The quests and the tooltip as wide as the widest of them, within the minimum and maximum width.")
    Dropdown(cat, "sidebar", "deco", "Icon and accent line", { { "left", "Left of the text" },
        { "right", "Right of the text" }, { "none", "None (text only)" } })
    Slider(cat, "sidebar", "minWidth", "Minimum width", 0, 400, 10, "Every card at least this wide, so the stack lines up.")
    Slider(cat, "sidebar", "maxWidth", "Maximum width", 120, 600, 10, "Lines longer than this wrap or end in \"...\".")
    Dropdown(cat, "sidebar", "overflow", "Long lines", { { "wrap", "Wrap onto the next line" },
        { "ellipsis", "Cut with \"...\"" } })
    Header(layout, "Collapsing")
    Dropdown(cat, "sidebar", "toggleChord", "Controller", function()
        local list = {}
        for _, c in ipairs(IMF.Sidebar.CHORDS) do list[#list + 1] = { c.key, c.name } end
        return list
    end, "How the View button collapses or expands it. A keyboard key: Options > Key Bindings > AddOns.")
    Checkbox(cat, "sidebar", "showTab", "Show the tab to click", "A small tab at the stack's start: click it to collapse or expand.")
    Slider(cat, "sidebar", "tabSize", "Tab text size", 10, 24, 1)
    Checkbox(cat, "sidebar", "tabOnlyCollapsed", "Tab only while collapsed")
    Checkbox(cat, "sidebar", "tooltipWhenCollapsed", "Keep the tooltip while collapsed")
    Checkbox(cat, "sidebar", "collapseInCombat", "Collapse in a fight")
    Header(layout, "Quests")
    Checkbox(cat, "sidebar", "quests", "Show quests")
    Checkbox(cat, "sidebar", "allObjectives", "All objectives of the focused quest", "Off: only the next one.")
    Checkbox(cat, "sidebar", "showDistance", "Yards to the focused quest")
    Dropdown(cat, "sidebar", "order", "Order of the other quests", function()
        local list = {}
        for _, o in ipairs(IMF.Sidebar.ORDERS) do list[#list + 1] = { o.key, o.name } end
        return list
    end, "Top to bottom. The quest the arrow points to always has its own card.")
    Checkbox(cat, "sidebar", "sayOrder", "Say the order over the list", "\"Other quests, nearest first\".")
    Checkbox(cat, "sidebar", "questLevels", "Levels of the other quests", "\"[12]\" before the name, in its difficulty's colour; \"+\" for an elite quest.")
    Slider(cat, "sidebar", "maxLines", "Lines for the other quests", 4, 40, 1)
    Checkbox(cat, "sidebar", "hideGameTracker", "Hide the game's quest tracker")
    Checkbox(cat, "sidebar", "flourish", "Shine when a quest is done")
    Header(layout, "Tooltip")
    Checkbox(cat, "sidebar", "tooltip", "Show the world tooltip here", "The unit or object under the cursor, in place of the game's.")
    Header(layout, "Text")
    local fonts = function()
        local list = {}
        for _, f in ipairs(IMF.FONTS) do list[#list + 1] = { f.key, f.name } end
        return list
    end
    Dropdown(cat, "sidebar", "titleFont", "Title font", fonts)
    Slider(cat, "sidebar", "titleSize", "Title size", 12, 28, 1)
    Dropdown(cat, "sidebar", "textFont", "Text font", fonts)
    Slider(cat, "sidebar", "textSize", "Text size", 9, 20, 1)
    Position(cat, layout, "sidebar")

    -- Loot and roll card
    cat, layout = Page(root, "Loot and rolls")
    Header(layout, "Loot: the D-pad picks, A takes, X takes all, Y leaves the rest. Rolls: A Need, X Greed, Y Pass, B leaves them to the game's frames. In a fight the pad stays the game's: Options > Key Bindings > AddOns has the three as key bindings.")
    Checkbox(cat, "loot", "window", "The loot window", "What a corpse or a chest holds, as the card.")
    Checkbox(cat, "loot", "rolls", "Group loot rolls", "Need, Greed or Pass on the pad, with each roll's time left.")
    Checkbox(cat, "loot", "hideGame", "Hide the game's loot window and roll frames",
        "While the card has the pad. In a fight they come back.")
    Checkbox(cat, "loot", "satchel", "Satchel's upgrade arrow and worth",
        "With Satchel on: a green arrow on an upgrade, and what it's worth (gold: at the auction house; white: to a vendor).")
    Slider(cat, "loot", "rows", "Rows at once", 3, 10, 1)
    Checkbox(cat, "loot", "dock", "Beside the sidebar", "Off: where you put it in Edit layout. Moving it there turns this off.")
    O.Button(cat, layout, "Move the card on screen", "Edit layout", O.EditLayout("loot"))
    Slider(cat, "loot", "scale", "Scale", 0.5, 2, 0.05, nil, 2)

end
