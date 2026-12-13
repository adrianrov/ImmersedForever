-- The layout editor: snapping, moving, undo, the settings' buttons and each
-- Edit Mode layout keeping its own positions
local T = ...
local IMF = T.IMF
local L = IMF.Layout

local function Mover(section)
    for _, m in ipairs(IMF.movers) do if m.section == section then return m end end
end
local function Shown(m, on) rawset(m.handle, "IsShown", function() return on end) end

T.test("snapping: a line in range first, then the grid, else as it is", function()
    T.eq(L.SnapValue(57, 32, { 60 }), 60, "near another piece")
    T.eq(L.SnapValue(57, 32, { 100 }), 64, "the grid")
    T.eq(L.SnapValue(-47, 32, {}), -32, "the grid, below the middle")
    T.eq(L.SnapValue(57, 0, { 100 }), 57, "no grid, nothing near")
    T.eq(L.SnapValue(4, 32, { 0, 6 }), 6, "the nearest of two in range")
end)

T.test("every Lens piece has a box", function()
    for _, section in ipairs({ "player", "target", "bar", "tracker", "compass", "cast", "arrow", "pet" }) do
        T.ok(Mover(section), "a box for " .. section)
    end
end)

T.test("the editor opens and closes", function()
    T.ok(L.Open("target"), "opened")
    T.ok(IMF.unlocked, "unlocked while open")
    T.eq(L.picked and L.picked.section, "target", "the piece asked for picked")
    L.Close()
    T.ok(not IMF.unlocked, "locked once closed")
    T.eq(L.picked, nil, "nothing picked once closed")
end)

T.test("nudging and resizing move the piece and undock it", function()
    local s = IMF.DB("tracker")
    local x, y, dock, scale = s.x, s.y, s.dock, s.scale
    s.dock = true
    local m = Mover("tracker")
    L.Move(m, 3, -2)
    -- (docked: from where it's shown; the stubs show every frame at the screen's middle)
    T.eq(s.x, 3, "x")
    T.eq(s.y, -2, "y")
    T.eq(s.dock, false, "undocked")
    L.Move(m, 3, -2)
    T.eq(s.x, 6, "x, free: from its place")
    T.eq(s.y, -4, "y, free: from its place")
    L.Resize(m, 0.05)
    T.near(s.scale, (scale or 1) + 0.05, 1e-9, "scale")
    for _ = 1, 40 do L.Resize(m, 0.05) end
    T.eq(s.scale, 2, "scale stops at 2")
    s.x, s.y, s.dock, s.scale = x, y, dock, scale
end)

T.test("undo all puts every piece back", function()
    local before = L.Snapshot()
    local s = IMF.DB("compass")
    local x = s.x
    L.Move(Mover("compass"), 50, 0)
    L.Restore(before)
    T.eq(s.x, x, "compass x back")
end)

T.test("reset puts one piece at its default place", function()
    local s = IMF.DB("cast")
    s.x, s.y = 123, 45
    L.Reset(Mover("cast"))
    T.eq(s.x, IMF.DEFAULTS.cast.x, "x")
    T.eq(s.y, IMF.DEFAULTS.cast.y, "y")
end)

T.test("a box let go near another piece's middle lines up with it", function()
    local lay = IMF.DB("layout")
    lay.snap, lay.grid = true, false
    local a, b = Mover("compass"), Mover("arrow")
    IMF.DB("arrow").x, IMF.DB("arrow").y = 200, 300
    Shown(b, true)
    local x, y = L.Snap(a, 205, 100)
    T.eq(x, 200, "x lined up")
    T.eq(y, 100, "y left alone")
    lay.snap = false
    x = L.Snap(a, 205, 100)
    T.eq(x, 205, "snap off")
    Shown(b, false)
    lay.snap, lay.grid = true, true
end)

T.test("moving the pet frame frees it from its corner", function()
    IMF.DB("player").petAt = "corner"
    L.Move(Mover("pet"), 1, 0)
    T.eq(IMF.DB("player").petAt, "free", "petAt")
end)

T.test("the settings have an Edit layout button, and one per piece", function()
    local found, perPiece = 0, 0
    for _, tab in ipairs(IMF.Options.tabs) do
        for _, page in ipairs(tab.pages) do
            for _, item in ipairs(page.items) do
                if item.kind == "button" and item.text == "Edit layout" then
                    found = found + 1
                    if item.label == "Move it on screen" then perPiece = perPiece + 1 end
                end
            end
        end
    end
    T.ok(found >= 3, "Edit layout buttons (core, its page, Lens), got " .. found)
    T.ok(perPiece >= 8, "a button on each piece's page, got " .. perPiece)
end)

T.test("each Edit Mode layout keeps its own positions", function()
    local current = "Deck"
    local old = rawget(_G, "EditModeManagerFrame")
    rawset(_G, "EditModeManagerFrame", {
        GetActiveLayoutInfo = function() return { layoutName = current } end,
    })
    local lay, s = IMF.DB("layout"), IMF.DB("player")
    lay.perEditLayout, lay.editLayout, lay.profiles = true, nil, nil
    local x = s.x
    L.FollowEditLayout()
    T.eq(lay.editLayout, "Deck", "the layout in use")
    -- (a new layout starts from where they are; moved there, then back)
    current = "Monitor"
    L.FollowEditLayout()
    s.x = x + 100
    current = "Deck"
    L.FollowEditLayout()
    T.eq(s.x, x, "the Deck's place back")
    current = "Monitor"
    L.FollowEditLayout()
    T.eq(s.x, x + 100, "the monitor's place back")
    current = "Deck"
    L.FollowEditLayout()
    lay.perEditLayout, lay.editLayout, lay.profiles = false, nil, nil
    rawset(_G, "EditModeManagerFrame", old)
end)

T.test("the game's Edit Mode opens ours, and closes it", function()
    IMF.DB("layout").withEditMode = true
    L.OnEditModeEnter()
    T.ok(IMF.unlocked and L.withGame, "open with the game's")
    L.OnEditModeExit()
    T.ok(not IMF.unlocked, "closed with it")
    -- (opened by hand first: leaving Edit Mode leaves it open)
    L.Open()
    L.OnEditModeEnter()
    L.OnEditModeExit()
    T.ok(IMF.unlocked, "still open")
    L.Close()
    IMF.DB("layout").withEditMode = false
    L.OnEditModeEnter()
    T.ok(not IMF.unlocked, "the setting off: not opened")
    IMF.DB("layout").withEditMode = true
end)
