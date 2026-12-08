-- The settings: Options > AddOns > Immersed Forever, in the game's own
-- settings window (which the controller already drives). The core's page
-- has the glyph style; each component adds its switches and its own pages.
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


-- The pieces a component builds its pages from
O.Register, O.Checkbox, O.Slider, O.Dropdown = Register, Checkbox, Slider, Dropdown
O.Colors, O.FontList, O.Header, O.Position = Colors, FontList, Header, Position
O.NAME_FORMATS = NAME_FORMATS

function O.Build()
    if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterProxySetting) then
        IMF.Print("this client has no settings window for add-ons; use /imf.")
        return
    end
    local root, rootLayout = Settings.RegisterVerticalLayoutCategory("Immersed Forever")
    O.category = root
    Header(rootLayout, "Immersed Forever " .. IMF.version)
    Dropdown(root, "glyphs", "style", "Controller glyphs", IMF.Glyphs.STYLES,
        "Which button art every component draws. Automatic follows the game, which can read a DualSense on the Deck as Xbox.")
    Header(rootLayout, "/imf unlock: drag pieces with the touchpad. /imf color: any colour. /imf reset all.")
    -- (each component's own settings: its switches here, its pages below)
    for _, c in ipairs(IMF.components) do
        if c.Options then
            local ok, err = pcall(c.Options, root, rootLayout)
            if not ok then IMF.Print(c.title .. " settings: " .. tostring(err)) end
        end
    end
    if #IMF.components == 0 then
        Header(rootLayout, "No component installed yet: add Immersed Forever: Lens for the HUD.")
    end
    Settings.RegisterAddOnCategory(root)
end

