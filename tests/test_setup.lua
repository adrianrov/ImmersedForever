-- Get started (first-run setup), starting layouts, profiles that switch by
-- themselves, the quick menu and the report's parts
local T = ...
local IMF, W = T.IMF, T.W
local db = _G.ImmersedForeverDB

local function Quiet(fn)
    local saved = IMF.Print
    IMF.Print = function() end
    local ok, err = pcall(fn)
    IMF.Print = saved
    if not ok then error(err, 2) end
end

local function FindPage(tabName, pageName)
    for _, t in ipairs(IMF.Options.tabs) do
        if t.name == tabName then
            for _, p in ipairs(t.pages) do if p.name == pageName then return p end end
        end
    end
end

---------------------------------------------------------------------------
-- Components
---------------------------------------------------------------------------
-- (the game's AddOns list: three components, Satchel installed but off)
local function AddOns()
    local list = { "ImmersedForever", "ImmersedForever_Lens", "ImmersedForever_Satchel", "OtherAddon",
        "ImmersedForever_Sextant" }
    local loaded = { ImmersedForever = true, ImmersedForever_Lens = true, ImmersedForever_Sextant = true }
    local enabled = { ImmersedForever_Lens = 2, ImmersedForever_Satchel = 0, ImmersedForever_Sextant = 2 }
    local saved = _G.C_AddOns
    _G.C_AddOns = {
        GetNumAddOns = function() return #list end,
        GetAddOnInfo = function(i) return list[i], "Immersed Forever: " .. tostring(list[i]):gsub("^ImmersedForever_", "") end,
        IsAddOnLoaded = function(name) return loaded[name] == true end,
        GetAddOnEnableState = function(name) return enabled[name] or 0 end,
        EnableAddOn = function(name) enabled[name] = 2 end,
        DisableAddOn = function(name) enabled[name] = 0 end,
        GetAddOnMetadata = saved.GetAddOnMetadata,
    }
    return function() _G.C_AddOns = saved end, enabled
end

T.test("lists every component installed, loaded or not, and not the core", function()
    local done = AddOns()
    local list = IMF.Setup.Components()
    done()
    T.eq(#list, 3, "components")
    T.eq(list[1].addon, "ImmersedForever_Lens", "sorted")
    T.eq(list[1].title, "Lens", "a loaded one's title")
    T.eq(list[2].title, "Satchel", "the TOC's title, its prefix off")
    T.eq(list[2].loaded, false, "Satchel isn't loaded")
end)

T.test("switching one on or off waits for a reload", function()
    local done, enabled = AddOns()
    T.eq(IMF.Setup.Waiting(), 0, "nothing waiting")
    IMF.Setup.SetEnabled("ImmersedForever_Satchel", true)
    T.eq(enabled.ImmersedForever_Satchel, 2, "enabled")
    T.eq(IMF.Setup.Enabled("ImmersedForever_Satchel"), true, "reads back")
    IMF.Setup.SetEnabled("ImmersedForever_Lens", false)
    T.eq(IMF.Setup.Waiting(), 2, "two wait")
    done()
end)

T.test("the Get started page is on the core's tab, second", function()
    local page = FindPage("Immersed Forever", "Get started")
    T.ok(page, "page")
    T.eq(IMF.Options.tabs[1].pages[2], page, "right after General")
    local labels = {}
    for _, item in ipairs(page.items) do labels[#labels + 1] = item.label end
    local all = table.concat(labels, "|")
    T.ok(all:find("Controller glyphs", 1, true), "glyphs")
    T.ok(all:find("Set up for the Deck", 1, true), "Deck")
    T.ok(all:find("Lay out for a docked monitor", 1, true), "layout")
    T.ok(all:find("Finish", 1, true), "finish")
end)

T.test("a new install opens it once; an update doesn't", function()
    local s = IMF.DB("setup")
    s.done = false
    IMF.Setup.pending = false
    IMF.newInstall = false
    IMF.Setup.Check()
    T.eq(IMF.Setup.pending, false, "an update")
    IMF.newInstall = true
    IMF.Setup.Check()
    T.eq(IMF.Setup.pending, true, "a new install")
    IMF.Setup.pending = false
    s.done = true
    IMF.Setup.Check()
    T.eq(IMF.Setup.pending, false, "already finished")
    IMF.newInstall = false
    s.done = false
end)

---------------------------------------------------------------------------
-- Starting layouts
---------------------------------------------------------------------------
T.test("Stretch: 1 on the Deck's 16:10, wider screens more", function()
    local L = IMF.Layout
    T.near(L.Stretch(1280, 800), 1, 1e-9, "Deck")
    T.near(L.Stretch(1920, 1080), (16 / 9) / 1.6, 1e-9, "16:9")
    T.near(L.Stretch(1024, 768), 1, 1e-9, "4:3: never narrower")
    T.eq(L.Stretch(0, 0), 1, "no size")
end)

T.test("a starting layout puts pieces back and spreads them for a monitor", function()
    local L = IMF.Layout
    local m = IMF.movers[1]
    T.ok(m, "a piece to move")
    local s, d = IMF.DB(m.section), IMF.DEFAULTS[m.section]
    s.x, s.y, s.scale = 123, 45, 1.7
    db.profileBackups = {}
    Quiet(function() L.Starting("deck") end)
    T.eq(s.x, d.x, "x back")
    T.eq(s.y, d.y, "y back")
    T.eq(s.scale, d.scale, "size back")
    T.eq(db.profileBackups[1].why, "Starting layout", "kept first")
    Quiet(function() L.Starting("monitor", 1.25) end)
    T.eq(s.x, math.floor((d.x or 0) * 1.25 + 0.5), "x spread")
    T.eq(s.y, d.y, "y as it starts")
end)

---------------------------------------------------------------------------
-- Profiles that switch by themselves
---------------------------------------------------------------------------
local P = IMF.Profiles
T.test("a spec rule beats a screen rule; none: no switch", function()
    db.profiles, db.profileOf, db.profile, db.profileAuto = { Deck = {}, Raid = {} }, {}, P.SHARED, {}
    local r = P.Rules()
    T.eq(P.Wanted(1, "deck"), nil, "no rules")
    r.deck = "Deck"
    T.eq(P.Wanted(1, "deck"), "Deck", "screen")
    T.eq(P.Wanted(1, "monitor"), nil, "other screen")
    r.spec2 = "Raid"
    T.eq(P.Wanted(2, "deck"), "Raid", "spec beats screen")
    T.eq(P.Wanted(1, "deck"), "Deck", "another spec: the screen's")
    r.deck = "Gone"
    T.eq(P.Wanted(1, "deck"), nil, "a deleted profile")
end)

T.test("Follow switches out of a fight, waits in one", function()
    db.profiles, db.profileOf, db.profile, db.profileAuto = { Deck = {} }, {}, P.SHARED, {}
    P.Rules().deck = "Deck"
    P.Rules().monitor = "Deck"
    local savedC = _G.InCombatLockdown
    _G.InCombatLockdown = function() return true end
    Quiet(function() P.Follow() end)
    T.eq(P.Current(), P.SHARED, "not in a fight")
    T.eq(P.followPending, true, "waits")
    _G.InCombatLockdown = savedC
    Quiet(function() P.Follow() end)
    T.eq(P.Current(), "Deck", "switched after")
    T.eq(P.followPending, false, "done")
    Quiet(function() P.Use(P.SHARED) end)
    db.profileAuto = {}
end)

---------------------------------------------------------------------------
-- The quick menu
---------------------------------------------------------------------------
local Q = IMF.Quick
T.test("the combo needs both buttons", function()
    local down = {}
    local function isDown(k) return down[k] == true end
    T.eq(Q.Both("sticks", isDown), false, "none")
    down.PADLSTICK = true
    T.eq(Q.Both("sticks", isDown), false, "one")
    down.PADRSTICK = true
    T.eq(Q.Both("sticks", isDown), true, "both")
    T.eq(Q.Both("backstart", isDown), false, "a combo that isn't offered")
    T.eq(Q.Both("off", isDown), false, "off")
end)

T.test("rows in order, the ones that can't run left out", function()
    db.profiles, db.profile = {}, P.SHARED
    local keys = {}
    for _, a in ipairs(Q.Items()) do keys[#keys + 1] = a.key end
    local list = table.concat(keys, ",")
    T.ok(list:find("^ui,layout"), "interface, then layout: " .. list)
    T.ok(list:find("settings$"), "settings last: " .. list)
    -- (one profile only: nothing to switch to)
    T.ok(not list:find("profile"), "no profile row")
end)

T.test("D-pad wraps; a closing row closes", function()
    Q.Open()
    Q.row = 1
    Q.Press("UP")
    T.eq(Q.row, #Q.Items(), "up from the top wraps")
    Q.Press("DOWN")
    T.eq(Q.row, 1, "down from the bottom wraps")
    local ran
    IMF.QuickAction({ key = "test", order = 1, label = "Test", close = true, run = function(dir) ran = dir end })
    Q.row = 1
    Q.Press("LEFT")
    T.eq(ran, -1, "left runs it backwards")
    for i, a in ipairs(Q.actions) do if a.key == "test" then table.remove(Q.actions, i) break end end
end)

T.test("camera speed steps through the three", function()
    local cvars = { gamepadcamerayawspeed = "1.3", gamepadcamerapitchspeed = "1" }
    local saved = _G.C_CVar
    _G.C_CVar = {
        GetCVar = function(n) return cvars[n:lower()] end,
        SetCVar = function(n, v) cvars[n:lower()] = tostring(v) end,
    }
    T.eq(Q.Camera(), nil, "your own")
    Q.NextCamera(1)
    T.eq(Q.Camera()[1], "slow", "first")
    Q.NextCamera(1)
    T.eq(Q.Camera()[1], "medium", "next")
    Q.NextCamera(-1)
    Q.NextCamera(-1)
    T.eq(Q.Camera()[1], "fast", "wraps back")
    _G.C_CVar = saved
    db.deckBackup = nil
end)

---------------------------------------------------------------------------
-- The report
---------------------------------------------------------------------------
T.test("the report has the components' parts: Sextant's probe", function()
    local text = IMF.ReportText()
    T.ok(text:find("Sextant probe:", 1, true), "the part's title")
    T.ok(text:find("  Sextant probe. Frames:", 1, true), "its lines")
    T.ok(text:find("Profile: ", 1, true), "the profile")
    IMF.ReportPart("Broken", function() error("boom") end)
    text = IMF.ReportText()
    T.ok(text:find("(couldn't:", 1, true), "an error is a line, not a stop")
    for i, p in ipairs(IMF.reportParts) do if p.title == "Broken" then table.remove(IMF.reportParts, i) break end end
end)
