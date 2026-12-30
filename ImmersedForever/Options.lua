-- The settings: Options > AddOns > Immersed Forever, in the game's own
-- settings window (which the controller already drives). The core's page
-- has the glyph style; each component adds its switches and its own pages.
local IMF = ImmersedForever

local O = {}
IMF.Options = O

local VT = Settings and Settings.VarType or {}
local HAS_SETTINGS = Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterProxySetting

---------------------------------------------------------------------------
-- The schema: every control any component adds is also written down here,
-- tab (the core, each component) > page > items, so our own controller
-- window (Menu.lua) shows exactly the same settings as the game's window.
---------------------------------------------------------------------------
O.tabs = {}
local pageOf = {}          -- (a category or a layout object -> its page)
local currentTab
-- (icon: the game's art for its side tab; about: a line on what it's for)
local function NewTab(name, icon, about)
    currentTab = { name = name, icon = icon, about = about, pages = {} }
    O.tabs[#O.tabs + 1] = currentTab
    return currentTab
end
local function NewPage(name, ...)
    local page = { name = name, items = {} }
    currentTab.pages[#currentTab.pages + 1] = page
    for _, key in ipairs({ ... }) do if key ~= nil then pageOf[key] = page end end
    return page
end
local function Record(key, item)
    local page = key ~= nil and pageOf[key]
    if not page then return end
    page.items[#page.items + 1] = item
end
O.Record = Record

-- A page of settings: a subcategory in the game's window, a page in ours
function O.Page(root, name)
    local cat, layout
    if HAS_SETTINGS then
        local ok, c, l = pcall(Settings.RegisterVerticalLayoutSubcategory, root, name)
        if ok then cat, layout = c, l end
    end
    cat = cat or { name = name }
    layout = layout or { layoutOf = name }
    NewPage(name, cat, layout)
    return cat, layout
end

-- A setting bound to IMF.DB(section)[field], every change applied at once
-- (one setting per variable: the game refuses a second; a control added
-- twice shares the first)
local registered = {}
local function Register(cat, section, field, label, default)
    local variable = "ImmersedForever_" .. section .. "_" .. field
    if registered[variable] then return registered[variable] end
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
    if not (ok and type(setting) == "table" and type(setting.GetVariableType) == "function") then
        error("couldn't register " .. variable)
    end
    registered[variable] = setting
    return setting
end

local function Checkbox(cat, section, field, label, tip)
    Record(cat, { kind = "check", section = section, field = field, label = label, tip = tip })
    if not HAS_SETTINGS then return end
    local s = Register(cat, section, field, label, IMF.DEFAULTS[section][field])
    local make = Settings.CreateCheckbox or Settings.CreateCheckBox
    make(cat, s, tip)
end

local function Slider(cat, section, field, label, min, max, step, tip, decimals)
    Record(cat, { kind = "slider", section = section, field = field, label = label, tip = tip,
        min = min, max = max, step = step, decimals = decimals })
    if not HAS_SETTINGS then return end
    local s = Register(cat, section, field, label, IMF.DEFAULTS[section][field])
    local opts = Settings.CreateSliderOptions(min, max, step)
    local fmt = decimals and ("%." .. decimals .. "f") or "%d"
    if MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
        opts:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(v) return fmt:format(v) end)
    end
    Settings.CreateSlider(cat, s, opts, tip)
end

local function Dropdown(cat, section, field, label, choices, tip)
    Record(cat, { kind = "dropdown", section = section, field = field, label = label, tip = tip, choices = choices })
    if not HAS_SETTINGS then return end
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
    return function(cat, section, field, label, ...)
        local ok, err = pcall(fn, cat, section, field, label, ...)
        if not ok and not O.warned then
            O.warned = true
            IMF.Print(("settings (%s.%s): %s"):format(tostring(section), tostring(field), tostring(err)))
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
    Record(layout, { kind = "header", label = text })
    if HAS_SETTINGS and layout and layout.AddInitializer and CreateSettingsListSectionHeaderInitializer then
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(text))
    end
end

-- A control bound to something other than our saved settings (a game
-- setting, as the Steam Deck page's): o = { kind = "check" | "slider" |
-- "dropdown", key, label, tip, get, set, min, max, step, decimals, choices }.
-- Both windows read get() and call set(v); the game's own window keeps its
-- default (what get() said when it was built).
local function Bound(cat, o)
    o.bound = true
    Record(cat, o)
    if not HAS_SETTINGS then return end
    local variable = "ImmersedForever_bound_" .. o.key
    local setting = registered[variable]
    if not setting then
        local current = o.get()
        local vtype = o.kind == "check" and (VT.Boolean or "boolean")
            or o.kind == "slider" and (VT.Number or "number") or (VT.String or "string")
        local default = current
        if default == nil then default = o.kind == "check" and false or o.kind == "slider" and (o.min or 0) or "" end
        local set = function(v) o.set(v) IMF.ApplyAll() end
        local ok, s = pcall(Settings.RegisterProxySetting, cat, variable, vtype, o.label, default, o.get, set)
        if not (ok and type(s) == "table") then
            ok, s = pcall(Settings.RegisterProxySetting, cat, variable, {}, vtype, o.label, default, o.get, set)
        end
        if not (ok and type(s) == "table" and type(s.GetVariableType) == "function") then
            error("couldn't register " .. variable)
        end
        registered[variable], setting = s, s
    end
    if o.kind == "check" then
        local make = Settings.CreateCheckbox or Settings.CreateCheckBox
        make(cat, setting, o.tip)
    elseif o.kind == "slider" then
        local opts = Settings.CreateSliderOptions(o.min, o.max, o.step)
        local fmt = o.decimals and ("%." .. o.decimals .. "f") or "%d"
        if MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
            opts:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(v) return fmt:format(v) end)
        end
        Settings.CreateSlider(cat, setting, opts, o.tip)
    else
        local function Options()
            local c = Settings.CreateControlTextContainer()
            for _, choice in ipairs(type(o.choices) == "function" and o.choices() or o.choices) do
                c:Add(choice[1], choice[2])
            end
            return c:GetData()
        end
        local make = Settings.CreateDropdown or Settings.CreateDropDown
        make(cat, setting, Options, o.tip)
    end
end
do
    local inner = Bound
    Bound = function(cat, o)
        local ok, err = pcall(inner, cat, o)
        if not ok and not O.warned then
            O.warned = true
            IMF.Print(("settings (%s): %s"):format(tostring(o.key), tostring(err)))
        end
    end
end

-- A button: A (or a click) runs fn(); status(), when given, is the words
-- left of it in our window (what it would do now). The game's window shows
-- the button with its tooltip (menuOnly: ours alone).
local function Button(cat, layout, label, text, fn, tip, menuOnly, status)
    Record(cat, { kind = "button", label = label, text = text, run = fn, tip = tip, status = status })
    if menuOnly or not HAS_SETTINGS then return end
    if layout and layout.AddInitializer and CreateSettingsButtonInitializer then
        layout:AddInitializer(CreateSettingsButtonInitializer(label, text, fn, tip, true))
    end
end
Button = (function(fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok and not O.warned then
            O.warned = true
            IMF.Print("settings (button): " .. tostring(err))
        end
    end
end)(Button)

-- A line of text with nothing to change (the What's new page): a row our
-- window can scroll to, its tip the longer words; a header in the game's
local function Note(cat, layout, label, tip)
    Record(cat, { kind = "note", label = label, tip = tip })
    if HAS_SETTINGS and layout and layout.AddInitializer and CreateSettingsListSectionHeaderInitializer then
        pcall(function() layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(label, tip)) end)
    end
end

---------------------------------------------------------------------------
-- Defaults: what a setting is now, what it starts as, and putting it back
-- (a bound control has a default only when it says so: o.default)
---------------------------------------------------------------------------
local CHANGEABLE = { check = true, slider = true, dropdown = true }

function O.Value(item)
    if item.bound then
        local ok, v = pcall(item.get)
        return ok and v or nil
    end
    local v = IMF.DB(item.section)[item.field]
    if v == nil then v = IMF.DEFAULTS[item.section] and IMF.DEFAULTS[item.section][item.field] end
    return v
end

function O.Default(item)
    if not CHANGEABLE[item.kind] then return nil end
    if item.bound then return item.default end
    local d = IMF.DEFAULTS[item.section]
    return d and d[item.field]
end

function O.Changed(item)
    local d = O.Default(item)
    if d == nil then return false end
    local v = O.Value(item)
    if item.kind == "check" then return (v and true or false) ~= (d and true or false) end
    if type(v) == "number" and type(d) == "number" then return math.abs(v - d) > 1e-6 end
    return v ~= d
end

-- Back to its default (true when it was changed)
function O.ResetItem(item)
    if not O.Changed(item) then return false end
    local d = O.Default(item)
    if item.bound then
        local ok, err = pcall(item.set, d)
        if not ok then IMF.Print(tostring(err)) end
    else
        IMF.DB(item.section)[item.field] = d
    end
    IMF.ApplyAll()
    return true
end

-- Any setting on a page not at its default?
function O.PageChanged(page)
    for _, item in ipairs(page.items) do
        if O.Changed(item) then return true end
    end
    return false
end

---------------------------------------------------------------------------
-- Search: every setting of every tab whose words (its name, tip, choices,
-- page and tab) hold all the words typed. A page of its own: a header for
-- each page with a match, then the settings themselves, changed in place.
---------------------------------------------------------------------------
local function Haystack(tab, page, item)
    local parts = { item.label or "", item.tip or "", item.text or "", page.name or "", tab.name or "" }
    if item.kind == "dropdown" then
        local c = item.choices
        if type(c) == "function" then
            local ok, list = pcall(c)
            c = ok and list or nil
        end
        for _, choice in ipairs(type(c) == "table" and c or {}) do parts[#parts + 1] = tostring(choice[2]) end
    end
    -- (colour codes and glyphs out, then lower case)
    return (table.concat(parts, " "):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):lower())
end

function O.Search(query)
    local words = {}
    for w in tostring(query or ""):lower():gmatch("%S+") do words[#words + 1] = w end
    local results = { name = "Search", items = {}, count = 0, search = true }
    if #words == 0 then return results end
    local seen = {}
    for _, tab in ipairs(O.tabs) do
        for _, page in ipairs(tab.pages) do
            local header
            for _, item in ipairs(page.items) do
                if item.kind ~= "header" and item.kind ~= "note" and not seen[item] then
                    local hay = Haystack(tab, page, item)
                    local all = true
                    for _, w in ipairs(words) do
                        if not hay:find(w, 1, true) then all = false break end
                    end
                    if all then
                        seen[item] = true
                        if not header then
                            header = { kind = "header", label = tab.name .. " · " .. page.name }
                            results.items[#results.items + 1] = header
                        end
                        results.items[#results.items + 1] = item
                        results.count = results.count + 1
                    end
                end
            end
        end
    end
    if results.count == 0 then
        results.items[1] = { kind = "header", label = "No setting matches \"" .. tostring(query) .. "\"." }
    end
    return results
end

-- The layout editor, opened from a button (that piece picked)
local function EditLayout(section)
    return function() if IMF.Layout then IMF.Layout.Open(section) end end
end

local function Position(cat, layout, section)
    Header(layout, "Position")
    Button(cat, layout, "Move it on screen", "Edit layout", EditLayout(section),
        "The layout editor, this piece picked: drag it with the touchpad, or nudge it with the D-pad.")
    Slider(cat, section, "x", "Left / right", -1000, 1000, 5, "Pixels from the middle of the screen.")
    Slider(cat, section, "y", "Down / up", -600, 600, 5, "Pixels from the middle of the screen.")
    Slider(cat, section, "scale", "Size", 0.5, 2, 0.05, nil, 2)
end


-- The pieces a component builds its pages from
O.Register, O.Checkbox, O.Slider, O.Dropdown = Register, Checkbox, Slider, Dropdown
O.Colors, O.FontList, O.Header, O.Position = Colors, FontList, Header, Position
O.Bound, O.Button, O.EditLayout, O.Note = Bound, Button, EditLayout, Note
O.NAME_FORMATS = NAME_FORMATS

function O.Build()
    O.tabs = {}
    local root, rootLayout
    if HAS_SETTINGS then
        root, rootLayout = Settings.RegisterVerticalLayoutCategory("Immersed Forever")
    end
    root, rootLayout = root or { name = "Immersed Forever" }, rootLayout or { layoutOf = "root" }
    O.category = root
    -- (the core's tab: its general page, the window's own page)
    NewTab("Immersed Forever", 134063, "What every component shares: layout, profiles, glyphs, the Deck.")   -- (INV_Misc_Gear_01)
    NewPage("General", root, rootLayout)
    Header(rootLayout, "Immersed Forever " .. IMF.version)
    Dropdown(root, "glyphs", "style", "Controller glyphs", IMF.Glyphs.STYLES,
        "Which button art every component draws. Automatic follows the game, which can read a DualSense on the Deck as Xbox.")
    Button(root, rootLayout, "Move the pieces on screen", "Edit layout", EditLayout(),
        "Every piece as a box: drag with the touchpad, or pick with L1 / R1 and nudge with the D-pad. Also /imf unlock.")
    Button(root, rootLayout, "Report a problem", "Report", function()
        if IMF.Menu and IMF.Menu.Close then IMF.Menu.Close() end
        if IMF.ShowReport then IMF.ShowReport() end
    end, "A text to share when something's wrong: what was blocked or broke, every version, the Sextant probe. It's selected to copy, and saved in your SavedVariables folder. Also /imf report.")
    Button(root, rootLayout, "Check for problems", "Check", function()
        if IMF.Menu and IMF.Menu.Close then IMF.Menu.Close() end
        if IMF.Check then IMF.Check.Show() end
    end, "Looks for everything of the game's that Immersed Forever relies on, after a game update say, and lists what's missing, any piece that stopped after an error, and our Lua errors. Also /imf check.")
    Header(rootLayout, "/imf color: any colour. Profiles, export and import: the Profiles page.")
    -- (the first-run setup: components, glyphs, the Deck, a starting layout)
    if IMF.Setup and IMF.Setup.Page then
        local ok, err = pcall(IMF.Setup.Page, root)
        if not ok then IMF.Print("Get started page: " .. tostring(err)) end
    end
    -- (the Steam Deck: the game's own settings for the Deck's screen and pad)
    if IMF.Deck and IMF.Deck.Page then
        local ok, err = pcall(IMF.Deck.Page, root)
        if not ok then IMF.Print("Steam Deck page: " .. tostring(err)) end
    end
    -- (the controller: X shoots the wand, X keeps attacking)
    if IMF.Shoot and IMF.Shoot.Page then
        local ok, err = pcall(IMF.Shoot.Page, root)
        if not ok then IMF.Print("Controller page: " .. tostring(err)) end
    end
    -- (profiles, export and import)
    if IMF.Profiles and IMF.Profiles.Page then
        local ok, err = pcall(IMF.Profiles.Page, root)
        if not ok then IMF.Print("Profiles page: " .. tostring(err)) end
    end
    local lcat, llayout = O.Page(root, "Layout")
    Button(lcat, llayout, "Move the pieces on screen", "Edit layout", EditLayout(),
        "Every piece as a box: drag with the touchpad, or pick with L1 / R1 and nudge with the D-pad. Also /imf unlock.")
    Header(llayout, "The editor")
    Checkbox(lcat, "layout", "grid", "Grid", "Lines from the middle of the screen out (Y in the editor).")
    Slider(lcat, "layout", "gridSize", "Grid spacing", 8, 128, 4)
    Checkbox(lcat, "layout", "snap", "Snap", "A piece let go near a grid line, the screen's middle or another piece's middle lines up with it (X in the editor).")
    Header(llayout, "The game's Edit Mode")
    Checkbox(lcat, "layout", "withEditMode", "Move our pieces in the game's Edit Mode too",
        "Entering Edit Mode (game menu > Edit Mode) shows our boxes beside the game's, on its grid and with its snap.")
    Checkbox(lcat, "layout", "perEditLayout", "Each Edit Mode layout keeps its own positions",
        "Switch layouts in Edit Mode (one for the Deck, one for a monitor) and our pieces move with it. A layout seen for the first time starts from where they are now.")
    local wcat, wlayout = O.Page(root, "Settings window")
    Header(wlayout, "This window: double-tap Start (or /imf) to open it.")
    Dropdown(wcat, "menu", "accent", "Accent colour", Colors("menu", "accent"),
        "The colour of what's picked: the row, the tab, the section, the sliders and ticks.")
    Checkbox(wcat, "menu", "doubleStart", "Double-tap Start to open it", "Out of a fight.")
    Checkbox(wcat, "menu", "whatsNew", "Show what's new after an update",
        "The first time you log in after an update, once out of a fight, this window opens on the What's new page. /imf new opens it any time.")
    Slider(wcat, "menu", "scale", "Window size", 0.7, 1.5, 0.05, nil, 2)
    Header(wlayout, "The quick menu: hide the interface, Edit layout, the minimap, camera speed, profile, report.")
    Dropdown(wcat, "quick", "combo", "Quick menu on", IMF.Quick and IMF.Quick.COMBOS or { { "off", "Off" } },
        "Both sticks pressed together, out of a fight (each also does its own job). Or bind \"Open the quick menu\" (Keybindings > AddOns > Immersed Forever) to a press with a modifier, like L1 + View, or a back button: a binding is ours alone. /imf quick opens it too.")
    -- (gear scoring: shared by Satchel's arrows and Signet's searches)
    local gcat, glayout = O.Page(root, "Gear scoring")
    Header(glayout, "How every component scores gear: Satchel's arrows, Signet's upgrades.")
    Dropdown(gcat, "items", "scoring", "Score by", {
        { "auto", "Stats for your class and talents, else item level" },
        { "stats", "Stats for your class and talents" }, { "ilvl", "Item level" } })
    Slider(gcat, "items", "margin", "Better by at least (%)", 0, 25, 1, "Smaller gains don't count as upgrades.")
    Checkbox(gcat, "items", "armorOnly", "Only your armour type", "Plate for a warrior from 40, cloth for a mage...")
    Checkbox(gcat, "items", "tooltipSpecs", "Each spec's gain in item tooltips",
        "How much better than what you wear, for each of your specs (your Pawn scales when Pawn is installed).")
    -- (sources: which installed addon answers what the components ask)
    local scat, slayout = O.Page(root, "Sources")
    Header(slayout, "What the components ask for, and which installed addon answers. Automatic picks the best one there.")
    Dropdown(scat, "services", "prices", "Auction prices", IMF.ProviderChoices("prices"))
    Dropdown(scat, "tooltipPrices", "show", "Prices in item tooltips", { { "auto", "When Auctionator isn't loaded" },
        { "on", "Always" }, { "off", "Never" } }, "What a vendor pays, and the lowest auction price Signet has seen, for one and for the stack.")
    Checkbox(scat, "tooltipPrices", "window", "Crafting cost and profit in the profession window",
        "Under the picked recipe's reagents: the profit after the auction house's 5% cut, what it costs to make (each reagent at its auction price or what a merchant asks, the cheaper) and what it sells for. The mouse over it lists each reagent.")
    Dropdown(scat, "tooltipPrices", "crafting", "Crafting cost and profit in item tooltips too", { { "off", "Never" },
        { "mine", "For my professions" }, { "all", "For every profession" } },
        "The same sums on a crafted item's tooltip, and on a recipe's for what it teaches.")
    Dropdown(scat, "services", "verdict", "What's junk, what's worth selling", IMF.ProviderChoices("verdict"))
    Header(slayout, "Game data: the game's recipe tables, built in. QuestieDB, when installed, adds quests and where items come from. /imf report for a text to share when something's wrong.")
    -- (what changed in the last updates)
    if IMF.WhatsNew and IMF.WhatsNew.Page then
        local ok, err = pcall(IMF.WhatsNew.Page, root)
        if not ok then IMF.Print("What's new page: " .. tostring(err)) end
    end
    -- (each component's tab: its switches on the main game page and its own
    -- general page here, then its pages)
    for _, c in ipairs(IMF.components) do
        if c.Options then
            NewTab(c.title, c.icon, c.about or c.notes)
            NewPage("General", root, rootLayout)
            local ok, err = pcall(c.Options, root, rootLayout)
            if not ok then IMF.Print(c.title .. " settings: " .. tostring(err)) end
        end
    end
    -- (the core's general page back on the root, for anything added later)
    pageOf[root], pageOf[rootLayout] = O.tabs[1].pages[1], O.tabs[1].pages[1]
    if #IMF.components == 0 then
        Header(rootLayout, "No component installed yet: add Immersed Forever: Lens for the HUD.")
    end
    if HAS_SETTINGS then Settings.RegisterAddOnCategory(root) end
end
