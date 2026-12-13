-- The rail: diamond tiles beside the map, drawn as the gamepad bar's are
-- (a dark face, the gold edge, the icon cut to the diamond), so they stay
-- sharp at any size. Each does the work of one of the game's minimap
-- buttons, which Sextant puts away:
--   tracking   what you track now; opens the Tracking list
--   calendar   opens the calendar; a red pip for pending invites
--   mail       only when you have new mail; who it's from in its tooltip
--   queue      only while you're queued; A / X click the game's queue button
--   add-ons    with how many; opens the Add-ons tray
-- Click or touch a tile, or take the rail on the pad ("Pick on the
-- minimap's rail" binding: up / down, A, X, left / right zoom, B).
local IMF = ImmersedForever
local X = IMF.Sextant
local GOLD = X.GOLD

local R = {}
X.Rail = R

local EDGE = 1.5     -- the tile's gold edge

-- The icon: a square as big as the tile's face, its corners cut by the
-- diamond mask (X.Masked), so most of the picture shows
function R.IconSize(side)
    return math.floor((side - EDGE * 2) * 0.94 + 0.5)
end

local ICONS = {
    tracking = "Interface\\Icons\\INV_Misc_Spyglass_03",
    calendar = "Interface\\Icons\\INV_Misc_Note_02",
    mail = "Interface\\Icons\\INV_Letter_15",
    queue = "Interface\\Icons\\INV_Misc_Eye_01",
    addons = "Interface\\Icons\\INV_Misc_Gear_01",
}
R.ICONS = ICONS

local function Shown(f) return f and f.IsShown and f:IsShown() and true or false end

-- The game's queue button that's up now, if any
local function QueueButton()
    for _, name in ipairs({ "QueueStatusButton", "QueueStatusMinimapButton", "MiniMapLFGFrame", "MiniMapBattlefieldFrame" }) do
        local f = X.Find(name)
        if Shown(f) then return f end
    end
end

local function PendingInvites()
    local cal = _G.C_Calendar
    if not (cal and cal.GetNumPendingInvites) then return 0 end
    local ok, n = pcall(cal.GetNumPendingInvites)
    return ok and X.Num(n, 0) or 0
end

local function NewMail()
    return HasNewMail and IMF.Flag(HasNewMail) or false
end

---------------------------------------------------------------------------
-- The tiles: when each shows, its icon, what A and X do, its tooltip
---------------------------------------------------------------------------
local DEFS = {
    { key = "tracking", label = "Tracking",
        shown = function() return X.Tracking.Count() > 0 end,
        icon = function() return X.Tracking.Icon() or ICONS.tracking end,
        run = function(_, tile) X.Lists.Open("tracking", tile) end,
        tip = function(tip)
            tip:AddLine("Tracking", GOLD[1], GOLD[2], GOLD[3])
            local on = {}
            for _, info in ipairs(X.Tracking.List()) do if info.active then on[#on + 1] = info.name end end
            tip:AddLine(#on > 0 and table.concat(on, ", ") or "Nothing", 1, 1, 1, true)
        end },
    { key = "calendar", label = "Calendar",
        shown = function() return type(_G.ToggleCalendar) == "function" or X.Find("GameTimeFrame") ~= nil end,
        icon = function() return ICONS.calendar end,
        pip = function() return PendingInvites() > 0 end,
        run = function()
            if type(_G.ToggleCalendar) == "function" then _G.ToggleCalendar()
            else
                local f = X.Find("GameTimeFrame")
                if f and f.Click then f:Click() end
            end
        end,
        tip = function(tip)
            tip:AddLine("Calendar", GOLD[1], GOLD[2], GOLD[3])
            local n = PendingInvites()
            if n > 0 then tip:AddLine(n == 1 and "1 invitation waiting" or (n .. " invitations waiting"), 1, 0.4, 0.3) end
        end },
    { key = "mail", label = "Mail",
        shown = NewMail,
        icon = function() return ICONS.mail end,
        run = function(_, tile) R.Tip(tile) end,
        tip = function(tip)
            tip:AddLine("New mail", GOLD[1], GOLD[2], GOLD[3])
            if GetLatestThreeSenders then
                local senders = { GetLatestThreeSenders() }
                for _, who in ipairs(senders) do
                    if type(who) == "string" then tip:AddLine(who, 1, 1, 1) end
                end
            end
        end },
    { key = "queue", label = "Queue",
        shown = function() return QueueButton() ~= nil end,
        icon = function() return ICONS.queue end,
        run = function(which)
            local b = QueueButton()
            if b and b.Click then pcall(b.Click, b, which == "X" and "RightButton" or "LeftButton") end
        end,
        tip = function(tip)
            tip:AddLine("In the queue", GOLD[1], GOLD[2], GOLD[3])
            tip:AddLine("A: its status. X: its menu (leave the queue).", 0.85, 0.85, 0.85, true)
        end },
    { key = "addons", label = "Add-ons",
        shown = function() return X.S().tray and X.Addons.Count() > 0 end,
        icon = function() return ICONS.addons end,
        badge = function() return X.Addons.Count() end,
        run = function(_, tile) X.Lists.Open("addons", tile) end,
        tip = function(tip)
            tip:AddLine("Add-ons", GOLD[1], GOLD[2], GOLD[3])
            tip:AddLine("Every add-on's minimap button, in one list.", 0.85, 0.85, 0.85, true)
        end },
}
R.DEFS = DEFS

local tiles = {}
local function Tile(def)
    local t = CreateFrame("Button", nil, X.holder)
    t.def = def
    t:RegisterForClicks("AnyUp")
    -- (a thin gold edge: the gold diamond a little bigger behind the face)
    t.edge = t:CreateTexture(nil, "BACKGROUND", nil, 0)
    t.edge:SetTexture(IMF.WHITE)
    t.edge:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
    t.edge:SetPoint("CENTER")
    t.edge:SetRotation(math.pi / 4)
    t.face = t:CreateTexture(nil, "BACKGROUND", nil, 1)
    t.face:SetTexture(IMF.WHITE)
    t.face:SetVertexColor(0.04, 0.035, 0.03, 0.92)
    t.face:SetPoint("CENTER")
    t.face:SetRotation(math.pi / 4)
    t.icon = X.Masked(t, nil, 20, "ARTWORK")
    t.icon:SetPoint("CENTER")
    t.lit = t:CreateTexture(nil, "ARTWORK", nil, 3)
    t.lit:SetTexture(IMF.WHITE)
    t.lit:SetBlendMode("ADD")
    t.lit:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    t.lit:SetPoint("CENTER")
    t.lit:SetRotation(math.pi / 4)
    t.lit:SetAlpha(0)
    -- (focus: a gold glow round it)
    t.glow = t:CreateTexture(nil, "BACKGROUND", nil, -1)
    t.glow:SetTexture(IMF.WHITE)
    t.glow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.45)
    t.glow:SetPoint("CENTER")
    t.glow:SetRotation(math.pi / 4)
    t.glow:Hide()
    -- (a count: the add-ons)
    t.badge = CreateFrame("Frame", nil, t)
    t.badge:SetSize(20, 18)
    t.badge.bg = t.badge:CreateTexture(nil, "OVERLAY")
    t.badge.bg:SetTexture(IMF.PILL)
    t.badge.bg:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
    t.badge.bg:SetAllPoints()
    t.badge.text = IMF.Text(t.badge, IMF.FONT_PLAIN, 13, "", "OVERLAY")
    t.badge.text:SetShadowOffset(0, 0)
    t.badge.text:SetTextColor(0.1, 0.07, 0.02)
    t.badge.text:SetPoint("CENTER", 0, 0)
    t.badge:SetPoint("CENTER", t, "BOTTOMRIGHT", -6, 8)
    t.badge:Hide()
    -- (a pip: something waiting)
    t.pip = t:CreateTexture(nil, "OVERLAY", nil, 2)
    t.pip:SetTexture(IMF.WHITE)
    t.pip:SetVertexColor(1, 0.35, 0.24, 1)
    t.pip:SetSize(9, 9)
    t.pip:SetRotation(math.pi / 4)
    t.pip:SetPoint("CENTER", t, "TOPRIGHT", -8, -8)
    t.pip:Hide()
    t:SetScript("OnClick", function(self, button) R.Run(self, button == "RightButton" and "X" or "A") end)
    t:SetScript("OnEnter", function(self) R.Tip(self) end)
    t:SetScript("OnLeave", function() if not R.focus then GameTooltip:Hide() end end)
    return t
end

for i, def in ipairs(DEFS) do tiles[i] = Tile(def) end
R.tiles = tiles

---------------------------------------------------------------------------
-- Which tiles show, and where
---------------------------------------------------------------------------
local visible = {}
local lastSig
local left = true

function R.Visible() return visible end

local function Size()
    local s = X.S()
    local side = s.buttonSize or 34
    return side, X.RailWidth(s)
end

-- The tiles shown, top to bottom from the map's top, on the map's left or right
function R.Layout(onLeft)
    if onLeft ~= nil then left = onLeft end
    local s = X.S()
    local side, width = Size()
    wipe(visible)
    for _, t in ipairs(tiles) do
        local ok, on = pcall(t.def.shown)
        if s.buttons and X.Taken() and ok and on then visible[#visible + 1] = t else t:Hide() end
    end
    for i, t in ipairs(visible) do
        t:SetSize(width, width)
        t.edge:SetSize(side, side)
        t.face:SetSize(side - EDGE * 2, side - EDGE * 2)
        t.lit:SetSize(side * 0.86, side * 0.86)
        t.glow:SetSize(side * 1.3, side * 1.3)
        X.SizeMasked(t.icon, R.IconSize(side))
        t:ClearAllPoints()
        local y = -(i - 1) * (width + 4) - 2
        if left then t:SetPoint("TOPRIGHT", X.box, "TOPLEFT", -10, y)
        else t:SetPoint("TOPLEFT", X.box, "TOPRIGHT", 10, y) end
        t:Show()
    end
    -- (the clock's row runs under the rail when it ends above it)
    if X.PlaceFoot then X.PlaceFoot() end
end

-- The tiles' looks (icons, the count, pips); laid out again when which
-- show changes. force: every time
function R.Update(force)
    if not X.Taken() then return end
    local sig = {}
    for _, t in ipairs(tiles) do
        local ok, on = pcall(t.def.shown)
        sig[#sig + 1] = (ok and on) and t.def.key or "-"
    end
    sig = table.concat(sig, ",")
    if force or sig ~= lastSig then
        lastSig = sig
        R.Layout()
        if R.focus and not visible[R.focus] then R.Focus(0) end
    end
    for _, t in ipairs(visible) do
        local d = t.def
        local ok, icon = pcall(d.icon)
        t.icon:SetTexture(ok and icon or ICONS[d.key])
        local n = d.badge and select(2, pcall(d.badge))
        if type(n) == "number" and n > 0 then
            t.badge.text:SetText(n > 99 and "99" or tostring(n))
            t.badge:SetWidth(n > 9 and 26 or 20)
            t.badge:Show()
        else
            t.badge:Hide()
        end
        local pip = d.pip and select(2, pcall(d.pip))
        t.pip:SetShown(pip == true)
    end
end

---------------------------------------------------------------------------
-- Using them: a click, a touch, or the pad's focus
---------------------------------------------------------------------------
function R.Tip(t)
    local tip = GameTooltip
    tip:SetOwner(t, left and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
    tip:ClearLines()
    pcall(t.def.tip, tip)
    tip:Show()
end

function R.Run(t, which)
    GameTooltip:Hide()
    local ok, err = pcall(t.def.run, which, t)
    if not ok then IMF.Print(t.def.label .. ": " .. tostring(err)) end
end

R.focus = nil
local function Light(t, on)
    t.glow:SetShown(on)
    t.lit:SetAlpha(on and 0.25 or 0)
end

-- Focus moves by d (0: stays, clamped), or to the first with absolute
function R.Focus(d, absolute)
    if #visible == 0 then R.focus = nil return end
    local i = absolute and d or ((R.focus or 1) + d)
    if i < 1 then i = #visible end
    if i > #visible then i = 1 end
    for _, t in ipairs(tiles) do Light(t, false) end
    R.focus = i
    Light(visible[i], true)
    R.Tip(visible[i])
end

function R.Unfocus()
    for _, t in ipairs(tiles) do Light(t, false) end
    R.focus = nil
    GameTooltip:Hide()
end

function R.Activate(which)
    local t = R.focus and visible[R.focus]
    if t then R.Run(t, which) end
end
