-- The settings window: every setting of the core and of each component, in a
-- window in the game's own look (its portrait window, as the character's
-- and the bank's, with its icon tabs down the right side), made for the
-- controller and working with the mouse too.
--   * a tab per component down the right side, by its icon (L1 / R1); the
--     picked one's icon, name and what it's for along the top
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
-- (the top: the picked tab's name and what it's for, the search box; the
-- lists start under it)
local TOP = 68
-- (a side tab: the game's own art, 45 x 60 with 5 of it clear at the foot,
-- one every TAB_STEP; the rail starts RAIL_Y down, a glyph's room above
-- the tabs and one below)
local TAB_W, TAB_H, TAB_STEP = 45, 60, 57
local RAIL_Y, RAIL_GLYPH = 26, 28
-- (a page's line on the left: as tall as they all fit, within these)
local CAT_H, CAT_MIN = 30, 24
-- (under the lists: the tip, three lines of it, then the buttons)
local LEGEND_Y, TIP_H = 12, 52
local LEGEND_H = 26   -- (the buttons' glyphs, taller than their words)
local FOOT = LEGEND_Y + LEGEND_H + 2 + TIP_H + 6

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

-- (an atlas, when this client has it: false when not)
local function Atlas(tex, name, own)
    local info = C_Texture and C_Texture.GetAtlasInfo
    if info and not info(name) then return false end
    return (pcall(tex.SetAtlas, tex, name, own))
end
local WHITE = "Interface\\Buttons\\WHITE8X8"
local function Plain(parent, layer, sub, r, g, b, a)
    local t = parent:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(WHITE)
    if r then t:SetVertexColor(r, g, b, a or 1) end
    return t
end
-- (a colour fading out to the right: what's picked)
local function Fade(tex, r, g, b, from, to)
    if not (CreateColor and tex.SetGradient
        and pcall(tex.SetGradient, tex, "HORIZONTAL", CreateColor(r, g, b, from), CreateColor(r, g, b, to))) then
        tex:SetVertexColor(r, g, b, (from + to) / 2)
    end
end
-- (the game's gold art in the accent colour)
local function Tint(tex, r, g, b)
    if tex.SetDesaturated then tex:SetDesaturated(true) end
    tex:SetVertexColor(r, g, b)
end
-- (an icon of the game's without its grey edge)
local function Icon(tex, icon)
    tex:SetTexture(icon or 134400)
    tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
end

-- (an inset: the game's dark well, or a plain dark box where that's missing)
local function Inset(parent)
    local f = NewFrame("Frame", nil, parent, "InsetFrameTemplate")
    if not f.Bg and not f.NineSlice then
        f = NewFrame("Frame", nil, parent, "BackdropTemplate")
        Backdrop(f, { 0.03, 0.03, 0.04, 0.95 }, { 0.35, 0.3, 0.22 })
        return f
    end
    -- (the character window's dark leather in it)
    local ground = f:CreateTexture(nil, "BACKGROUND", nil, 2)
    ground:SetPoint("TOPLEFT", 2, -2)
    ground:SetPoint("BOTTOMRIGHT", -2, 2)
    if not Atlas(ground, "UI-Character-Info-General-BG") then
        ground:SetColorTexture(0.05, 0.035, 0.025, 1)
    end
    return f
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
-- (from a row's right side: its edge, an arrow, a slider's groove, a choice's
-- box with the arrows in it)
local EDGE, ARROW, TRACK, BOX = 12, 22, 150, 262
local function Row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, frame.right)
    r:SetHeight(ROW_H)
    r:RegisterForClicks("AnyUp")
    r.focus = Plain(r, "BACKGROUND")
    r.focus:SetAllPoints()
    r.bar = Plain(r, "ARTWORK")
    r.bar:SetPoint("TOPLEFT")
    r.bar:SetPoint("BOTTOMLEFT")
    r.bar:SetWidth(3)
    -- (a faint line under each, the accent's under a header)
    r.rule = Plain(r, "BACKGROUND", 1)
    r.rule:SetPoint("BOTTOMLEFT", 8, 0)
    r.rule:SetPoint("BOTTOMRIGHT", -8, 0)
    r.rule:SetHeight(1)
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
    r.value:SetJustifyH("RIGHT")
    -- (the box a choice or a button sits in)
    r.edge = Plain(r, "BORDER", 1, 0.36, 0.29, 0.19)
    r.box = Plain(r, "BORDER", 2, 0.03, 0.025, 0.02)
    r.box:SetPoint("TOPLEFT", r.edge, "TOPLEFT", 1, -1)
    r.box:SetPoint("BOTTOMRIGHT", r.edge, "BOTTOMRIGHT", -1, 1)
    local function Arrow(atlas, w, h, file)
        local a = CreateFrame("Button", nil, r)
        a:SetSize(ARROW, ROW_H - 4)
        a.art = a:CreateTexture(nil, "ARTWORK")
        a.art:SetPoint("CENTER")
        if Atlas(a.art, atlas) then
            a.art:SetSize(w, h)
        else
            a.art:SetTexture(file)
            a.art:SetSize(28, 28)
        end
        return a
    end
    r.left = Arrow("Minimal_SliderBar_Button_Left", 11, 19, "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up")
    r.right = Arrow("Minimal_SliderBar_Button_Right", 9, 18, "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
    r.right:SetPoint("RIGHT", -EDGE, 0)
    r.check = r:CreateTexture(nil, "ARTWORK")
    r.check:SetPoint("RIGHT", -EDGE, 0)
    r.tick = r:CreateTexture(nil, "OVERLAY")
    r.tick:SetPoint("CENTER", r.check)
    for tex, art in pairs({ [r.check] = { "checkbox-minimal", "UI-CheckBox-Up" },
        [r.tick] = { "checkmark-minimal", "UI-CheckBox-Check" } }) do
        tex:SetSize(28, 27)
        if not Atlas(tex, art[1]) then tex:SetTexture("Interface\\Buttons\\" .. art[2]) end
    end
    -- (a slider: the game's groove, filled up to its diamond)
    r.track = CreateFrame("Frame", nil, r)
    r.track:SetPoint("RIGHT", r.right, "LEFT", 0, 0)
    r.track:SetSize(TRACK, 17)
    local from, to = r.track:CreateTexture(nil, "BACKGROUND"), r.track:CreateTexture(nil, "BACKGROUND")
    local mid = r.track:CreateTexture(nil, "BACKGROUND")
    if Atlas(from, "Minimal_SliderBar_Left") and Atlas(to, "Minimal_SliderBar_Right")
        and Atlas(mid, "_Minimal_SliderBar_Middle") then
        from:SetSize(11, 17)
        from:SetPoint("LEFT")
        to:SetSize(11, 17)
        to:SetPoint("RIGHT")
        mid:SetPoint("TOPLEFT", from, "TOPRIGHT")
        mid:SetPoint("BOTTOMRIGHT", to, "BOTTOMLEFT")
    else
        mid:SetTexture(WHITE)
        mid:SetVertexColor(0, 0, 0, 0.6)
        mid:SetPoint("LEFT")
        mid:SetPoint("RIGHT")
        mid:SetHeight(6)
    end
    r.fill = Plain(r.track, "ARTWORK")
    r.fill:SetPoint("LEFT", 4, 0)
    r.fill:SetHeight(4)
    r.thumb = r.track:CreateTexture(nil, "OVERLAY")
    r.thumb:SetSize(20, 19)
    if not Atlas(r.thumb, "Minimal_SliderBar_Button") then r.thumb:SetTexture(IMF.DIAMOND) end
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
    b.focus = Plain(b, "BACKGROUND")
    b.focus:SetAllPoints()
    b.bar = Plain(b, "ARTWORK")
    b.bar:SetPoint("TOPLEFT")
    b.bar:SetPoint("BOTTOMLEFT")
    b.bar:SetWidth(3)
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

-- A tab down the right side: the game's side tab (as its character and bank
-- windows have), an icon filling it. Its pieces are sized here rather than
-- by the game's template, which goes by what its art says. The Handbook's
-- window has them too, and its tab on the game's own windows.
function IMF.SideTab(name, parent)
    local t = CreateFrame("Button", name, parent)
    t:SetSize(TAB_W, TAB_STEP)
    t:RegisterForClicks("AnyUp")
    local function Art(layer, sub, atlas)
        local tex = t:CreateTexture(nil, layer, nil, sub)
        tex:SetPoint("TOPLEFT")
        tex:SetSize(TAB_W, TAB_H)
        return tex, Atlas(tex, atlas)
    end
    local back, found = Art("BACKGROUND", 0, "common-sidetab")
    if not found then
        back:SetColorTexture(0.1, 0.08, 0.05, 0.95)
        back:SetSize(TAB_W, TAB_STEP - 2)
    end
    -- (inside the art's rim: 37 x 47, its right corners cut)
    t.icon = t:CreateTexture(nil, "ARTWORK")
    t.icon:SetPoint("TOPLEFT", 1.5, -6.5)
    t.icon:SetSize(37, 47)
    local mask = t.CreateMaskTexture and t:CreateMaskTexture()
    if mask and Atlas(mask, "common-sidetab-mask") then
        -- (its shape is 45 x 44 of its 55 x 60, 2 in and 8 down: stretched over the icon)
        mask:SetSize(55 * 37 / 45, 60 * 47 / 44)
        mask:SetPoint("TOPLEFT", t.icon, "TOPLEFT", -2 * 37 / 45, 8 * 47 / 44)
        t.icon:AddMaskTexture(mask)
    end
    t.shade = Plain(t, "ARTWORK", 1, 0, 0, 0, 0.35)
    t.shade:SetAllPoints(t.icon)
    if mask then t.shade:AddMaskTexture(mask) end
    t.glow, found = Art("OVERLAY", 0, "common-sidetab-selected")
    if not found then t.glow:SetColorTexture(1, 1, 1, 0.3) end
    local hover
    hover, found = Art("HIGHLIGHT", 0, "common-sidetab-hover")
    if not found then hover:SetColorTexture(1, 1, 1, 0.12) end
    function t:Set(icon, on, r, g, b)
        Icon(self.icon, icon)
        -- (the icon is square, its place taller: its sides cut, not squeezed)
        self.icon:SetTexCoord(0.16, 0.84, 0.07, 0.93)
        self.shade:SetShown(not on)
        self.glow:SetShown(on and true or false)
        Tint(self.glow, r, g, b)
    end
    return t
end
IMF.SIDE_TAB_STEP, IMF.SIDE_TAB_WIDTH = TAB_STEP, TAB_W

local function Tab(i)
    local t = tabs[i]
    if t then return t end
    t = IMF.SideTab("ImmersedForeverMenuTab" .. i, frame.rail)
    t:SetPoint("TOPLEFT", 0, -RAIL_GLYPH - (i - 1) * TAB_STEP)
    t:SetScript("OnClick", function(self)
        M.ClearSearch()
        state.tab, state.page, state.row, state.scroll = self.index, 1, 1, 0
        PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB or 841)
        Render()
    end)
    t:SetScript("OnEnter", function(self)
        local tab = O.tabs[self.index]
        if not tab then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(tab.name, 1, 1, 1)
        if tab.about then GameTooltip:AddLine(tab.about, nil, nil, nil, true) end
        GameTooltip:Show()
    end)
    t:SetScript("OnLeave", function() GameTooltip:Hide() end)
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

-- The tabs down the side: their size, 1 until there are more than fit (8),
-- then smaller together, so none is out of reach
function M.FitTabs(count)
    local room = H - RAIL_Y - 2 * RAIL_GLYPH
    return math.min(1, (room + 2 * RAIL_GLYPH) / (math.max(1, count) * TAB_STEP + 2 * RAIL_GLYPH))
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
        b.focus:SetShown(on)
        b.bar:SetShown(on)
        Fade(b.focus, ar, ag, ab, 0.42, 0.04)
        b.bar:SetVertexColor(ar, ag, ab)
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
    local count = #O.tabs
    frame.rail:SetScale(M.FitTabs(count))
    for i, t in ipairs(O.tabs) do
        local b = Tab(i)
        b.index = i
        b:Set(t.icon, i == state.tab and not search.results, ar, ag, ab)
        b:Show()
    end
    for i = count + 1, #tabs do tabs[i]:Hide() end
    frame.railNext:SetPoint("TOP", frame.rail, "TOP", 0, -RAIL_GLYPH - count * TAB_STEP - 4)
    -- the top: whose settings these are
    local found = search.results
    Icon(frame.face, not found and tab.icon or found and 134442 or nil)
    frame.name:SetText(found and "Search" or tab.name)
    frame.name:SetTextColor(ar, ag, ab)
    frame.about:SetText(not found and (tab.about or "")
        or ("%d %s found, on every tab"):format(found.count, found.count == 1 and "setting" or "settings"))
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
            r.focus:SetShown(focused)
            r.bar:SetShown(focused)
            Fade(r.focus, ar, ag, ab, 0.36, 0.04)
            r.bar:SetVertexColor(ar, ag, ab)
            if item.kind == "header" then Fade(r.rule, ar, ag, ab, 0.7, 0)
            else Fade(r.rule, 1, 0.9, 0.7, 0.08, 0.08) end
            r.label:SetText(item.label or "")
            r.label:ClearAllPoints()
            r.label:SetPoint("LEFT", item.kind == "header" and 12 or 22, 0)
            r.mark:SetShown(O.Changed(item))
            r.mark.dot:SetVertexColor(ar, ag, ab)
            r.check:Hide() r.tick:Hide() r.left:Hide() r.right:Hide() r.track:Hide() r.edge:Hide() r.box:Hide()
            r.value:ClearAllPoints()
            Size(r.value, SIZE)
            r.value:SetWordWrap(false)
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
                -- (a choice's box is the widest: the words stop before it)
                r.label:SetWidth(width - (item.kind == "check" and 90 or BOX + EDGE + 30))
                r:EnableMouse(true)
                local v = Get(item)
                if item.kind == "check" then
                    r.check:Show()
                    r.tick:SetShown(v and true or false)
                    Tint(r.tick, ar, ag, ab)
                elseif item.kind == "slider" then
                    r.left:Show() r.right:Show()
                    r.left:ClearAllPoints()
                    r.left:SetPoint("RIGHT", r.track, "LEFT", 0, 0)
                    r.value:SetPoint("RIGHT", r.left, "LEFT", -6, 0)
                    local fmt = item.decimals and ("%." .. item.decimals .. "f") or "%d"
                    r.value:SetText(fmt:format(tonumber(v) or 0))
                    r.track:Show()
                    local span = (item.max - item.min)
                    local f = span > 0 and ((tonumber(v) or item.min) - item.min) / span or 0
                    -- (the diamond's middle runs from 8 in to 8 from the end)
                    local at = 8 + (TRACK - 16) * math.max(0, math.min(1, f))
                    r.fill:SetWidth(at - 4)
                    r.fill:SetVertexColor(ar, ag, ab)
                    r.thumb:ClearAllPoints()
                    r.thumb:SetPoint("CENTER", r.track, "LEFT", at, 0)
                elseif item.kind == "dropdown" then
                    r.edge:Show() r.box:Show()
                    r.edge:ClearAllPoints()
                    r.edge:SetPoint("RIGHT", -EDGE, 0)
                    r.edge:SetSize(BOX, ROW_H - 6)
                    r.left:Show() r.right:Show()
                    r.left:ClearAllPoints()
                    r.left:SetPoint("LEFT", r.edge, "LEFT", 0, 0)
                    r.value:SetPoint("LEFT", r.left, "RIGHT", 2, 0)
                    r.value:SetPoint("RIGHT", r.right, "LEFT", -2, 0)
                    r.value:SetJustifyH("CENTER")
                    r.value:SetText(ChoiceLabel(item, v))
                    -- (a long one: smaller, then on two lines)
                    local room = BOX - 2 * ARROW - 4
                    local function Long()
                        local w = r.value:GetUnboundedStringWidth()
                        return IMF.Number(w) and w > room
                    end
                    if Long() then Size(r.value, 14) end
                    if Long() then
                        Size(r.value, 12)
                        r.value:SetWordWrap(true)
                    end
                    r.value:SetTextColor(ar, ag, ab)
                elseif item.kind == "button" then
                    local ok, status = pcall(item.status or function() return "" end)
                    status = ok and status or ""
                    r.edge:Show() r.box:Show()
                    r.value:SetPoint("RIGHT", r, "RIGHT", -EDGE - 14, 0)
                    r.value:SetText(((status ~= "" and ("|cffbbbbbb" .. status .. "|r   ")) or "")
                        .. IMF.Glyphs.Markup("PAD1", SIZE) .. " " .. (item.text or ""))
                    r.edge:ClearAllPoints()
                    r.edge:SetPoint("RIGHT", -EDGE, 0)
                    r.edge:SetSize(math.max(110, (r.value:GetStringWidth() or 100) + 28), ROW_H - 6)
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
    -- the scroll hint, the tip of the focused one
    local more = #items > vis and ("%d / %d"):format(state.row, #items) or ""
    frame.scrollText:SetText(more)
    local item = items[state.row]
    local tip = item and Focusable(item) and item.tip or ""
    if item and O.Changed(item) then
        tip = (tip ~= "" and (tip .. "  ") or "") .. ("|cff999999Default: %s.|r %s |cff999999puts it back.|r"):format(
            Shown(item, O.Default(item)), IMF.Glyphs.Markup("PAD3", SMALL))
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
    frame = NewFrame("Frame", "ImmersedForeverMenu", UIParent, "PortraitFrameTemplate")
    local title
    if frame.NineSlice then
        title = frame.TitleContainer and frame.TitleContainer.TitleText
        -- (its grey rock: the bank's stone over it, dark, as Satchel's vault)
        local ground = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
        ground:SetPoint("TOPLEFT", 2, -21)
        ground:SetPoint("BOTTOMRIGHT", -2, 2)
        if Atlas(ground, "bank-frame-background") then ground:SetVertexColor(0.42, 0.42, 0.45)
        else ground:SetColorTexture(0.05, 0.05, 0.055, 1) end
        if frame.TopTileStreaks then frame.TopTileStreaks:Hide() end
        frame.face = frame.PortraitContainer and frame.PortraitContainer.portrait
    else
        frame = NewFrame("Frame", "ImmersedForeverMenu2", UIParent, "BackdropTemplate")
        Backdrop(frame, { 0.06, 0.05, 0.04, 0.96 }, { 0.6, 0.5, 0.3 })
    end
    if not title then
        title = Text(frame, "GameFontNormal")
        title:SetPoint("TOP", 0, -6)
    end
    title:SetText("Immersed Forever settings")
    if not frame.face then
        frame.face = frame:CreateTexture(nil, "ARTWORK")
        frame.face:SetSize(44, 44)
        frame.face:SetPoint("TOPLEFT", 10, -14)
    end
    frame:SetSize(W, H)
    -- (the tabs stick out on the right: the two centred together)
    frame:SetPoint("CENTER", -TAB_W / 2, 0)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:SetClampRectInsets(0, TAB_W, 0, 0)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()
    local close = frame.CloseButton
    if not close then
        close = NewFrame("Button", nil, frame, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", 0, 0)
    end
    close:SetScript("OnClick", function() M.Close() end)
    -- (whose settings: the name, what it's for)
    frame.name = Text(frame, "GameFontNormal")
    IMF.SetFont(frame.name, IMF.FONT, 21)
    frame.name:SetPoint("TOPLEFT", 64, -24)
    frame.about = Text(frame, "GameFontHighlight", SMALL)
    frame.about:SetPoint("TOPLEFT", 64, -49)
    frame.about:SetPoint("RIGHT", frame, "RIGHT", -PAD - CAT_W - 16, 0)
    frame.about:SetJustifyH("LEFT")
    frame.about:SetWordWrap(false)
    frame.about:SetTextColor(0.85, 0.82, 0.75)
    -- (the tabs, L1 above them and R1 below)
    frame.rail = CreateFrame("Frame", nil, frame)
    frame.rail:SetSize(TAB_W, 10)
    frame.rail:SetPoint("TOPLEFT", frame, "TOPRIGHT", 2, -RAIL_Y)
    frame.railPrev = Text(frame.rail, "GameFontHighlight", SMALL)
    frame.railPrev:SetPoint("TOP", 0, -2)
    frame.railNext = Text(frame.rail, "GameFontHighlight", SMALL)
    -- (the search box, at the top right)
    local box = NewFrame("EditBox", "ImmersedForeverMenuSearch", frame, "SearchBoxTemplate")
    if not box.Instructions then
        box = NewFrame("EditBox", "ImmersedForeverMenuSearch2", frame, "InputBoxTemplate")
        box.hint = Text(box, "GameFontDisable", SMALL)
        box.hint:SetPoint("LEFT", 4, 0)
    end
    box:SetAutoFocus(false)
    box:SetHeight(26)
    box:SetPoint("TOPRIGHT", -PAD - 2, -33)
    box:SetWidth(CAT_W)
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
    frame.left:SetPoint("TOPLEFT", PAD, -TOP)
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
    local function g(key, text) return G.Markup(key, text or SMALL + 1) end
    frame.legend:SetText(("%s Change    %s %s    %s%s Move    %s%s Value    %s %s Section"):format(
        g("PAD1"), g("PAD2"), search.results and "Clear search" or "Close",
        g("PADDUP"), g("PADDDOWN"), g("PADDLEFT"), g("PADDRIGHT"),
        g("PADLTRIGGER"), g("PADRTRIGGER")))
    frame.railPrev:SetText(g("PADLSHOULDER", SMALL))
    frame.railNext:SetText(g("PADRSHOULDER", SMALL))
    local hint = g("PAD4", frame.search.Instructions or frame.search.hint) .. " Search"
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
