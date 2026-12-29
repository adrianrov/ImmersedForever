-- The settings window: every setting of the core and of each component, in a
-- window in the game's own look (its flat panel, an inset list, its tabs),
-- made for the controller and working with the mouse too.
--   * a tab per component along the bottom (L1 / R1)
--   * its pages down the left (L2 / R2)
--   * the page's settings on the right (the D-pad up / down), each changed in
--     place: left / right (a slider's step, a list's next choice), A to flip
--     a switch or step a list; B or Escape closes
--   * Y (or Ctrl-F) searches every tab: type with the Steam keyboard
--     (Steam + X) or a keyboard, the matches change in place; B clears it
--   * a dot beside every setting not at its default (and on its page); X
--     (Delete, a click on the dot) puts the picked one back
-- What it lists is what the components gave the game's settings window
-- (Options.lua writes both from one call), so nothing is missing from either.
-- What's picked shows in the accent colour (Settings window page).
-- Opened by double-tapping Start, or /imf; out of combat only: the pad's
-- presses are lent to it (override bindings) while it's up.
-- The idea is Improved Forever's configuration panel (Menu.lua, MIT,
-- markgravity); this one is written for Immersed Forever.
local IMF = ImmersedForever
local O = IMF.Options

local M = {}
IMF.Menu = M

local W, H = 860, 560
local CAT_W = 210
local ROW_H = 34
-- (text sizes: the settings and pages, headers, the tip and legend)
local SIZE, HEAD, SMALL = 16, 14, 14
local PAD = 12
-- (a page's line on the left: as tall as they all fit, within these)
local CAT_H, CAT_MIN = 30, 24
-- (under the lists: the tip, three lines of it, then the buttons)
local LEGEND_Y, TIP_H = 12, 52
local GLYPH_MAX = 26
local FOOT = LEGEND_Y + GLYPH_MAX + 2 + TIP_H + 6

local function Accent()
    return IMF.Color(IMF.DB("menu").accent, "gold")
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local frame
local state = { tab = 1, page = 1, row = 1, scroll = 0, catScroll = 0 }
-- (a search: what's typed, its results as a page, the row to go back to)
local search = { query = "", results = nil, row = 1, scroll = 0 }

local function NewFrame(kind, name, parent, template)
    if template then
        local ok, f = pcall(CreateFrame, kind, name, parent, template)
        if ok and f then return f end
    end
    return CreateFrame(kind, name, parent)
end

local function Backdrop(f, bg, edge)
    if not f.SetBackdrop then return end
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 0.92)
    f:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4] or 1)
end

-- (an inset: the game's dark well, or a plain dark box where that's missing)
local function Inset(parent)
    local f = NewFrame("Frame", nil, parent, "InsetFrameTemplate")
    if not f.Bg and not f.NineSlice then
        f = NewFrame("Frame", nil, parent, "BackdropTemplate")
        Backdrop(f, { 0.03, 0.03, 0.04, 0.85 }, { 0.35, 0.3, 0.22 })
    end
    return f
end

local function Text(parent, template, size)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
    if size then
        local file, _, flags = fs:GetFont()
        if file then fs:SetFont(file, size, flags) end
    end
    return fs
end
local function Size(fs, size)
    local file, _, flags = fs:GetFont()
    if file then fs:SetFont(file, size, flags) end
end
-- (glyphs as big as the gamepad bar's, a little smaller in a line of text;
-- never so big that the line of buttons grows into the tip over it)
local function GlyphSize()
    return math.min(GLYPH_MAX, math.floor(((IMF.DB("bar") and IMF.DB("bar").glyphSize) or 36) * 0.7))
end

local rows, cats, tabs = {}, {}, {}
local Render

---------------------------------------------------------------------------
-- Values: read and written straight in the saved settings, applied at once
---------------------------------------------------------------------------
local Get = O.Value
local function Set(item, v)
    if item.bound then
        local ok, err = pcall(item.set, v)
        if not ok then IMF.Print(tostring(err)) end
    else
        IMF.DB(item.section)[item.field] = v
    end
    IMF.ApplyAll()
    PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
end
local function Choices(item)
    local c = item.choices
    if type(c) == "function" then
        local ok, list = pcall(c)
        c = ok and list or {}
    end
    return type(c) == "table" and c or {}
end
local function ChoiceLabel(item, v)
    for _, c in ipairs(Choices(item)) do if c[1] == v then return c[2] end end
    return tostring(v)
end
-- (a value as the window shows it: On / Off, the slider's number, the choice)
local function Shown(item, v)
    if item.kind == "check" then return v and "On" or "Off" end
    if item.kind == "slider" then
        return ((item.decimals and ("%." .. item.decimals .. "f") or "%d")):format(tonumber(v) or 0)
    end
    return ChoiceLabel(item, v)
end

-- Back to its default: X, or a click on the dot
local function Reset(item)
    if item and O.ResetItem(item) then
        PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF or 857)
        return true
    end
    return false
end

-- Change an item: dir -1 / 1 (left / right), 0 (A)
local function Change(item, dir)
    if item.kind == "button" then
        if dir == 0 and item.run then
            local ok, err = pcall(item.run)
            if not ok then IMF.Print(tostring(err)) end
            PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
        end
    elseif item.kind == "check" then
        Set(item, not Get(item))
    elseif item.kind == "slider" then
        local v = tonumber(Get(item)) or item.min
        local step = item.step or 1
        if dir == 0 then dir = 1 end
        v = math.max(item.min, math.min(item.max, v + dir * step))
        v = math.floor(v / step + 0.5) * step
        if item.decimals then v = tonumber(("%." .. item.decimals .. "f"):format(v)) end
        Set(item, v)
    elseif item.kind == "dropdown" then
        local list = Choices(item)
        if #list == 0 then return end
        local cur = Get(item)
        local at = 1
        for i, c in ipairs(list) do if c[1] == cur then at = i end end
        if dir == 0 then dir = 1 end
        at = (at - 1 + dir) % #list + 1
        Set(item, list[at][1])
    end
end

---------------------------------------------------------------------------
-- The pieces: a settings row, a page button, a tab
---------------------------------------------------------------------------
local function Row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, frame.right)
    r:SetHeight(ROW_H)
    r:RegisterForClicks("AnyUp")
    r.focus = r:CreateTexture(nil, "BACKGROUND")
    r.focus:SetAllPoints()
    r.focus:SetTexture("Interface\\Buttons\\WHITE8X8")
    r.bar = r:CreateTexture(nil, "ARTWORK")
    r.bar:SetPoint("TOPLEFT")
    r.bar:SetPoint("BOTTOMLEFT")
    r.bar:SetWidth(3)
    r.bar:SetTexture("Interface\\Buttons\\WHITE8X8")
    r.label = Text(r, "GameFontHighlight", SIZE)
    r.label:SetPoint("LEFT", 22, 0)
    r.label:SetJustifyH("LEFT")
    -- (the dot of a setting not at its default: a click puts it back)
    r.mark = CreateFrame("Button", nil, r)
    r.mark:SetSize(16, 16)
    r.mark:SetPoint("LEFT", 5, 0)
    r.mark.dot = r.mark:CreateTexture(nil, "OVERLAY")
    r.mark.dot:SetSize(9, 9)
    r.mark.dot:SetPoint("CENTER")
    r.mark.dot:SetTexture(IMF.DIAMOND)
    r.mark:SetScript("OnClick", function()
        state.row = r.index
        Reset(r.item)
        Render()
    end)
    r.mark:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Changed", 1, 1, 1)
        GameTooltip:AddLine("Click (or X) to put it back to its default.", nil, nil, nil, true)
        GameTooltip:Show()
    end)
    r.mark:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.value = Text(r, "GameFontNormal", SIZE)
    r.value:SetPoint("RIGHT", -40, 0)
    r.value:SetJustifyH("RIGHT")
    r.left = CreateFrame("Button", nil, r)
    r.left:SetSize(28, 28)
    r.left:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up")
    r.left:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Down")
    r.right = CreateFrame("Button", nil, r)
    r.right:SetSize(28, 28)
    r.right:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
    r.right:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Down")
    r.right:SetPoint("RIGHT", -8, 0)
    r.check = r:CreateTexture(nil, "ARTWORK")
    r.check:SetSize(30, 30)
    r.check:SetPoint("RIGHT", -12, 0)
    r.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
    r.tick = r:CreateTexture(nil, "OVERLAY")
    r.tick:SetSize(30, 30)
    r.tick:SetPoint("CENTER", r.check)
    r.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    -- (a slider's line under its value)
    r.track = r:CreateTexture(nil, "ARTWORK")
    r.track:SetTexture("Interface\\Buttons\\WHITE8X8")
    r.track:SetVertexColor(0, 0, 0, 0.6)
    r.track:SetHeight(4)
    r.fill = r:CreateTexture(nil, "ARTWORK", nil, 1)
    r.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
    r.fill:SetHeight(4)
    r:SetScript("OnClick", function(self, button)
        state.row = self.index
        Change(self.item, button == "RightButton" and -1 or 0)
        Render()
    end)
    r.left:SetScript("OnClick", function() state.row = r.index Change(r.item, -1) Render() end)
    r.right:SetScript("OnClick", function() state.row = r.index Change(r.item, 1) Render() end)
    r:SetScript("OnEnter", function(self)
        if self.item and self.item.tip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.item.label, 1, 1, 1)
            GameTooltip:AddLine(self.item.tip, nil, nil, nil, true)
            GameTooltip:Show()
        end
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rows[i] = r
    return r
end

local function Cat(i)
    local b = cats[i]
    if b then return b end
    b = CreateFrame("Button", nil, frame.left)
    b:SetHeight(30)
    b:RegisterForClicks("AnyUp")
    b.focus = b:CreateTexture(nil, "BACKGROUND")
    b.focus:SetAllPoints()
    b.focus:SetTexture("Interface\\Buttons\\WHITE8X8")
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetTexture("Interface\\Buttons\\WHITE8X8")
    b.hl:SetVertexColor(1, 1, 1, 0.06)
    b.text = Text(b, "GameFontNormal", SIZE)
    b.text:SetPoint("LEFT", 12, 0)
    b.text:SetPoint("RIGHT", -20, 0)
    b.text:SetJustifyH("LEFT")
    -- (a dot: something on this page isn't at its default)
    b.mark = b:CreateTexture(nil, "OVERLAY")
    b.mark:SetSize(8, 8)
    b.mark:SetPoint("RIGHT", -9, 0)
    b.mark:SetTexture(IMF.DIAMOND)
    b:SetScript("OnClick", function(self)
        M.ClearSearch()
        state.page, state.row, state.scroll = self.index, 1, 0
        PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION or 852)
        Render()
    end)
    cats[i] = b
    return b
end

local function Tab(i)
    local t = tabs[i]
    if t then return t end
    t = NewFrame("Button", "ImmersedForeverMenuTab" .. i, frame, "PanelTabButtonTemplate")
    if not t.GetFontString or not t:GetFontString() then
        t = NewFrame("Button", nil, frame, "UIPanelButtonTemplate")
        t:SetSize(140, 24)
    end
    t:SetScript("OnClick", function(self)
        M.ClearSearch()
        state.tab, state.page, state.row, state.scroll = self.index, 1, 1, 0
        PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB or 841)
        Render()
    end)
    t.mark = t:CreateTexture(nil, "OVERLAY")
    t.mark:SetHeight(2)
    t.mark:SetPoint("BOTTOMLEFT", 10, 6)
    t.mark:SetPoint("BOTTOMRIGHT", -10, 6)
    t.mark:SetTexture("Interface\\Buttons\\WHITE8X8")
    tabs[i] = t
    return t
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function CurrentPage()
    local tab = O.tabs[state.tab]
    if search.results then return tab, search.results end
    return tab, tab and tab.pages[state.page]
end

local function Focusable(item) return item and item.kind ~= "header" end

local function VisibleRows()
    return math.floor((frame.right:GetHeight() - 8) / ROW_H)
end

-- The pages down the left: how tall each line is, how many show and how far
-- they're scrolled. All of them when they fit (closer together if need be);
-- past that they scroll, `keep` (the picked page) staying in view.
function M.FitPages(height, count, scroll, keep)
    local space = height - 8
    local h = math.max(CAT_MIN, math.min(CAT_H, math.floor(space / math.max(1, count))))
    local vis = math.max(1, math.min(count, math.floor(space / h)))
    if keep then scroll = math.max(keep - vis, math.min(scroll, keep - 1)) end
    return h, vis, math.max(0, math.min(scroll, count - vis))
end

local function RenderPages(tab, ar, ag, ab)
    local count = #tab.pages
    -- (brought into view when it's picked, not while the wheel looks around)
    local picked = state.tab .. ":" .. state.page
    local keep = picked ~= state.catPicked and state.page or nil
    state.catPicked = picked
    local height = frame.left:GetHeight()
    local h, vis, scroll = M.FitPages(height, count, state.catScroll, keep)
    state.catScroll = scroll
    for n = 1, vis do
        local i = n + scroll
        local p = tab.pages[i]
        local b = Cat(n)
        b.index = i
        b:SetHeight(h)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", frame.left, "TOPLEFT", 4, -4 - (n - 1) * h)
        b:SetPoint("TOPRIGHT", frame.left, "TOPRIGHT", -4, -4 - (n - 1) * h)
        b.text:SetText(p.name)
        local on = i == state.page and not search.results
        b.focus:SetVertexColor(ar, ag, ab, on and 0.22 or 0)
        b.mark:SetVertexColor(ar, ag, ab)
        b.mark:SetShown(O.PageChanged(p))
        b.text:SetTextColor(on and 1 or 0.85, on and 1 or 0.78, on and 1 or 0.55)
        b:Show()
    end
    for n = vis + 1, #cats do cats[n]:Hide() end
    -- (a thin bar at the edge when there are more than show)
    local bar = frame.catBar
    bar:SetShown(vis < count)
    if vis < count then
        local track = height - 8
        bar:SetHeight(track * vis / count)
        bar:ClearAllPoints()
        bar:SetPoint("TOPRIGHT", frame.left, "TOPRIGHT", -4, -4 - track * scroll / count)
        bar:SetVertexColor(ar, ag, ab, 0.6)
    end
end

Render = function()
    if not (frame and frame:IsShown()) then return end
    local ar, ag, ab = Accent()
    local tab, page = CurrentPage()
    if not page then return end
    -- tabs
    local x = 14
    for i, t in ipairs(O.tabs) do
        local b = Tab(i)
        b.index = i
        b:SetText(t.name)
        local fs = b.GetFontString and b:GetFontString()
        if fs then Size(fs, SIZE) end
        if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, b, 16) end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", x, 2)
        x = x + (b:GetWidth() or 120) - 2
        local on = i == state.tab
        if PanelTemplates_SelectTab and PanelTemplates_DeselectTab then
            pcall(on and PanelTemplates_SelectTab or PanelTemplates_DeselectTab, b)
        end
        b.mark:SetVertexColor(ar, ag, ab, on and 1 or 0)
        b:Show()
    end
    for i = #O.tabs + 1, #tabs do tabs[i]:Hide() end
    -- pages
    RenderPages(tab, ar, ag, ab)
    -- rows, scrolled to keep the focused one in view
    local items = page.items
    if not Focusable(items[state.row]) then
        for i = state.row, #items do if Focusable(items[i]) then state.row = i break end end
    end
    local vis = VisibleRows()
    if state.row - state.scroll > vis then state.scroll = state.row - vis end
    if state.row - 1 < state.scroll then state.scroll = math.max(0, state.row - 2) end
    state.scroll = math.max(0, math.min(state.scroll, math.max(0, #items - vis)))
    local width = frame.right:GetWidth() - 8
    for n = 1, vis do
        local i = n + state.scroll
        local item = items[i]
        local r = Row(n)
        if item then
            r.index, r.item = i, item
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", frame.right, "TOPLEFT", 4, -4 - (n - 1) * ROW_H)
            r:SetWidth(width)
            local focused = i == state.row
            r.focus:SetVertexColor(ar, ag, ab, focused and 0.18 or 0)
            r.bar:SetVertexColor(ar, ag, ab, focused and 1 or 0)
            r.label:SetText(item.label or "")
            r.label:ClearAllPoints()
            r.label:SetPoint("LEFT", item.kind == "header" and 12 or 22, 0)
            r.mark:SetShown(O.Changed(item))
            r.mark.dot:SetVertexColor(ar, ag, ab)
            r.check:Hide() r.tick:Hide() r.left:Hide() r.right:Hide() r.track:Hide() r.fill:Hide()
            r.value:SetText("")
            r.value:SetJustifyH("RIGHT")
            if item.kind == "header" then
                r.label:SetFontObject("GameFontNormal")
                Size(r.label, HEAD)
                r.label:SetTextColor(ar, ag, ab)
                r.label:SetWidth(width - 20)
                r.label:SetWordWrap(false)
                r:EnableMouse(false)
            elseif item.kind == "note" then
                r.label:SetFontObject("GameFontHighlight")
                Size(r.label, SIZE)
                r.label:SetTextColor(1, 1, 1)
                r.label:SetWidth(width - 30)
                r.label:SetWordWrap(false)
                r:EnableMouse(true)
            else
                r.label:SetFontObject("GameFontHighlight")
                Size(r.label, SIZE)
                r.label:SetTextColor(1, 1, 1)
                r.label:SetWidth(width * 0.55)
                r:EnableMouse(true)
                local v = Get(item)
                if item.kind == "check" then
                    r.check:Show()
                    r.tick:SetShown(v and true or false)
                    r.tick:SetVertexColor(ar, ag, ab)
                elseif item.kind == "slider" then
                    r.left:Show() r.right:Show()
                    r.left:ClearAllPoints()
                    r.left:SetPoint("RIGHT", r, "RIGHT", -170, 0)
                    local fmt = item.decimals and ("%." .. item.decimals .. "f") or "%d"
                    r.value:ClearAllPoints()
                    r.value:SetPoint("BOTTOM", r, "RIGHT", -96, 1)
                    r.value:SetText(fmt:format(tonumber(v) or 0))
                    r.track:ClearAllPoints()
                    r.track:SetPoint("LEFT", r.left, "RIGHT", 4, -7)
                    r.track:SetPoint("RIGHT", r.right, "LEFT", -4, -7)
                    r.track:Show()
                    local span = (item.max - item.min)
                    local f = span > 0 and ((tonumber(v) or item.min) - item.min) / span or 0
                    r.fill:ClearAllPoints()
                    r.fill:SetPoint("LEFT", r.track, "LEFT")
                    r.fill:SetWidth(math.max(1, (r.track:GetWidth() or 100) * math.max(0, math.min(1, f))))
                    r.fill:SetVertexColor(ar, ag, ab)
                    r.fill:Show()
                elseif item.kind == "dropdown" then
                    r.left:Show() r.right:Show()
                    r.left:ClearAllPoints()
                    r.left:SetPoint("RIGHT", r, "RIGHT", -230, 0)
                    r.value:ClearAllPoints()
                    r.value:SetPoint("LEFT", r.left, "RIGHT", 2, 0)
                    r.value:SetPoint("RIGHT", r.right, "LEFT", -2, 0)
                    r.value:SetJustifyH("CENTER")
                    r.value:SetText(ChoiceLabel(item, v))
                    r.value:SetTextColor(ar, ag, ab)
                elseif item.kind == "button" then
                    local ok, status = pcall(item.status or function() return "" end)
                    status = ok and status or ""
                    r.value:ClearAllPoints()
                    r.value:SetPoint("RIGHT", r, "RIGHT", -16, 0)
                    r.value:SetJustifyH("RIGHT")
                    r.value:SetText(((status ~= "" and ("|cffbbbbbb" .. status .. "|r   ")) or "")
                        .. IMF.Glyphs.Markup("PAD1", GlyphSize()) .. " " .. (item.text or ""))
                end
                if item.kind == "button" then r.value:SetTextColor(ar, ag, ab)
                elseif item.kind ~= "dropdown" then r.value:SetTextColor(1, 0.82, 0) end
            end
            r:Show()
        else
            r:Hide()
        end
    end
    for n = vis + 1, #rows do rows[n]:Hide() end
    -- the title, the scroll hint, the tip of the focused one
    local title = "Immersed Forever: " .. tab.name
    if search.results then
        title = ("Immersed Forever: %d found"):format(search.results.count)
    end
    if frame.SetTitle then pcall(frame.SetTitle, frame, title)
    elseif frame.title then frame.title:SetText(title) end
    local more = #items > vis and ("%d / %d"):format(state.row, #items) or ""
    frame.scrollText:SetText(more)
    local item = items[state.row]
    local tip = item and Focusable(item) and item.tip or ""
    if item and O.Changed(item) then
        tip = (tip ~= "" and (tip .. "  ") or "") .. ("|cff999999Default: %s.|r %s |cff999999puts it back.|r"):format(
            Shown(item, O.Default(item)), IMF.Glyphs.Markup("PAD3", math.floor(GlyphSize() * 0.7)))
    end
    frame.tip:SetText(tip)
    frame.tip:SetTextColor(0.8, 0.8, 0.8)
    M.Legend()
end

---------------------------------------------------------------------------
-- The pad's presses (and the keyboard's), lent while the window is up
---------------------------------------------------------------------------
local function Step(dir)
    local _, page = CurrentPage()
    if not page then return end
    local i = state.row
    repeat i = i + dir until i < 1 or i > #page.items or Focusable(page.items[i])
    if i >= 1 and i <= #page.items then
        state.row = i
        PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
    end
end

-- (a window over this one, the share window: it takes the presses)
local modal

local function Press(name)
    if modal then
        local ok, err = pcall(modal.press, name)
        if not ok then IMF.Print(tostring(err)) end
        Render()
        return
    end
    local tab, page = CurrentPage()
    -- (a tab or a page picked: the search is left)
    if search.results and (name == "TABPREV" or name == "TABNEXT" or name == "PAGEPREV" or name == "PAGENEXT") then
        M.ClearSearch()
        Render()
        return
    end
    if name == "SEARCH" then
        if frame.search then frame.search:SetFocus() end
        return
    elseif name == "RESET" then
        Reset(page and page.items[state.row])
    elseif name == "B" and search.results then
        M.ClearSearch()
    elseif name == "UP" then Step(-1)
    elseif name == "DOWN" then Step(1)
    elseif name == "LEFT" or name == "RIGHT" or name == "A" then
        local item = page and page.items[state.row]
        if item and Focusable(item) then Change(item, name == "LEFT" and -1 or name == "RIGHT" and 1 or 0) end
    elseif name == "B" then M.Close() return
    elseif name == "TABPREV" or name == "TABNEXT" then
        state.tab = (state.tab - 1 + (name == "TABNEXT" and 1 or -1)) % #O.tabs + 1
        state.page, state.row, state.scroll = 1, 1, 0
        PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB or 841)
    elseif name == "PAGEPREV" or name == "PAGENEXT" then
        state.page = (state.page - 1 + (name == "PAGENEXT" and 1 or -1)) % #tab.pages + 1
        state.row, state.scroll = 1, 0
        PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION or 852)
    end
    Render()
end

local NAV = {
    PADDUP = "UP", PADDDOWN = "DOWN", PADDLEFT = "LEFT", PADDRIGHT = "RIGHT", PAD1 = "A", PAD2 = "B",
    PADLSHOULDER = "TABPREV", PADRSHOULDER = "TABNEXT", PADLTRIGGER = "PAGEPREV", PADRTRIGGER = "PAGENEXT",
    PAD3 = "RESET", PAD4 = "SEARCH",
    UP = "UP", DOWN = "DOWN", LEFT = "LEFT", RIGHT = "RIGHT", ENTER = "A", SPACE = "A", ESCAPE = "B",
    DELETE = "RESET", BACKSPACE = "RESET", ["CTRL-F"] = "SEARCH",
    TAB = "PAGENEXT", ["SHIFT-TAB"] = "PAGEPREV", PAGEUP = "TABPREV", PAGEDOWN = "TABNEXT",
}
local REPEAT = { UP = true, DOWN = true, LEFT = true, RIGHT = true }
local PREFIXES = { "", "SHIFT-", "CTRL-", "ALT-" }
local buttons = {}
local held = { name = nil, at = 0 }
-- (a pad press the search box took as well as the binding: once)
local last = { name = nil, at = -1 }
local function PressOnce(name)
    local now = GetTime()
    if last.name == name and last.at == now then return end
    last.name, last.at = name, now
    Press(name)
end

-- A pad press an edit box took (the binding may have it too: once)
function M.PadPress(key)
    local name = NAV[key]
    if name then PressOnce(name) end
end

-- A window over this one takes the pad's presses (press(name)) until it's
-- closed; close() runs when this one closes
function M.SetModal(press, close)
    modal = press and { press = press, close = close } or nil
end

local function MakeButtons()
    for key, name in pairs(NAV) do
        local b = CreateFrame("Button", "ImmersedForeverMenuKey" .. key:gsub("%-", ""), UIParent)
        b:SetSize(1, 1)
        b:RegisterForClicks("AnyDown", "AnyUp")
        b:SetScript("OnClick", function(_, _, down)
            if down == false then
                if held.name == name then held.name = nil end
                return
            end
            if REPEAT[name] then held.name, held.at = name, GetTime() + 0.35 end
            PressOnce(name)
        end)
        buttons[key] = b
    end
end

local function Bind()
    if InCombatLockdown() or not frame then return end
    ClearOverrideBindings(frame)
    for key, b in pairs(buttons) do
        if key:find("^PAD") then
            for _, p in ipairs(PREFIXES) do SetOverrideBindingClick(frame, true, p .. key, b:GetName()) end
        else
            SetOverrideBindingClick(frame, true, key, b:GetName())
        end
    end
end
local function Unbind()
    if frame and not InCombatLockdown() then ClearOverrideBindings(frame) end
end

---------------------------------------------------------------------------
-- Making the window
---------------------------------------------------------------------------
local function Make()
    frame = NewFrame("Frame", "ImmersedForeverMenu", UIParent, "DefaultPanelFlatTemplate")
    if not frame.NineSlice and not frame.Bg then
        frame = NewFrame("Frame", "ImmersedForeverMenu2", UIParent, "BackdropTemplate")
        Backdrop(frame, { 0.06, 0.05, 0.04, 0.96 }, { 0.6, 0.5, 0.3 })
        frame.title = Text(frame, "GameFontNormal")
        frame.title:SetPoint("TOP", 0, -8)
    end
    frame:SetSize(W, H)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()
    local close = NewFrame("Button", nil, frame, "UIPanelCloseButtonDefaultAnchors")
    if not close.GetNormalTexture or not close:GetNormalTexture() then
        close = NewFrame("Button", nil, frame, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", 0, 0)
    end
    close:SetScript("OnClick", function() M.Close() end)
    -- (the search box, over the pages)
    local box = NewFrame("EditBox", "ImmersedForeverMenuSearch", frame, "SearchBoxTemplate")
    if not box.Instructions then
        box = NewFrame("EditBox", "ImmersedForeverMenuSearch2", frame, "InputBoxTemplate")
        box.hint = Text(box, "GameFontDisable", SMALL)
        box.hint:SetPoint("LEFT", 4, 0)
    end
    box:SetAutoFocus(false)
    box:SetHeight(26)
    box:SetPoint("TOPLEFT", PAD + 6, -32)
    box:SetWidth(CAT_W - 8)
    box:SetMaxLetters(40)
    box:HookScript("OnTextChanged", function(self)
        local text = self:GetText() or ""
        if self.hint then self.hint:SetShown(text == "") end
        M.SetQuery(text)
    end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
    end)
    -- (the pad while typing: A done, B clears, the rest as in the list)
    box:HookScript("OnKeyDown", function(self, key)
        if type(key) ~= "string" or not key:find("^PAD") then return end
        local name = NAV[key]
        last.name, last.at = name, GetTime()
        self:ClearFocus()
        if name == "B" then self:SetText("")
        elseif name and name ~= "A" and name ~= "SEARCH" then Press(name) end
    end)
    frame.search = box
    frame.left = Inset(frame)
    frame.left:SetPoint("TOPLEFT", PAD, -30 - 32)
    frame.left:SetPoint("BOTTOMLEFT", PAD, FOOT)
    frame.left:SetWidth(CAT_W)
    frame.left:EnableMouseWheel(true)
    frame.left:SetScript("OnMouseWheel", function(_, delta)
        state.catScroll = state.catScroll - delta
        Render()
    end)
    frame.catBar = frame.left:CreateTexture(nil, "OVERLAY")
    frame.catBar:SetWidth(3)
    frame.catBar:SetTexture("Interface\\Buttons\\WHITE8X8")
    frame.right = Inset(frame)
    frame.right:SetPoint("TOPLEFT", frame.left, "TOPRIGHT", 6, 0)
    frame.right:SetPoint("BOTTOMRIGHT", -PAD, FOOT)
    frame.right:EnableMouseWheel(true)
    frame.right:SetScript("OnMouseWheel", function(_, delta) Step(-delta) Render() end)
    frame.tip = Text(frame, "GameFontHighlight", SMALL)
    -- (the whole width of the window, so the long ones fit over the buttons)
    frame.tip:SetPoint("TOPLEFT", frame.left, "BOTTOMLEFT", 4, -6)
    frame.tip:SetPoint("TOPRIGHT", frame.right, "BOTTOMRIGHT", -64, -6)
    frame.tip:SetJustifyH("LEFT")
    frame.tip:SetJustifyV("TOP")
    frame.tip:SetWordWrap(true)
    frame.tip:SetHeight(TIP_H)
    frame.scrollText = Text(frame, "GameFontDisable", SMALL)
    frame.scrollText:SetPoint("TOPRIGHT", frame.right, "BOTTOMRIGHT", -6, -6)
    frame.legend = Text(frame, "GameFontHighlight", SMALL + 1)
    frame.legend:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", PAD + 4, LEGEND_Y)
    frame:SetScript("OnShow", function() Bind() end)
    frame:SetScript("OnHide", function() Unbind() held.name = nil end)
    frame:SetScript("OnUpdate", function()
        if held.name and GetTime() >= held.at then
            held.at = GetTime() + 0.08
            Press(held.name)
        end
    end)
    MakeButtons()
end

function M.Legend()
    if not frame then return end
    local G = IMF.Glyphs
    local size = GlyphSize()
    local function g(key) return G.Markup(key, size) end
    frame.legend:SetText(("%s Change    %s %s    %s%s Move    %s%s Value    %s %s Tab    %s %s Section"):format(
        g("PAD1"), g("PAD2"), search.results and "Clear search" or "Close",
        g("PADDUP"), g("PADDDOWN"), g("PADDLEFT"), g("PADDRIGHT"),
        g("PADLSHOULDER"), g("PADRSHOULDER"), g("PADLTRIGGER"), g("PADRTRIGGER")))
    local hint = g("PAD4") .. " Search"
    if frame.search.Instructions then frame.search.Instructions:SetText(hint)
    elseif frame.search.hint then frame.search.hint:SetText(hint) end
end

-- Search: the results page while something's typed, back where you were
-- once it's cleared
function M.SetQuery(text)
    text = tostring(text or "")
    if text:match("^%s*$") then
        if search.results then
            search.results = nil
            state.row, state.scroll = search.row, search.scroll
        end
    else
        if not search.results then search.row, search.scroll = state.row, state.scroll end
        search.results = O.Search(text)
        state.row, state.scroll = 1, 0
    end
    search.query = text
    Render()
end

function M.ClearSearch()
    if frame and frame.search and (frame.search:GetText() or "") ~= "" then frame.search:SetText("") end
    M.SetQuery("")
end

function M.Open()
    if InCombatLockdown() then IMF.Print("the settings window opens out of a fight.") return false end
    if not O.tabs or #O.tabs == 0 then return false end
    if not frame then Make() end
    frame:SetScale(IMF.DB("menu").scale or 1)
    state.tab = math.min(state.tab, #O.tabs)
    frame:Show()
    PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN or 839)
    Render()
    return true
end

-- Open on a page: the tab and page by their names (the core's tab first)
function M.OpenAt(tabName, pageName)
    for ti, t in ipairs(O.tabs or {}) do
        if t.name == tabName then
            for pi, p in ipairs(t.pages) do
                if p.name == pageName then
                    M.ClearSearch()
                    state.tab, state.page, state.row, state.scroll = ti, pi, 1, 0
                end
            end
        end
    end
    return M.Open()
end

function M.Close()
    if modal then
        local m = modal
        modal = nil
        if m.close then pcall(m.close) end
    end
    if frame and frame:IsShown() then
        frame:Hide()
        PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_CLOSE or 840)
    end
end

function M.Toggle()
    if frame and frame:IsShown() then M.Close() else M.Open() end
end

-- /imf with nothing after it opens this window
O.Open = M.Open
O.OpenAt = M.OpenAt
IMF.ColorSettings({ "menu.accent" })

-- A setting changed elsewhere (the game's window, /imf): drawn again
function M.Refresh() if frame and frame:IsShown() then Render() end end

---------------------------------------------------------------------------
-- Double-tap Start (out of a fight): the game's menu opens and closes with
-- the two presses, this window opens after
---------------------------------------------------------------------------
local watch = CreateFrame("Frame")
local wasDown, lastPress = false, 0
watch:SetScript("OnUpdate", function()
    local down = IsKeyDown and IsKeyDown("PADFORWARD") and true or false
    if down and not wasDown then
        local now = GetTime()
        if now - lastPress < 0.35 then
            lastPress = 0
            if IMF.DB("menu").doubleStart and not InCombatLockdown() then
                -- (the game's own menu took both presses: open, then closed)
                M.Toggle()
            end
        else
            lastPress = now
        end
    end
    wasDown = down
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent", function() M.Close() end)
