-- Signet: the panel. A tab of the game's auction window (the default), or
-- a window in the game's look beside it (right, or left where the screen
-- has no room), opened with it, closed with it. Made for the pad, working
-- with the mouse too:
-- one layout on every tab, each button meaning the same thing:
--   L1 / R1     the tabs              D-pad up / down   move
--   L2 / R2     the previous / next   D-pad left/right  the focused row's
--               group (a page)                          number (quantity,
--   A           open, or Buy... /                       price)
--               Post... (the confirm  X     type or set an exact value (a
--               window: A does it)          name, a bid, a price; Upgrades:
--   B           back one step, then         the sort)
--               leave Signet          Y     money: the budget, Sell's preset
--   View        the item's tooltip    L3    filters and options
--                                     R3    search again (Sell: full scan)
-- The confirm window can take keys of its own (o.keys: Sell's quantity on
-- left / right, its duration on L2 / R2).
-- The pad's presses are lent to it (override bindings) while it's up.
-- A tab can be a page of another (tab.under = "Buy"): opened from a line on
-- that tab (P.PageRows; tab.title and tab.Blurb() are its words), B steps
-- back, and L1 / R1 come back to it. So the tabs' line stays four long.
-- Tabs register with P.Tab(tab): tab.name, tab.Rows() -> rows, and
-- tab.Act(row, action) for "A", "hold", "left", "right", "X", "R3"; tab.Columns()
-- (a table: one line a row, row.cols = { key = text }) and tab.Summary();
-- optional: tab.Back() (B steps back inside the tab; true when it did),
-- tab.Typing() (its text box has the keyboard), tab.DrawChips(shown) (a
-- line of its own in the chips: Buy's search box).
-- A row: { kind = "header" | "item" | "note", text, sub, right, subRight,
-- icon, color, top, deal, market (Trends.Of's answer: its tag), link, hold
-- (can be held), dim, toggle (it folds: a plus when row.more, else a minus),
-- depth (an option in a tree, from 0) }
local IMF = ImmersedForever
local SG = IMF.Signet
local P = {}
SG.Panel = P

local W, H = 420, 600
local ROW_H, HEAD_H = 46, 30
local PAD = 12
local INDENT = 22   -- a fold button and its gap; a step in for each depth
local HOLD = 0.6
local GOLD = { 1, 0.82, 0.2 }
local GREEN = { 0.35, 1, 0.45 }
local GREY = { 0.7, 0.7, 0.7 }

local function Accent() return IMF.Color(IMF.DB("menu").accent, "gold") end
local function NewFrame(kind, name, parent, template)
    if template then
        local ok, f = pcall(CreateFrame, kind, name, parent, template)
        if ok and f then return f end
    end
    return CreateFrame(kind, name, parent)
end
local function Text(parent, size, template)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
    local file, _, flags = fs:GetFont()
    if file and size then fs:SetFont(file, size, flags) end
    return fs
end
local function Glyph(key, text) return IMF.Glyphs.Markup(key, text or 14) end   -- (text: its size)

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
-- One frame for both places: a tab of the game's auction window (the
-- default: inside it, its content swapped for ours by the game's own
-- display modes), or beside it (a window of its own, with a frame drawn)
local frame = CreateFrame("Frame", "ImmersedForeverSignet", UIParent)
frame:SetSize(W, H)
frame:EnableMouse(true)
frame:Hide()
P.frame = frame
local chrome = NewFrame("Frame", nil, frame, "DefaultPanelFlatTemplate")
chrome:SetAllPoints()
chrome:SetFrameLevel(frame:GetFrameLevel())
chrome:Hide()
do
    local tc = rawget(chrome, "TitleContainer")
    if type(tc) == "table" and type(tc.TitleText) == "table" then
        tc.TitleText:SetText("Signet")
    elseif type(rawget(chrome, "TitleText")) == "table" then
        chrome.TitleText:SetText("Signet")
    end
end
-- (a dark ground in the auction window, under our list)
local ground = frame:CreateTexture(nil, "BACKGROUND")
ground:SetAllPoints()
ground:SetColorTexture(0.05, 0.04, 0.03, 0.92)
-- (the stone the game's own framed windows use, tiled, over the dark: the
-- auction window's look; when this client lacks it, the dark alone)
local stone = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
stone:SetAllPoints()
if stone:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock", "REPEAT", "REPEAT") == false then
    stone:Hide()
else
    if stone.SetHorizTile then stone:SetHorizTile(true); stone:SetVertTile(true) end
    stone:SetVertexColor(0.55, 0.52, 0.5, 1)
end

-- (the tabs, L1 and R1 at their sides)
local tabsLine = CreateFrame("Frame", nil, frame)
tabsLine:SetPoint("TOPLEFT", PAD, -8)
tabsLine:SetPoint("TOPRIGHT", -PAD, -8)
tabsLine:SetHeight(28)
local tabText = Text(tabsLine, 17, "GameFontNormal")
tabText:SetPoint("CENTER")
-- (the full scan: a button under the tabs on the right, on every tab. It says
-- itself when it can go again; how old the last one is stands left of it)
local SCAN_H = 24
local scanButton = CreateFrame("Button", nil, frame)
scanButton:SetSize(160, SCAN_H)
scanButton:SetPoint("TOPRIGHT", tabsLine, "BOTTOMRIGHT", 0, -4)
scanButton:RegisterForClicks("LeftButtonUp")
scanButton.edge = scanButton:CreateTexture(nil, "BACKGROUND")
scanButton.edge:SetAllPoints()
scanButton.edge:SetColorTexture(0.75, 0.15, 0.1, 1)
scanButton.fill = scanButton:CreateTexture(nil, "BORDER")
scanButton.fill:SetPoint("TOPLEFT", 1, -1)
scanButton.fill:SetPoint("BOTTOMRIGHT", -1, 1)
scanButton.fill:SetColorTexture(0.42, 0.06, 0.04, 1)
scanButton.hl = scanButton:CreateTexture(nil, "HIGHLIGHT")
scanButton.hl:SetAllPoints()
scanButton.hl:SetColorTexture(1, 0.8, 0.4, 0.2)
scanButton.text = Text(scanButton, 13)
scanButton.text:SetPoint("CENTER")
scanButton.text:SetText("Scan auction house")
scanButton:SetScript("OnClick", function()
    local ok, why = SG.Market.FullScan()
    if P.Banner then P.Banner(ok and "info" or "warn", ok and "Reading every listing's price..." or why) end
end)
local scanText = Text(frame, 12)
scanText:SetPoint("RIGHT", scanButton, "LEFT", -8, 0)
scanText:SetJustifyH("RIGHT")
scanText:SetTextColor(0.7, 0.7, 0.7)
local function Ago(sec)
    if sec < 60 then return "just now" end
    if sec < 3600 then return math.floor(sec / 60) .. " min ago" end
    if sec < 86400 then return math.floor(sec / 3600) .. " h ago" end
    return math.floor(sec / 86400) .. " days ago"
end
-- The scan button's words, and those beside it: the wait is the button's, so
-- the line beside it stays short and leaves its row to the budget
function P.ScanWords()
    local full = SG.Market.full
    if full and full.state == "reading" then
        return ("Reading prices %d%%"):format(math.floor(full.done / math.max(1, full.total) * 100)), ""
    end
    if full and full.state == "asking" then return "Scanning...", "" end
    local _, last = IMF.Prices.Count()
    local own = IMF.DB("signet").lastFullScan
    last = math.max(last or 0, own or 0)
    local wait = SG.Market.FullScanWait()
    return wait > 0 and ("Scan again in %d min"):format(math.ceil(wait / 60)) or "Scan auction house",
        last == 0 and "No full scan yet" or "Last scan " .. Ago(time() - last)
end
-- Where the tabs start, from the line's centre: centred, never off the left
-- edge (buttonW: room kept on the right, none now the scan button is below)
function P.TabsStart(total, lineW, buttonW)
    local x = -total / 2
    local maxRight = lineW / 2 - (buttonW or 0)
    if x + total > maxRight then x = maxRight - total end
    return math.max(-lineW / 2, x)
end
-- (each part of the tabs line a button: LB, each tab, RB)
local tabParts = {}
local function TabPart(i)
    local b = tabParts[i]
    if b then return b end
    b = CreateFrame("Button", nil, tabsLine)
    b:SetHeight(30)
    b:RegisterForClicks("LeftButtonUp")
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.08)
    b.text = Text(b, 17, "GameFontNormal")
    b.text:SetPoint("CENTER")
    b:SetScript("OnClick", function(self)
        if self.go then self.go() end
    end)
    tabParts[i] = b
    return b
end

-- (the chips, three lines: the budget, whom it shops for or a tab's own line,
-- and what the search keeps. Each is centred on a height of its own, so a
-- tall glyph in one never pushes the next into the list)
local CHIP_Y = { -14, -42, -64 }
local chips = CreateFrame("Frame", nil, frame)
chips:SetPoint("TOPLEFT", tabsLine, "BOTTOMLEFT", 0, -2)
chips:SetPoint("TOPRIGHT", tabsLine, "BOTTOMRIGHT", 0, -2)
chips:SetHeight(74)
P.chips, P.CHIP_Y = chips, CHIP_Y
---------------------------------------------------------------------------
-- Money boxes: gold, silver, copper, each its coin after it; typed into with
-- a keyboard (the mouse: click one), or set with the pad (P.EditMoney)
---------------------------------------------------------------------------
local COIN = { "Interface\\MoneyFrame\\UI-GoldIcon", "Interface\\MoneyFrame\\UI-SilverIcon",
    "Interface\\MoneyFrame\\UI-CopperIcon" }
local UNIT = { 10000, 100, 1 }
function P.MoneyBoxes(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(196, 26)
    f.boxes, f.edges, f.value = {}, {}, 0
    local x = 0
    for i = 1, 3 do
        local w = i == 1 and 64 or 34
        local edge = f:CreateTexture(nil, "BACKGROUND")
        edge:SetColorTexture(0.45, 0.4, 0.3, 1)
        edge:SetSize(w, 24)
        edge:SetPoint("LEFT", f, "LEFT", x, 0)
        local fill = f:CreateTexture(nil, "BORDER")
        fill:SetColorTexture(0.02, 0.02, 0.02, 1)
        fill:SetPoint("TOPLEFT", edge, "TOPLEFT", 1, -1)
        fill:SetPoint("BOTTOMRIGHT", edge, "BOTTOMRIGHT", -1, 1)
        local eb = CreateFrame("EditBox", nil, f)
        eb:SetAllPoints(edge)
        eb:SetAutoFocus(false)
        if eb.SetNumeric then eb:SetNumeric(true) end
        if eb.SetMaxLetters then eb:SetMaxLetters(i == 1 and 6 or 2) end
        if eb.SetFontObject then eb:SetFontObject("GameFontHighlight") end
        if eb.SetJustifyH then eb:SetJustifyH("RIGHT") end
        if eb.SetTextInsets then eb:SetTextInsets(4, 5, 0, 0) end
        eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        eb:SetScript("OnEscapePressed", function(self) self.cancel = true; self:ClearFocus() end)
        eb:SetScript("OnEditFocusLost", function(self)
            if self.cancel then self.cancel = nil; f:Set(f.value) return end
            local v = f:Read()
            f:Set(v)
            if f.onType then f.onType(v) end
        end)
        local coin = f:CreateTexture(nil, "ARTWORK")
        coin:SetTexture(COIN[i])
        coin:SetSize(14, 14)
        coin:SetPoint("LEFT", edge, "RIGHT", 3, 0)
        f.boxes[i], f.edges[i] = eb, edge
        x = x + w + 22
    end
    f:SetWidth(x)
    function f:Set(copper)
        copper = math.max(0, math.floor(copper or 0))
        f.value = copper
        f.boxes[1]:SetText(tostring(math.floor(copper / 10000)))
        f.boxes[2]:SetText(tostring(math.floor(copper / 100) % 100))
        f.boxes[3]:SetText(tostring(copper % 100))
    end
    function f:Read()
        local v = 0
        for i = 1, 3 do v = v + (tonumber(f.boxes[i]:GetText() or "") or 0) * UNIT[i] end
        return v
    end
    -- (the field the pad changes, marked gold; nil: none)
    function f:Mark(i)
        for n = 1, 3 do
            if n == i then f.edges[n]:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
            else f.edges[n]:SetColorTexture(0.45, 0.4, 0.3, 1) end
        end
    end
    function f:Dim(on) f:SetAlpha(on and 0.45 or 1) end
    return f
end

-- The pad's money editor: up / down change the marked coin (held: faster),
-- left / right pick gold, silver or copper, LB / RB ten at a time, A keeps
-- it, B puts it back; X and Y can be the caller's (o.x, o.y: { label, fn })
local edit
P.editing = function() return edit end
function P.EditMoney(boxes, copper, o)
    edit = { boxes = boxes, value = copper or 0, start = copper or 0, field = 1, o = o or {}, n = 0 }
    boxes:Set(edit.value)
    boxes:Mark(1)
    PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
    P.Render()
end
local function EndEdit(keep)
    local e = edit
    if not e then return end
    edit = nil
    e.boxes:Mark(nil)
    if keep then
        if e.o.done then e.o.done(e.value) end
    else
        e.boxes:Set(e.start)
        if e.o.cancel then e.o.cancel() end
    end
    P.Render()
end
local function EditAction(action, repeats)
    local e = edit
    if action == "up" or action == "down" or action == "tabPrev" or action == "tabNext" then
        local mult = (repeats or 0) > 20 and 10 or (repeats or 0) > 8 and 5 or 1
        if action == "tabPrev" or action == "tabNext" then mult = 10 end
        local dir = (action == "up" or action == "tabNext") and 1 or -1
        e.value = math.max(0, math.min(99999999, e.value + dir * mult * UNIT[e.field]))
        e.boxes:Set(e.value)
        if e.o.live then e.o.live(e.value) end
    elseif action == "left" or action == "right" then
        e.field = math.max(1, math.min(3, e.field + (action == "left" and -1 or 1)))
        e.boxes:Mark(e.field)
    elseif action == "A" then
        return EndEdit(true)
    elseif action == "B" then
        return EndEdit(false)
    elseif (action == "X" or action == "Y") and e.o[action:lower()] then
        local fn = e.o[action:lower()][2]
        edit = nil
        e.boxes:Mark(nil)
        fn()
    end
    P.Render()
end
local function EditLegend()
    local e = edit
    local H = P.Hint
    local list = {
        H({ "PADDUP" }, "More", "up"), H({ "PADDDOWN" }, "Less", "down"),
        H({ "PADDLEFT" }, "Coin", "left"), H({ "PADDRIGHT" }, "Coin", "right"),
        H({ "PADRSHOULDER" }, "+10", "tabNext"), H({ "PADLSHOULDER" }, "-10", "tabPrev"), H({ "PAD1" }, "Set", "A"),
    }
    if e.o.x then list[#list + 1] = H({ "PAD3" }, e.o.x[1], "X") end
    if e.o.y then list[#list + 1] = H({ "PAD4" }, e.o.y[1], "Y") end
    list[#list + 1] = H({ "PAD2" }, "Cancel", "B")
    return list
end

-- (the budget: its boxes, then what it is)
local budgetLabel = Text(chips, 14)
budgetLabel:SetPoint("LEFT", chips, "TOPLEFT", 2, CHIP_Y[1])
budgetLabel:SetText("Budget")
budgetLabel:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
local budgetBoxes = P.MoneyBoxes(chips)
budgetBoxes:SetPoint("LEFT", budgetLabel, "RIGHT", 10, 0)
local budgetText = Text(chips, 14)
budgetText:SetPoint("LEFT", budgetBoxes, "RIGHT", 6, 0)
budgetText:SetJustifyH("LEFT")
budgetText:SetWordWrap(false)
budgetText:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
-- (typed: a limit of your own)
budgetBoxes.onType = function(v)
    local s = IMF.DB("signet")
    s.budget, s.limit = "limit", v / 10000
    local tab = P.Current and P.Current()
    if tab and tab.BudgetChanged then tab.BudgetChanged() end
    P.Render()
end
P.budgetBoxes = budgetBoxes
-- (the budget's words: a click opens its editor, as Y does)
local budgetClick = CreateFrame("Button", nil, chips)
budgetClick:SetPoint("TOPLEFT", budgetText, "TOPLEFT")
budgetClick:SetPoint("BOTTOMRIGHT", budgetText, "BOTTOMRIGHT")
budgetClick:SetScript("OnClick", function() if P.Click then P.Click("Y") end end)
local profileText = Text(chips, 14)
profileText:SetPoint("LEFT", chips, "TOPLEFT", 2, CHIP_Y[2])
profileText:SetJustifyH("LEFT")
profileText:SetWordWrap(false)
-- (the talent trees: a button each, the one scoring lit; a click picks it)
local specButtons = {}
local function SpecButton(i)
    local b = specButtons[i]
    if b then return b end
    b = CreateFrame("Button", nil, chips)
    b:SetHeight(22)
    b:RegisterForClicks("LeftButtonUp")
    b.edge = b:CreateTexture(nil, "BACKGROUND")
    b.edge:SetAllPoints()
    b.fill = b:CreateTexture(nil, "BORDER")
    b.fill:SetPoint("TOPLEFT", 1, -1)
    b.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 0.8, 0.4, 0.2)
    b.text = Text(b, 12)
    b.text:SetPoint("CENTER")
    b:SetScript("OnClick", function(self)
        local pr = SG.Profile()
        local s = IMF.DB("signet")
        s.trees = s.trees or {}
        s.trees[pr.key] = self.tree
        PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
        P.Render()
    end)
    specButtons[i] = b
    return b
end
local function DrawSpecs(pr)
    local trees = SG.TREES[pr.profile.class or ""]
    local cur = pr.profile.tree
    local prev = profileText
    for i, b in ipairs(specButtons) do b:Hide() end
    profileText:SetWidth(0)
    if not trees then return end
    local taken = 0
    for i, name in ipairs(trees) do
        local b = SpecButton(i)
        b.tree = i
        b.text:SetText(name)
        local w = b.text:GetStringWidth()
        w = (IMF.Number(w) and w > 0 and w or 70) + 18
        b:SetWidth(w)
        taken = taken + w + (i == 1 and 12 or 4)
    end
    -- (a long name or scale is cut short rather than push the trees out)
    local lineW, textW = chips:GetWidth(), profileText:GetStringWidth()
    if IMF.Number(lineW) and lineW > 0 and IMF.Number(textW) and textW > lineW - 4 - taken then
        profileText:SetWidth(math.max(40, lineW - 4 - taken))
    end
    for i, b in ipairs(specButtons) do
        if i > #trees then break end
        b:ClearAllPoints()
        b:SetPoint("LEFT", prev, "RIGHT", i == 1 and 12 or 4, 0)
        if i == cur then
            b.edge:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
            b.fill:SetColorTexture(0.45, 0.08, 0.05, 1)
            b.text:SetTextColor(1, 0.95, 0.8)
        else
            b.edge:SetColorTexture(0.45, 0.4, 0.3, 1)
            b.fill:SetColorTexture(0.12, 0.08, 0.06, 1)
            b.text:SetTextColor(0.75, 0.75, 0.75)
        end
        b:Show()
        prev = b
    end
end
-- (a click on who it's for: the next character, as View does)
local profileClick = CreateFrame("Button", nil, chips)
profileClick:SetPoint("TOPLEFT", profileText, "TOPLEFT")
profileClick:SetPoint("BOTTOMRIGHT", profileText, "BOTTOMRIGHT")
profileClick:SetScript("OnClick", function()
    SG.NextProfile()
    local tab = P.Current and P.Current()
    if tab and tab.ProfileChanged then tab.ProfileChanged() end
    P.Render()
end)
local summaryText = Text(chips, 13)
summaryText:SetPoint("LEFT", chips, "TOPLEFT", 2, CHIP_Y[3])
summaryText:SetPoint("RIGHT", chips, "TOPRIGHT", -2, CHIP_Y[3])
summaryText:SetJustifyH("LEFT")
summaryText:SetWordWrap(false)
summaryText:SetTextColor(GREY[1], GREY[2], GREY[3])
local summaryClick = CreateFrame("Button", nil, chips)
summaryClick:SetPoint("TOPLEFT", summaryText, "TOPLEFT")
summaryClick:SetPoint("BOTTOMRIGHT", summaryText, "BOTTOMRIGHT")
summaryClick:SetScript("OnClick", function() if P.Click then P.Click("L3") end end)

local list = NewFrame("Frame", nil, frame, "InsetFrameTemplate")
-- (a tab's own pane on the right, for what the focused row needs: Sell's
-- sale; the list then takes the left part)
local pane = CreateFrame("Frame", nil, frame)
pane:Hide()
P.pane = pane
local paneFor
-- (the budget and the scan share a row; the window beside the auction house is
-- too narrow for both, and gives the scan one of its own)
local SHARED_ROW_W = 600
local function PlaceBudget()
    local w = tabsLine:GetWidth()
    local narrow = IMF.Number(w) and w > 0 and w < SHARED_ROW_W
    local y = narrow and -(SCAN_H + 6) or -2
    chips:ClearAllPoints()
    chips:SetPoint("TOPLEFT", tabsLine, "BOTTOMLEFT", 0, y)
    chips:SetPoint("TOPRIGHT", tabsLine, "BOTTOMRIGHT", 0, y)
    budgetText:ClearAllPoints()
    budgetText:SetPoint("LEFT", budgetBoxes, "RIGHT", 6, 0)
    if narrow then budgetText:SetPoint("RIGHT", chips, "TOPRIGHT", -2, CHIP_Y[1])
    else budgetText:SetPoint("RIGHT", scanText, "LEFT", -8, 0) end
end
-- (where the list goes: under the chips, or under the tabs line when the
-- tab has none; full width, or left of its pane)
local function PlaceList(tab)
    local noChips = tab and tab.chips == false
    chips:SetShown(not noChips)
    PlaceBudget()
    local above = noChips and tabsLine or chips
    local w = tab and (tab.PaneWidth and tab.PaneWidth() or tab.paneWidth)
    list:ClearAllPoints()
    -- (no chips: room for the scan row first)
    list:SetPoint("TOPLEFT", above, "BOTTOMLEFT", -4, noChips and -(SCAN_H + 8) or -4)
    list:SetPoint("BOTTOM", frame, "BOTTOM", 0, P.FootHeight and P.FootHeight() or 112)
    if w then
        list:SetPoint("RIGHT", frame, "RIGHT", -(PAD + w + 8), 0)
        pane:ClearAllPoints()
        pane:SetPoint("TOPLEFT", list, "TOPRIGHT", 8, 0)
        -- (down to the window's foot: the action bar stays under the list)
        pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PAD, 8)
        if paneFor ~= tab and tab.BuildPane then
            if pane.built and pane.built ~= tab then pane.built.paneRoot:Hide() end
            if not tab.paneRoot then
                tab.paneRoot = CreateFrame("Frame", nil, pane)
                tab.paneRoot:SetAllPoints()
                tab.BuildPane(tab.paneRoot)
            end
            tab.paneRoot:Show()
            pane.built = tab
            paneFor = tab
        end
        pane:Show()
    else
        list:SetPoint("RIGHT", above, "RIGHT", 4, 0)
        pane:Hide()
        paneFor = nil
    end
end
P.PlaceList = PlaceList
PlaceList(nil)

-- (the column headings, for tabs laid out as a table)
local COLHEAD_H = 20
local colHead = CreateFrame("Frame", nil, list)
colHead:SetPoint("TOPLEFT", 4, -4)
colHead:SetPoint("TOPRIGHT", -4, -4)
colHead:SetHeight(COLHEAD_H)
colHead.line = colHead:CreateTexture(nil, "ARTWORK")
colHead.line:SetColorTexture(1, 1, 1, 0.12)
colHead.line:SetHeight(1)
colHead.line:SetPoint("BOTTOMLEFT")
colHead.line:SetPoint("BOTTOMRIGHT")
colHead.cells = {}
colHead:Hide()

-- (the mouse wheel moves through the list)
list:EnableMouseWheel(true)
list:SetScript("OnMouseWheel", function(_, delta)
    -- (the pointer stays put while the wheel scrolls: the rows passing
    -- under it don't take the focus)
    if P.NotePointer then P.NotePointer() end
    if P.Click then P.Click(delta > 0 and "up" or "down") end
end)

local foot = CreateFrame("Frame", nil, frame)
foot:SetAllPoints()
foot:SetFrameLevel(frame:GetFrameLevel() + 5)
-- (what the focused row changes: its stats against what's worn)
local detail = Text(foot, 13)
detail:SetPoint("TOPLEFT", list, "BOTTOMLEFT", 4, -5)
detail:SetPoint("RIGHT", frame, "RIGHT", -PAD, 0)
detail:SetJustifyH("LEFT")
detail:SetWordWrap(false)
local status = Text(foot, 12)
status:SetPoint("TOPLEFT", detail, "BOTTOMLEFT", 0, -4)
status:SetPoint("RIGHT", frame, "RIGHT", -PAD, 0)
status:SetJustifyH("LEFT")
status:SetTextColor(GREY[1], GREY[2], GREY[3])
status:SetWordWrap(false)

local legend = Text(foot, 14)
legend:SetPoint("BOTTOMLEFT", PAD, 10)
legend:SetPoint("BOTTOMRIGHT", -PAD, 10)
legend:SetJustifyH("LEFT")
legend:SetWordWrap(true)

---------------------------------------------------------------------------
-- The action bar: each pad action also a button for the mouse (the
-- buttons' glyphs say which pad button does the same). A tab's Legend()
-- returns { P.Hint({ "PAD1" }, "Check price", "A"), ... }; a click does
-- what the press does (a buy or a post too: a click is a press).
-- The bar keeps one order whatever order a tab lists them in: the face
-- buttons (A, B, X, Y), the shoulders and triggers, the sticks, View, and
-- the D-pad last, as it comes and goes with the row. Two sides of one thing
-- (L2 / R2, left / right) share a button, a glyph at each end.
---------------------------------------------------------------------------
function P.Hint(keys, label, action) return { keys = keys, label = label, action = action } end
local BAR_ORDER = { "PAD1", "PAD2", "PAD3", "PAD4", "PADLSHOULDER", "PADRSHOULDER", "PADLTRIGGER", "PADRTRIGGER",
    "PADLSTICK", "PADRSTICK", "PADBACK", "PADDUP", "PADDDOWN", "PADDLEFT", "PADDRIGHT" }
local BAR_RANK = {}
for i, key in ipairs(BAR_ORDER) do BAR_RANK[key] = i end
local PARTNER = { PADLSHOULDER = "PADRSHOULDER", PADLTRIGGER = "PADRTRIGGER", PADDUP = "PADDDOWN", PADDLEFT = "PADDRIGHT" }
-- The hints as the bar shows them: { hint } or { hint, its partner }
function P.BarEntries(hints)
    local sorted = {}
    for i, h in ipairs(hints) do
        sorted[i] = { hint = h, rank = BAR_RANK[h.keys and h.keys[1] or ""] or #BAR_ORDER + 1, i = i }
    end
    table.sort(sorted, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        return a.i < b.i
    end)
    local out, i = {}, 1
    while sorted[i] do
        local h, after = sorted[i].hint, sorted[i + 1] and sorted[i + 1].hint
        local partner = h.keys and PARTNER[h.keys[1]]
        if partner and after and after.keys and after.keys[1] == partner then
            out[#out + 1] = { h, after }
            i = i + 2
        else
            out[#out + 1] = { h }
            i = i + 1
        end
    end
    return out
end
local bar = CreateFrame("Frame", nil, foot)
bar:SetPoint("BOTTOMLEFT", PAD, 6)
bar:SetPoint("BOTTOMRIGHT", -PAD, 6)
bar:SetHeight(62)
local barButtons = {}
local function BarButton(i)
    local b = barButtons[i]
    if b then return b end
    b = CreateFrame("Button", nil, bar)
    b:SetHeight(28)
    b:RegisterForClicks("LeftButtonUp")
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(1, 1, 1, 0.07)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetPoint("TOPLEFT")
    b.hl:SetPoint("BOTTOMLEFT")
    b.hl:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.25)
    b.text = Text(b, 14)
    b.text:SetPoint("CENTER")
    local function OnClick(self)
        PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
        if P.Click then P.Click(self.action) end
    end
    b:SetScript("OnClick", OnClick)
    -- (a pair: its right half is the second one's)
    b.second = CreateFrame("Button", nil, b)
    b.second:SetPoint("TOPRIGHT")
    b.second:SetPoint("BOTTOMRIGHT")
    b.second:RegisterForClicks("LeftButtonUp")
    b.second.hl = b.second:CreateTexture(nil, "HIGHLIGHT")
    b.second.hl:SetAllPoints()
    b.second.hl:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.25)
    b.second:SetScript("OnClick", OnClick)
    barButtons[i] = b
    return b
end
local function DrawBar(entries)
    for _, b in ipairs(barButtons) do b:Hide() end
    if type(entries) ~= "table" then
        legend:SetText(entries or "")
        legend:Show()
        return
    end
    legend:SetText("")
    local width = bar:GetWidth()
    if not IMF.Number(width) or width <= 0 then
        local fw = frame:GetWidth()
        width = (IMF.Number(fw) and fw > 0 and fw or W) - PAD * 2 - (bar.paneW or 0)
    end
    local x, y = 0, 0
    local function Glyphs(hint)
        local glyphs = ""
        for _, k in ipairs(hint.keys or {}) do glyphs = glyphs .. Glyph(k) end
        return glyphs
    end
    for i, e in ipairs(P.BarEntries(entries)) do
        local b = BarButton(i)
        local first, second = e[1], e[2]
        local glyphs = Glyphs(first)
        local words = glyphs .. (glyphs ~= "" and " " or "") .. first.label
        if second then
            words = words .. (second.label ~= first.label and (" / " .. second.label) or "") .. " " .. Glyphs(second)
        end
        b.text:SetText(words)
        local w = (b.text:GetStringWidth() or 80)
        if not IMF.Number(w) or w <= 0 then w = 80 end
        w = w + 16
        if x > 0 and x + w > width then x, y = 0, y + 31 end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", bar, "TOPLEFT", x, -y)
        b:SetWidth(w)
        b.hl:SetWidth(second and w / 2 or w)
        b.second:SetWidth(w / 2)
        b.second:SetShown(second ~= nil)
        b.action, b.second.action = first.action, second and second.action
        b:Show()
        x = x + w + 6
    end
    return #entries > 0 and (y / 31 + 1) or 0
end
P.barButtons = barButtons

-- (the foot: the action bar, as many lines as its buttons take, then the
-- detail and status lines above it; with a pane, all of it under the list
-- only, so it never covers the pane: Sell's listings)
local barRows = 2
-- (a tab's bar keeps the most lines it took: moving between rows with more
-- and fewer buttons doesn't make the list jump)
local mostRows, mostFor = 0, nil
local BAR_LINE, FOOT_TEXT = 31, 44
function P.FootHeight() return 6 + math.max(1, barRows) * BAR_LINE + FOOT_TEXT end
local function FitFoot(tab, rows)
    local w = tab and (tab.PaneWidth and tab.PaneWidth() or tab.paneWidth)
    local right = w and -(PAD + w + 8) or -PAD
    bar.paneW = w and (w + 8) or 0
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOMLEFT", PAD, 6)
    bar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", right, 6)
    detail:SetPoint("RIGHT", frame, "RIGHT", right, 0)
    status:SetPoint("RIGHT", frame, "RIGHT", right, 0)
    if rows then
        if mostFor ~= tab then mostRows, mostFor = 0, tab end
        rows = math.max(rows, mostRows)
        -- (the money editor's own buttons don't count: it's soon over)
        if not edit then mostRows = rows end
    end
    if rows and rows ~= barRows then
        barRows = rows
        bar:SetHeight(math.max(1, rows) * BAR_LINE)
        list:SetPoint("BOTTOM", frame, "BOTTOM", 0, P.FootHeight())
        return true
    end
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
-- Two layouts: a table (the tab gives Columns(); a row gives cols = {key =
-- text}, one line each) or two lines (name over sub, right over subRight)
local LINE_H, NOTE_H = 28, 26
local pool = {}
local function Row(i)
    local r = pool[i]
    if r then return r end
    r = CreateFrame("Button", nil, list)
    r:SetHeight(ROW_H)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.bg:SetColorTexture(1, 1, 1, 0)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(32, 32)
    r.icon:SetPoint("LEFT", 6, 0)
    r.name = Text(r, 15)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.right = Text(r, 15)
    r.right:SetJustifyH("RIGHT")
    r.badges = CreateFrame("Frame", nil, r)
    r.badges:SetSize(170, 20)
    -- (the picks: each a tag of its own, its own colour, bordered)
    -- (a capsule, its round ends from IMF.PILL's halves: three pieces, so it
    -- stretches without squashing the ends)
    local function Capsule(owner, layer, sub, inset)
        local c = {}
        for i, tc in ipairs({ { 0, 0.25 }, { 0.25, 0.75 }, { 0.75, 1 } }) do
            local t = owner:CreateTexture(nil, layer, nil, sub)
            t:SetTexture(IMF.PILL)
            t:SetTexCoord(tc[1], tc[2], 0, 1)
            c[i] = t
        end
        c[1]:SetPoint("TOPLEFT", inset, -inset)
        c[1]:SetPoint("BOTTOMLEFT", inset, inset)
        c[3]:SetPoint("TOPRIGHT", -inset, -inset)
        c[3]:SetPoint("BOTTOMRIGHT", -inset, inset)
        c[2]:SetPoint("TOPLEFT", c[1], "TOPRIGHT")
        c[2]:SetPoint("BOTTOMRIGHT", c[3], "BOTTOMLEFT")
        function c.Size(h) local cap = (h - inset * 2) / 2; c[1]:SetWidth(cap); c[3]:SetWidth(cap) end
        function c.Color(r, g, b, a) for i = 1, 3 do c[i]:SetVertexColor(r, g, b, a) end end
        return c
    end
    local function Pill(color, icon, iconColor)
        local pill = CreateFrame("Frame", nil, r.badges)
        pill:SetHeight(20)
        local border = Capsule(pill, "BACKGROUND", 0, 0)
        border.Size(20)
        local fill = Capsule(pill, "BACKGROUND", 1, 1)
        fill.Size(20)
        pill.icon = pill:CreateTexture(nil, "ARTWORK")
        pill.icon:SetTexture(icon)
        if iconColor then pill.icon:SetVertexColor(iconColor[1], iconColor[2], iconColor[3]) end
        pill.icon:SetSize(12, 12)
        pill.icon:SetPoint("LEFT", 6, 0)
        pill.text = Text(pill, 12)
        pill.text:SetPoint("LEFT", pill.icon, "RIGHT", 4, 0)
        function pill.Color(c)
            border.Color(c[1], c[2], c[3], 0.95)
            fill.Color(c[1] * 0.22, c[2] * 0.22, c[3] * 0.22, 1)
            pill.text:SetTextColor(c[1] * 0.5 + 0.5, c[2] * 0.5 + 0.5, c[3] * 0.5 + 0.5)
        end
        if color then pill.Color(color) end
        pill:Hide()
        return pill
    end
    r.topPill = Pill(GOLD, IMF.DIAMOND, GOLD)
    r.dealPill = Pill(GREEN, "Interface\\MoneyFrame\\UI-GoldIcon")
    -- (what the item is doing on the market: Trends.lua's tags, each with its
    -- own sign and colour, set as the row is drawn)
    r.marketPill = Pill(nil, IMF.TAGS)
    r.toggle = r:CreateTexture(nil, "ARTWORK")
    r.toggle:SetSize(16, 16)
    r.toggle:SetPoint("LEFT", 8, 0)
    r.toggle:Hide()
    r.sub = Text(r, 12)
    r.sub:SetJustifyH("LEFT")
    r.sub:SetTextColor(GREY[1], GREY[2], GREY[3])
    r.subRight = Text(r, 13)
    r.subRight:SetJustifyH("RIGHT")
    r.subRight:SetTextColor(0.85, 0.85, 0.85)
    r.cells = {}
    r.hold = r:CreateTexture(nil, "BORDER")
    r.hold:SetPoint("BOTTOMLEFT")
    r.hold:SetHeight(3)
    r.hold:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.9)
    r.hold:Hide()
    -- (a click: what A does on it; right-click on a filter: back one)
    r:SetScript("OnClick", function(self, button)
        P.Focus(self.index, true)
        if button == "RightButton" then P.Act("left") else P.Act("A") end
    end)
    -- (only a mouse that moved takes the focus: the list scrolling under a
    -- pointer left where it was isn't the mouse choosing a row; that pulled
    -- the focus back to wherever the pointer sat as the pad moved it)
    r:SetScript("OnEnter", function(self)
        if not P.MouseMoved() then return end
        P.Focus(self.index, true, true)
    end)
    r:SetScript("OnLeave", function() P.mouseTip = false; P.Tooltip() end)
    pool[i] = r
    return r
end

-- (the picks: a diamond for the Top pick, a coin for the Best deal; with
-- words where there's room, both fitting in the same space; row.market: the
-- market's tag) -> whether there's any, how wide they are
local function Badges(r, row, words)
    local x = 0
    local market = row.market and row.market.tag and row.market
    if market then
        r.marketPill.Color(market.color)
        r.marketPill.icon:SetVertexColor(market.color[1], market.color[2], market.color[3])
        r.marketPill.icon:SetTexCoord((market.sign - 1) / 8, market.sign / 8, 0, 1)
    end
    for _, k in ipairs({ { row.top, r.topPill, "Top pick" }, { row.deal, r.dealPill, "Best deal" },
        { market, r.marketPill, market and market.tag } }) do
        local pill = k[2]
        if k[1] then
            pill:ClearAllPoints()
            pill:SetPoint("LEFT", r.badges, "LEFT", x, 0)
            pill.text:SetText(words and k[3] or "")
            local w = words and (pill.text:GetStringWidth() or 50) + 30 or 24
            if not IMF.Number(w) then w = 80 end
            pill:SetWidth(w)
            pill:Show()
            x = x + w + 4
        else
            pill:Hide()
        end
    end
    return x > 0, math.max(1, x - 4)
end

local function Cell(owner, key, size)
    local c = owner.cells[key]
    if not c then
        c = Text(owner, size or 14)
        c:SetWordWrap(false)
        owner.cells[key] = c
    end
    return c
end

-- The table's columns at this width: { key, title, width, justify, x }
-- from the right edge (x: its right end); "name" takes what's left
local function Layout(tab)
    local cols = tab.Columns and tab.Columns()
    if not cols then return nil end
    local width = (list:GetWidth() or 0) - 8
    if width <= 0 then width = W - 16 end
    local narrow = width < 600
    local out, x = {}, 8
    for i = #cols, 1, -1 do
        local c = cols[i]
        if c.key ~= "name" and not (narrow and c.wide) then
            local w = narrow and (c.narrow or c.width) or c.width
            out[#out + 1] = { key = c.key, title = narrow and (c.shortTitle or c.title) or c.title, width = w,
                justify = c.justify or "RIGHT", x = x }
            x = x + w + 8
        end
    end
    local name
    for _, c in ipairs(cols) do if c.key == "name" then name = c end end
    return { cols = out, nameRight = x, narrow = narrow, nameTitle = name and name.title or "Item" }
end

local function DrawHeadings(layout)
    for _, c in pairs(colHead.cells) do c:Hide() end
    if not layout then colHead:Hide() return 0 end
    colHead:Show()
    local t = Cell(colHead, "name", 12)
    t:ClearAllPoints()
    t:SetPoint("LEFT", 36, 0)
    t:SetText(layout.nameTitle)
    t:SetTextColor(GREY[1], GREY[2], GREY[3])
    t:Show()
    for _, c in ipairs(layout.cols) do
        local h = Cell(colHead, c.key, 12)
        h:ClearAllPoints()
        h:SetPoint("RIGHT", colHead, "RIGHT", -c.x, 0)
        h:SetWidth(c.width)
        h:SetJustifyH(c.justify)
        h:SetText(c.title)
        h:SetTextColor(GREY[1], GREY[2], GREY[3])
        h:Show()
    end
    return COLHEAD_H + 2
end

---------------------------------------------------------------------------
-- State and drawing
---------------------------------------------------------------------------
local tabs = {}               -- (the ones on the line)
local pages = {}              -- (every one, pages of a tab too)
local state = { tab = 1, page = {}, focus = 1, top = 1, rows = {}, message = nil }
P.state = state

function P.Tab(tab)
    pages[#pages + 1] = tab
    if not tab.under then tabs[#tabs + 1] = tab end
end
function P.TabCount() return #tabs end
function P.Pages() return pages end
local function Current()
    local tab = tabs[state.tab]
    return tab and state.page[tab.name] or tab
end
P.Current = Current

-- (items, and the headers that fold: A opens or closes them)
local function Selectable(row)
    return row and (row.kind == "item" or row.kind == "option" or (row.kind == "header" and row.toggle)) and true or false
end

local function Height(row, tabled)
    if row.kind == "header" then return HEAD_H end
    if row.kind == "note" then return NOTE_H end
    if row.kind == "option" then return LINE_H end
    return (tabled and row.cols) and LINE_H or ROW_H
end

-- (the header of the group a row is in)
local function HeaderOf(rows, i)
    while i >= 1 do
        if rows[i].kind == "header" then return i end
        i = i - 1
    end
end

-- The rows that fit from `top` (the group's header pinned first when the
-- first row isn't one): a list of row indexes
local function Fit(rows, top, room, tabled)
    local out, used = {}, 0
    local first = rows[top]
    if first and first.kind ~= "header" then
        local h = HeaderOf(rows, top - 1)
        if h then out[1] = h; used = Height(rows[h], tabled) end
    end
    local i = top
    while rows[i] do
        local hgt = Height(rows[i], tabled)
        if used + hgt > room and #out > 0 then break end
        out[#out + 1] = i
        used = used + hgt
        i = i + 1
    end
    return out
end

local function Fits(list_, i)
    for _, v in ipairs(list_) do if v == i then return true end end
    return false
end

function P.Message(text) state.message = text; P.Render() end
-- (a row's identity: its own id, else its link or words)
function P.RowId(r) return r.id or r.link or r.text end

-- A banner over the top of the list, for what must not be missed (a
-- purchase's end): kind "ok" (green), "fail" (red), "warn" (amber), "info"
-- (grey); it goes after a few seconds, or when the next one comes
local banner = CreateFrame("Frame", nil, list)
banner:SetPoint("TOPLEFT", list, "TOPLEFT", 4, -4)
banner:SetPoint("RIGHT", frame, "RIGHT", -PAD - 4, 0)
banner:SetHeight(34)
banner:SetFrameLevel(list:GetFrameLevel() + 40)
banner.edge = banner:CreateTexture(nil, "BACKGROUND")
banner.edge:SetAllPoints()
banner.fill = banner:CreateTexture(nil, "BORDER")
banner.fill:SetPoint("TOPLEFT", 2, -2)
banner.fill:SetPoint("BOTTOMRIGHT", -2, 2)
banner.text = Text(banner, 15)
banner.text:SetPoint("LEFT", 12, 0)
banner.text:SetPoint("RIGHT", -12, 0)
banner.text:SetJustifyH("LEFT")
banner.text:SetWordWrap(false)
banner:Hide()
local BANNER = {
    ok = { 0.25, 0.85, 0.35 }, fail = { 0.95, 0.3, 0.25 }, warn = { 1, 0.75, 0.2 }, info = { 0.7, 0.7, 0.7 },
}
function P.Banner(kind, text, seconds)
    local c = BANNER[kind] or BANNER.info
    banner.edge:SetColorTexture(c[1], c[2], c[3], 1)
    banner.fill:SetColorTexture(c[1] * 0.18, c[2] * 0.18, c[3] * 0.18, 0.97)
    banner.text:SetText(text)
    banner.text:SetTextColor(c[1] * 0.4 + 0.6, c[2] * 0.4 + 0.6, c[3] * 0.4 + 0.6)
    banner:Show()
    local token = {}
    banner.token = token
    if C_Timer then
        C_Timer.After(seconds or (kind == "fail" and 12 or kind == "info" and 20 or 7), function()
            if banner.token == token then banner:Hide() end
        end)
    end
    if kind == "ok" then PlaySound(SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND or 120)
    elseif kind == "fail" then PlaySound(SOUNDKIT and SOUNDKIT.IG_PLAYER_INVITE_DECLINE or 882) end
end
function P.BannerText() return banner:IsShown() and banner.text:GetText() or nil end

---------------------------------------------------------------------------
-- The confirm window: before a purchase or a post, what you're about to do,
-- with its live price. P.Confirm({ icon, name, color, lines = { { label,
-- value, color } }, warn, warnColor, okText, ready, wait, onOK, onCancel });
-- P.ConfirmUpdate(changes) as news comes (the live price, a quote); A or
-- its Buy button does it (a press: what the game wants), B or Cancel backs out
---------------------------------------------------------------------------
local modal = CreateFrame("Frame", nil, frame)
modal:SetAllPoints()
modal:SetFrameLevel(frame:GetFrameLevel() + 90)
modal:EnableMouse(true)
modal:Hide()
modal.dim = modal:CreateTexture(nil, "BACKGROUND")
modal.dim:SetAllPoints()
modal.dim:SetColorTexture(0, 0, 0, 0.6)
local box = CreateFrame("Frame", nil, modal)
box:SetSize(440, 250)
box:SetPoint("CENTER", modal, "CENTER", 0, 10)
box.edge = box:CreateTexture(nil, "BACKGROUND")
box.edge:SetAllPoints()
box.edge:SetColorTexture(GOLD[1] * 0.8, GOLD[2] * 0.8, GOLD[3] * 0.4, 1)
box.fill = box:CreateTexture(nil, "BORDER")
box.fill:SetPoint("TOPLEFT", 2, -2)
box.fill:SetPoint("BOTTOMRIGHT", -2, 2)
box.fill:SetColorTexture(0.06, 0.05, 0.04, 1)
box.icon = box:CreateTexture(nil, "ARTWORK")
box.icon:SetSize(36, 36)
box.icon:SetPoint("TOPLEFT", 16, -16)
box.name = Text(box, 16)
box.name:SetPoint("TOPLEFT", box.icon, "TOPRIGHT", 10, -1)
box.name:SetPoint("RIGHT", box, "RIGHT", -16, 0)
box.name:SetJustifyH("LEFT")
box.name:SetWordWrap(false)
-- (what the window's own keys change: Sell's quantity and duration)
box.hint = Text(box, 12)
box.hint:SetPoint("TOPLEFT", box.name, "BOTTOMLEFT", 0, -4)
box.hint:SetPoint("RIGHT", box, "RIGHT", -16, 0)
box.hint:SetJustifyH("LEFT")
box.hint:SetWordWrap(false)
box.hint:SetTextColor(GREY[1], GREY[2], GREY[3])
-- (the hint says a key's press: a click on it does the same)
box.hintClick = CreateFrame("Button", nil, box)
box.hintClick:SetPoint("TOPLEFT", box.hint, "TOPLEFT")
box.hintClick:SetPoint("BOTTOMRIGHT", box.hint, "BOTTOMRIGHT")
box.hintClick:SetScript("OnClick", function()
    local o = P.Confirming()
    if o and o.keys and o.keys.Y then P.Click("Y") end
end)
box.rows = {}
for i = 1, 6 do
    local l = Text(box, 13)
    l:SetPoint("TOPLEFT", 18, -62 - (i - 1) * 22)
    l:SetJustifyH("LEFT")
    l:SetTextColor(GREY[1], GREY[2], GREY[3])
    local v = Text(box, 14)
    v:SetPoint("TOPRIGHT", -18, -62 - (i - 1) * 22)
    v:SetJustifyH("RIGHT")
    box.rows[i] = { l = l, v = v }
end
box.warn = Text(box, 12)
box.warn:SetPoint("BOTTOMLEFT", 18, 52)
box.warn:SetPoint("BOTTOMRIGHT", -18, 52)
box.warn:SetJustifyH("LEFT")
box.warn:SetWordWrap(true)
local function ModalButton(label, red)
    local b = CreateFrame("Button", nil, box)
    b:SetSize(190, 30)
    b:RegisterForClicks("LeftButtonUp")
    b.edge = b:CreateTexture(nil, "BACKGROUND")
    b.edge:SetAllPoints()
    b.edge:SetColorTexture(red and 0.8 or 0.45, red and 0.2 or 0.4, red and 0.12 or 0.3, 1)
    b.fill = b:CreateTexture(nil, "BORDER")
    b.fill:SetPoint("TOPLEFT", 1, -1)
    b.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    b.fill:SetColorTexture(red and 0.45 or 0.12, red and 0.07 or 0.1, red and 0.05 or 0.08, 1)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 0.8, 0.4, 0.2)
    b.text = Text(b, 14)
    b.text:SetPoint("CENTER")
    return b
end
box.ok = ModalButton("Buy", true)
box.ok:SetPoint("BOTTOMLEFT", 18, 14)
box.cancel = ModalButton("Cancel")
box.cancel:SetPoint("BOTTOMRIGHT", -18, 14)
local confirm
local function DrawConfirm()
    local o = confirm
    if not o then return end
    box.icon:SetTexture(o.icon)
    box.icon:SetShown(o.icon ~= nil)
    local c = o.color or { 1, 1, 1 }
    box.name:SetText(o.name or "")
    box.name:SetTextColor(c[1], c[2], c[3])
    for i, r in ipairs(box.rows) do
        local line = o.lines and o.lines[i]
        r.l:SetText(line and line[1] or "")
        r.v:SetText(line and line[2] or "")
        local lc = line and line[3] or { 1, 1, 1 }
        r.v:SetTextColor(lc[1], lc[2], lc[3])
    end
    local warn = (not o.ready and o.wait) or o.warn or ""
    box.warn:SetText(warn)
    local wc = (not o.ready and o.wait) and GREY or o.warnColor or { 1, 0.75, 0.2 }
    box.warn:SetTextColor(wc[1], wc[2], wc[3])
    box.ok.text:SetText(Glyph("PAD1") .. " " .. (o.okText or "Buy"))
    box.ok:SetAlpha(o.ready and 1 or 0.4)
    box.ok:SetShown(o.okText ~= false)
    box.cancel.text:SetText(Glyph("PAD2") .. " " .. (o.cancelText or "Cancel"))
    box.hint:SetText(o.hint or "")
end
function P.Confirm(o)
    confirm = o
    modal:Show()
    DrawConfirm()
end
function P.ConfirmUpdate(changes)
    if not confirm then return end
    for k, v in pairs(changes) do confirm[k] = v end
    DrawConfirm()
end
function P.Confirming() return confirm end
local function CloseConfirm(ok)
    local o = confirm
    if not o then return end
    if ok and not o.ready then return end
    confirm = nil
    modal:Hide()
    if ok then
        if o.onOK then local fine, err = pcall(o.onOK) if not fine and IMF.LogError then IMF.LogError("Signet confirm", err) end end
    elseif o.onCancel then
        pcall(o.onCancel)
    end
    if P.Render then P.Render() end
end
P.CloseConfirm = CloseConfirm
box.ok:SetScript("OnClick", function() CloseConfirm(true) end)
box.cancel:SetScript("OnClick", function() CloseConfirm(false) end)
modal:SetScript("OnHide", function() if confirm then local o = confirm; confirm = nil; if o.onCancel then pcall(o.onCancel) end end end)

-- The "updating" strip over the list: while a tab's results are still
-- coming in (tab.Busy() gives the words), so a list that changes doesn't
-- surprise; a light runs along it
local busyStrip = CreateFrame("Frame", nil, list)
busyStrip:SetPoint("BOTTOMLEFT", list, "BOTTOMLEFT", 4, 4)
busyStrip:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", -4, 4)
busyStrip:SetHeight(20)
busyStrip:SetFrameLevel(list:GetFrameLevel() + 35)
busyStrip.bg = busyStrip:CreateTexture(nil, "BACKGROUND")
busyStrip.bg:SetAllPoints()
busyStrip.bg:SetColorTexture(0.35, 0.22, 0.02, 0.92)
busyStrip.light = busyStrip:CreateTexture(nil, "BORDER")
busyStrip.light:SetColorTexture(1, 0.8, 0.3, 0.35)
busyStrip.light:SetSize(80, 20)
busyStrip.text = Text(busyStrip, 12)
busyStrip.text:SetPoint("LEFT", 8, 0)
busyStrip.text:SetTextColor(1, 0.9, 0.6)
busyStrip:Hide()
-- (the light slides in at the left and out at the right, cut to the strip:
-- never drawn past its ends, so it never spills over the window's edge)
if busyStrip.SetClipsChildren then busyStrip:SetClipsChildren(true) end
local LIGHT = 80
function P.BusyLight(x, width)
    local left, right = math.max(0, x - LIGHT), math.min(width, x)
    if right - left < 1 then return nil end
    return left, right - left
end
busyStrip:SetScript("OnUpdate", function(self, elapsed)
    local width = self:GetWidth()
    if not IMF.Number(width) or width <= 0 then width = 400 end
    self.x = ((self.x or 0) + (elapsed or 0.016) * 220) % (width + LIGHT)
    local left, w = P.BusyLight(self.x, width)
    if not left then self.light:Hide() return end
    self.light:Show()
    self.light:ClearAllPoints()
    self.light:SetPoint("LEFT", self, "LEFT", left, 0)
    self.light:SetWidth(w)
end)

-- P.Render(true): only the focus moved, so the tab's rows are drawn as
-- they were built last time, not built again (building some, Upgrades' and
-- Buy's, is the slow part of a press)
function P.Render(focusOnly)
    if not frame:IsShown() then return end
    local tab = Current()
    if not tab then return end
    local reuse = focusOnly and state.built == tab and state.builtFilters == (state.filters and true or false)
    -- tabs line
    local accent = { Accent() }
    local parts = {}
    for i, t in ipairs(tabs) do
        if i == state.tab then
            local page = state.page[t.name]
            parts[#parts + 1] = ("|cff%02x%02x%02x%s|r"):format(math.floor(accent[1] * 255), math.floor(accent[2] * 255), math.floor(accent[3] * 255),
                t.name .. (page and (": " .. page.name) or ""))
        else
            parts[#parts + 1] = "|cff999999" .. t.name .. "|r"
        end
    end
    tabText:SetText("")
    local scanLabel, scanAge = P.ScanWords()
    scanButton.text:SetText(scanLabel)
    scanText:SetText(scanAge)
    local scanning = SG.Market.full and SG.Market.full.state ~= "idle"
    scanButton:SetAlpha((scanning or SG.Market.FullScanWait() > 0) and 0.55 or 1)
    local pieces = { { "PADLSHOULDER", function() P.Click("tabPrev") end } }
    for i, part in ipairs(parts) do pieces[#pieces + 1] = { part, function() P.TabClicked(i) end } end
    pieces[#pieces + 1] = { "PADRSHOULDER", function() P.Click("tabNext") end }
    local lineW = tabsLine:GetWidth()
    local total, widths
    -- (the names a size smaller while they'd overflow the line, in the
    -- narrow window beside the auction house)
    for size = 17, 12, -1 do
        total, widths = 0, {}
        for i, piece in ipairs(pieces) do
            local b = TabPart(i)
            local file, _, flags = b.text:GetFont()
            if file then b.text:SetFont(file, size, flags) end
            -- (the glyphs keep their size as the names shrink)
            b.text:SetText((i == 1 or i == #pieces) and Glyph(piece[1], size) or piece[1])
            local w = b.text:GetStringWidth()
            if not IMF.Number(w) or w <= 0 then w = 60 end
            widths[i] = w + math.floor(size)
            total = total + widths[i]
            b.go = piece[2]
        end
        if not (IMF.Number(lineW) and lineW > 0) or total <= lineW then break end
    end
    -- (centred on the whole line, kept inside it)
    local x = -total / 2
    if IMF.Number(lineW) and lineW > 0 then
        x = P.TabsStart(total, lineW, 0)
    end
    for i = 1, #pieces do
        local b = tabParts[i]
        b:ClearAllPoints()
        b:SetPoint("LEFT", tabsLine, "CENTER", x, 0)
        b:SetWidth(widths[i])
        b:Show()
        x = x + widths[i]
    end
    for i = #pieces + 1, #tabParts do tabParts[i]:Hide() end
    -- chips
    local budget, words = SG.Budget()
    local showBudget = tab.budget ~= false
    budgetLabel:SetShown(showBudget)
    budgetBoxes:SetShown(showBudget)
    budgetText:SetShown(showBudget)
    if showBudget and not (edit and edit.boxes == budgetBoxes) then
        budgetBoxes:Set(budget or 0)
        budgetBoxes:Dim(budget == nil)
        budgetText:SetText(Glyph("PAD4") .. " " .. (budget and words or "Any price"))
    elseif edit and edit.boxes == budgetBoxes then
        budgetBoxes:Dim(false)
        budgetText:SetText("Setting your limit")
    end
    if tab.profile then
        -- (who, and what scores it: the tree and Pawn's scale; L3 changes them)
        local pr = SG.Profile()
        local scored = ""
        if pr.profile.pawn then
            local label = pr.profile.pawn
            for _, sc in ipairs(IMF.Items.PawnScales and IMF.Items.PawnScales() or {}) do
                if sc.name == pr.profile.pawn then label = sc.label end
            end
            scored = " · Pawn: " .. label
        end
        profileText:SetText(("%s For: %s%s"):format(Glyph("PADLSTICK"), (pr.label:gsub(" %(.*%)$", "")), scored))
        DrawSpecs(pr)
        profileText:Show()
    else
        profileText:Hide()
        for _, b in ipairs(specButtons) do b:Hide() end
    end
    -- (a tab's own line in the chips, where whom it shops for goes: Buy's
    -- search box; each tab told whether it's the one showing)
    for _, t in ipairs(pages) do
        if t.DrawChips then
            local ok, err = pcall(t.DrawChips, t == tab)
            if not ok and IMF.LogError then IMF.LogError("Signet chips", err) end
        end
    end
    summaryText:SetText(tab.Summary and tab.Summary() or "")
    PlaceList(tab)
    -- (the action bar first: how many lines it takes sets where the list ends)
    FitFoot(tab)
    FitFoot(tab, DrawBar(edit and EditLegend() or (tab.Legend and tab.Legend()) or ""))
    -- rows
    local filtering = state.filters and tab.Filters ~= nil
    local layout = not filtering and Layout(tab) or nil
    local tabled = layout ~= nil
    local headH = DrawHeadings(layout)
    local rows
    if reuse then
        rows = state.rows
    elseif filtering then
        rows = { { kind = "header", text = "Filters", right = "A / right: change · left: back one · B: done" } }
        for _, f in ipairs(tab.Filters()) do
            rows[#rows + 1] = { kind = "option", text = f.text, right = f.value, opt = f }
        end
    else
        rows = tab.Rows() or {}
    end
    state.rows = rows
    state.built, state.builtFilters = tab, state.filters and true or false
    if not Selectable(rows[state.focus]) then
        local i = math.min(state.focus, #rows)
        while rows[i] and not Selectable(rows[i]) do i = i + 1 end
        if not rows[i] then
            i = 1
            while rows[i] and not Selectable(rows[i]) do i = i + 1 end
        end
        state.focus = rows[i] and i or 1
    end
    -- (the same item keeps the focus when the list changes under it)
    if state.focusId then
        local cur = rows[state.focus]
        if not (cur and P.RowId(cur) == state.focusId) then
            for i, r in ipairs(rows) do
                if P.RowId(r) == state.focusId and Selectable(r) then state.focus = i break end
            end
        end
    end
    local room = (list:GetHeight() or 0) - 8 - headH
    if room <= 0 then room = H - 220 end
    state.top = math.max(1, math.min(state.top, #rows))
    if state.focus < state.top then state.top = state.focus end
    -- (a header just above the focused row comes into sight with it)
    if rows[state.top - 1] and rows[state.top - 1].kind == "header" and state.focus == state.top then
        state.top = state.top - 1
    end
    local shown = Fit(rows, state.top, room, tabled)
    while rows[state.focus] and not Fits(shown, state.focus) and state.top < state.focus do
        state.top = state.top + 1
        shown = Fit(rows, state.top, room, tabled)
    end
    local y = -4 - headH
    local stripe = 0
    for i = 1, math.max(#pool, #shown) do
        local idx = shown[i]
        local row = idx and rows[idx]
        local r = row and Row(i) or pool[i]
        if r and row then
            r.index = idx
            local header = row.kind == "header"
            local line = tabled and row.cols ~= nil
            local hgt = Height(row, tabled)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", list, "TOPLEFT", 4, y)
            r:SetPoint("RIGHT", list, "RIGHT", -4, 0)
            r:SetHeight(hgt)
            y = y - hgt
            for _, c in pairs(r.cells) do c:Hide() end
            r.toggle:Hide()
            r.icon:SetShown(row.icon ~= nil)
            r.icon:ClearAllPoints()
            r.icon:SetPoint("LEFT", 6, 0)
            r.icon:SetSize(line and 22 or 32, line and 22 or 32)
            if row.icon then r.icon:SetTexture(row.icon) end
            r.name:ClearAllPoints()
            r.right:ClearAllPoints()
            r.sub:ClearAllPoints()
            r.subRight:ClearAllPoints()
            r.badges:ClearAllPoints()
            local c = row.color or (header and GOLD) or { 1, 1, 1 }
            r.name:SetTextColor(c[1], c[2], c[3])
            r.name:SetText(row.text or "")
            if line then
                -- one line: the name, then the columns
                local font, _, flags = r.name:GetFont()
                if font then r.name:SetFont(font, 14, flags) end
                r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
                r.name:SetPoint("RIGHT", r, "RIGHT", -layout.nameRight, 0)
                r.right:SetText("")
                r.sub:SetText("")
                r.subRight:SetText("")
                local badged = false
                for _, col in ipairs(layout.cols) do
                    if col.key == "pick" or (col.key == "market" and row.market and row.market.tag) then
                        r.badges:SetPoint("RIGHT", r, "RIGHT", -col.x, 0)
                        r.badges:SetSize(col.width, 20)
                        badged = Badges(r, row, not layout.narrow)
                    else
                        local cell = Cell(r, col.key, 14)
                        cell:ClearAllPoints()
                        cell:SetPoint("RIGHT", r, "RIGHT", -col.x, 0)
                        cell:SetWidth(col.width)
                        cell:SetJustifyH(col.justify)
                        local v = row.cols[col.key]
                        cell:SetText(v or "")
                        local cc = row.colColors and row.colColors[col.key] or { 0.9, 0.9, 0.9 }
                        cell:SetTextColor(cc[1], cc[2], cc[3])
                        cell:Show()
                    end
                end
                r.badges:SetShown(badged)
            else
                local font, _, flags = r.name:GetFont()
                if font then r.name:SetFont(font, header and 15 or 15, flags) end
                if header or row.kind == "option" then
                    -- a header: one line, the group on the left, a note (what's
                    -- worn) on the right; an option: its name, its value
                    local option = row.kind == "option"
                    -- (an option in a tree, Buy's categories: set in by its
                    -- depth, room for the button kept so the names line up)
                    local left = option and 16 + (row.depth or 0) * INDENT or 8
                    if row.toggle then
                        r.toggle:ClearAllPoints()
                        r.toggle:SetPoint("LEFT", left, 0)
                        r.toggle:SetTexture(row.more and "Interface\\Buttons\\UI-PlusButton-Up"
                            or "Interface\\Buttons\\UI-MinusButton-Up")
                        r.toggle:Show()
                    end
                    r.name:SetPoint("LEFT", r, "LEFT", left + ((row.toggle or row.depth) and INDENT or 0), 0)
                    r.right:SetPoint("RIGHT", r, "RIGHT", -8, 0)
                    r.right:SetText(row.right or "")
                    if option then r.right:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
                    else r.right:SetTextColor(GREY[1], GREY[2], GREY[3]) end
                    local f2, _, fl2 = r.right:GetFont()
                    if f2 then r.right:SetFont(f2, option and 14 or 12, fl2) end
                    if option then
                        local f3, _, fl3 = r.name:GetFont()
                        if f3 then r.name:SetFont(f3, 14, fl3) end
                    end
                    r.badges:Hide()
                    r.sub:SetText("")
                    r.subRight:SetText("")
                elseif row.kind == "note" then
                    r.name:SetPoint("LEFT", r, "LEFT", row.icon and 36 or 12, 0)
                    r.name:SetPoint("RIGHT", r, "RIGHT", -8, 0)
                    r.right:SetText("")
                    r.badges:Hide()
                    r.sub:SetText("")
                    r.subRight:SetText("")
                else
                    -- two lines
                    local f2, _, fl2 = r.right:GetFont()
                    if f2 then r.right:SetFont(f2, 15, fl2) end
                    r.right:SetTextColor(1, 1, 1)
                    r.right:SetPoint("TOPRIGHT", -8, -6)
                    r.subRight:SetPoint("BOTTOMRIGHT", -8, 6)
                    if row.icon then r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 2)
                    else r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 8, -6) end
                    r.name:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
                    r.right:SetText(row.right or "")
                    r.badges:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, -2)
                    local badged, wide = Badges(r, row, true)
                    -- (what's after the picks lines up from row to row; after
                    -- the market's tag, it follows on)
                    r.badges:SetSize(row.market and wide or 220, 20)
                    r.badges:SetShown(badged)
                    if badged then r.sub:SetPoint("LEFT", r.badges, "RIGHT", 8, 0)
                    elseif row.icon then r.sub:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, -2)
                    else r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3) end
                    r.sub:SetText(row.sub or "")
                    r.subRight:SetText(row.subRight or "")
                end
            end
            r:SetAlpha(row.dim and 0.55 or 1)
            local focused = idx == state.focus and Selectable(row)
            -- (rows striped like a spreadsheet, counted from each header;
            -- headers a warm colour of their own; the focus over both)
            if header then stripe = 0 else stripe = stripe + 1 end
            if focused then
                r.bg:SetColorTexture(accent[1], accent[2], accent[3], 0.32)
            elseif header then
                r.bg:SetColorTexture(0.42, 0.29, 0.10, 0.55)
            elseif stripe % 2 == 0 then
                r.bg:SetColorTexture(1, 1, 1, 0.09)
            else
                r.bg:SetColorTexture(1, 1, 1, 0.025)
            end
            r:Show()
        elseif r then
            r:Hide()
        end
    end
    local focusedRow = rows[state.focus]
    state.focusId = focusedRow and P.RowId(focusedRow) or nil
    local busyText = not filtering and tab.Busy and tab.Busy() or nil
    busyStrip:SetShown(busyText ~= nil)
    if busyText then busyStrip.text:SetText(busyText) end
    -- (what it changes, as a line: only when the game's tooltip, which shows
    -- the same comparison, is off)
    local d = not P.TipOn() and focusedRow and Selectable(focusedRow) and focusedRow.detail
    if type(d) == "function" then
        local ok, text = pcall(d)
        d = ok and text or ""
    end
    detail:SetText(d or "")
    status:SetText(state.message or (tab.Status and tab.Status()) or "")
    FitFoot(tab, DrawBar(edit and EditLegend() or (tab.Legend and tab.Legend()) or ""))
    if (tab.PaneWidth and tab.PaneWidth() or tab.paneWidth) and tab.DrawPane then
        local ok, err = pcall(tab.DrawPane, P.Focused())
        if not ok and IMF.LogError then IMF.LogError("Signet pane", err) end
    end
    P.Tooltip()
end

function P.Focused() return state.rows[state.focus] end

-- The game's tooltip: only while the mouse is on a row, or asked for (a
-- tab's toggle: P.tip), and beside the window on its roomier side, never
-- over the list
-- (on by default, a setting; D-pad right turns it off and on)
-- (each tab its own: Upgrades on by default, Sell off, where the sale's
-- pane needs the room)
function P.TipOn()
    local tab = Current()
    local key = tab and tab.tipKey or "tooltip"
    local v = IMF.DB("signet")[key]
    if v == nil then return not (tab and tab.tipDefault == false) end
    return v ~= false
end
function P.ToggleTip()
    local tab = Current()
    IMF.DB("signet")[tab and tab.tipKey or "tooltip"] = not P.TipOn()
    P.mouseTip = false
    P.Render()
end
function P.Tooltip()
    local row = P.Focused()
    if not (row and row.link and frame:IsShown() and (P.TipOn() or P.mouseTip)) then
        if GameTooltip:GetOwner() == frame then GameTooltip:Hide() end
        return
    end
    GameTooltip:SetOwner(frame, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    local at = P.anchor or frame
    local left = at:GetLeft() or 0
    local right = (UIParent:GetRight() or 0) - (at:GetRight() or 0)
    if left > right then
        GameTooltip:SetPoint("TOPRIGHT", at, "TOPLEFT", -6, -40)
    else
        GameTooltip:SetPoint("TOPLEFT", at, "TOPRIGHT", 6, -40)
    end
    pcall(GameTooltip.SetHyperlink, GameTooltip, row.link)
    GameTooltip:Show()
    -- (a tab with no use for the comparison, Sell: the item alone)
    local tab = Current()
    if tab and tab.noCompare then
        local function hide()
            for _, t in ipairs({ _G.ShoppingTooltip1, _G.ShoppingTooltip2 }) do
                if t and t:IsShown() then t:Hide() end
            end
        end
        hide()
        if C_Timer then C_Timer.After(0, hide) end
    end
end

function P.Focus(i, quiet, mouse)
    if not Selectable(state.rows[i]) then return end
    state.focus = i
    state.focusId = P.RowId(state.rows[i])
    if mouse then P.mouseTip = true end
    if not quiet then PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115) end
    P.Render(true)
end

local function Move(dir)
    local rows = state.rows
    local i = state.focus
    repeat i = i + dir until i < 1 or i > #rows or Selectable(rows[i])
    if rows[i] then P.Focus(i) end
end

-- (the previous / next group: its header if it folds, else its first item)
local function Jump(dir)
    local rows = state.rows
    local cur = HeaderOf(rows, state.focus) or 0
    local i = cur
    if dir > 0 then
        repeat i = i + 1 until i > #rows or rows[i].kind == "header"
    else
        repeat i = i - 1 until i < 1 or rows[i].kind == "header"
    end
    while rows[i] and not Selectable(rows[i]) do
        i = i + 1
        if rows[i] and rows[i].kind == "header" and not Selectable(rows[i]) then break end
    end
    if rows[i] and Selectable(rows[i]) then return P.Focus(i) end
    -- (no other group that way: a page of rows instead)
    i = math.max(1, math.min(#rows, state.focus + dir * 8))
    while rows[i] and not Selectable(rows[i]) do i = i + dir end
    if not rows[i] then
        i = dir > 0 and #rows or 1
        while rows[i] and not Selectable(rows[i]) do i = i - dir end
    end
    if rows[i] and i ~= state.focus then P.Focus(i) end
end

function P.ToggleFilters()
    local tab = Current()
    if not (tab and tab.Filters) then return end
    state.filters = not state.filters
    state.focusId = nil
    if state.filters then
        state.keep = { focus = state.focus, top = state.top }
        state.focus, state.top = 2, 1
    else
        local k = state.keep or {}
        state.focus, state.top = k.focus or 1, k.top or 1
    end
    PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
    P.Render()
end

function P.Act(action)
    local tab = Current()
    if not tab then return end
    state.message = nil
    if state.filters then
        local row = P.Focused()
        local dir = (action == "A" or action == "right") and 1 or action == "left" and -1 or nil
        if row and row.opt and dir then
            pcall(row.opt.Change, dir)
            PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
            return P.Render()
        end
        if action ~= "Y" and action ~= "BACK" then return P.Render() end
    end
    if action == "Y" and tab.budget ~= false then
        -- (the budget: set with the pad; X what you carry, Y any price)
        local function changed()
            if tab.BudgetChanged then tab.BudgetChanged() end
            P.Render()
        end
        local s = IMF.DB("signet")
        return P.EditMoney(budgetBoxes, SG.Budget() or 0, {
            done = function(v) s.budget, s.limit = "limit", v / 10000; changed() end,
            x = { "What you carry", function() s.budget = "carry"; changed() end },
            y = { "Any price", function() s.budget = "none"; changed() end },
        })
    elseif action == "BACK" then
        -- (View: the item's tooltip, on every tab)
        return P.ToggleTip()
    end
    local row = P.Focused()
    if row and row.page then
        if action == "A" or action == "hold" or action == "right" then return P.Go(row.page) end
        if action == "left" then return end
    end
    if tab.Act then tab.Act(row, action) end
    P.Render()
end

-- (back to the top of the tab's list: a tab switching what it shows)
function P.Home() state.focus, state.top, state.focusId = 1, 1, nil end

function P.SetTab(i)
    if not tabs[i] then return end
    state.tab, state.focus, state.top, state.filters, state.focusId = i, 1, 1, false, nil
    state.message = nil   -- (one tab's message isn't the next one's: "Searching for consumables..." on Sell)
    local tab = Current()
    if tab.Shown then tab.Shown() end
    P.Render()
end

-- Any tab or page, wherever it lives
function P.Go(tab)
    for i, t in ipairs(tabs) do
        if t == tab or t.name == tab.under then
            state.page[t.name] = t ~= tab and tab or nil
            PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
            return P.SetTab(i)
        end
    end
end
-- (out of a page, to its line on the tab it's under; false on a tab)
function P.LeavePage()
    local top = tabs[state.tab]
    local page = top and state.page[top.name]
    if not page then return false end
    P.Go(top)
    state.focusId = "page:" .. page.name
    P.Render()
    return true
end
-- (a click on the tab you're in: out of its page)
function P.TabClicked(i)
    if i == state.tab and tabs[i] and state.page[tabs[i].name] then return P.Go(tabs[i]) end
    P.SetTab(i)
end
-- The lines that open a tab's pages, for its own list
function P.PageRows(under)
    local rows = {}
    for _, t in ipairs(pages) do
        if t.under == under.name then
            local ok, words = true, nil
            if t.Blurb then ok, words = pcall(t.Blurb) end
            rows[#rows + 1] = { kind = "option", id = "page:" .. t.name, page = t, text = t.title or t.name,
                right = ok and words or "" }
        end
    end
    return rows
end

---------------------------------------------------------------------------
-- Holding A: a bar fills on the row; let go when it's full
---------------------------------------------------------------------------
local hold
local holder = CreateFrame("Frame")
holder:Hide()
holder:SetScript("OnUpdate", function()
    if not hold then holder:Hide() return end
    local p = math.min(1, (GetTime() - hold.start) / HOLD)
    hold.progress = p
    for _, r in pairs(pool) do
        if r:IsShown() and r.index == hold.index then
            r.hold:SetWidth(math.max(1, r:GetWidth() * p))
            r.hold:Show()
        else
            r.hold:Hide()
        end
    end
end)
local function EndHold()
    for _, r in pairs(pool) do r.hold:Hide() end
    hold = nil
    holder:Hide()
end

local function PressA(down)
    local row = P.Focused()
    local tab = Current()
    if tab and tab.Typing and tab.Typing() then
        if down and tab.Act then tab.Act(row, "A") end
        return P.Render()
    end
    if down then
        if row and row.hold then
            hold = { start = GetTime(), index = state.focus, progress = 0 }
            holder:Show()
            -- (a tab can start something as the hold begins: a commodity's
            -- price asked, to be confirmed on the release)
            if tab and tab.HoldStart then pcall(tab.HoldStart, row) end
        end
        return
    end
    -- (let go: this release is the press the server wants for buying and posting)
    if hold then
        local full = (GetTime() - hold.start) >= HOLD
        local index = hold.index
        EndHold()
        if full and index == state.focus then return P.Act("hold") end
        if tab and tab.HoldCancel then pcall(tab.HoldCancel, row) end
        if not full then return P.Act("A") end
        return
    end
    P.Act("A")
end

---------------------------------------------------------------------------
-- The pad: lent to the panel while it's up
---------------------------------------------------------------------------
local NAV = {
    PADDUP = "up", PADDDOWN = "down", PADDLEFT = "left", PADDRIGHT = "right",
    PAD1 = "A", PAD2 = "B", PAD3 = "X", PAD4 = "Y",
    PADLSHOULDER = "tabPrev", PADRSHOULDER = "tabNext", PADLTRIGGER = "groupPrev", PADRTRIGGER = "groupNext",
    PADBACK = "BACK", PADRSTICK = "R3", PADLSTICK = "L3",
    UP = "up", DOWN = "down", LEFT = "left", RIGHT = "right", ENTER = "A",
}
local REPEAT = { up = true, down = true, left = true, right = true }

-- The pointer while the pad drives the panel: where it was at the last
-- press (a row the list scrolls under it doesn't take the focus unless the
-- mouse moved since), and the game's pad pointer put away (the arrow left
-- far from the row the pad is on), given back as the panel closes. Setting
-- signet.padPointer: "hide" (default) or "keep".
local padAt, pointerOff
function P.MouseMoved()
    if not padAt or not GetCursorPosition then return true end
    local ok, x, y = pcall(GetCursorPosition)
    if not (ok and IMF.Number(x) and IMF.Number(y)) then return true end
    if math.abs(x - padAt[1]) < 2 and math.abs(y - padAt[2]) < 2 then return false end
    padAt = nil
    return true
end
local function NotePointer()
    if not GetCursorPosition then return end
    local ok, x, y = pcall(GetCursorPosition)
    if ok and IMF.Number(x) and IMF.Number(y) then padAt = { x, y } end
end
P.NotePointer = NotePointer
local function PadPressed()
    NotePointer()
    if pointerOff or IMF.DB("signet").padPointer == "keep" then return end
    if type(IsGamePadCursorControlEnabled) == "function" and type(SetGamePadCursorControl) == "function" then
        local ok, on = pcall(IsGamePadCursorControlEnabled)
        if ok and on == true and pcall(SetGamePadCursorControl, false) then pointerOff = true end
    end
end
P.PadPressed = PadPressed
local function PointerBack()
    padAt = nil
    if not pointerOff then return end
    pointerOff = nil
    if type(SetGamePadCursorControl) == "function" then pcall(SetGamePadCursorControl, true) end
end
P.PointerBack = PointerBack
-- (A goes to the money editor while it's up, not to the row's hold)
local repeater = CreateFrame("Frame")
repeater:Hide()
local held

-- (closing the auction house: the game's own way)
local function CloseAH()
    if C_AuctionHouse and C_AuctionHouse.CloseAuctionHouse then pcall(C_AuctionHouse.CloseAuctionHouse) end
end

local function Do(action, repeats)
    if confirm then
        if action == "A" then CloseConfirm(true) elseif action == "B" then CloseConfirm(false)
        elseif confirm.keys and confirm.keys[action] then
            local ok, err = pcall(confirm.keys[action], repeats)
            if not ok and IMF.LogError then IMF.LogError("Signet confirm", err) end
            DrawConfirm()
        end
        return
    end
    if edit then return EditAction(action, repeats) end
    local tab = Current()
    -- (a tab's text box has the keyboard: A and B are its, the rest wait)
    if tab and tab.Typing and tab.Typing() then
        if tab.Act then tab.Act(P.Focused(), action, repeats) end
        return P.Render()
    end
    -- (B: a step back inside the tab first, when it has one: Buy's listings)
    if action == "B" and not state.filters and tab and tab.Back and tab.Back() then
        PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
        return P.Render()
    end
    if action == "B" and not state.filters and P.LeavePage() then return end
    -- (a tab can take a button for itself: Sell's triggers are its duration)
    local on = P.Focused()
    if tab and tab.keys and tab.keys[action] and not state.filters and not (on and on.page) then
        state.message = nil
        if tab.Act then tab.Act(P.Focused(), action, repeats) end
        return P.Render()
    end
    if action == "up" then Move(-1)
    elseif action == "down" then Move(1)
    elseif action == "groupPrev" then Jump(-1)
    elseif action == "groupNext" then Jump(1)
    elseif action == "tabPrev" then P.SetTab((state.tab - 2) % #tabs + 1)
    elseif action == "tabNext" then P.SetTab(state.tab % #tabs + 1)
    elseif action == "L3" then P.ToggleFilters()
    elseif action == "B" and state.filters then P.ToggleFilters()
    elseif action == "B" then
        -- (out of Signet, to the game's own tab under it: the window stays;
        -- View brings Signet back, B there closes the window)
        P.Close()
    else
        P.Act(action)
    end
end

-- (a mouse click on any of Signet's buttons: what the pad's press does;
-- "hold" is the held A, a buy or a post)
function P.Click(action)
    if not action then return end
    if confirm then return Do(action) end
    if action == "hold" then
        if not edit then P.Act("hold") end
        return
    end
    Do(action)
end

repeater:SetScript("OnUpdate", function()
    if not held then repeater:Hide() return end
    if GetTime() >= held.next then
        held.next = GetTime() + 0.09
        held.n = (held.n or 0) + 1
        Do(held.action, held.n)
    end
end)

local buttons = {}
for key, action in pairs(NAV) do
    local b = buttons[action]
    if not b then
        b = CreateFrame("Button", "ImmersedForeverSignet_" .. action, frame)
        b:SetSize(1, 1)
        b:RegisterForClicks("AnyDown", "AnyUp")
        b:SetScript("OnClick", function(_, _, down)
            -- (a pad's press, or the keyboard's: noted, not the mouse; a
            -- click on these 1-pixel buttons is never the mouse)
            if down then PadPressed() end
            -- (A pressed in the money editor: its release is the editor's too,
            -- not a press on the row under it)
            if action == "A" and (edit or confirm or b.swallow) then
                if down then b.swallow = true; Do("A")
                else b.swallow = nil end
                return
            end
            if action == "A" then return PressA(down) end
            if not down then
                if held and held.action == action then held = nil end
                return
            end
            Do(action)
            if REPEAT[action] then
                held = { action = action, next = GetTime() + 0.35 }
                repeater:Show()
            end
        end)
        buttons[action] = b
    end
end

local function Bind(on)
    if InCombatLockdown() then return end
    ClearOverrideBindings(frame)
    -- (Satchel lets go of L3 while the panel's up, and takes it back after)
    if IMF.RebindCleanup then C_Timer.After(0, function() pcall(IMF.RebindCleanup) end) end
    if not on then return end
    for key, action in pairs(NAV) do
        SetOverrideBindingClick(frame, true, key, buttons[action]:GetName())
    end
end

---------------------------------------------------------------------------
-- Docking beside the game's window, opening and closing with it
---------------------------------------------------------------------------
-- The window's portrait (the auctioneer, top left in its gold ring) hangs
-- down over the top of the window, where our ground covered its lower
-- half. Ours draws it again over the ground, from the game's own pieces:
-- the face and the ring, each where the game put it. Read, never changed.
local face = CreateFrame("Frame", nil, frame)
face:SetAllPoints()
face:SetFrameLevel(frame:GetFrameLevel() + 1)
face:Hide()
local faceTex = face:CreateTexture(nil, "ARTWORK")
-- (the face drawn this much inside the game's portrait on every side: the
-- round picture at full size showed past the ring's opening)
local FACE_INSET = 5
local ringTex = face:CreateTexture(nil, "OVERLAY")
local function Region(t, ...)
    for _, k in ipairs({ ... }) do
        t = type(t) == "table" and rawget(t, k) or nil
        if t == nil then return nil end
    end
    return type(t) == "table" and t.GetObjectType and t or nil
end
local function Copy(dst, src)
    if not (src and src.IsShown and src:IsShown()) then dst:Hide() return false end
    dst:ClearAllPoints()
    dst:SetAllPoints(src)
    local atlas = src.GetAtlas and src:GetAtlas()
    if type(atlas) == "string" and atlas ~= "" then dst:SetAtlas(atlas)
    else
        local file = src:GetTexture()
        if not file then dst:Hide() return false end
        dst:SetTexture(file)
        dst:SetTexCoord(src:GetTexCoord())
    end
    dst:SetVertexColor(src:GetVertexColor())
    dst:Show()
    return true
end
local function ShowPortrait()
    local ah = _G.AuctionHouseFrame
    local ok = ah and pcall(function()
        local portrait = (ah.GetPortrait and ah:GetPortrait()) or Region(ah, "PortraitContainer", "portrait")
            or Region(ah, "portrait")
        local ring = Region(ah, "NineSlice", "TopLeftCorner") or Region(ah, "TopLeftCorner")
            or Region(ah, "PortraitFrame") or Region(ah, "portraitFrame")
        if not (portrait and portrait.IsShown and portrait:IsShown()) then error("no portrait") end
        -- (the auctioneer's face: drawn for the unit when it's a live portrait)
        faceTex:SetTexCoord(0, 1, 0, 1)
        if UnitExists and UnitExists("npc") and SetPortraitTexture then
            SetPortraitTexture(faceTex, "npc")
            faceTex:Show()
        else
            Copy(faceTex, portrait)
        end
        faceTex:ClearAllPoints()
        faceTex:SetPoint("TOPLEFT", portrait, "TOPLEFT", FACE_INSET, -FACE_INSET)
        faceTex:SetPoint("BOTTOMRIGHT", portrait, "BOTTOMRIGHT", -FACE_INSET, FACE_INSET)
        Copy(ringTex, ring)
    end)
    face:SetShown(ok and true or false)
end
P.ShowPortrait = ShowPortrait

-- Beside the game's window: a window of its own
local function Dock()
    local ah = _G.AuctionHouseFrame
    frame:SetParent(UIParent)
    frame:SetFrameStrata("HIGH")
    frame:SetScale(IMF.DB("menu").scale or 1)
    frame:SetSize(W, H)
    frame:ClearAllPoints()
    chrome:Show()
    ground:Hide()
    stone:Hide()
    face:Hide()
    tabsLine:SetPoint("TOPLEFT", PAD, -30)
    tabsLine:SetPoint("TOPRIGHT", -PAD, -30)
    P.anchor = frame
    if not ah then
        frame:SetPoint("CENTER")
        P.side = "right"
        return
    end
    local side = IMF.DB("signet").side
    if side == "auto" then
        local right = ah:GetRight() or 0
        local room = (UIParent:GetRight() or 0) - right
        side = (room * UIParent:GetEffectiveScale() >= W * frame:GetEffectiveScale() + 10) and "right" or "left"
    end
    P.side = side
    if side == "left" then
        frame:SetPoint("TOPRIGHT", ah, "TOPLEFT", -6, 0)
    else
        frame:SetPoint("TOPLEFT", ah, "TOPRIGHT", 6, 0)
    end
end

---------------------------------------------------------------------------
-- A tab of the game's auction window (the default). Taint-free: the game's
-- tables (its display modes, its tab list) are never written to and its
-- SetDisplayMode never called by us -- an addon doing so taints the game's
-- tab switching, and through it the gamepad bar's interact target (a
-- forbidden action). Instead: our own tab-looking button after the game's
-- last tab, and our own opaque panel laid over the window's content. When
-- the game switches tabs (any tab: the game's, Auctionator's), a secure
-- hook hides our panel.
---------------------------------------------------------------------------
local tabButton, hooked
local InTabNow   -- (set below, once InTab exists)
local function Tabbed() return IMF.DB("signet").place ~= "beside" end

local function TabSelected(on)
    if not tabButton then return end
    if tabButton.mark then tabButton.mark:SetShown(on and true or false) end
    local fs = tabButton:GetFontString()
    if fs then
        if on then fs:SetTextColor(1, 1, 1) else fs:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) end
    end
end

-- (after the right-most tab hanging under the window, whoever made it: the
-- game's, Auctionator's, any other addon's; looked at, never changed)
local function PlaceTab()
    local ah = _G.AuctionHouseFrame
    if not (ah and tabButton) then return end
    local bottom = ah:GetBottom()
    local last, lastRight
    -- (Auctionator keeps its tabs in a holder of its own: a few levels down)
    local function Look(parent, depth)
        for _, child in ipairs({ parent:GetChildren() }) do
            if child ~= tabButton and child:IsShown() then
                if child.IsObjectType and child:IsObjectType("Button") then
                    local top, right, left = child:GetTop(), child:GetRight(), child:GetLeft()
                    local w, h = child:GetWidth() or 0, child:GetHeight() or 0
                    -- (a tab: hangs below the window's bottom edge, tab-sized)
                    if top and right and left and top <= bottom + 14 and top >= bottom - 24 and w >= 40
                        and w <= 240 and h >= 16 and h <= 50 and (not lastRight or right > lastRight) then
                        last, lastRight = child, right
                    end
                end
                if depth < 3 then Look(child, depth + 1) end
            end
        end
    end
    if bottom then pcall(Look, ah, 1) end
    tabButton:ClearAllPoints()
    if last then tabButton:SetPoint("TOPLEFT", last, "TOPRIGHT", 2, 0)
    else tabButton:SetPoint("TOPLEFT", ah, "BOTTOMLEFT", 20, 2) end
end
P.PlaceTab = PlaceTab

local function MakeTab()
    local ah = _G.AuctionHouseFrame
    if not ah then return false end
    local ok, err = pcall(function()
        if not tabButton then
            local template = "PanelTabButtonTemplate"
            if C_XMLUtil and C_XMLUtil.GetTemplateInfo and pcall(C_XMLUtil.GetTemplateInfo, "AuctionHouseFrameTabTemplate")
                and C_XMLUtil.GetTemplateInfo("AuctionHouseFrameTabTemplate") then
                template = "AuctionHouseFrameTabTemplate"
            end
            tabButton = NewFrame("Button", "ImmersedForeverSignetTab", ah, template)
            -- (our own scripts only: the template's would ask the game window)
            tabButton:SetScript("OnClick", function()
                PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB or 841)
                if frame:IsShown() then return end
                P.Open()
            end)
            tabButton:SetScript("OnShow", nil)
            tabButton:SetText("Signet")
            if not tabButton:GetFontString() then
                -- (no template here: a label of our own)
                local label = tabButton:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                label:SetPoint("CENTER", 0, 2)
                tabButton:SetFontString(label)
            end
            local fs = tabButton:GetFontString()
            tabButton:SetText("Signet " .. Glyph("PADBACK", fs or 10))
            local tw = fs and fs:GetStringWidth() or 50
            tabButton:SetWidth(math.max(90, (IMF.Number(tw) and tw or 50) + 40))
            if (tabButton:GetHeight() or 0) < 16 then tabButton:SetHeight(32) end
            -- (a gold line under the label while ours is the one showing)
            local mark = tabButton:CreateTexture(nil, "OVERLAY")
            mark:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.9)
            mark:SetHeight(2)
            mark:SetPoint("BOTTOMLEFT", 14, 8)
            mark:SetPoint("BOTTOMRIGHT", -14, 8)
            mark:Hide()
            tabButton.mark = mark
            TabSelected(false)
        end
        if not hooked then
            hooked = true
            -- (any tab the game shows hides ours; secure hooks don't taint)
            hooksecurefunc(ah, "SetDisplayMode", function()
                if InTabNow and InTabNow() then frame:Hide() end
            end)
            ah:HookScript("OnHide", function() if InTabNow and InTabNow() then frame:Hide() end end)
            ah:HookScript("OnShow", function()
                if C_Timer then
                    C_Timer.After(0.5, PlaceTab)
                    C_Timer.After(2, PlaceTab)
                end
            end)
        end
        tabButton:Show()
        PlaceTab()
        -- (again a moment later: other addons add their tabs late)
        if C_Timer then
            C_Timer.After(0.5, PlaceTab)
            C_Timer.After(2, PlaceTab)
        end
        -- (over the window's content: opaque, above whatever tab is showing)
        frame:SetParent(ah)
        -- (a layer above the whole window: the game's Sell screen keeps
        -- buttons at levels no offset reaches, and they drew over us)
        local NEXT = { BACKGROUND = "LOW", LOW = "MEDIUM", MEDIUM = "HIGH", HIGH = "DIALOG", DIALOG = "FULLSCREEN",
            FULLSCREEN = "FULLSCREEN_DIALOG" }
        frame:SetFrameStrata(NEXT[ah:GetFrameStrata() or "HIGH"] or "DIALOG")
        frame:SetFrameLevel(10)
        frame:SetScale(1)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", ah, "TOPLEFT", 6, -26)
        frame:SetPoint("BOTTOMRIGHT", ah, "BOTTOMRIGHT", -6, 30)
        chrome:Hide()
        ground:Show()
        ground:SetColorTexture(0.05, 0.04, 0.03, 1)
        tabsLine:SetPoint("TOPLEFT", PAD, -8)
        tabsLine:SetPoint("TOPRIGHT", -PAD, -8)
        P.anchor, P.side = ah, "right"
        ShowPortrait()
    end)
    if not ok then
        IMF.Print("Signet: couldn't add its tab to the auction window (" .. tostring(err) .. "); it opens beside it.")
        if IMF.LogError then IMF.LogError("Signet tab", err) end
        return false
    end
    return true
end

-- (the pad lent to it while it shows)
frame:SetScript("OnShow", function()
    Bind(true)
    if InTabNow and InTabNow() then ShowPortrait() end
    TabSelected(true)
    local tab = Current()
    if tab and tab.Shown then tab.Shown() end
    P.Render()
end)
frame:SetScript("OnHide", function()
    EndHold()
    held = nil
    PointerBack()
    Bind(false)
    TabSelected(false)
    if GameTooltip:GetOwner() == frame then GameTooltip:Hide() end
end)

local function InTab()
    local ah = _G.AuctionHouseFrame
    return tabButton ~= nil and Tabbed() and ah ~= nil and frame:GetParent() == ah
end
InTabNow = InTab

function P.Open()
    if InCombatLockdown() then return end
    if Tabbed() and MakeTab() then
        frame:Show()
        return
    end
    if tabButton then tabButton:Hide() end
    ground:SetColorTexture(0.05, 0.04, 0.03, 0.92)
    Dock()
    frame:Show()
end

-- (in a tab, closing ours leaves the game's tab that was under it)
function P.Close()
    frame:Hide()
end

-- While the auction window is up without Signet: View (the pad's Back /
-- Select button) brings Signet back, so the pad never gets stuck on the
-- game's own tabs
local opener = CreateFrame("Button", "ImmersedForeverSignetOpen", UIParent)
opener:SetSize(1, 1)
opener:RegisterForClicks("AnyDown")
opener:SetScript("OnClick", function() P.Open() end)
local function Opener()
    if InCombatLockdown() then return end
    ClearOverrideBindings(opener)
    local s = IMF.DB("signet")
    if s.enabled and SG.Market.IsOpen() and not frame:IsShown() then
        SetOverrideBindingClick(opener, true, "PADBACK", opener:GetName())
    end
end
P.Opener = Opener
frame:HookScript("OnShow", Opener)
frame:HookScript("OnHide", function()
    edit = nil
    if confirm then CloseConfirm(false) end
    if C_Timer then C_Timer.After(0, Opener) else Opener() end
end)

SG.Market.Listen(function(event)
    if event == "AUCTION_HOUSE_SHOW" then
        -- (a moment later: after the game's own setup, and other addons' tabs)
        C_Timer.After(0.1, function()
            local s = IMF.DB("signet")
            if not s.enabled then return end
            if Tabbed() then MakeTab() elseif tabButton then tabButton:Hide() end
            if s.openWithAH then P.Open() end
        end)
        -- (a full scan as the window opens, when the last was 15 minutes
        -- ago or more: a setting, on by default, as Auctionator's)
        C_Timer.After(1.5, function()
            local s = IMF.DB("signet")
            if s.enabled and s.autoFullScan ~= false and SG.Market.IsOpen() and SG.Market.FullScanWait() == 0 then
                local ok = SG.Market.FullScan(function(n)
                    if P.Banner and frame:IsShown() then P.Banner("ok", ("Prices read: %d listings."):format(n)) end
                end)
                if ok and frame:IsShown() then P.Render() end
            end
        end)
        C_Timer.After(0.2, Opener)
    elseif event == "AUCTION_HOUSE_CLOSED" then
        frame:Hide()
        if not InCombatLockdown() then ClearOverrideBindings(opener) end
    end
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_MONEY")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then return P.Close() end
    local tab = Current()
    if frame:IsShown() and tab and tab.BudgetChanged and IMF.DB("signet").budget == "carry" then tab.BudgetChanged() end
    P.Render()
end)

IMF.Command("signet", function(rest)
    if (rest or ""):lower() == "debug" then
        local q = SG.Upgrades and SG.Upgrades.lastQuery
        IMF.Print(("Signet: auction house %s, busy %s, place %s, tab %s, shown %s"):format(
            tostring(SG.Market.IsOpen()), tostring(SG.Market.Busy()), IMF.DB("signet").place, tostring(tabButton ~= nil),
            tostring(frame:IsShown())))
        if q then
            IMF.Print(("  last search: levels %d-%d, %d class filters, %d filters"):format(q.minLevel or -1, q.maxLevel or -1,
                #(q.itemClassFilters or {}), #(q.filters or {})))
        end
        for _, line in ipairs(SG.Market.Recent()) do IMF.Print("  " .. line) end
        return
    end
    if (rest or ""):lower() == "bags" then
        local list = SG.Sell.Missing()
        if #list == 0 then return IMF.Print("Signet: everything in your bags is on the Sell list.") end
        IMF.Print(("Signet: %d bag item%s not on the Sell list:"):format(#list, #list == 1 and "" or "s"))
        for _, m in ipairs(list) do IMF.Print(("  %s (bag %d, slot %d): %s"):format(m.link or "?", m.bag, m.slot, m.why)) end
        return
    end
    if frame:IsShown() then P.Close()
    elseif SG.Market.IsOpen() then P.Open()
    else IMF.Print("Signet opens with the auction house.") end
end, "/imf signet [debug | bags] - show or hide Signet at the auction house; debug: what it asked and heard; bags: what's not on the Sell list and why")

local m = IMF.Module("SignetPanel")
function m.Apply()
    if frame:IsShown() then
        if not InTab() and not Tabbed() then Dock() end
        P.Render()
    end
end
