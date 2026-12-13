-- The quick menu: a small pad menu for what people reach for mid-play, without opening the settings:
-- hide the interface, the layout editor, the minimap (Sextant), the camera
-- speed, the profile, the report, the settings. D-pad up / down picks, A (or
-- left / right) does it, B closes. Out of a fight only, like the settings
-- window (the pad's presses are lent to it while it's up).
-- How to open it: a key binding (Keybindings > AddOns > Immersed Forever >
-- Open the quick menu), which the game hands to us alone, so put it on a
-- press with a modifier (e.g. L1 + View) or a back button; or L3 + R3 (both
-- sticks pressed at once, watched here; each stick still does its own job);
-- or /imf quick. Start can't be part of it: the game's menu always takes it.
-- Components add their own rows: IMF.QuickAction{ key, label, run, state,
-- close, order } (state() -> the words on the right; close: the menu closes
-- after run).
local IMF = ImmersedForever

local Q = {}
IMF.Quick = Q

IMF.RegisterDefaults({ quick = { combo = "sticks" } })

Q.COMBOS = {
    { "sticks", "L3 + R3 (both sticks pressed)" },
    { "off", "Only its key binding" },
}
local KEYS = { sticks = { "PADLSTICK", "PADRSTICK" } }

---------------------------------------------------------------------------
-- The rows
---------------------------------------------------------------------------
Q.actions = {}
function IMF.QuickAction(a)
    for i, old in ipairs(Q.actions) do
        if old.key == a.key then Q.actions[i] = a return a end
    end
    a.order = a.order or (#Q.actions + 1) * 10
    Q.actions[#Q.actions + 1] = a
    return a
end

-- The rows in order, the ones that can't run here left out
function Q.Items()
    local list = {}
    for _, a in ipairs(Q.actions) do
        local ok, shown = true, true
        if a.shown then ok, shown = pcall(a.shown) end
        if ok and shown then list[#list + 1] = a end
    end
    table.sort(list, function(x, y) return x.order < y.order end)
    return list
end

function Q.State(a)
    if not a.state then return "" end
    local ok, v = pcall(a.state)
    return ok and tostring(v or "") or ""
end

-- Hide the interface (as Alt+Z does), back when a fight starts: the game's
-- frames can't be shown in one, and PLAYER_REGEN_DISABLED comes just before
local uiHidden = false
function Q.UIHidden() return uiHidden end
function Q.SetUIHidden(hide)
    if IMF.InCombat() or not UIParent then return false end
    if hide then UIParent:Hide() else UIParent:Show() end
    uiHidden = hide and true or false
    return true
end

-- The camera: three speeds for the right stick, the Deck page's two settings
Q.CAMERA = {
    { "slow", "Slow", 1.0, 0.8 },
    { "medium", "Medium", 2.0, 1.5 },
    { "fast", "Fast", 3.5, 2.5 },
}
function Q.Camera()
    local D = IMF.Deck
    local yaw = D and tonumber(D.Read("GamePadCameraYawSpeed") or "")
    if not yaw then return nil end
    local best, bestD
    for _, c in ipairs(Q.CAMERA) do
        local d = math.abs(c[3] - yaw)
        if not bestD or d < bestD then best, bestD = c, d end
    end
    if bestD and bestD < 0.05 then return best end
    return nil
end
function Q.NextCamera(dir)
    local D = IMF.Deck
    if not D then return false end
    local now = Q.Camera()
    local i = 0
    for n, c in ipairs(Q.CAMERA) do if c == now then i = n end end
    if i == 0 then i = dir < 0 and #Q.CAMERA + 1 or 0 end
    i = (i - 1 + dir) % #Q.CAMERA + 1
    local c = Q.CAMERA[i]
    D.Write("GamePadCameraYawSpeed", c[3])
    D.Write("GamePadCameraPitchSpeed", c[4])
    return c
end

-- The next profile in the list (or the one before)
function Q.NextProfile(dir)
    local P = IMF.Profiles
    if not P then return false end
    local list, now = P.List(), P.Current()
    local i = 1
    for n, name in ipairs(list) do if name == now then i = n end end
    local name = list[(i - 1 + dir) % #list + 1]
    if name == now then return false end
    return P.Use(name)
end

IMF.QuickAction({ key = "ui", order = 10, label = "Interface",
    state = function() return uiHidden and "Hidden" or "Shown" end,
    run = function() Q.SetUIHidden(not uiHidden) end })
IMF.QuickAction({ key = "layout", order = 20, label = "Move the pieces (Edit layout)", close = true,
    run = function() if IMF.Layout then IMF.Layout.Open() end end })
IMF.QuickAction({ key = "camera", order = 40, label = "Camera speed",
    shown = function() return IMF.Deck and IMF.Deck.Read("GamePadCameraYawSpeed") ~= nil end,
    state = function() local c = Q.Camera() return c and c[2] or "Your own" end,
    run = function(dir) Q.NextCamera(dir == -1 and -1 or 1) end })
IMF.QuickAction({ key = "profile", order = 50, label = "Profile",
    shown = function() return IMF.Profiles ~= nil and #IMF.Profiles.List() > 1 end,
    state = function() return IMF.Profiles.Current() end,
    run = function(dir) Q.NextProfile(dir == -1 and -1 or 1) end })
IMF.QuickAction({ key = "report", order = 80, label = "Report a problem", close = true,
    run = function() if IMF.ShowReport then IMF.ShowReport() end end })
IMF.QuickAction({ key = "check", order = 85, label = "Check for problems", close = true,
    run = function() if IMF.Check then IMF.Check.Show() end end })
IMF.QuickAction({ key = "settings", order = 90, label = "Every setting", close = true,
    run = function() if IMF.Menu then IMF.Menu.Open() end end })

---------------------------------------------------------------------------
-- The window: parented to nothing, so it stays when the interface is hidden
---------------------------------------------------------------------------
local ROW_H, W, PAD = 30, 340, 10
local frame, rows = nil, {}
Q.row = 1

local function Accent() return IMF.Color(IMF.DB("menu").accent, "gold") end

local function Render()
    if not frame then return end
    local items = Q.Items()
    Q.row = math.max(1, math.min(Q.row, #items))
    local r, g, b = Accent()
    for i = 1, math.max(#items, #rows) do
        local row = rows[i]
        local a = items[i]
        if a and not row then
            row = CreateFrame("Frame", nil, frame)
            row:SetSize(W - 2 * PAD, ROW_H)
            row:SetPoint("TOPLEFT", PAD, -PAD - 24 - (i - 1) * ROW_H)
            row.bg = row:CreateTexture(nil, "BACKGROUND")
            row.bg:SetAllPoints()
            row.bg:SetTexture(IMF.WHITE)
            row.label = IMF.Text(row, IMF.FONT_PLAIN, 15)
            row.label:SetPoint("LEFT", 8, 0)
            row.state = IMF.Text(row, IMF.FONT_PLAIN, 15)
            row.state:SetPoint("RIGHT", -8, 0)
            rows[i] = row
        end
        if row then
            row:SetShown(a ~= nil)
            if a then
                local picked = i == Q.row
                row.label:SetText(a.label)
                row.state:SetText(Q.State(a))
                row.bg:SetVertexColor(r, g, b, picked and 0.3 or 0)
                if picked then row.label:SetTextColor(r, g, b) else row.label:SetTextColor(1, 1, 1) end
                row.state:SetTextColor(r, g, b)
            end
        end
    end
    frame:SetHeight(PAD * 2 + 24 + #items * ROW_H + 22)
end

function Q.Press(name)
    local items = Q.Items()
    if name == "UP" then Q.row = Q.row <= 1 and #items or Q.row - 1
    elseif name == "DOWN" then Q.row = Q.row >= #items and 1 or Q.row + 1
    elseif name == "B" then Q.Close() return
    elseif name == "A" or name == "LEFT" or name == "RIGHT" then
        local a = items[Q.row]
        if not a then return end
        if a.close then Q.Close() end
        local ok, err = pcall(a.run, name == "LEFT" and -1 or 1)
        if not ok then IMF.Print(tostring(err)) end
        if a.close then return end
        if PlaySound then PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856) end
    end
    Render()
end

local NAV = {
    PADDUP = "UP", PADDDOWN = "DOWN", PADDLEFT = "LEFT", PADDRIGHT = "RIGHT", PAD1 = "A", PAD2 = "B",
    UP = "UP", DOWN = "DOWN", LEFT = "LEFT", RIGHT = "RIGHT", ENTER = "A", ESCAPE = "B",
}
local buttons = {}

local function Make()
    frame = CreateFrame("Frame", "ImmersedForeverQuick", nil, "BackdropTemplate")
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetSize(W, 200)
    frame:SetPoint("CENTER", 0, 60)
    frame:EnableMouse(true)
    if frame.SetBackdrop then
        frame:SetBackdrop({ bgFile = IMF.WHITE, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        frame:SetBackdropColor(0.06, 0.05, 0.04, 0.94)
        frame:SetBackdropBorderColor(0.6, 0.5, 0.3, 1)
    end
    frame.title = IMF.Text(frame, IMF.FONT, 16)
    frame.title:SetPoint("TOP", 0, -PAD)
    frame.title:SetText("Immersed Forever")
    frame.legend = IMF.Text(frame, IMF.FONT_PLAIN, 13)
    frame.legend:SetPoint("BOTTOM", 0, PAD)
    frame:Hide()
    for key, name in pairs(NAV) do
        local b = CreateFrame("Button", "ImmersedForeverQuickKey" .. key, frame)
        b:SetScript("OnClick", function() Q.Press(name) end)
        buttons[key] = b
    end
    frame:SetScript("OnShow", function()
        if InCombatLockdown() then return end
        for key, b in pairs(buttons) do SetOverrideBindingClick(frame, true, key, b:GetName()) end
    end)
    frame:SetScript("OnHide", function()
        if not InCombatLockdown() then ClearOverrideBindings(frame) end
    end)
end

function Q.IsOpen() return frame ~= nil and frame:IsShown() == true end

function Q.Open()
    if IMF.InCombat() then IMF.Print("the quick menu opens out of a fight.") return false end
    if not frame then Make() end
    -- (no parent: the interface's own size by hand)
    local ok, scale = pcall(UIParent.GetEffectiveScale, UIParent)
    if ok and IMF.Number(scale) and scale > 0 then frame:SetScale(scale) end
    local g = IMF.Glyphs and IMF.Glyphs.Markup or function(k) return k end
    frame.legend:SetText(("%s Do it   %s Close"):format(g("PAD1", 18), g("PAD2", 18)))
    Q.row = 1
    frame:Show()
    Render()
    if PlaySound then PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN or 839) end
    return true
end

function Q.Close()
    if frame and frame:IsShown() then frame:Hide() end
end

function Q.Toggle()
    if Q.IsOpen() then Q.Close() else Q.Open() end
end

---------------------------------------------------------------------------
-- The combo: both buttons down (the game also sees each press)
---------------------------------------------------------------------------
local wasBoth = false
function Q.Both(combo, isDown)
    local keys = KEYS[combo]
    if not keys then return false end
    isDown = isDown or IsKeyDown
    if not isDown then return false end
    return isDown(keys[1]) and isDown(keys[2]) and true or false
end

function Q.Watch()
    local combo = IMF.DB("quick").combo
    local both = Q.Both(combo)
    if both and not wasBoth and not InCombatLockdown() then Q.Toggle() end
    wasBoth = both
end

local watch = CreateFrame("Frame")
watch:SetScript("OnUpdate", function() Q.Watch() end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent", function()
    Q.Close()
    if uiHidden and UIParent then
        UIParent:Show()
        uiHidden = false
    end
end)

IMF.Command({ "quick", "q" }, function() Q.Toggle() end,
    "/imf quick - the quick menu (also L3 + R3, or its key binding: Settings window page)")

BINDING_HEADER_IMMERSEDFOREVER = "Immersed Forever"
BINDING_NAME_IMMERSEDFOREVER_QUICKMENU = "Open the quick menu"
