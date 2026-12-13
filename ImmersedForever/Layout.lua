-- The layout editor: every piece a component lets you move (IMF.Movable),
-- shown at once as a named box to drag with the touchpad or nudge with the
-- pad. The screen dims under a grid; boxes snap to the grid, the screen's
-- middle and each other; a bar at the top has the switches and Done.
--
-- Opened from the settings (Edit layout, or Move on screen on a piece's
-- page), /imf unlock (or /imf layout), and with the game's own Edit Mode:
-- entering it shows our boxes too (its grid and snap are used then), and
-- each Edit Mode layout can keep its own set of our positions.
local IMF = ImmersedForever

local L = {}
IMF.Layout = L

IMF.DEFAULTS.layout = {
    grid = true, gridSize = 32, snap = true,
    withEditMode = true,     -- the game's Edit Mode shows our boxes too
    perEditLayout = false,   -- each Edit Mode layout keeps its own positions
}

-- (how near, in pixels, a box's centre must come to a line to snap to it)
L.SNAP_RANGE = 10
-- (what a piece's place is made of: kept, undone and reset together)
local FIELDS = { "x", "y", "scale", "dock" }

IMF.movers = {}
IMF.unlocked = false

local Refresh, Select

---------------------------------------------------------------------------
-- Positions: read, written, snapped
---------------------------------------------------------------------------
-- The nearest line within range: one of targets, else the nearest grid line
-- (grid 0: none), else v as it is
function L.SnapValue(v, grid, targets, range)
    range = range or L.SNAP_RANGE
    local best, bestD
    for _, t in ipairs(targets or {}) do
        local d = math.abs(v - t)
        if d <= range and (not bestD or d < bestD) then best, bestD = t, d end
    end
    if best then return best end
    if grid and grid > 0 then return math.floor(v / grid + 0.5) * grid end
    return v
end

-- The game's Edit Mode: open?, its grid (shown, spacing), its snap
local function EM() return _G.EditModeManagerFrame end
function L.InEditMode()
    local E = EM()
    return E and type(E.IsEditModeActive) == "function" and IMF.Flag(E.IsEditModeActive, E) or false
end
local function GameGrid()
    local E = EM()
    local g = E and E.Grid
    local shown = g and type(g.IsShown) == "function" and IMF.Flag(g.IsShown, g)
    local spacing = g and g.gridSpacing
    if type(spacing) ~= "number" and E and type(E.GetGridSpacing) == "function" then
        local ok, v = pcall(E.GetGridSpacing, E)
        spacing = ok and v or nil
    end
    return shown and type(spacing) == "number" and spacing > 0 and spacing or nil
end
local function GameSnap()
    local E = EM()
    if E and type(E.IsSnapEnabled) == "function" then return IMF.Flag(E.IsSnapEnabled, E) end
    return IMF.DB("layout").snap
end

-- The grid and snap in force: the game's while in its Edit Mode, else ours
function L.GridSize()
    if L.withGame then return GameGrid() or 0 end
    local s = IMF.DB("layout")
    return s.grid and s.gridSize or 0
end
function L.SnapOn()
    if L.withGame then return GameSnap() end
    return IMF.DB("layout").snap and true or false
end

-- Where a box would like to sit: the screen's middle and the other boxes'
-- centres, then the grid
function L.Snap(m, x, y)
    if not L.SnapOn() then return x, y end
    local xs, ys = { 0 }, { 0 }
    for _, o in ipairs(IMF.movers) do
        if o ~= m and o.handle:IsShown() then
            local s = IMF.DB(o.section)
            if s then xs[#xs + 1], ys[#ys + 1] = s.x or 0, s.y or 0 end
        end
    end
    local grid = L.GridSize()
    return L.SnapValue(x, grid, xs), L.SnapValue(y, grid, ys)
end

-- (every change goes through here: the piece placed at once, the modules
-- told a moment later, once a held nudge has stopped)
local applyToken = 0
local function Changed(m)
    local s = IMF.DB(m.section)
    if s.dock then s.dock = false end   -- (moved: it stays where you put it)
    if m.moved then pcall(m.moved, s) end
    IMF.Place(m.frame, m.section)
    applyToken = applyToken + 1
    local mine = applyToken
    C_Timer.After(0.25, function() if mine == applyToken then IMF.ApplyAll() end end)
    if Refresh then Refresh() end
end

-- Where a frame sits now, as (x, y) from the screen's middle in its terms
function L.Offset(frame)
    local okC, cx, cy = pcall(frame.GetCenter, frame)
    if not (okC and IMF.Number(cx) and IMF.Number(cy)) then return nil end
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local ux, uy = UIParent:GetCenter()
    return cx * scale - ux, cy * scale - uy
end

function L.Move(m, dx, dy)
    local s = IMF.DB(m.section)
    -- (docked to another piece: nudged from where it is, not from its old free place)
    if s.dock then
        local x, y = L.Offset(m.frame)
        if x then s.x, s.y = math.floor(x + 0.5), math.floor(y + 0.5) end
    end
    s.x, s.y = (s.x or 0) + dx, (s.y or 0) + dy
    Changed(m)
end

function L.Resize(m, by)
    local s = IMF.DB(m.section)
    local v = math.max(0.5, math.min(2, (s.scale or 1) + by))
    s.scale = math.floor(v * 100 + 0.5) / 100
    Changed(m)
end

function L.Reset(m)
    local s, d = IMF.DB(m.section), IMF.DEFAULTS[m.section] or {}
    for _, k in ipairs(FIELDS) do s[k] = d[k] end
    IMF.Place(m.frame, m.section)
    IMF.ApplyAll()
    if Refresh then Refresh() end
end

-- Every piece's place, to undo to or to keep for an Edit Mode layout
function L.Snapshot()
    local snap = {}
    for _, m in ipairs(IMF.movers) do
        local s = IMF.DB(m.section)
        if s then
            local one = {}
            for _, k in ipairs(FIELDS) do one[k] = s[k] end
            snap[m.section] = one
        end
    end
    return snap
end
function L.Restore(snap)
    for section, one in pairs(snap or {}) do
        local s = IMF.DB(section)
        if type(s) == "table" and IMF.DEFAULTS[section] then
            for _, k in ipairs(FIELDS) do s[k] = one[k] end
        end
    end
    for _, m in ipairs(IMF.movers) do IMF.Place(m.frame, m.section) end
    IMF.ApplyAll()
    if Refresh then Refresh() end
end

---------------------------------------------------------------------------
-- Starting layouts (first-run setup): every piece back where it starts, for
-- the Deck's own 16:10 screen, or stretched sideways for a wider one (a
-- docked monitor or TV at 16:9 or wider), so each piece keeps its distance
-- from the screen's sides. The settings in use are kept first (Undo on the
-- Profiles page).
---------------------------------------------------------------------------
L.DECK_ASPECT = 1280 / 800

-- How much wider than the Deck's this screen is (1 on the Deck, never less)
function L.Stretch(w, h)
    if w == nil and UIParent then
        local okW, vw = pcall(UIParent.GetWidth, UIParent)
        local okH, vh = pcall(UIParent.GetHeight, UIParent)
        w, h = okW and vw, okH and vh
    end
    if not (IMF.Number(w) and IMF.Number(h)) or h <= 0 or w <= 0 then return 1 end
    return math.max(1, (w / h) / L.DECK_ASPECT)
end

-- kind: "deck" or "monitor"; stretch: for tests (else this screen's)
function L.Starting(kind, stretch)
    if IMF.InCombat() then IMF.Print("the layout changes out of a fight.") return false end
    if IMF.Profiles and IMF.Profiles.Backup then IMF.Profiles.Backup("Starting layout") end
    stretch = kind == "monitor" and (stretch or L.Stretch()) or 1
    local done = {}
    for _, m in ipairs(IMF.movers) do
        local s, d = IMF.DB(m.section), IMF.DEFAULTS[m.section]
        if type(s) == "table" and type(d) == "table" and not done[m.section] then
            done[m.section] = true
            for _, k in ipairs(FIELDS) do s[k] = d[k] end
            -- (a piece that works out its own first place does it again: Sextant)
            if d.placed ~= nil then s.placed = d.placed end
            if type(s.x) == "number" then s.x = math.floor(s.x * stretch + 0.5) end
            pcall(IMF.Place, m.frame, m.section)
        end
    end
    IMF.ApplyAll()
    if Refresh then Refresh() end
    return true, stretch
end

---------------------------------------------------------------------------
-- The boxes: one over each piece, to drag; the picked one lit, with its place
---------------------------------------------------------------------------
local function Accent() return IMF.Color(IMF.DB("menu") and IMF.DB("menu").accent, "gold") end

local function Border(f, size)
    local edges = {}
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local t = f:CreateTexture(nil, "BORDER")
        t:SetTexture(IMF.WHITE)
        if side == "TOP" or side == "BOTTOM" then
            t:SetPoint(side .. "LEFT") t:SetPoint(side .. "RIGHT") t:SetHeight(size)
        else
            t:SetPoint("TOP" .. side) t:SetPoint("BOTTOM" .. side) t:SetWidth(size)
        end
        edges[#edges + 1] = t
    end
    return edges
end

-- A piece you can move. opts.moved(s): called after each move (the pet
-- frame leaves its corner for where it was put); opts.labelAt: where its
-- name sits in its box ("TOP", "BOTTOM"; else the middle), for a piece that
-- shares its place with another (the banners, in the quest arrow's)
function IMF.Movable(frame, section, label, opts)
    local h = CreateFrame("Frame", nil, UIParent)
    h:SetFrameStrata("DIALOG")
    h:SetAllPoints(frame)
    h:EnableMouse(true)
    h:SetMovable(true)
    h:RegisterForDrag("LeftButton")
    h:Hide()
    local m = { handle = h, frame = frame, section = section, label = label or section,
        moved = opts and opts.moved }
    h.bg = h:CreateTexture(nil, "BACKGROUND")
    h.bg:SetAllPoints()
    h.bg:SetTexture(IMF.WHITE)
    h.edges = Border(h, 2)
    h.text = IMF.Text(h, IMF.FONT_PLAIN, 12, "OUTLINE")
    local at = opts and opts.labelAt
    if at then h.text:SetPoint(at, 0, at == "TOP" and -6 or 6) else h.text:SetPoint("CENTER") end
    h.text:SetText(m.label)
    h.place = IMF.Text(h, IMF.FONT_PLAIN, 11, "OUTLINE")
    h.place:SetPoint("TOP", h, "BOTTOM", 0, -2)
    h:SetScript("OnMouseDown", function() Select(m) end)
    h:SetScript("OnDragStart", function()
        Select(m)
        frame:SetMovable(true)
        frame:SetClampedToScreen(true)
        frame:StartMoving()
        m.dragging = true
    end)
    h:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        m.dragging = false
        local s = IMF.DB(section)
        local x, y = L.Offset(frame)
        x, y = L.Snap(m, x or 0, y or 0)
        s.x, s.y = math.floor(x + 0.5), math.floor(y + 0.5)
        Changed(m)
    end)
    IMF.movers[#IMF.movers + 1] = m
    -- (made while the editor is up, e.g. Satchel's at its first notice: shown too)
    if IMF.unlocked then h:Show() if Refresh then Refresh() end end
    return m
end

local function Paint(m, picked)
    local h = m.handle
    local r, g, b = Accent()
    if picked then
        h.bg:SetVertexColor(r, g, b, 0.35)
        for _, e in ipairs(h.edges) do e:SetVertexColor(r, g, b, 1) end
        local s = IMF.DB(m.section)
        h.place:SetText(("%d, %d  x%.2f"):format(s.x or 0, s.y or 0, s.scale or 1))
        h:SetFrameLevel(20)
    else
        h.bg:SetVertexColor(0.2, 0.6, 1, 0.22)
        for _, e in ipairs(h.edges) do e:SetVertexColor(0.3, 0.7, 1, 0.8) end
        h.place:SetText("")
        h:SetFrameLevel(10)
    end
end

-- The boxes there now, in the order they were made
local function Shown()
    local list = {}
    for _, m in ipairs(IMF.movers) do if m.handle:IsShown() then list[#list + 1] = m end end
    return list
end

Select = function(m)
    L.picked = m
    if Refresh then Refresh() end
end

function L.Cycle(dir)
    local list = Shown()
    if #list == 0 then return end
    local at = 0
    for i, m in ipairs(list) do if m == L.picked then at = i end end
    if at == 0 then at = dir > 0 and 0 or 1 end
    Select(list[(at - 1 + dir) % #list + 1])
end

---------------------------------------------------------------------------
-- The screen: dimmed, with the grid (ours; the game's draws its own)
---------------------------------------------------------------------------
local overlay, lines = nil, {}

local function Line(i)
    local t = lines[i]
    if not t then
        t = overlay:CreateTexture(nil, "ARTWORK")
        t:SetTexture(IMF.WHITE)
        lines[i] = t
    end
    return t
end

local function DrawGrid()
    for _, t in ipairs(lines) do t:Hide() end
    local grid = L.GridSize()
    if L.withGame or grid <= 0 then return end
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    local r, g, b = Accent()
    local n = 0
    local function Add(vertical, at, centre)
        n = n + 1
        local t = Line(n)
        t:ClearAllPoints()
        if vertical then
            t:SetPoint("TOP", UIParent, "TOP", at, 0) t:SetPoint("BOTTOM", UIParent, "BOTTOM", at, 0)
            t:SetWidth(centre and 2 or 1)
        else
            t:SetPoint("LEFT", UIParent, "LEFT", 0, at) t:SetPoint("RIGHT", UIParent, "RIGHT", 0, at)
            t:SetHeight(centre and 2 or 1)
        end
        if centre then t:SetVertexColor(r, g, b, 0.7) else t:SetVertexColor(1, 1, 1, 0.12) end
        t:Show()
    end
    -- (from the middle out, as the game's Edit Mode draws its grid)
    Add(true, 0, true) Add(false, 0, true)
    for i = 1, math.floor(w / 2 / grid) do Add(true, i * grid) Add(true, -i * grid) end
    for i = 1, math.floor(h / 2 / grid) do Add(false, i * grid) Add(false, -i * grid) end
end

---------------------------------------------------------------------------
-- The bar at the top: what's picked, the switches, Done
---------------------------------------------------------------------------
local bar
local before          -- (every place as it was when the editor opened: Undo all)

local function Button(parent, text, w, fn)
    local ok, b = pcall(CreateFrame, "Button", nil, parent, "UIPanelButtonTemplate")
    if not ok then b = CreateFrame("Button", nil, parent) end
    b:SetSize(w, 24)
    b:SetText(text)
    b:SetScript("OnClick", function() fn() PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115) end)
    return b
end

local function Legend()
    local G = IMF.Glyphs
    local function g(key) return G and G.Markup and G.Markup(key, 18) or key end
    return ("%s%s Pick   %s Nudge   %s%s Size   %s Grid   %s Snap   %s Reset   %s Done"):format(
        g("PADLSHOULDER"), g("PADRSHOULDER"), g("PADDUP"), g("PADLTRIGGER"), g("PADRTRIGGER"),
        g("PAD4"), g("PAD3"), g("PADBACK"), g("PAD2"))
end

local function MakeBar()
    local ok, f = pcall(CreateFrame, "Frame", "ImmersedForeverLayoutBar", UIParent, "BackdropTemplate")
    bar = ok and f or CreateFrame("Frame", "ImmersedForeverLayoutBar", UIParent)
    bar:SetSize(620, 92)
    bar:SetPoint("TOP", UIParent, "TOP", 0, -24)
    bar:SetFrameStrata("FULLSCREEN_DIALOG")
    bar:EnableMouse(true)
    bar:SetMovable(true)
    bar:SetClampedToScreen(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", bar.StartMoving)
    bar:SetScript("OnDragStop", bar.StopMovingOrSizing)
    if bar.SetBackdrop then
        bar:SetBackdrop({ bgFile = IMF.WHITE, edgeFile = IMF.WHITE, edgeSize = 1 })
        bar:SetBackdropColor(0.06, 0.05, 0.04, 0.92)
        bar:SetBackdropBorderColor(0.6, 0.5, 0.3, 1)
    end
    bar:Hide()
    bar.title = IMF.Text(bar, IMF.FONT, 16)
    bar.title:SetPoint("TOPLEFT", 12, -8)
    bar.picked = IMF.Text(bar, IMF.FONT_PLAIN, 13)
    bar.picked:SetPoint("TOPRIGHT", -12, -10)
    bar.picked:SetJustifyH("RIGHT")
    local s = function() return IMF.DB("layout") end
    bar.grid = Button(bar, "", 96, function() s().grid = not s().grid Refresh() end)
    bar.snap = Button(bar, "", 96, function() s().snap = not s().snap Refresh() end)
    bar.reset = Button(bar, "Reset piece", 104, function() if L.picked then L.Reset(L.picked) end end)
    bar.undo = Button(bar, "Undo all", 96, function() if before then L.Restore(before) end end)
    bar.done = Button(bar, "Done", 96, function() L.Close() end)
    bar.grid:SetPoint("TOPLEFT", 12, -32)
    bar.snap:SetPoint("LEFT", bar.grid, "RIGHT", 6, 0)
    bar.reset:SetPoint("LEFT", bar.snap, "RIGHT", 6, 0)
    bar.undo:SetPoint("LEFT", bar.reset, "RIGHT", 6, 0)
    bar.done:SetPoint("LEFT", bar.undo, "RIGHT", 6, 0)
    bar.legend = IMF.Text(bar, IMF.FONT_PLAIN, 12)
    bar.legend:SetPoint("BOTTOMLEFT", 12, 8)
    overlay = CreateFrame("Frame", "ImmersedForeverLayoutGrid", UIParent)
    overlay:SetAllPoints(UIParent)
    overlay:SetFrameStrata("BACKGROUND")
    overlay:Hide()
    overlay.dim = overlay:CreateTexture(nil, "BACKGROUND")
    overlay.dim:SetAllPoints()
    overlay.dim:SetTexture(IMF.WHITE)
    overlay.dim:SetVertexColor(0, 0, 0, 0.35)
end

Refresh = function()
    if not (bar and IMF.unlocked) then return end
    local s = IMF.DB("layout")
    for _, m in ipairs(IMF.movers) do Paint(m, m == L.picked) end
    bar.title:SetText(L.withGame and "Layout: Lens pieces (with the game's Edit Mode)" or "Layout")
    -- (in the game's Edit Mode its own grid and snap are the ones that count)
    bar.grid:SetShown(not L.withGame)
    bar.snap:SetShown(not L.withGame)
    bar.grid:SetText("Grid: " .. (s.grid and "on" or "off"))
    bar.snap:SetText("Snap: " .. (s.snap and "on" or "off"))
    bar.reset:SetEnabled(L.picked ~= nil)
    local m = L.picked
    if m then
        local p = IMF.DB(m.section)
        bar.picked:SetText(("%s   %d, %d   x%.2f"):format(m.label, p.x or 0, p.y or 0, p.scale or 1))
    else
        bar.picked:SetText("Pick a piece: tap it, or " .. (IMF.Glyphs and IMF.Glyphs.Markup
            and IMF.Glyphs.Markup("PADRSHOULDER", 16) or "RB"))
    end
    bar.legend:SetText(L.withGame and "Drag our boxes with the touchpad. Leave Edit Mode to keep them."
        or Legend())
    overlay:SetShown(not L.withGame)
    DrawGrid()
end
L.Refresh = function() if Refresh then Refresh() end end

---------------------------------------------------------------------------
-- The pad's presses (and the keyboard's), lent while the editor is up
---------------------------------------------------------------------------
local NAV = {
    PADDUP = "UP", PADDDOWN = "DOWN", PADDLEFT = "LEFT", PADDRIGHT = "RIGHT",
    PADLSHOULDER = "PREV", PADRSHOULDER = "NEXT", PADLTRIGGER = "SMALLER", PADRTRIGGER = "BIGGER",
    PAD4 = "GRID", PAD3 = "SNAP", PADBACK = "RESET", PAD2 = "DONE", PADFORWARD = "DONE",
    UP = "UP", DOWN = "DOWN", LEFT = "LEFT", RIGHT = "RIGHT", TAB = "NEXT", ["SHIFT-TAB"] = "PREV",
    ["SHIFT-UP"] = "UP10", ["SHIFT-DOWN"] = "DOWN10", ["SHIFT-LEFT"] = "LEFT10", ["SHIFT-RIGHT"] = "RIGHT10",
    ESCAPE = "DONE", ENTER = "DONE",
}
local STEPS = { UP = { 0, 1 }, DOWN = { 0, -1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 },
    UP10 = { 0, 10 }, DOWN10 = { 0, -10 }, LEFT10 = { -10, 0 }, RIGHT10 = { 10, 0 } }
local REPEAT = { SMALLER = true, BIGGER = true }
local PREFIXES = { "", "SHIFT-", "CTRL-", "ALT-" }
local keys, held = {}, { name = nil, at = 0, since = 0 }

function L.Press(name)
    local m = L.picked
    if STEPS[name] then
        if not m then L.Cycle(1) return end
        -- (held: one pixel at a time, then faster)
        local fast = held.name == name and GetTime() - held.since > 1.2 and 4 or 1
        L.Move(m, STEPS[name][1] * fast, STEPS[name][2] * fast)
    elseif name == "PREV" or name == "NEXT" then L.Cycle(name == "NEXT" and 1 or -1)
    elseif name == "SMALLER" or name == "BIGGER" then
        if m then L.Resize(m, name == "BIGGER" and 0.05 or -0.05) end
    elseif name == "GRID" then IMF.DB("layout").grid = not IMF.DB("layout").grid Refresh()
    elseif name == "SNAP" then IMF.DB("layout").snap = not IMF.DB("layout").snap Refresh()
    elseif name == "RESET" then if m then L.Reset(m) end
    elseif name == "DONE" then L.Close()
    end
end

local function MakeKeys()
    for key, name in pairs(NAV) do
        local b = CreateFrame("Button", "ImmersedForeverLayoutKey" .. key:gsub("%-", ""), UIParent)
        b:SetSize(1, 1)
        b:RegisterForClicks("AnyDown", "AnyUp")
        b:SetScript("OnClick", function(_, _, down)
            if down == false then
                if held.name == name then held.name = nil end
                return
            end
            if STEPS[name] or REPEAT[name] then held.name, held.at, held.since = name, GetTime() + 0.35, GetTime() end
            L.Press(name)
        end)
        keys[key] = b
    end
end

local function Bind()
    if InCombatLockdown() or not bar then return end
    ClearOverrideBindings(bar)
    for key, b in pairs(keys) do
        if key:find("^PAD") then
            for _, p in ipairs(PREFIXES) do SetOverrideBindingClick(bar, true, p .. key, b:GetName()) end
        else
            SetOverrideBindingClick(bar, true, key, b:GetName())
        end
    end
end
local function Unbind()
    if bar and not InCombatLockdown() then ClearOverrideBindings(bar) end
    held.name = nil
end

---------------------------------------------------------------------------
-- Opening and closing
---------------------------------------------------------------------------
local function Make()
    if bar then return end
    MakeBar()
    MakeKeys()
    bar:SetScript("OnUpdate", function()
        if held.name and GetTime() >= held.at then
            held.at = GetTime() + 0.06
            L.Press(held.name)
        end
    end)
end

-- (the settings windows, ours and the game's, out of the way first)
local function ClearScreen()
    if IMF.Menu and IMF.Menu.Close then IMF.Menu.Close() end
    local panel = _G.SettingsPanel
    if panel and panel.IsShown and IMF.Flag(panel.IsShown, panel) then
        pcall(HideUIPanel, panel)
    end
end

-- Open the editor; section: that piece picked; withGame: opened by the
-- game's Edit Mode (its grid and snap, no pad keys of ours: it has its own)
function L.Open(section, withGame)
    if IMF.InCombat() then
        IMF.Print("the layout editor opens out of a fight.")
        return false
    end
    Make()
    if not withGame then ClearScreen() end
    local was = IMF.unlocked
    L.withGame = withGame and true or false
    IMF.unlocked = true
    if not was then before = L.Snapshot() end
    for _, m in ipairs(IMF.movers) do m.handle:Show() end
    L.picked = nil
    for _, m in ipairs(IMF.movers) do if m.section == section then L.picked = m end end
    bar:Show()
    if L.withGame then Unbind() else Bind() end
    IMF.ApplyAll()
    Refresh()
    if not was then PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN or 839) end
    return true
end

function L.Close()
    if not IMF.unlocked then return end
    IMF.unlocked = false
    L.withGame, L.picked, before = false, nil, nil
    for _, m in ipairs(IMF.movers) do m.handle:Hide() end
    if bar then Unbind() bar:Hide() overlay:Hide() end
    applyToken = applyToken + 1
    IMF.ApplyAll()
    L.SaveForEditLayout()
    PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_CLOSE or 840)
end

function L.IsOpen() return IMF.unlocked end

-- (the old way in, still used by /imf unlock | lock)
function IMF.SetUnlocked(on)
    if on then L.Open() else L.Close() end
end

---------------------------------------------------------------------------
-- The game's Edit Mode: ours opens and closes with it; each of its layouts
-- can keep its own set of our positions
---------------------------------------------------------------------------
-- The name of the game's Edit Mode layout in use (nil: can't tell)
function L.EditLayoutName()
    local E = EM()
    if E and type(E.GetActiveLayoutInfo) == "function" then
        local ok, info = pcall(E.GetActiveLayoutInfo, E)
        if ok and type(info) == "table" and type(info.layoutName) == "string" then return info.layoutName end
    end
    local C = _G.C_EditMode
    if not (C and type(C.GetLayouts) == "function") then return nil end
    local ok, info = pcall(C.GetLayouts)
    if not (ok and type(info) == "table" and type(info.activeLayout) == "number") then return nil end
    -- (the game's presets come first and aren't in the list)
    local meta = Enum and Enum.EditModePresetLayoutsMeta
    local presets = meta and type(meta.NumValues) == "number" and meta.NumValues or 2
    local at = info.activeLayout
    if at <= presets then return "preset " .. at end
    local l = type(info.layouts) == "table" and info.layouts[at - presets]
    return l and type(l.layoutName) == "string" and l.layoutName or nil
end

-- The positions in use kept for the Edit Mode layout they belong to
function L.SaveForEditLayout()
    local s = IMF.DB("layout")
    if not (s.perEditLayout and s.editLayout) then return end
    s.profiles = s.profiles or {}
    s.profiles[s.editLayout] = L.Snapshot()
end

-- The game switched layouts: ours follow (a layout seen for the first
-- time starts from the positions in use)
function L.FollowEditLayout()
    local s = IMF.DB("layout")
    if not s.perEditLayout then return end
    local name = L.EditLayoutName()
    if not name or name == s.editLayout then return end
    s.profiles = s.profiles or {}
    L.SaveForEditLayout()
    s.editLayout = name
    if s.profiles[name] then
        L.Restore(s.profiles[name])
        IMF.Print("Lens positions for the Edit Mode layout \"" .. name .. "\".")
    else
        s.profiles[name] = L.Snapshot()
    end
end

function L.OnEditModeEnter()
    if not IMF.DB("layout").withEditMode or IMF.unlocked then return end
    L.Open(nil, true)
end
function L.OnEditModeExit()
    if L.withGame then L.Close() end
    L.FollowEditLayout()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_LOGIN")
-- (a client without Edit Mode doesn't know the event)
pcall(events.RegisterEvent, events, "EDIT_MODE_LAYOUTS_UPDATED")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        -- (a fight: the pad's keys go back before the game locks them)
        if IMF.unlocked then
            L.Close()
            IMF.Print("layout kept: the editor closes in a fight.")
        end
    elseif event == "PLAYER_LOGIN" then
        local hooked = false
        if EventRegistry and type(EventRegistry.RegisterCallback) == "function" then
            hooked = pcall(EventRegistry.RegisterCallback, EventRegistry, "EditMode.Enter", L.OnEditModeEnter, L)
                and pcall(EventRegistry.RegisterCallback, EventRegistry, "EditMode.Exit", L.OnEditModeExit, L)
        end
        local E = EM()
        if not hooked and E and type(E.HookScript) == "function" then
            pcall(E.HookScript, E, "OnShow", L.OnEditModeEnter)
            pcall(E.HookScript, E, "OnHide", L.OnEditModeExit)
        end
        L.FollowEditLayout()
    else
        L.FollowEditLayout()
    end
end)

-- (the setting turned on: the layout in use now is the one these belong to)
IMF.Module("LayoutSync").Apply = function() L.FollowEditLayout() end

---------------------------------------------------------------------------
-- /imf layout (and the old /imf unlock | lock in Core)
---------------------------------------------------------------------------
IMF.Command({ "layout", "edit" }, function(rest)
    if IMF.unlocked then L.Close() else L.Open(rest ~= "" and rest or nil) end
end, "/imf layout - the layout editor: drag or nudge every piece (also /imf unlock)")
