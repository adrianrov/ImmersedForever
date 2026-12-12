-- Get started: the first-run setup. One page of the settings window that
-- walks a new install through what matters, in order, on the pad:
--   1. which components are on (the game's AddOns list, here: a reload
--      applies it)
--   2. the controller glyphs (PlayStation, Xbox, Switch or Automatic)
--   3. Set up for the Deck (the Steam Deck page's button)
--   4. a starting layout: the Deck's screen, or a docked monitor
-- It opens by itself once, the first time a new install logs in (out of a
-- fight), and any time with /imf setup. It only wires up what the other
-- pages already do: every choice here can be changed there later.
local IMF = ImmersedForever

local S = {}
IMF.Setup = S

IMF.RegisterDefaults({ setup = { done = false } })

local CORE_TAB, PAGE = "Immersed Forever", "Get started"

---------------------------------------------------------------------------
-- Components: every ImmersedForever_* addon installed, loaded or not
---------------------------------------------------------------------------
local function API(name) return (C_AddOns and C_AddOns[name]) or _G[name] end

local function Me()
    local ok, n = pcall(UnitName, "player")
    if ok and type(n) == "string" and not IMF.Secret(n) then return n end
end

-- { addon, title, loaded } for each component folder the game lists
function S.Components()
    local list = {}
    local count, info, loaded = API("GetNumAddOns"), API("GetAddOnInfo"), API("IsAddOnLoaded")
    if not (count and info) then return list end
    local ok, n = pcall(count)
    if not ok or type(n) ~= "number" then return list end
    for i = 1, n do
        local okI, name, title = pcall(info, i)
        if okI and type(name) == "string" and name:find("^ImmersedForever_") then
            local okL, on = pcall(loaded or function() return false end, name)
            -- (a loaded component's own words, else its TOC title, else its folder's name)
            local short = name:gsub("^ImmersedForever_", "")
            if type(title) == "string" and not title:find("|") then
                short = title:gsub("^Immersed Forever:%s*", "")
            end
            local notes
            for _, c in ipairs(IMF.components) do
                if c.addon == name then short, notes = c.title or short, c.notes end
            end
            list[#list + 1] = { addon = name, title = short, notes = notes, loaded = okL and on == true }
        end
    end
    table.sort(list, function(a, b) return a.addon < b.addon end)
    return list
end

-- On after the next reload? (the game's enable state for this character)
function S.Enabled(addon)
    local get = API("GetAddOnEnableState")
    if get then
        -- (the 10.2+ order is name, character; older clients: character, name)
        local ok, v = pcall(get, addon, Me())
        if ok and type(v) == "number" then return v > 0 end
        ok, v = pcall(get, Me(), addon)
        if ok and type(v) == "number" then return v > 0 end
    end
    local loaded = API("IsAddOnLoaded")
    local ok, on = pcall(loaded or function() return false end, addon)
    return ok and on == true
end

function S.SetEnabled(addon, on)
    local fn = API(on and "EnableAddOn" or "DisableAddOn")
    if not fn then return false end
    return (pcall(fn, addon, Me()))
end

-- Components switched on or off that wait for a reload
function S.Waiting()
    local n = 0
    for _, c in ipairs(S.Components()) do
        if S.Enabled(c.addon) ~= c.loaded then n = n + 1 end
    end
    return n
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------
local function ScreenWords()
    local stretch = IMF.Layout and IMF.Layout.Stretch and IMF.Layout.Stretch() or 1
    if stretch <= 1.01 then return "This screen: like the Deck's" end
    return ("This screen: %d%% wider"):format(math.floor((stretch - 1) * 100 + 0.5))
end

function S.Finish()
    IMF.DB("setup").done = true
    if IMF.Menu and IMF.Menu.Close then IMF.Menu.Close() end
    IMF.Print("all set. /imf setup brings this page back; double-tap Start for every setting.")
end

function S.Page(root)
    local O = IMF.Options
    local cat, layout = O.Page(root, PAGE)
    O.Header(layout, "Set up Immersed Forever in one pass. Every choice can be changed later.")
    -- 1. components
    local components = S.Components()
    if #components > 0 then
        O.Header(layout, "1. Components: what's on")
        for _, c in ipairs(components) do
            O.Bound(cat, { kind = "check", key = "setup_" .. c.addon, label = c.title,
                tip = (c.notes and (c.notes .. " ") or "") .. "On or off takes effect after a reload (the button below).",
                get = function() return S.Enabled(c.addon) end,
                set = function(v) S.SetEnabled(c.addon, v) end })
        end
        O.Button(cat, layout, "Reload to switch them", "Reload", function()
            if ReloadUI then ReloadUI() end
        end, "The interface reloads (a second or two) with the components picked above.",
            nil, function()
                local n = S.Waiting()
                return n == 0 and "Nothing waiting" or (n == 1 and "1 change waits" or (n .. " changes wait"))
            end)
    end
    -- 2. glyphs
    O.Header(layout, "2. Button art")
    O.Dropdown(cat, "glyphs", "style", "Controller glyphs", IMF.Glyphs.STYLES,
        "Which button art every component draws. On the Deck, Automatic can read a DualSense as Xbox: pick yours to be sure.")
    -- 3. the Deck
    if IMF.Deck and IMF.Deck.Apply then
        O.Header(layout, "3. The game's settings for the Deck")
        O.Button(cat, layout, "Set up for the Deck", "Set up", function() IMF.Deck.Apply() end,
            "UI size Readable, the controller on, soft targeting Always, auto loot. The Steam Deck page lists each, and Put back undoes them.",
            nil, function()
                local n = #IMF.Deck.Pending()
                return n == 0 and "All set" or (n == 1 and "1 to change" or (n .. " to change"))
            end)
    end
    -- 4. layout
    if IMF.Layout and IMF.Layout.Starting then
        O.Header(layout, "4. A starting layout (your settings are kept first: Undo on the Profiles page)")
        O.Button(cat, layout, "Lay out for the Deck's screen", "Deck screen",
            function() IMF.Layout.Starting("deck") end,
            "Every piece where it starts, made for the Deck's 1280 x 800 screen.")
        O.Button(cat, layout, "Lay out for a docked monitor or TV", "Monitor",
            function() IMF.Layout.Starting("monitor") end,
            "Every piece where it starts, spread out to a wider screen so each keeps its distance from the sides. Press it while docked. To keep one layout per screen, see Layout > Each Edit Mode layout keeps its own positions, or Profiles > Switch by themselves.",
            nil, ScreenWords)
        O.Button(cat, layout, "Move the pieces yourself", "Edit layout", O.EditLayout(),
            "The layout editor: drag with the touchpad, or pick with L1 / R1 and nudge with the D-pad.")
    end
    O.Header(layout, "Done")
    O.Button(cat, layout, "Finish", "Finish", S.Finish,
        "Closes this window. /imf setup opens this page again; double-tap Start (or /imf) for every setting.",
        nil, function() return IMF.DB("setup").done and "Done before" or "" end)
    return cat, layout
end

function S.Open()
    return IMF.Menu and IMF.Menu.OpenAt and IMF.Menu.OpenAt(CORE_TAB, PAGE) or false
end

---------------------------------------------------------------------------
-- A new install: the page opens once, a few seconds into the world, out of
-- a fight (an update never opens it: What's new does that)
---------------------------------------------------------------------------
S.pending = false

function S.Check()
    if IMF.newInstall and not IMF.DB("setup").done then S.pending = true end
end
IMF.OnLogin(S.Check)

local events = CreateFrame("Frame")

function S.Announce()
    if not S.pending then return end
    if InCombatLockdown() then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    S.pending = false
    if S.Open() then return end
    IMF.Print("new here? /imf setup walks you through it.")
end

events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(self, event)
    self:UnregisterEvent(event)
    if S.pending then C_Timer.After(event == "PLAYER_ENTERING_WORLD" and 4 or 2, S.Announce) end
end)

IMF.Command({ "setup", "start" }, function() if not S.Open() then IMF.Print("the setup opens out of a fight.") end end,
    "/imf setup - get started: components, button art, the Deck, a starting layout")
