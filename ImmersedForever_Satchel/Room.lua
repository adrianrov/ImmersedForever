-- Satchel: make room. When something won't fit as you loot ("Inventory is
-- full"), a pad list of what you carry that's least worth keeping (Discard's
-- candidates: junk first, then the cheapest a vendor buys; never what's kept,
-- a quest's, worth more at the auction house, or held back by the Full bags
-- page). D-pad picks, A twice destroys the one picked (the game wants a press
-- for that), then the loot that didn't fit is taken into the slot it frees.
-- B closes. Out of a fight only: the pad's presses are lent to it while it's
-- up, as the quick menu does. Also /imf satchel room, or the quick menu.
local IMF = ImmersedForever
local S = IMF.Satchel
local R = IMF.Module("SatchelRoom")
S.Room = R

R.ROWS = 8          -- (at most, on the screen at once)
R.row = 1
R.list = {}
R.armed = nil       -- (the row A was pressed on once: the next A destroys it)

---------------------------------------------------------------------------
-- What's waiting in the loot window, and taking it
---------------------------------------------------------------------------
local lootOpen = false

-- The items still in the loot window (not money): { slot, link, name, icon, count }
function R.Waiting()
    local out = {}
    if not lootOpen or not GetNumLootItems then return out end
    for i = 1, GetNumLootItems() or 0 do
        local link = GetLootSlotLink and GetLootSlotLink(i)
        if link then
            local icon, name, count = GetLootSlotInfo(i)
            out[#out + 1] = { slot = i, link = link, name = name, icon = icon, count = count or 1 }
        end
    end
    return out
end

-- Take what's waiting (what still won't fit says so again, and the list
-- comes back for the next)
function R.TakeLoot()
    local waiting = R.Waiting()
    for _, w in ipairs(waiting) do pcall(LootSlot, w.slot) end
    return #waiting
end

---------------------------------------------------------------------------
-- Destroying the pick
---------------------------------------------------------------------------
local awaiting = nil   -- (a destroy sent: take the loot once the bags say so)

local function AfterDestroy()
    if not awaiting then return end
    awaiting = nil
    if lootOpen and R.TakeLoot() > 0 then return end
    IMF.Print("Satchel: room made. Pick it up again.")
end

-- c: a candidate (bag, slot, link). True when it went.
function R.Destroy(c)
    if not c or IMF.InCombat() then return false end
    -- (the bags may have moved since the list was made: the same item, or nothing)
    local info = C_Container.GetContainerItemInfo(c.bag, c.slot)
    if not info or info.hyperlink ~= c.link or info.isLocked then
        IMF.Print("Satchel: that item moved; the list is fresh again.")
        R.Refresh()
        return false
    end
    if CursorHasItem and CursorHasItem() then ClearCursor() end
    C_Container.PickupContainerItem(c.bag, c.slot)
    if not (CursorHasItem and CursorHasItem()) then return false end
    DeleteCursorItem()
    if CursorHasItem and CursorHasItem() then ClearCursor() return false end
    IMF.Print(("Satchel: destroyed %s."):format(c.link))
    awaiting = true
    -- (in case the bags' update never comes)
    C_Timer.After(1.5, AfterDestroy)
    return true
end

---------------------------------------------------------------------------
-- The window: parented to nothing, so it stays when the interface is hidden
---------------------------------------------------------------------------
local ROW_H, W, PAD, HEAD = 34, 420, 10, 58
local frame, rows, buttons = nil, {}, {}
local RED = { 1, 0.35, 0.25 }

local function Accent() return IMF.Color(IMF.DB("menu").accent, "gold") end
local function QualityColor(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

local function Row(i)
    local row = CreateFrame("Frame", nil, frame)
    row:SetSize(W - 2 * PAD, ROW_H)
    row:SetPoint("TOPLEFT", PAD, -PAD - HEAD - (i - 1) * ROW_H)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.bg:SetTexture(IMF.WHITE)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ROW_H - 6, ROW_H - 6)
    row.icon:SetPoint("LEFT", 4, 0)
    row.label = IMF.Text(row, IMF.FONT_PLAIN, 14)
    row.label:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 0)
    row.why = IMF.Text(row, IMF.FONT_PLAIN, 11)
    row.why:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 0)
    row.why:SetTextColor(0.7, 0.7, 0.7)
    row.value = IMF.Text(row, IMF.FONT_PLAIN, 13)
    row.value:SetPoint("RIGHT", -8, 0)
    rows[i] = row
    return row
end

function R.Render()
    if not frame then return end
    local list = R.list
    R.row = math.max(1, math.min(R.row, math.max(1, #list)))
    -- (a window of rows that follows the pick down the list)
    local first = math.max(1, math.min(R.row - R.ROWS + 1, #list - R.ROWS + 1))
    if R.row < first then first = R.row end
    local r, g, b = Accent()
    local shown = math.min(R.ROWS, #list)
    for i = 1, math.max(shown, #rows) do
        local row = rows[i] or (i <= shown and Row(i))
        local c = i <= shown and list[first + i - 1]
        if row then
            row:SetShown(c and true or false)
            if c then
                local picked = first + i - 1 == R.row
                local armed = picked and R.armed == c
                row.icon:SetTexture(c.icon)
                row.label:SetText((c.name or "?") .. (c.count > 1 and (" x" .. c.count) or ""))
                row.label:SetTextColor(QualityColor(c.quality))
                row.why:SetText(armed and ("%s again: destroy it"):format(IMF.Glyphs.Markup("PAD1", 13)) or (c.why or ""))
                if armed then row.why:SetTextColor(RED[1], RED[2], RED[3]) else row.why:SetTextColor(0.7, 0.7, 0.7) end
                row.value:SetText(S.Money(c.value or 0))
                if armed then
                    row.bg:SetVertexColor(RED[1], RED[2], RED[3], 0.3)
                else
                    row.bg:SetVertexColor(r, g, b, picked and 0.3 or 0)
                end
            end
        end
    end
    -- (the head: what's waiting to be picked up)
    local waiting = R.Waiting()
    local w = waiting[1]
    if w then
        frame.wantIcon:SetTexture(w.icon)
        frame.wantIcon:Show()
        local more = #waiting > 1 and ("  (and %d more)"):format(#waiting - 1) or ""
        frame.want:SetText("To pick up: " .. w.link .. more)
    else
        frame.wantIcon:Hide()
        frame.want:SetText(("Bags full: %d free"):format(S.Cleanup.Free()))
    end
    if #list == 0 then
        frame.empty:SetText("Nothing Satchel would throw away.\nThe Full bags page says what it holds back.")
        frame.empty:Show()
    else
        frame.empty:Hide()
    end
    local g2 = IMF.Glyphs.Markup
    frame.legend:SetText(#list > 0 and ("%s Destroy   %s Close"):format(g2("PAD1", 18), g2("PAD2", 18))
        or ("%s Close"):format(g2("PAD2", 18)))
    frame:SetHeight(PAD * 2 + HEAD + math.max(shown, 2) * ROW_H + 26)
end

function R.Refresh()
    R.list = S.Discard.Candidates()
    R.armed = nil
    R.Render()
end

function R.Press(name)
    local list = R.list
    if name == "B" then R.Close() return end
    if name == "UP" or name == "DOWN" then
        if #list == 0 then return end
        if name == "UP" then R.row = R.row <= 1 and #list or R.row - 1
        else R.row = R.row >= #list and 1 or R.row + 1 end
        R.armed = nil
    elseif name == "A" then
        local c = list[R.row]
        if not c then return end
        if R.armed ~= c then
            R.armed = c
            if PlaySound then PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856) end
        else
            R.armed = nil
            if R.Destroy(c) then
                R.Close(true)
                return
            end
        end
    end
    R.Render()
end

local NAV = {
    PADDUP = "UP", PADDDOWN = "DOWN", PAD1 = "A", PAD2 = "B",
    UP = "UP", DOWN = "DOWN", ENTER = "A", ESCAPE = "B",
}

local function Make()
    frame = CreateFrame("Frame", "ImmersedForeverSatchelRoom", nil, "BackdropTemplate")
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
    frame.title:SetText("Make room")
    frame.wantIcon = frame:CreateTexture(nil, "ARTWORK")
    frame.wantIcon:SetSize(20, 20)
    frame.wantIcon:SetPoint("TOPLEFT", PAD + 4, -PAD - 26)
    frame.want = IMF.Text(frame, IMF.FONT_PLAIN, 14)
    frame.want:SetPoint("LEFT", frame.wantIcon, "RIGHT", 8, 0)
    frame.want:SetPoint("RIGHT", frame, "RIGHT", -PAD, 0)
    frame.want:SetJustifyH("LEFT")
    frame.empty = IMF.Text(frame, IMF.FONT_PLAIN, 13)
    frame.empty:SetPoint("TOP", 0, -PAD - HEAD - 4)
    frame.empty:SetTextColor(0.75, 0.75, 0.75)
    frame.legend = IMF.Text(frame, IMF.FONT_PLAIN, 13)
    frame.legend:SetPoint("BOTTOM", 0, PAD)
    frame:Hide()
    for key, name in pairs(NAV) do
        local b = CreateFrame("Button", "ImmersedForeverSatchelRoomKey" .. key, frame)
        b:SetScript("OnClick", function() R.Press(name) end)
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

function R.IsOpen() return frame ~= nil and frame:IsShown() == true end

function R.Open()
    if IMF.InCombat() then return false end
    if not frame then Make() end
    local ok, scale = pcall(UIParent.GetEffectiveScale, UIParent)
    if ok and IMF.Number(scale) and scale > 0 then frame:SetScale(scale) end
    R.row = 1
    R.list = S.Discard.Candidates()
    R.armed = nil
    frame:Show()
    R.Render()
    if PlaySound then PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN or 839) end
    return true
end

local closedAt, closedFor = 0, nil
-- made: room was made (the next "full" may open it again at once)
function R.Close(made)
    if frame and frame:IsShown() then
        frame:Hide()
        -- (closed by hand: not again for the same loot for a while)
        local w = R.Waiting()[1]
        if made then closedFor = nil
        else closedAt, closedFor = GetTime and GetTime() or 0, w and w.link or "" end
    end
    R.armed = nil
end

---------------------------------------------------------------------------
-- When: the game says the bags are full
---------------------------------------------------------------------------
local afterFight = false

function R.OnFull()
    local s = IMF.DB("satchel")
    if not (s.enabled and s.room) or R.IsOpen() then return end
    if IMF.InCombat() then afterFight = true return end
    local w = R.Waiting()[1]
    local now = GetTime and GetTime() or 0
    if closedFor and closedFor == (w and w.link or "") and now - closedAt < 20 then return end
    R.Open()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("UI_ERROR_MESSAGE")
ev:RegisterEvent("LOOT_OPENED")
ev:RegisterEvent("LOOT_CLOSED")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event, a1, a2)
    if event == "UI_ERROR_MESSAGE" then
        local msg = type(a2) == "string" and a2 or a1
        if type(msg) == "string" and not IMF.Secret(msg) and _G.ERR_INV_FULL and msg == _G.ERR_INV_FULL then
            -- (after the game's own answer is done)
            C_Timer.After(0, R.OnFull)
        end
    elseif event == "LOOT_OPENED" then
        lootOpen = true
    elseif event == "LOOT_CLOSED" then
        lootOpen = false
        afterFight = false
        if R.IsOpen() then R.Render() end
    elseif event == "BAG_UPDATE_DELAYED" then
        if awaiting then AfterDestroy() end
        if R.IsOpen() then R.Refresh() end
    elseif event == "PLAYER_REGEN_DISABLED" then
        if R.IsOpen() then
            R.Close(true)
            afterFight = lootOpen
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if afterFight and lootOpen then
            afterFight = false
            C_Timer.After(0.2, R.OnFull)
        end
        afterFight = false
    end
end)

-- (for the tests: the loot window's state)
function R.SetLootOpen(open) lootOpen = open and true or false end

IMF.QuickAction({ key = "satchelroom", order = 60, label = "Make room in the bags", close = true,
    shown = function() return IMF.DB("satchel").enabled and S.Cleanup.Free() <= (IMF.DB("satchel").fullAt or 2) end,
    run = function() R.Open() end })

function R.Apply() end
