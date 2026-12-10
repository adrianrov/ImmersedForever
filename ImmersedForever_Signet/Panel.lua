-- Signet: the panel. A tab of the game's auction window (the default), or
-- a window in the game's look beside it (right, or left where the screen
-- has no room), opened with it, closed with it. Made for the pad, working
-- with the mouse too:
--   L1 / R1     the tabs              D-pad       move; left / right change
--   L2 / R2     the previous / next   A           act; held: buy or post (a
--               group (a slot)                    bar fills; let go when full)
--   X           the view / the sort   Y           the budget: what you carry,
--   Back        whom it shops for                 a limit, no limit
--   R3          search again          B           close the auction house
-- The pad's presses are lent to it (override bindings) while it's up.
-- Tabs register with P.Tab(tab): tab.name, tab.Rows() -> rows, and
-- tab.Act(row, action) for "A", "hold", "left", "right", "X", "R3".
-- A row: { kind = "header" | "item" | "note", text, sub, right, subRight,
-- icon, color, top, deal, link, hold (can be held), dim }
local IMF = ImmersedForever
local SG = IMF.Signet
local P = {}
SG.Panel = P

local W, H = 420, 600
local ROW_H, HEAD_H = 46, 30
local PAD = 12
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
local function Glyph(key, size) return IMF.Glyphs.Markup(key, size or 22) end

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

-- (the tabs, L1 and R1 at their sides)
local tabsLine = CreateFrame("Frame", nil, frame)
tabsLine:SetPoint("TOPLEFT", PAD, -8)
tabsLine:SetPoint("TOPRIGHT", -PAD, -8)
tabsLine:SetHeight(28)
local tabText = Text(tabsLine, 17, "GameFontNormal")
tabText:SetPoint("CENTER")

-- (the chips: the budget, whom it shops for)
local chips = CreateFrame("Frame", nil, frame)
chips:SetPoint("TOPLEFT", tabsLine, "BOTTOMLEFT", 0, -2)
chips:SetPoint("TOPRIGHT", tabsLine, "BOTTOMRIGHT", 0, -2)
chips:SetHeight(44)
local budgetText = Text(chips, 14)
budgetText:SetPoint("TOPLEFT", 2, -2)
budgetText:SetPoint("RIGHT", -2, 0)
budgetText:SetJustifyH("LEFT")
budgetText:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
local profileText = Text(chips, 14)
profileText:SetPoint("TOPLEFT", budgetText, "BOTTOMLEFT", 0, -6)
profileText:SetPoint("RIGHT", -2, 0)
profileText:SetJustifyH("LEFT")

local list = NewFrame("Frame", nil, frame, "InsetFrameTemplate")
list:SetPoint("TOPLEFT", chips, "BOTTOMLEFT", -4, -4)
list:SetPoint("TOPRIGHT", chips, "BOTTOMRIGHT", 4, -4)
list:SetPoint("BOTTOM", frame, "BOTTOM", 0, 74)

local foot = CreateFrame("Frame", nil, frame)
foot:SetAllPoints()
foot:SetFrameLevel(frame:GetFrameLevel() + 5)
local status = Text(foot, 13)
status:SetPoint("TOPLEFT", list, "BOTTOMLEFT", 4, -6)
status:SetPoint("RIGHT", frame, "RIGHT", -PAD, 0)
status:SetJustifyH("LEFT")
status:SetTextColor(GREY[1], GREY[2], GREY[3])

local legend = Text(foot, 13)
legend:SetPoint("BOTTOMLEFT", PAD, 10)
legend:SetPoint("BOTTOMRIGHT", -PAD, 10)
legend:SetJustifyH("LEFT")
legend:SetWordWrap(true)

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local pool = {}
local function Row(i)
    local r = pool[i]
    if r then return r end
    r = CreateFrame("Button", nil, list)
    r:SetHeight(ROW_H)
    r:RegisterForClicks("AnyUp")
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
    r.right:SetPoint("TOPRIGHT", -8, -6)
    r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 2)
    r.name:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
    -- (the badges: a fixed area, room for both, so a row never grows)
    r.badges = CreateFrame("Frame", nil, r)
    r.badges:SetSize(170, 16)
    r.badges:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, -2)
    r.topIcon = r.badges:CreateTexture(nil, "ARTWORK")
    r.topIcon:SetTexture(IMF.DIAMOND)
    r.topIcon:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    r.topIcon:SetSize(12, 12)
    r.dealIcon = r.badges:CreateTexture(nil, "ARTWORK")
    r.dealIcon:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
    r.dealIcon:SetSize(13, 13)
    r.badgeText = Text(r.badges, 12)
    r.badgeText:SetJustifyH("LEFT")
    r.sub = Text(r, 12)
    r.sub:SetJustifyH("LEFT")
    r.sub:SetTextColor(GREY[1], GREY[2], GREY[3])
    r.subRight = Text(r, 13)
    r.subRight:SetJustifyH("RIGHT")
    r.subRight:SetPoint("BOTTOMRIGHT", -8, 6)
    r.subRight:SetTextColor(0.85, 0.85, 0.85)
    r.hold = r:CreateTexture(nil, "BORDER")
    r.hold:SetPoint("BOTTOMLEFT")
    r.hold:SetHeight(3)
    r.hold:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.9)
    r.hold:Hide()
    r:SetScript("OnClick", function(self) P.Focus(self.index); P.Act("A") end)
    r:SetScript("OnEnter", function(self) P.Focus(self.index, true) end)
    pool[i] = r
    return r
end

local function Badges(r, row)
    r.topIcon:Hide()
    r.dealIcon:Hide()
    r.badgeText:SetText("")
    local x = 0
    if row.top then
        r.topIcon:ClearAllPoints()
        r.topIcon:SetPoint("LEFT", r.badges, "LEFT", x, 0)
        r.topIcon:Show()
        x = x + 15
    end
    if row.deal then
        r.dealIcon:ClearAllPoints()
        r.dealIcon:SetPoint("LEFT", r.badges, "LEFT", x, 0)
        r.dealIcon:Show()
        x = x + 16
    end
    if row.top or row.deal then
        r.badgeText:ClearAllPoints()
        r.badgeText:SetPoint("LEFT", r.badges, "LEFT", x + 2, 0)
        local words = row.top and row.deal and "Top pick · Best deal" or row.top and "Top pick" or "Best deal"
        r.badgeText:SetText(words)
        local c = row.top and GOLD or GREEN
        r.badgeText:SetTextColor(c[1], c[2], c[3])
    end
    return (row.top or row.deal) and true or false
end

---------------------------------------------------------------------------
-- State and drawing
---------------------------------------------------------------------------
local tabs = {}
local state = { tab = 1, focus = 1, top = 1, rows = {}, message = nil }
P.state = state

function P.Tab(tab) tabs[#tabs + 1] = tab end
local function Current() return tabs[state.tab] end
P.Current = Current

local function Selectable(row) return row and row.kind == "item" end

local function Visible()
    local h = list:GetHeight()
    if not h or h <= 0 then h = H - 200 end
    return math.max(3, math.floor((h - 8) / ROW_H))
end

function P.Message(text) state.message = text; P.Render() end

function P.Render()
    if not frame:IsShown() then return end
    local tab = Current()
    if not tab then return end
    -- tabs line
    local accent = { Accent() }
    local parts = {}
    for i, t in ipairs(tabs) do
        if i == state.tab then
            parts[#parts + 1] = ("|cff%02x%02x%02x%s|r"):format(math.floor(accent[1] * 255), math.floor(accent[2] * 255), math.floor(accent[3] * 255), t.name)
        else
            parts[#parts + 1] = "|cff999999" .. t.name .. "|r"
        end
    end
    tabText:SetText(Glyph("PADLSHOULDER", 20) .. "   " .. table.concat(parts, "     ") .. "   " .. Glyph("PADRSHOULDER", 20))
    -- chips
    local budget, words = SG.Budget()
    budgetText:SetText(("Budget: %s · %s   %s"):format(budget and SG.Money(budget) or "any price", words, Glyph("PAD4", 16)))
    if tab.profile then
        profileText:SetText(("For: %s   %s"):format(SG.Profile().label, Glyph("PADBACK", 16)))
        profileText:Show()
    else
        profileText:Hide()
    end
    -- rows
    local rows = tab.Rows() or {}
    state.rows = rows
    if not Selectable(rows[state.focus]) then
        state.focus = 1
        while rows[state.focus] and not Selectable(rows[state.focus]) do state.focus = state.focus + 1 end
    end
    local n = Visible()
    if state.focus < state.top then state.top = state.focus end
    if state.focus >= state.top + n then state.top = state.focus - n + 1 end
    -- (a header just above the picked row stays in sight)
    if state.top > 1 and rows[state.top - 1] and rows[state.top - 1].kind == "header" and state.focus == state.top then
        state.top = state.top - 1
    end
    local y = -4
    for i = 1, math.max(#pool, n) do
        local r = (i <= n) and Row(i) or pool[i]
        local row = rows[state.top + i - 1]
        if r then
            if i <= n and row then
                r.index = state.top + i - 1
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT", list, "TOPLEFT", 4, y)
                r:SetPoint("RIGHT", list, "RIGHT", -4, 0)
                local header = row.kind == "header"
                r:SetHeight(header and HEAD_H or ROW_H)
                y = y - (header and HEAD_H or ROW_H)
                r.icon:SetShown(row.icon ~= nil)
                if row.icon then r.icon:SetTexture(row.icon) end
                r.name:ClearAllPoints()
                if row.icon then
                    r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 2)
                else
                    r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 8, header and -8 or -6)
                end
                r.name:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
                r.name:SetText(row.text or "")
                local c = row.color or (header and GOLD) or { 1, 1, 1 }
                r.name:SetTextColor(c[1], c[2], c[3])
                r.right:SetText(row.right or "")
                local badged = Badges(r, row)
                r.sub:ClearAllPoints()
                if badged then
                    r.sub:SetPoint("LEFT", r.badgeText, "RIGHT", 8, 0)
                elseif row.icon then
                    r.sub:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, -2)
                else
                    r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
                end
                r.sub:SetText(row.sub or "")
                r.subRight:SetText(row.subRight or "")
                r:SetAlpha(row.dim and 0.55 or 1)
                local focused = (state.top + i - 1) == state.focus and Selectable(row)
                if focused then
                    r.bg:SetColorTexture(accent[1], accent[2], accent[3], 0.22)
                elseif header then
                    r.bg:SetColorTexture(1, 1, 1, 0.04)
                else
                    r.bg:SetColorTexture(1, 1, 1, 0)
                end
                r:Show()
            else
                r:Hide()
            end
        end
    end
    status:SetText(state.message or (tab.Status and tab.Status()) or "")
    legend:SetText(tab.Legend and tab.Legend() or "")
    P.Tooltip()
end

function P.Focused() return state.rows[state.focus] end

function P.Tooltip()
    local row = P.Focused()
    if not (row and row.link and frame:IsShown()) then
        if GameTooltip:GetOwner() == frame then GameTooltip:Hide() end
        return
    end
    GameTooltip:SetOwner(frame, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    local at = P.anchor or frame
    if P.side == "left" then
        GameTooltip:SetPoint("TOPRIGHT", at, "TOPLEFT", -6, -40)
    else
        GameTooltip:SetPoint("TOPLEFT", at, "TOPRIGHT", 6, -40)
    end
    pcall(GameTooltip.SetHyperlink, GameTooltip, row.link)
    GameTooltip:Show()
end

function P.Focus(i, quiet)
    if not Selectable(state.rows[i]) then return end
    state.focus = i
    if not quiet then PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115) end
    P.Render()
end

local function Move(dir)
    local rows = state.rows
    local i = state.focus
    repeat i = i + dir until i < 1 or i > #rows or Selectable(rows[i])
    if rows[i] then P.Focus(i) end
end

-- (the first item of the previous / next group)
local function Jump(dir)
    local rows = state.rows
    local i = state.focus
    if dir > 0 then
        repeat i = i + 1 until i > #rows or rows[i].kind == "header"
        repeat i = i + 1 until i > #rows or Selectable(rows[i])
    else
        repeat i = i - 1 until i < 1 or rows[i].kind == "header"
        repeat i = i - 1 until i < 1 or rows[i].kind == "header"
        repeat i = i + 1 until i > #rows or Selectable(rows[i])
    end
    if rows[i] then P.Focus(i) end
end

function P.Act(action)
    local tab = Current()
    if not tab then return end
    state.message = nil
    if action == "Y" then
        SG.NextBudget()
        PlaySound(SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115)
        if tab.BudgetChanged then tab.BudgetChanged() end
        return P.Render()
    elseif action == "BACK" and tab.profile then
        SG.NextProfile()
        if tab.ProfileChanged then tab.ProfileChanged() end
        return P.Render()
    end
    if tab.Act then tab.Act(P.Focused(), action) end
    P.Render()
end

function P.SetTab(i)
    if not tabs[i] then return end
    state.tab, state.focus, state.top = i, 1, 1
    local tab = Current()
    if tab.Shown then tab.Shown() end
    P.Render()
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
    if down then
        if row and row.hold then
            hold = { start = GetTime(), index = state.focus, progress = 0 }
            holder:Show()
        end
        return
    end
    -- (let go: this release is the press the server wants for buying and posting)
    if hold then
        local full = (GetTime() - hold.start) >= HOLD
        local index = hold.index
        EndHold()
        if full and index == state.focus then return P.Act("hold") end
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
    PADBACK = "BACK", PADRSTICK = "R3",
    UP = "up", DOWN = "down", LEFT = "left", RIGHT = "right", ENTER = "A",
}
local REPEAT = { up = true, down = true, left = true, right = true }
local repeater = CreateFrame("Frame")
repeater:Hide()
local held

-- (closing the auction house: the game's own way)
local function CloseAH()
    if C_AuctionHouse and C_AuctionHouse.CloseAuctionHouse then pcall(C_AuctionHouse.CloseAuctionHouse) end
end

local function Do(action)
    if action == "up" then Move(-1)
    elseif action == "down" then Move(1)
    elseif action == "groupPrev" then Jump(-1)
    elseif action == "groupNext" then Jump(1)
    elseif action == "tabPrev" then P.SetTab((state.tab - 2) % #tabs + 1)
    elseif action == "tabNext" then P.SetTab(state.tab % #tabs + 1)
    elseif action == "B" then
        CloseAH()
    else
        P.Act(action)
    end
end

repeater:SetScript("OnUpdate", function()
    if not held then repeater:Hide() return end
    if GetTime() >= held.next then
        held.next = GetTime() + 0.09
        Do(held.action)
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
    if not on then return end
    for key, action in pairs(NAV) do
        SetOverrideBindingClick(frame, true, key, buttons[action]:GetName())
    end
end

---------------------------------------------------------------------------
-- Docking beside the game's window, opening and closing with it
---------------------------------------------------------------------------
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
-- A tab of the game's auction window (the default): a display mode of its
-- own (the game's way: picking it hides the game's content and shows ours,
-- picking one of the game's hides ours), its tab after the last one there
-- (Auctionator's included)
---------------------------------------------------------------------------
local tabButton, MODE
local function Tabbed() return IMF.DB("signet").place ~= "beside" end

local function MakeTab()
    local ah = _G.AuctionHouseFrame
    local modes = _G.AuctionHouseFrameDisplayMode
    if not ah or type(modes) ~= "table" or type(ah.Tabs) ~= "table" then return false end
    local ok, err = pcall(function()
        if not tabButton then
            MODE = modes.ImmersedForeverSignet or { "ImmersedForeverSignetFrame" }
            modes.ImmersedForeverSignet = MODE
            ah.ImmersedForeverSignetFrame = frame
            tabButton = CreateFrame("Button", "AuctionHouseFrameSignetTab", ah, "AuctionHouseFrameDisplayModeTabTemplate")
            tabButton.displayMode = MODE
            tabButton:SetText("Signet")
            local listed = false
            for _, t in ipairs(ah.Tabs) do if t == tabButton then listed = true end end
            if not listed then table.insert(ah.Tabs, tabButton) end
        end
        -- (after the last tab that isn't ours: added late by other addons too)
        local last
        for _, t in ipairs(ah.Tabs) do
            if t ~= tabButton and t:IsShown() then last = t end
        end
        tabButton:ClearAllPoints()
        if last then tabButton:SetPoint("LEFT", last, "RIGHT", -15, 0) end
        for i, t in ipairs(ah.Tabs) do
            if t == tabButton and ah.tabsForDisplayMode then ah.tabsForDisplayMode[MODE] = i end
        end
        PanelTemplates_SetNumTabs(ah, #ah.Tabs)
        if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, tabButton, 0) end
        tabButton:Show()
        -- (inside the window, where its content goes)
        frame:SetParent(ah)
        frame:SetFrameStrata(ah:GetFrameStrata())
        frame:SetFrameLevel(ah:GetFrameLevel() + 20)
        frame:SetScale(1)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", ah, "TOPLEFT", 6, -26)
        frame:SetPoint("BOTTOMRIGHT", ah, "BOTTOMRIGHT", -6, 30)
        chrome:Hide()
        ground:Show()
        tabsLine:SetPoint("TOPLEFT", PAD, -8)
        tabsLine:SetPoint("TOPRIGHT", -PAD, -8)
        P.anchor, P.side = ah, "right"
    end)
    if not ok then
        IMF.Print("Signet: couldn't add its tab to the auction window (" .. tostring(err) .. "); it opens beside it.")
        if IMF.LogError then IMF.LogError("Signet tab", err) end
        return false
    end
    return true
end

-- (shown and hidden by the game in a tab; the pad lent to it while it shows)
frame:SetScript("OnShow", function()
    Bind(true)
    local tab = Current()
    if tab and tab.Shown then tab.Shown() end
    P.Render()
end)
frame:SetScript("OnHide", function()
    EndHold()
    held = nil
    Bind(false)
    if GameTooltip:GetOwner() == frame then GameTooltip:Hide() end
end)

local function InTab()
    local ah = _G.AuctionHouseFrame
    return tabButton ~= nil and Tabbed() and ah and frame:GetParent() == ah
end

function P.Open()
    if InCombatLockdown() then return end
    local ah = _G.AuctionHouseFrame
    if Tabbed() and MakeTab() then
        pcall(ah.SetDisplayMode, ah, MODE)
        if not frame:IsShown() then frame:Show() end
        return
    end
    Dock()
    frame:Show()
end

function P.Close()
    local ah = _G.AuctionHouseFrame
    if InTab() and ah:IsShown() then
        if frame:IsShown() and AuctionHouseFrameDisplayMode then pcall(ah.SetDisplayMode, ah, AuctionHouseFrameDisplayMode.Buy) end
        return
    end
    frame:Hide()
end

SG.Market.Listen(function(event)
    if event == "AUCTION_HOUSE_SHOW" then
        -- (a moment later: after the game's own setup, and other addons' tabs)
        C_Timer.After(0.1, function()
            local s = IMF.DB("signet")
            if not s.enabled then return end
            if Tabbed() and MakeTab() then
                if s.openWithAH then pcall(_G.AuctionHouseFrame.SetDisplayMode, _G.AuctionHouseFrame, MODE) end
            elseif s.openWithAH then
                P.Open()
            end
        end)
    elseif event == "AUCTION_HOUSE_CLOSED" then
        -- (in a tab it goes with the window; beside it, closed with it)
        if not InTab() then frame:Hide() end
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
    if frame:IsShown() then P.Close()
    elseif SG.Market.IsOpen() then P.Open()
    else IMF.Print("Signet opens with the auction house.") end
end, "/imf signet [debug] - show or hide Signet at the auction house; debug: what it asked and heard")

local m = IMF.Module("SignetPanel")
function m.Apply()
    if frame:IsShown() then
        if not InTab() and not Tabbed() then Dock() end
        P.Render()
    end
end
