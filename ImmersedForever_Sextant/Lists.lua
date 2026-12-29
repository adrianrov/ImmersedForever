-- The rail's lists: a card beside the rail (Lens's cards' look: dark, fading
-- at its far end, a Morpheus title) with a row per choice. Tracking (each
-- of the game's tracking choices, on or off) and Add-ons (every add-on's
-- minimap button, Addons.lua).
--
-- On the pad (X.Pad): the rail's binding ("Pick on the minimap's rail")
-- takes the D-pad, A, X and B while the rail or a list is up: up / down
-- move, left / right zoom (on the rail), A opens or uses, X is the right
-- click, B steps back, then lets go. Never in a fight (the bindings can't
-- change then); a fight starting closes it. A click anywhere outside the
-- card closes it too, as the game's menus do.
local IMF = ImmersedForever
local X = IMF.Sextant
local GOLD = X.GOLD

---------------------------------------------------------------------------
-- Tracking: the game's choices (C_Minimap on Forever, the old API else)
---------------------------------------------------------------------------
local T = {}
X.Tracking = T

local function Api(name)
    local cm = _G.C_Minimap
    if cm and type(cm[name]) == "function" then return cm[name] end
    local old = rawget(_G, name)
    if type(old) == "function" then return old end
end

function T.Count()
    local f = Api("GetNumTrackingTypes")
    if not f then return 0 end
    local ok, n = pcall(f)
    return ok and X.Num(n, 0) or 0
end

-- { name, texture, active, type, index } (a table on new clients, values on old)
function T.Info(i)
    local f = Api("GetTrackingInfo")
    if not f then return nil end
    local r = { pcall(f, i) }
    if not r[1] then return nil end
    local info
    if type(r[2]) == "table" then
        info = r[2]
    elseif r[2] ~= nil then
        info = { name = r[2], texture = r[3], active = r[4], type = r[5], subType = r[6], spellID = r[7] }
    end
    if info and type(info.name) == "string" then
        info.index = i
        return info
    end
end

-- Choices that are one to a player share a key. Forever has two for bankers
-- (the bank's and the account bank's; the game's own menu shows only the
-- first), and any two of the same name would be as hard to tell apart.
-- Spells stay as they are.
local function Key(info)
    if info.type == "spell" then return nil end
    local f, filters = Api("GetTrackingFilter"), Enum and Enum.MinimapTrackingFilter
    if f and type(filters) == "table" then
        local ok, filter = pcall(f, info.index)
        local id = ok and type(filter) == "table" and filter.filterID
        if id and (id == filters.Banker or id == filters.AccountBanker) then return "banker" end
    end
    return info.name
end

-- Each choice once. One that stands for several has their indexes in
-- "also", and is on when any of them is
function T.List()
    local list, byKey = {}, {}
    for i = 1, T.Count() do
        local info = T.Info(i)
        local key = info and Key(info)
        local first = key and byKey[key]
        if first then
            first.also = first.also or {}
            first.also[#first.also + 1] = i
            first.active = first.active or info.active
        elseif info then
            list[#list + 1] = info
            if key then byKey[key] = info end
        end
    end
    return list
end

-- also: the other indexes the same row stands for
function T.Set(i, on, also)
    local f = Api("SetTracking")
    if not f then return end
    pcall(f, i, on and true or false)
    for _, other in ipairs(also or {}) do pcall(f, other, on and true or false) end
end

-- The tile's icon: what you track now (a spell's: herbs, minerals...)
function T.Icon()
    for _, info in ipairs(T.List()) do
        if info.active and info.texture and info.type == "spell" then return info.texture end
    end
    for _, info in ipairs(T.List()) do
        if info.active and info.texture then return info.texture end
    end
end

---------------------------------------------------------------------------
-- The card
---------------------------------------------------------------------------
local L = {}
X.Lists = L

local ROWS = 10
local card = CreateFrame("Frame", "ImmersedForeverSextantCard", UIParent)
card:SetFrameStrata("DIALOG")
card:SetSize(300, 200)
card:EnableMouse(true)
card:Hide()
L.card = card

card.fade = card:CreateTexture(nil, "BACKGROUND")
card.fade:SetTexture(IMF.WHITE)
card.fade:SetPoint("TOPLEFT")
card.fade:SetPoint("BOTTOMLEFT")
card.fade:SetWidth(40)
card.solid = card:CreateTexture(nil, "BACKGROUND")
card.solid:SetTexture(IMF.WHITE)
card.solid:SetVertexColor(0, 0, 0, 0.82)
card.solid:SetPoint("TOPLEFT", card.fade, "TOPRIGHT")
card.solid:SetPoint("BOTTOMRIGHT")
if not pcall(function()
    card.fade:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, 0.82))
end) then card.fade:SetVertexColor(0, 0, 0, 0.4) end
card.title = IMF.Text(card, IMF.FONT, 19, "OUTLINE")
card.title:SetPoint("TOPLEFT", 34, -12)
card.title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
card.hint = IMF.Text(card, IMF.FONT_PLAIN, 14, "OUTLINE")
card.hint:SetPoint("BOTTOMLEFT", 34, 10)
card.hint:SetTextColor(0.85, 0.8, 0.7)
card.empty = IMF.Text(card, IMF.FONT_PLAIN, 15, "OUTLINE")
card.empty:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -12)
card.empty:SetTextColor(0.7, 0.7, 0.7)

local rows = {}
local function Row(i)
    if rows[i] then return rows[i] end
    local r = CreateFrame("Button", nil, card)
    r:RegisterForClicks("AnyUp")
    r.pick = r:CreateTexture(nil, "BACKGROUND")
    r.pick:SetTexture(IMF.WHITE)
    r.pick:SetAllPoints()
    r.pick:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.28)
    pcall(function()
        r.pick:SetGradient("HORIZONTAL", CreateColor(GOLD[1], GOLD[2], GOLD[3], 0.3), CreateColor(GOLD[1], GOLD[2], GOLD[3], 0))
    end)
    r.bar = r:CreateTexture(nil, "BORDER")
    r.bar:SetTexture(IMF.WHITE)
    r.bar:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1)
    r.bar:SetPoint("TOPLEFT")
    r.bar:SetPoint("BOTTOMLEFT")
    r.bar:SetWidth(2)
    r.mark = X.Diamond(r, 18, "ARTWORK")
    r.mark:SetPoint("CENTER", r, "LEFT", 20, 0)
    r.icon = X.Masked(r, nil, 22, "OVERLAY")
    r.icon:SetPoint("CENTER", r, "LEFT", 20, 0)
    r.text = IMF.Text(r, IMF.FONT_PLAIN, 17, "OUTLINE")
    r.text:SetPoint("LEFT", 40, 0)
    r.text:SetPoint("RIGHT", -8, 0)
    r.text:SetJustifyH("LEFT")
    r:SetScript("OnClick", function(self, button)
        L.pick = self.index
        L.Press(button == "RightButton" and "X" or "A")
    end)
    r:SetScript("OnEnter", function(self)
        L.pick = self.index
        L.Draw()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rows[i] = r
    return r
end

---------------------------------------------------------------------------
-- What each list shows and does
---------------------------------------------------------------------------
local KINDS = {
    tracking = {
        title = "Tracking",
        items = function()
            local list = {}
            for _, info in ipairs(T.List()) do
                list[#list + 1] = { label = info.name, icon = info.texture, on = info.active and true or false,
                    index = info.index, also = info.also }
            end
            return list
        end,
        empty = "Nothing to track here.",
        hint = function() return L.Glyph("A") .. " On / off    " .. L.Glyph("B") .. " Close" end,
        use = function(item)
            T.Set(item.index, not item.on, item.also)
            return "refresh"
        end,
    },
    addons = {
        title = "Add-ons",
        items = function()
            local list = {}
            for _, a in ipairs(X.Addons.List()) do
                list[#list + 1] = { label = a.label, icon = a.icon, on = true, item = a }
            end
            return list
        end,
        empty = "No add-on has a minimap button.",
        hint = function() return L.Glyph("A") .. " Open    " .. L.Glyph("X") .. " Options    " .. L.Glyph("B") .. " Close" end,
        use = function(item, which, row)
            X.Addons.Use(item.item, which == "X" and "RightButton" or "LeftButton", row)
        end,
        tip = function(item, row) X.Addons.Tip(item.item, row) end,
    },
}
L.KINDS = KINDS

function L.Glyph(key)
    local G = IMF.Glyphs
    if G and G.Markup then
        local ok, m = pcall(G.Markup, key, 18)
        if ok and m then return m end
    end
    return "[" .. key .. "]"
end

L.kind, L.items, L.pick, L.top = nil, {}, 1, 1

function L.IsOpen() return L.kind ~= nil end

-- Drawn again: rows from the top shown, the picked one lit
function L.Draw()
    local k = KINDS[L.kind]
    if not k then return end
    local s = X.S()
    local size = s.listSize or 17
    local rowH = math.max(26, size + 12)
    local n = #L.items
    L.pick = math.max(1, math.min(n, L.pick))
    if L.pick < L.top then L.top = L.pick end
    if L.pick > L.top + ROWS - 1 then L.top = L.pick - ROWS + 1 end
    card.title:SetText(k.title)
    IMF.SetFont(card.title, IMF.FontFile(s.font), size + 2, "OUTLINE")
    card.hint:SetText(k.hint())
    card.empty:SetText(n == 0 and k.empty or "")
    local width = 260
    for i = 1, ROWS do
        local r = Row(i)
        local item = L.items[L.top + i - 1]
        if item then
            r.index = L.top + i - 1
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", card, "TOPLEFT", 28, -(size + 22) - (i - 1) * rowH)
            r:SetSize(width, rowH)
            IMF.SetFont(r.text, IMF.FONT_PLAIN, size, "OUTLINE")
            r.text:SetText(item.label)
            r.icon:SetTexture(item.icon)
            r.icon:SetShown(item.icon ~= nil)
            r.mark:SetShown(item.icon == nil)
            local picked = r.index == L.pick
            r.pick:SetShown(picked)
            r.bar:SetShown(picked)
            local on = item.on
            r.text:SetTextColor(on and 1 or 0.55, on and 1 or 0.55, on and 1 or 0.55)
            r.icon:SetDesaturated(not on)
            r.icon:SetAlpha(on and 1 or 0.6)
            r:Show()
            if picked and k.tip and card:IsShown() then pcall(k.tip, item, r) end
        else
            r:Hide()
        end
    end
    local shown = math.min(ROWS, n)
    card:SetSize(width + 40, (size + 22) + math.max(1, shown) * rowH + 40)
end

-- Opened beside the rail (its far side from the map)
function L.Open(kind, anchor)
    if not KINDS[kind] then return false end
    if L.kind == kind then L.Close() return false end
    L.kind, L.tile, L.leaving = kind, anchor, nil
    L.items = KINDS[kind].items()
    L.pick, L.top = 1, 1
    local s = X.S()
    card:ClearAllPoints()
    local at = anchor or X.holder
    if s.buttonSide == "right" then
        card:SetPoint("TOPLEFT", at, "TOPRIGHT", 8, 10)
    else
        card:SetPoint("TOPRIGHT", at, "TOPLEFT", -8, 10)
    end
    card:SetClampedToScreen(true)
    card:Show()
    card:RegisterEvent("GLOBAL_MOUSE_DOWN")
    card:RegisterEvent("GLOBAL_MOUSE_UP")
    L.Draw()
    if X.Pad then X.Pad.ListOpened() end
    return true
end

function L.Close(quiet)
    if not L.kind then return end
    L.kind, L.tile, L.leaving = nil, nil, nil
    L.items = {}
    card:UnregisterEvent("GLOBAL_MOUSE_DOWN")
    card:UnregisterEvent("GLOBAL_MOUSE_UP")
    card:Hide()
    GameTooltip:Hide()
    if X.Addons and X.Addons.Back then X.Addons.Back() end
    if not quiet and X.Pad then X.Pad.ListClosed() end
end

-- A click outside the card closes it and lets go of the pad. Not one on the
-- tile that opened it: that tile's own click closes it. While an add-on's
-- button is out on its row, its menu may hang from it, so the card waits
-- until that click is done.
card:SetScript("OnEvent", function(_, event, button)
    if not L.kind or (button ~= "LeftButton" and button ~= "RightButton") then return end
    if event == "GLOBAL_MOUSE_DOWN" then
        L.leaving = nil
        if card:IsMouseOver() or (L.tile and L.tile:IsMouseOver()) then return end
        if X.Addons.InUse() then L.leaving = L.kind else X.Pad.Stop() end
    elseif L.leaving then
        C_Timer.After(0, function()
            if L.leaving and L.leaving == L.kind then X.Pad.Stop() end
        end)
    end
end)

function L.Move(d)
    if not L.kind then return end
    L.pick = L.pick + d
    if L.pick < 1 then L.pick = #L.items end
    if L.pick > #L.items then L.pick = 1 end
    L.Draw()
end

-- A or X on the picked row
function L.Press(which)
    local k = KINDS[L.kind]
    local item = L.items[L.pick]
    if not (k and item) then return end
    local row
    for _, r in ipairs(rows) do if r.index == L.pick and r:IsShown() then row = r end end
    local result = k.use(item, which, row)
    if result == "refresh" then
        L.items = k.items()
        L.Draw()
    end
end

---------------------------------------------------------------------------
-- The pad: the rail, then a list
---------------------------------------------------------------------------
local P = {}
X.Pad = P

local KEYS = {
    PADDUP = "UP", PADDDOWN = "DOWN", PADDLEFT = "LEFT", PADDRIGHT = "RIGHT",
    PAD1 = "A", PAD2 = "B", PAD3 = "X",
    UP = "UP", DOWN = "DOWN", LEFT = "LEFT", RIGHT = "RIGHT", ENTER = "A", ESCAPE = "B",
}
local PREFIXES = { "", "SHIFT-", "CTRL-", "ALT-" }
local owner = CreateFrame("Frame", nil, UIParent)
local buttons = {}
for key, name in pairs(KEYS) do
    local b = CreateFrame("Button", "ImmersedForeverSextantKey" .. key, UIParent)
    b:SetSize(1, 1)
    b:RegisterForClicks("AnyDown")
    b:SetScript("OnClick", function() P.Press(name) end)
    buttons[key] = b
end

P.mode = nil         -- "rail" (picking a tile), "list" (a list opened by a click)
P.bound = false

local function Bind()
    if InCombatLockdown() then return false end
    ClearOverrideBindings(owner)
    for key, b in pairs(buttons) do
        if key:find("^PAD") then
            for _, p in ipairs(PREFIXES) do SetOverrideBindingClick(owner, true, p .. key, b:GetName()) end
        else
            SetOverrideBindingClick(owner, true, key, b:GetName())
        end
    end
    P.bound = true
    return true
end
local function Unbind()
    if P.bound and not InCombatLockdown() then ClearOverrideBindings(owner) end
    P.bound = false
end

-- The rail's binding: start picking on the rail (again: stop)
function P.Toggle()
    if P.mode then P.Stop() return end
    if not X.Taken() or not X.holder:IsShown() then return end
    if InCombatLockdown() then IMF.Print("The minimap's rail opens out of a fight.") return end
    if not Bind() then return end
    P.mode = "rail"
    if X.Rail then X.Rail.Focus(1, true) end
end

function P.Stop()
    L.Close(true)
    if X.Rail then X.Rail.Unfocus() end
    Unbind()
    P.mode = nil
end

-- A list opened by a click or the touchpad: the pad can use it too
function P.ListOpened()
    if P.mode then return end
    if Bind() then P.mode = "list" end
end

-- A list closed: back on the rail when it was opened from there
function P.ListClosed()
    if P.mode == "list" then P.Stop() end
end

function P.Press(name)
    if L.IsOpen() then
        if name == "UP" then L.Move(-1)
        elseif name == "DOWN" then L.Move(1)
        elseif name == "A" or name == "X" then L.Press(name)
        elseif name == "B" then
            L.Close(true)
            if P.mode == "rail" then
                if X.Rail then X.Rail.Focus(0) end
            else
                P.Stop()
            end
        end
        return
    end
    if P.mode ~= "rail" then return end
    if name == "UP" then X.Rail.Focus(-1)
    elseif name == "DOWN" then X.Rail.Focus(1)
    elseif name == "LEFT" then X.Zoom(-1)
    elseif name == "RIGHT" then X.Zoom(1)
    elseif name == "A" or name == "X" then X.Rail.Activate(name)
    elseif name == "B" then P.Stop()
    end
end

-- (a fight starting: let go of the pad while we still may)
owner:RegisterEvent("PLAYER_REGEN_DISABLED")
owner:SetScript("OnEvent", function()
    if P.mode then P.Stop() else L.Close(true) end
end)
