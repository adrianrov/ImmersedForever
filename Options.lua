-- The settings: Options > AddOns > Immersed Forever, in the game's own
-- settings window (which the controller already drives): a page per piece,
-- with switches, sliders (also for placing each piece) and colour lists.
local IMF = ImmersedForever

local O = {}
IMF.Options = O

local VT = Settings and Settings.VarType or {}

-- A setting bound to IMF.DB(section)[field], every change applied at once
local function Register(cat, section, field, label, default)
    local variable = "ImmersedForever_" .. section .. "_" .. field
    local vtype = type(default) == "boolean" and (VT.Boolean or "boolean")
        or type(default) == "number" and (VT.Number or "number") or (VT.String or "string")
    local get = function()
        local v = IMF.DB(section)[field]
        if v == nil then return default end
        return v
    end
    local set = function(v)
        IMF.DB(section)[field] = v
        IMF.ApplyAll()
    end
    -- (the 11.x signature, then the 10.x one)
    local ok, setting = pcall(Settings.RegisterProxySetting, cat, variable, vtype, label, default, get, set)
    if not (ok and type(setting) == "table") then
        ok, setting = pcall(Settings.RegisterProxySetting, cat, variable, {}, vtype, label, default, get, set)
    end
    if not (ok and type(setting) == "table") then error("couldn't register " .. variable) end
    return setting
end

local function Checkbox(cat, section, field, label, tip)
    local s = Register(cat, section, field, label, IMF.DEFAULTS[section][field])
    local make = Settings.CreateCheckbox or Settings.CreateCheckBox
    make(cat, s, tip)
end

local function Slider(cat, section, field, label, min, max, step, tip, decimals)
    local s = Register(cat, section, field, label, IMF.DEFAULTS[section][field])
    local opts = Settings.CreateSliderOptions(min, max, step)
    local fmt = decimals and ("%." .. decimals .. "f") or "%d"
    if MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
        opts:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(v) return fmt:format(v) end)
    end
    Settings.CreateSlider(cat, s, opts, tip)
end

local function Dropdown(cat, section, field, label, choices, tip)
    local s = Register(cat, section, field, label, IMF.DEFAULTS[section][field])
    local function Options()
        local c = Settings.CreateControlTextContainer()
        for _, choice in ipairs(type(choices) == "function" and choices() or choices) do
            c:Add(choice[1], choice[2])
        end
        return c:GetData()
    end
    local make = Settings.CreateDropdown or Settings.CreateDropDown
    make(cat, s, Options, tip)
end

-- A colour list: the presets, "class colour" where asked, and the custom one
-- set with /imf color (shown once it exists)
local function Colors(section, field, withClass)
    return function()
        local list = {}
        if withClass then list[#list + 1] = { "class", "Class colour" } end
        for _, c in ipairs(IMF.COLORS) do list[#list + 1] = { c.key, c.name } end
        local key = section .. "." .. field
        if IMF.DB("custom")[key] then list[#list + 1] = { "custom:" .. key, "Custom (/imf color)" } end
        return list
    end
end

-- (one control that fails to build is said once and skipped, the rest still built)
local function Guarded(fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok and not O.warned then
            O.warned = true
            IMF.Print("settings: " .. tostring(err))
        end
    end
end
Checkbox, Slider, Dropdown = Guarded(Checkbox), Guarded(Slider), Guarded(Dropdown)

local function FontList()
    local list = {}
    for _, f in ipairs(IMF.FONTS) do list[#list + 1] = { f.key, f.name } end
    return list
end
local NAME_FORMATS = { { "first", "First name" }, { "full", "First and last name" },
    { "firstInitial", "First name, last initial (Chata R.)" }, { "initialLast", "First initial, last name (C. Rogfire)" } }

local function Header(layout, text)
    if layout and CreateSettingsListSectionHeaderInitializer then
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(text))
    end
end

local function Position(cat, layout, section)
    Header(layout, "Position (or /imf unlock and drag with the touchpad)")
    Slider(cat, section, "x", "Left / right", -1000, 1000, 5, "Pixels from the middle of the screen.")
    Slider(cat, section, "y", "Down / up", -600, 600, 5, "Pixels from the middle of the screen.")
    Slider(cat, section, "scale", "Size", 0.5, 2, 0.05, nil, 2)
end

function O.Build()
    if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterProxySetting) then
        IMF.Print("this client has no settings window for add-ons; use /imf.")
        return
    end
    local root, rootLayout = Settings.RegisterVerticalLayoutCategory("Immersed Forever")
    O.category = root
    Header(rootLayout, "Turn pieces on and off here; each has its own page below.")
    Checkbox(root, "arrow", "enabled", "Quest arrow", "The gem pointing the way to your focused quest.")
    Checkbox(root, "compass", "enabled", "Compass", "A strip that turns with you, with your quests and party.")
    Checkbox(root, "cast", "enabled", "Cast bar", "Your casts as a line with the spell's icon in a diamond.")
    Checkbox(root, "plates", "enabled", "Nameplates", "Calm while walking, detailed in a fight.")
    Checkbox(root, "target", "enabled", "Target frame", "Your target's health, power, cast, buffs and debuffs.")
    Checkbox(root, "player", "enabled", "Player and pet frame", "You and your pet in the target frame's look.")
    Checkbox(root, "sidebar", "enabled", "Sidebar", "Your quests and the world tooltip as cards, anywhere on screen.")
    Dropdown(root, "glyphs", "style", "Controller glyphs", IMF.Glyphs.STYLES,
        "Which button art this addon draws. Automatic follows the game, which can read a DualSense on the Deck as Xbox.")
    Checkbox(root, "bar", "enabled", "Gamepad action bar", "The game's gamepad bar in diamonds, centred.")
    Checkbox(root, "general", "auraTooltips", "Buff tooltips while on the controller",
        "Off: a tooltip popped by the hidden cursor over a buff icon stays hidden. The mouse always shows them.")
    Header(rootLayout, "/imf unlock: drag pieces with the touchpad. /imf color: any colour. /imf reset all.")

    -- Quest arrow
    local cat, layout = Settings.RegisterVerticalLayoutSubcategory(root, "Quest arrow")
    Dropdown(cat, "arrow", "colorMode", "Gem colour", {
        { "direction", "By direction (green ahead, red behind)" }, { "fixed", "One colour" } })
    Dropdown(cat, "arrow", "color", "Gem colour (one colour)", Colors("arrow", "color"))
    Dropdown(cat, "arrow", "textColor", "Text colour", Colors("arrow", "textColor"))
    Checkbox(cat, "arrow", "showName", "Show the quest's name")
    Checkbox(cat, "arrow", "showYards", "Show the yards left")
    Checkbox(cat, "arrow", "combatSmall", "Small and plain in a fight", "The words hide and the gem shrinks.")
    Checkbox(cat, "arrow", "useTracked", "Point at a tracked quest when none is focused")
    Header(layout, "Text")
    Dropdown(cat, "arrow", "font", "Font", FontList)
    Slider(cat, "arrow", "nameSize", "Quest name size", 10, 28, 1)
    Slider(cat, "arrow", "yardsSize", "Yards size", 9, 24, 1)
    Checkbox(cat, "arrow", "background", "Dark band behind the text", "As the sidebar's cards have.")
    Checkbox(cat, "arrow", "flourish", "Flare when the quest is done")
    Position(cat, layout, "arrow")

    -- Compass
    cat, layout = Settings.RegisterVerticalLayoutSubcategory(root, "Compass")
    Header(layout, "What it shows")
    Checkbox(cat, "compass", "showOtherQuests", "Other tracked quests")
    Checkbox(cat, "compass", "showParty", "Party members")
    Checkbox(cat, "compass", "showPartyNames", "Party members' names")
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
    cat, layout = Settings.RegisterVerticalLayoutSubcategory(root, "Cast bar")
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
    cat, layout = Settings.RegisterVerticalLayoutSubcategory(root, "Nameplates")
    Dropdown(cat, "plates", "combatLook", "Detailed look", {
        { "combat", "In a fight" }, { "always", "Always (on what you can attack)" }, { "never", "Never" } })
    Header(layout, "In the detailed look")
    Checkbox(cat, "plates", "healthText", "Health percent")
    Checkbox(cat, "plates", "power", "Mana / rage / energy")
    Checkbox(cat, "plates", "cast", "Cast bar")
    Checkbox(cat, "plates", "debuffs", "Debuffs")
    Checkbox(cat, "plates", "debuffsMineOnly", "Only my debuffs")
    Checkbox(cat, "plates", "buffs", "Buffs")
    Header(layout, "Look")
    Dropdown(cat, "plates", "font", "Name font", function()
        local list = {}
        for _, f in ipairs(IMF.FONTS) do list[#list + 1] = { f.key, f.name } end
        return list
    end)
    Dropdown(cat, "plates", "outline", "Name outline", {
        { "", "None (shadow only)" }, { "OUTLINE", "Thin" }, { "THICKOUTLINE", "Thick" } })
    Slider(cat, "plates", "width", "Width", 80, 250, 5)
    Slider(cat, "plates", "scale", "Size", 0.5, 2, 0.05, nil, 2)
    Slider(cat, "plates", "nameSize", "Name size", 8, 24, 1)
    Checkbox(cat, "plates", "classColors", "Class colours for players")
    Checkbox(cat, "plates", "friendlyBars", "Health line on friendly NPCs too")

    -- Target frame
    cat, layout = Settings.RegisterVerticalLayoutSubcategory(root, "Target frame")
    Dropdown(cat, "target", "showFor", "Show for", { { "all", "Every target" }, { "enemies", "Enemies only" } })
    Checkbox(cat, "target", "hideGame", "Hide the game's target frame", "Only while ours shows.")
    Header(layout, "What it shows")
    Checkbox(cat, "target", "healthNumbers", "Health numbers")
    Checkbox(cat, "target", "healthPercent", "Health percent")
    Checkbox(cat, "target", "showPower", "Mana / rage / energy bar")
    Checkbox(cat, "target", "powerNumbers", "Power numbers")
    Checkbox(cat, "target", "showCast", "Cast bar")
    Checkbox(cat, "target", "showToT", "Who it's targeting")
    Checkbox(cat, "target", "showThreat", "Threat (words and the portrait's rim)")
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
    Position(cat, layout, "target")

    -- Player and pet
    cat, layout = Settings.RegisterVerticalLayoutSubcategory(root, "Player and pet")
    Dropdown(cat, "player", "align", "Shape", { { "auto", "Auto (from where it sits)" },
        { "left", "For the left side (portrait at the left)" }, { "center", "For the middle (lines both ways)" },
        { "right", "For the right side (portrait at the right)" } })
    Checkbox(cat, "player", "hideGame", "Hide the game's player and pet frames")
    Checkbox(cat, "player", "castInFrame", "Show your casts on this frame",
        "A cast line over your health, the spell's icon rising from your portrait. The separate cast bar steps aside.")
    Header(layout, "Numbers")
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
    Checkbox(cat, "player", "showRested", "Rested experience", "Adds \"+N rested\" while you have some.")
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
    Dropdown(cat, "player", "auraAxis", "Orientation", { { "horizontal", "Horizontal (rows)" },
        { "vertical", "Vertical (columns)" } })
    Dropdown(cat, "player", "auraGrowX", "Grow sideways", { { "auto", "Auto (away from the portrait)" },
        { "left", "To the left" }, { "right", "To the right" } })
    Dropdown(cat, "player", "auraGrowY", "Grow up or down", { { "auto", "Auto (away from the frame)" },
        { "up", "Up" }, { "down", "Down" } })
    Slider(cat, "player", "auraSpacing", "Space between icons", 0, 12, 1)
    Slider(cat, "player", "auraPerLine", "Icons per line", 2, 16, 1)
    Slider(cat, "player", "auraMax", "Most icons", 2, 32, 1)
    Header(layout, "Flair")
    Checkbox(cat, "player", "showPet", "Your pet")
    Checkbox(cat, "player", "heartbeat", "Heartbeat on low health", "The portrait's rim beats red under 30% health.")
    Checkbox(cat, "player", "zzz", "Drifting z's while resting")
    Header(layout, "Look")
    Slider(cat, "player", "width", "Width", 160, 600, 10)
    Dropdown(cat, "player", "font", "Font", function()
        local list = {}
        for _, f in ipairs(IMF.FONTS) do list[#list + 1] = { f.key, f.name } end
        return list
    end)
    Position(cat, layout, "player")

    -- Gamepad bar
    cat, layout = Settings.RegisterVerticalLayoutSubcategory(root, "Gamepad bar")
    Checkbox(cat, "bar", "dock", "Dock over the player frame",
        "Sits centred right over your frame and follows it. Dragging it with /imf unlock undocks it.")
    Slider(cat, "bar", "dockGap", "Space over the frame", -40, 60, 1)
    Checkbox(cat, "bar", "hideGame", "Hide the game's gamepad bar", "Ours only shows: the game's still does every press.")
    Header(layout, "Look")
    Slider(cat, "bar", "faceSize", "Face button size", 20, 60, 1)
    Slider(cat, "bar", "dpadSize", "D-pad size", 20, 60, 1, "Same as the face buttons by default.")
    Slider(cat, "bar", "spacing", "Space between buttons", 0, 30, 1)
    Slider(cat, "bar", "glyphSize", "Glyph size", 14, 60, 1, "Each glyph sits just outside its button.")
    Slider(cat, "bar", "iconFit", "Icon size in the diamond", 0.45, 0.9, 0.01,
        "Bigger crops more of the icon's corners; smaller shows more of it.", 2)
    Checkbox(cat, "bar", "emptyGlyphs", "Glyph inside empty buttons", "Like the game's bar: a faint glyph where nothing is bound.")
    Checkbox(cat, "bar", "triggers", "Trigger icons (L2, R2)", "In the diamonds' inner corners, lit while held.")
    Slider(cat, "bar", "gap", "Gap in the middle", 0, 300, 2, "Room between the diamonds, where your cast's icon rises.")
    Checkbox(cat, "bar", "glyphs", "Button glyphs")
    Checkbox(cat, "bar", "cooldownText", "Cooldown time on the icons")
    Checkbox(cat, "bar", "classActions", "Class actions (L1 + L2, R1 + R2)")
    Header(layout, "Glyph style: on the main Immersed Forever page")
    Position(cat, layout, "bar")

    -- Sidebar
    cat, layout = Settings.RegisterVerticalLayoutSubcategory(root, "Sidebar")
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
    Checkbox(cat, "sidebar", "tabOnlyCollapsed", "Tab only while collapsed")
    Checkbox(cat, "sidebar", "tooltipWhenCollapsed", "Keep the tooltip while collapsed")
    Checkbox(cat, "sidebar", "collapseInCombat", "Collapse in a fight")
    Header(layout, "Quests")
    Checkbox(cat, "sidebar", "quests", "Show quests")
    Checkbox(cat, "sidebar", "allObjectives", "All objectives of the focused quest", "Off: only the next one.")
    Checkbox(cat, "sidebar", "showDistance", "Yards to the focused quest")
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

    Settings.RegisterAddOnCategory(root)
end
