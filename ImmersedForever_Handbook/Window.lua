-- The window: the game's own window's frame, three pages on L1 / R1, rows
-- moved through with the D-pad.
--   A        open what a row leads to; fold a heading; on something to make,
--            step into what else would do (or press right), A there picks it
--   X        show the way        Y  what's missing to Signet; hide a spell
--   L2 / R2  Professions: the profession before / next; else the next heading
--   L3       options             View  the tooltip     B  back, close
-- Out of a fight only: the pad's presses are lent to it while it's up.
local IMF = ImmersedForever
local A = IMF.Handbook
local G = A.Pages

A.ROWS = 10
A.page, A.focus, A.first = "now", 1, 1
A.rows, A.detail = {}, nil
A.alt = nil            -- (the focused line of what else would do, or nil: the list)
A.options = nil        -- (L3's list is open: the focused line)
A.message = nil

local W, ROW_H, PAD, HEAD, FOOT, TITLE = 800, 36, 12, 40, 64, 26
local LEFT = 410       -- (the list's width beside the right side)
local frame, buttons, rows, lines, tabs = nil, {}, {}, {}, {}

local function Glyph(k, text) return IMF.Glyphs.Markup(k, text or 13) end
local function Accent() return IMF.Color(IMF.DB("menu").accent, "gold") end
local function Sound(kit, id) if PlaySound then PlaySound(SOUNDKIT and SOUNDKIT[kit] or id) end end
local function S() return IMF.DB("handbook") end

local function NewFrame(kind, name, parent, template)
    if template then
        local ok, f = pcall(CreateFrame, kind, name, parent, template)
        if ok and f then return f end
    end
    return CreateFrame(kind, name, parent)
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
-- (a focus band: the accent fading to the right, a bright edge on its left)
local function Band(row, on)
    local r, g, b = Accent()
    local a = on and 0.35 or 0
    local ok = a > 0 and CreateColor and pcall(row.bg.SetGradient, row.bg, "HORIZONTAL",
        CreateColor(r, g, b, a), CreateColor(r, g, b, a * 0.1))
    if not ok then row.bg:SetVertexColor(r, g, b, a) end
    row.edge:SetShown(on and true or false)
    row.edge:SetVertexColor(r, g, b, 1)
end

local function NewRow(parent, onClick)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(ROW_H)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.bg:SetTexture(IMF.WHITE)
    row.edge = row:CreateTexture(nil, "BORDER")
    row.edge:SetTexture(IMF.WHITE)
    row.edge:SetWidth(2)
    row.edge:SetPoint("TOPLEFT")
    row.edge:SetPoint("BOTTOMLEFT")
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ROW_H - 8, ROW_H - 8)
    row.icon:SetPoint("LEFT", 8, 0)
    if row.icon.SetTexCoord then row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
    row.right = IMF.Text(row, IMF.FONT_PLAIN, 14)
    row.right:SetJustifyH("RIGHT")
    row.rightSub = IMF.Text(row, IMF.FONT_PLAIN, 12)
    row.rightSub:SetJustifyH("RIGHT")
    row.rightSub:SetTextColor(0.75, 0.75, 0.75)
    row.title = IMF.Text(row, IMF.FONT_PLAIN, 14)
    row.title:SetJustifyH("LEFT")
    row.sub = IMF.Text(row, IMF.FONT_PLAIN, 12)
    row.sub:SetJustifyH("LEFT")
    for _, fs in ipairs({ row.title, row.sub }) do if fs.SetWordWrap then fs:SetWordWrap(false) end end
    row.head = IMF.Text(row, IMF.FONT, 15)
    row.toggle = row:CreateTexture(nil, "ARTWORK")
    row.toggle:SetSize(16, 16)
    row.toggle:SetPoint("BOTTOMLEFT", 4, 7)
    row.rule = row:CreateTexture(nil, "BORDER")
    row.rule:SetTexture(IMF.WHITE)
    row.rule:SetHeight(1)
    row.rule:SetPoint("BOTTOMLEFT", 4, 2)
    row.rule:SetPoint("BOTTOMRIGHT", -4, 2)
    row:SetScript("OnClick", onClick)
    return row
end

-- (one row drawn: e is a page's row or a line of the right side)
local function Draw(row, e, focused)
    local head, note = e.kind == "head", e.kind == "note" or e.kind == "text"
    local r, g, b = Accent()
    local icon = e.icon or (e.item and A.ItemIcon(e.item)) or (e.kind == "alt" and A.SpellIcon(e.spell)) or nil
    row.icon:SetShown(icon ~= nil)
    if icon then row.icon:SetTexture(icon) end
    row.toggle:SetShown(head and e.fold ~= nil)
    row.rule:SetShown(head)
    row.head:SetShown(head)
    if head then
        row.head:ClearAllPoints()
        row.head:SetPoint("BOTTOMLEFT", e.fold and 26 or 6, 7)
        row.head:SetText(e.text)
        row.head:SetTextColor(r, g, b)
        row.rule:SetVertexColor(r, g, b, 0.5)
        row.toggle:SetTexture(e.folded and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
    end
    local left = icon and ROW_H + 8 or 8
    local sub = not head and not note and e.sub and e.sub ~= "" and e.sub or nil
    -- (the words on the right take the room they need; the title the rest)
    row.right:SetText(e.right or "")
    row.rightSub:SetText(e.rightSub or "")
    local c = e.color
    if head then row.right:SetTextColor(0.75, 0.75, 0.75) elseif c then row.right:SetTextColor(c[1], c[2], c[3]) else row.right:SetTextColor(1, 1, 1) end
    row.right:ClearAllPoints()
    row.rightSub:ClearAllPoints()
    if head then row.right:SetPoint("BOTTOMRIGHT", -8, 7)
    elseif e.rightSub and not e.right then row.rightSub:SetPoint("RIGHT", -8, 0)
    elseif e.rightSub then
        row.right:SetPoint("TOPRIGHT", -8, -3)
        row.rightSub:SetPoint("BOTTOMRIGHT", -8, 3)
    else row.right:SetPoint("RIGHT", -8, 0) end
    local room = math.max(e.right and row.right:GetStringWidth() or 0, e.rightSub and row.rightSub:GetStringWidth() or 0)
    row.title:SetText(not head and (e.title or e.text) or "")
    row.title:ClearAllPoints()
    row.title:SetPoint(sub and "TOPLEFT" or "LEFT", left, sub and -3 or 0)
    row.title:SetPoint("RIGHT", row, "RIGHT", -16 - room, 0)
    row.sub:SetText(sub or "")
    row.sub:ClearAllPoints()
    row.sub:SetPoint("BOTTOMLEFT", left, 3)
    row.sub:SetPoint("RIGHT", row, "RIGHT", -16 - room, 0)
    -- (dimmed, but still plain to read on the Deck's small screen)
    local w = (note or e.dim) and 0.78 or 1
    row.title:SetTextColor(w, w, w)
    row.sub:SetTextColor(0.75, 0.75, 0.75)
    if row.icon.SetDesaturated then row.icon:SetDesaturated(e.dim and true or false) end
    Band(row, focused)
end

local function CanFocus(e) return e and e.kind ~= "note" and (e.kind ~= "head" or e.fold) end
function A.Focused() return A.rows[A.focus] end

-- (the lines of the right side A can pick)
local function Alts()
    local out = {}
    for i, l in ipairs(A.detail and A.detail.lines or {}) do if l.kind == "alt" or l.kind == "place" then out[#out + 1] = i end end
    return out
end
A.Alts = Alts
function A.FocusedAlt()
    local at = A.alt and Alts()[A.alt]
    return at and A.detail.lines[at] or nil
end

---------------------------------------------------------------------------
-- What the buttons do here, in words
---------------------------------------------------------------------------
local function PlaceOf(e)
    local alt = A.FocusedAlt()
    if alt then
        if alt.place then return alt.place end
        if alt.e.from == "trainer" then return A.Way.Near(alt.e.trainers) end
        if alt.e.from == "vendor" then return A.Way.Near(alt.e.vendors) end
        return nil
    end
    return e and type(e.place) == "function" and e.place() or nil
end

local function Legend()
    if A.options then return ("%s Choose    %s Close"):format(Glyph("PAD1"), Glyph("PAD2")), "" end
    local e, alt = A.Focused(), A.FocusedAlt()
    local one = {}
    local function Add(k, words) one[#one + 1] = Glyph(k) .. " " .. words end
    if alt and alt.kind == "alt" then
        Add("PAD1", "Make this one")
    elseif not alt and e then
        if e.kind == "head" then Add("PAD1", e.folded and "Unfold" or "Fold")
        elseif e.go then Add("PAD1", "Open")
        elseif #Alts() > 0 then Add("PAD1", e.step and e.step.kind == "make" and "What else would do" or "Who teaches it") end
    end
    if PlaceOf(e) then Add("PAD3", "Show the way") end
    if not alt and e and e.step and e.step.kind == "make" and IMF.Signet and IMF.Signet.List then Add("PAD4", "Missing to Signet") end
    if e and e.hide then Add("PAD4", e.hidden and "Show it again" or "Hide this spell") end
    local two = { ("%s%s Pages"):format(Glyph("PADLSHOULDER"), Glyph("PADRSHOULDER")) }
    if A.page == "professions" and #A.Professions() > 1 then
        two[#two + 1] = ("%s%s Profession"):format(Glyph("PADLTRIGGER"), Glyph("PADRTRIGGER"))
    end
    two[#two + 1] = Glyph("PADLSTICK") .. " Options"
    two[#two + 1] = Glyph("PADBACK") .. " Tooltip"
    two[#two + 1] = Glyph("PAD2") .. (alt and " Back" or " Close")
    return table.concat(one, "    "), table.concat(two, "    ")
end

local function Tooltip()
    if not GameTooltip then return end
    local e, alt = A.Focused(), A.FocusedAlt()
    local spell = alt and alt.spell or (not alt and e and e.spell) or nil
    if not (A.IsOpen() and S().tip and spell and not A.options) then
        if GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
        return
    end
    GameTooltip:SetOwner(frame, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint("TOPLEFT", frame, "TOPRIGHT", 6, 0)
    -- (what a recipe makes says more than the recipe)
    local r = IMF.Data and IMF.Data.Recipes and IMF.Data.Recipes.recipes[spell]
    local makes = r and r[2] ~= 0 and r[2]
    local ok
    if makes then ok = pcall(GameTooltip.SetItemByID, GameTooltip, makes) end
    if not ok then ok = pcall(GameTooltip.SetSpellByID, GameTooltip, spell) end
    if ok then GameTooltip:Show() else GameTooltip:Hide() end
end

---------------------------------------------------------------------------
-- L3: options
---------------------------------------------------------------------------
function A.OptionLines()
    local out = {}
    local p = A.page == "professions" and G.Line()
    if p and A.Route.HasPicks(p.line) then
        out[#out + 1] = { text = "Back to the cheapest way (forget my picks)", run = function() A.Route.ClearPicks(p.line) end }
    end
    if next(A.Char().hidden) then
        out[#out + 1] = { text = "Show every hidden spell again", run = function() wipe(A.Char().hidden) end }
    end
    if IMF.WayName() then out[#out + 1] = { text = "Take the map pin off", run = A.Way.Stop } end
    out[#out + 1] = { text = S().tip and "Tooltip: on" or "Tooltip: off", run = function() S().tip = not S().tip end }
    out[#out + 1] = { text = "Settings", run = function() A.Close(); if IMF.Menu then IMF.Menu.Open() end end }
    return out
end

local function DrawOptions()
    local o = frame.opts
    if not A.options then o:Hide() return end
    local list = A.OptionLines()
    A.options = math.max(1, math.min(A.options, #list))
    local r, g, b = Accent()
    for i = 1, math.max(#list, #o.lines) do
        local l = o.lines[i]
        if not l then
            l = CreateFrame("Frame", nil, o)
            l:SetSize(360, 28)
            l:SetPoint("TOP", 0, -36 - (i - 1) * 28)
            l.bg = l:CreateTexture(nil, "BACKGROUND")
            l.bg:SetAllPoints()
            l.bg:SetTexture(IMF.WHITE)
            l.text = IMF.Text(l, IMF.FONT_PLAIN, 14)
            l.text:SetPoint("LEFT", 10, 0)
            o.lines[i] = l
        end
        l:SetShown(list[i] ~= nil)
        if list[i] then
            l.text:SetText(list[i].text)
            l.bg:SetVertexColor(r, g, b, i == A.options and 0.3 or 0)
        end
    end
    o:SetHeight(48 + #list * 28)
    o:Show()
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function DrawTabs()
    local r, g, b = Accent()
    for i, t in ipairs(G.LIST) do
        local on = A.page == t[1]
        tabs[i].bg:SetVertexColor(r, g, b, on and 0.28 or 0.06)
        tabs[i].line:SetShown(on)
        tabs[i].line:SetVertexColor(r, g, b, 1)
        if on then tabs[i].text:SetTextColor(r, g, b) else tabs[i].text:SetTextColor(0.8, 0.8, 0.8) end
    end
end

local function DrawDetail()
    local d = A.detail
    frame.side:SetShown(d ~= nil)
    if not d then return end
    frame.side.title:SetText(d.title or "")
    frame.side.sub:SetText(d.sub or "")
    local alts = Alts()
    local focus = A.alt and alts[A.alt]
    -- (more lines than fit: the end of the list wins once you're in it)
    local fit = A.ROWS - 1
    local skip = focus and math.max(0, focus - fit) or 0
    for i = 1, math.max(fit, #lines) do
        local index = i + skip
        local l = i <= fit and d.lines[index] or nil
        local row = lines[i]
        if l and not row then
            row = NewRow(frame.side, function(self)
                for k, at in ipairs(Alts()) do if at == self.index then A.alt = k A.Press("A") return end end
            end)
            row:SetPoint("TOPLEFT", 4, -46 - (i - 1) * ROW_H)
            row:SetPoint("RIGHT", -4, 0)
            lines[i] = row
        end
        if row then
            row:SetShown(l ~= nil)
            row.index = l and index or nil
            if l then Draw(row, l, focus == index) end
        end
    end
end

function A.Render()
    if not frame then return end
    local n = #A.rows
    A.focus = math.max(1, math.min(A.focus, math.max(1, n)))
    -- (what's focused stays on screen, with its heading when it can)
    if A.focus < A.first then A.first = A.focus end
    if A.focus > A.first + A.ROWS - 1 then A.first = A.focus - A.ROWS + 1 end
    A.first = math.max(1, math.min(A.first, math.max(1, n - A.ROWS + 1)))
    if A.first == A.focus and A.first > 1 and not CanFocus(A.rows[A.first - 1]) then A.first = A.first - 1 end
    local e = A.Focused()
    A.detail = A.page == "professions" and G.Detail(e) or nil
    local alts = Alts()
    if A.alt then A.alt = #alts > 0 and math.max(1, math.min(A.alt, #alts)) or nil end
    local width = A.page == "professions" and LEFT or W - PAD * 2
    for i = 1, math.max(A.ROWS, #rows) do
        local at = A.first + i - 1
        local it = i <= A.ROWS and A.rows[at] or nil
        local row = rows[i]
        if it and not row then
            row = NewRow(frame, function(self, mouse)
                if not self.index or A.options then return end
                A.alt = nil
                if CanFocus(A.rows[self.index]) then A.focus = self.index end
                A.Render()
                A.Press(mouse == "RightButton" and "X" or "A")
            end)
            row:SetPoint("TOPLEFT", PAD, -TITLE - HEAD - (i - 1) * ROW_H)
            rows[i] = row
        end
        if row then
            row:SetShown(it ~= nil)
            row.index = it and at or nil
            if it then
                row:SetWidth(width)
                Draw(row, it, at == A.focus and not A.alt and not A.options and CanFocus(it))
            end
        end
    end
    if frame.titleText then frame.titleText:SetText(G.Title(A.page)) end
    DrawTabs()
    DrawDetail()
    local l1, l2 = Legend()
    frame.legend:SetText(l1)
    frame.legend2:SetText(l2)
    frame.message:SetText(A.message or "")
    frame.more:SetText(n > A.ROWS and ("%d to %d of %d"):format(A.first, math.min(n, A.first + A.ROWS - 1), n) or "")
    DrawOptions()
    Tooltip()
end

local function KeyOf(e) return e and e.key end
-- (read afresh; the focus stays on the same row where it's still there)
function A.Refresh()
    local was = KeyOf(A.Focused())
    A.rows = G.Rows(A.page)
    local found
    for i, e in ipairs(A.rows) do if was and e.key == was then found = i break end end
    if found then A.focus = found end
    if not CanFocus(A.rows[A.focus]) then
        for d = 0, #A.rows do
            if CanFocus(A.rows[A.focus + d]) then A.focus = A.focus + d break end
            if CanFocus(A.rows[A.focus - d]) then A.focus = A.focus - d break end
        end
    end
    A.Render()
end
function A.Redraw() if A.IsOpen() then A.Refresh() end end

-- To a page: the focus on its first row that isn't a heading
local function First()
    A.focus, A.first, A.alt = 1, 1, nil
    A.rows = G.Rows(A.page)
    for i, e in ipairs(A.rows) do if e.kind == "row" then A.focus = i break end end
end
function A.Go(page, line)
    if line then G.SetLine(line) end
    A.page = page
    S().page = page
    A.message = nil
    First()
    A.Render()
end

---------------------------------------------------------------------------
-- The buttons
---------------------------------------------------------------------------
local function Move(dir)
    if A.alt then
        local n = #Alts()
        A.alt = (A.alt - 1 + dir) % math.max(1, n) + 1
        return
    end
    local n = #A.rows
    for k = 1, n do
        local i = (A.focus - 1 + dir * k) % n + 1
        if CanFocus(A.rows[i]) then A.focus = i return end
    end
end
local function Jump(dir)
    for k = 1, #A.rows do
        local i = A.focus + dir * k
        if i < 1 or i > #A.rows then return end
        if A.rows[i].kind == "head" and A.rows[i].fold then A.focus = i return end
    end
end
local function Page(dir)
    local i = 1
    for n, t in ipairs(G.LIST) do if t[1] == A.page then i = n end end
    A.Go(G.LIST[(i - 1 + dir) % #G.LIST + 1][1])
    Sound("U_CHAT_SCROLL_BUTTON", 1115)
end

local function Option(name)
    local list = A.OptionLines()
    if name == "B" or name == "L3" then A.options = nil
    elseif name == "UP" then A.options = A.options <= 1 and #list or A.options - 1
    elseif name == "DOWN" then A.options = A.options >= #list and 1 or A.options + 1
    elseif name == "A" then
        local l = list[math.min(A.options, #list)]
        A.options = nil
        l.run()
        if not A.IsOpen() then return end
        return A.Refresh()
    end
    A.Render()
end

function A.Press(name)
    if A.options then return Option(name) end
    local e, alt = A.Focused(), A.FocusedAlt()
    if name ~= "UP" and name ~= "DOWN" then A.message = nil end
    if name == "B" then
        if A.alt then A.alt = nil else return A.Close() end
    elseif name == "UP" then Move(-1)
    elseif name == "DOWN" then Move(1)
    elseif name == "TABPREV" then return Page(-1)
    elseif name == "TABNEXT" then return Page(1)
    elseif name == "GROUPPREV" or name == "GROUPNEXT" then
        local dir = name == "GROUPNEXT" and 1 or -1
        if A.page == "professions" then
            if G.NextLine(dir) then
                Sound("U_CHAT_SCROLL_BUTTON", 1115)
                return A.Go("professions")
            end
        else Jump(dir) end
    elseif name == "LEFT" then A.alt = nil
    elseif name == "RIGHT" then if #Alts() > 0 then A.alt = A.alt or 1 end
    elseif name == "A" and alt then
        if alt.kind == "alt" then
            local p, st = G.Line(), e.step
            A.Route.Pick(p.line, alt.spell, true, st.from)
            A.message = A.SpellName(alt.spell) .. " it is. L3 goes back to the cheapest way."
            A.alt = nil
            Sound("IG_MAINMENU_OPTION_CHECKBOX_ON", 856)
            First()
            for i, r in ipairs(A.rows) do if r.step and r.step.kind == "make" and r.spell == alt.spell then A.focus = i break end end
        end
    elseif name == "A" and e then
        if e.kind == "head" and e.fold then
            G.folds[e.fold] = not e.folded
            Sound("U_CHAT_SCROLL_BUTTON", 1115)
            return A.Refresh()
        elseif e.go then
            Sound("U_CHAT_SCROLL_BUTTON", 1115)
            return A.Go(e.go[1], e.go[2])
        elseif #Alts() > 0 then A.alt = 1 end
    elseif name == "X" then
        local place = PlaceOf(e)
        if place then
            local _, words = A.Way.Show(place)
            A.message = words
            Sound("IG_MAINMENU_OPTION_CHECKBOX_ON", 856)
        end
    elseif name == "Y" and e then
        if e.hide then
            A.SetHidden(e.hide, not e.hidden)
            Sound("IG_MAINMENU_OPTION_CHECKBOX_ON", 856)
            -- (the next row takes its place under the focus)
            A.rows[A.focus] = {}
            return A.Refresh()
        elseif not alt and e.step and e.step.kind == "make" then
            local n = A.Route.ToSignet(e.step)
            if n == nil then A.message = "Signet isn't installed: it keeps the shopping list."
            elseif n == 0 then A.message = "You have everything for it."
            else
                A.message = ("On Signet's shopping list: %d reagent%s for %s."):format(n, n == 1 and "" or "s", A.SpellName(e.step.spell))
                Sound("IG_BACKPACK_OPEN", 862)
            end
        end
    elseif name == "L3" then A.options = 1
    elseif name == "BACK" then S().tip = not S().tip end
    A.Render()
end

local NAV = {
    PADDUP = "UP", PADDDOWN = "DOWN", PADDLEFT = "LEFT", PADDRIGHT = "RIGHT",
    PAD1 = "A", PAD2 = "B", PAD3 = "X", PAD4 = "Y",
    PADLSHOULDER = "TABPREV", PADRSHOULDER = "TABNEXT", PADLTRIGGER = "GROUPPREV", PADRTRIGGER = "GROUPNEXT",
    PADBACK = "BACK", PADLSTICK = "L3",
    UP = "UP", DOWN = "DOWN", LEFT = "LEFT", RIGHT = "RIGHT", ENTER = "A", ESCAPE = "B",
}
A.NAV = NAV

---------------------------------------------------------------------------
-- The frame
---------------------------------------------------------------------------
-- The game's window: PortraitFrameTemplate (its metal border, a portrait,
-- the title, the close button), as its own bank and professions windows use;
-- where this client lacks it, a plain edge
local function Chrome()
    local chrome = NewFrame("Frame", nil, frame, "PortraitFrameTemplate")
    chrome:SetAllPoints()
    chrome:SetFrameLevel(frame:GetFrameLevel())
    local tc = rawget(chrome, "TitleContainer")
    frame.titleText = type(tc) == "table" and type(tc.TitleText) == "table" and tc.TitleText or nil
    for _, key in ipairs({ "Bg", "TopTileStreaks" }) do
        local t = rawget(chrome, key)
        if type(t) == "table" and t.Hide then t:Hide() end
    end
    local close = rawget(chrome, "CloseButton")
    if type(close) == "table" and close.SetScript then close:SetScript("OnClick", function() A.Close() end) end
    local pc = rawget(chrome, "PortraitContainer")
    local portrait = type(pc) == "table" and type(pc.portrait) == "table" and pc.portrait or nil
    if portrait then
        -- (cut round, as the ring wants it)
        local ok = SetPortraitToTexture and pcall(SetPortraitToTexture, portrait, A.ICON)
        if not ok then portrait:SetTexture(A.ICON) end
    end
    frame.portrait = portrait
    local ground = chrome:CreateTexture(nil, "BACKGROUND", nil, 2)
    ground:SetPoint("TOPLEFT", 2, -21)
    ground:SetPoint("BOTTOMRIGHT", -2, 2)
    ground:SetColorTexture(0.03, 0.03, 0.035, 0.97)
    local rock = chrome:CreateTexture(nil, "BACKGROUND", nil, 3)
    rock:SetAllPoints(ground)
    if rock:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock", "REPEAT", "REPEAT") == false then rock:Hide()
    else
        if rock.SetHorizTile then rock:SetHorizTile(true); rock:SetVertTile(true) end
        rock:SetVertexColor(0.35, 0.35, 0.37, 1)
    end
    if not frame.titleText then
        if frame.SetBackdrop then
            frame:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 })
            frame:SetBackdropBorderColor(0.6, 0.6, 0.62, 1)
        end
        frame.titleText = IMF.Text(frame, IMF.FONT, 14)
        frame.titleText:SetPoint("TOP", 0, -6)
    end
end

local function Tabs()
    -- (clear of the portrait in the corner)
    local x = 64
    local l1 = IMF.Text(frame, IMF.FONT_PLAIN, 14)
    frame.l1 = l1
    x = x + 30
    for i, t in ipairs(G.LIST) do
        local b = CreateFrame("Button", nil, frame)
        b:SetSize(120, 28)
        b:SetPoint("TOPLEFT", x + (i - 1) * 126, -TITLE - 4)
        b.bg = b:CreateTexture(nil, "BACKGROUND")
        b.bg:SetAllPoints()
        b.bg:SetTexture(IMF.WHITE)
        b.line = b:CreateTexture(nil, "ARTWORK")
        b.line:SetTexture(IMF.WHITE)
        b.line:SetHeight(2)
        b.line:SetPoint("BOTTOMLEFT")
        b.line:SetPoint("BOTTOMRIGHT")
        b.text = IMF.Text(b, IMF.FONT_PLAIN, 14)
        b.text:SetPoint("CENTER")
        b.text:SetText(t[2])
        b:SetScript("OnClick", function() if not A.options then A.Go(t[1]) end end)
        tabs[i] = b
    end
    l1:SetPoint("RIGHT", tabs[1], "LEFT", -8, 0)
    local r1 = IMF.Text(frame, IMF.FONT_PLAIN, 14)
    r1:SetPoint("LEFT", tabs[#tabs], "RIGHT", 8, 0)
    frame.r1 = r1
    frame.more = IMF.Text(frame, IMF.FONT_PLAIN, 12)
    frame.more:SetPoint("TOPRIGHT", -PAD - 4, -TITLE - 12)
    frame.more:SetTextColor(0.75, 0.75, 0.75)
end

local function Make()
    frame = CreateFrame("Frame", "ImmersedForeverHandbook", nil, "BackdropTemplate")
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetSize(W, TITLE + HEAD + A.ROWS * ROW_H + FOOT + 8)
    frame:SetPoint("CENTER", 0, 30)
    frame:EnableMouse(true)
    Chrome()
    Tabs()
    -- the right side of Professions
    local side = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    side:SetPoint("TOPLEFT", PAD + LEFT + 8, -TITLE - HEAD - 2)
    side:SetPoint("BOTTOMRIGHT", -PAD, FOOT + 8)
    if side.SetBackdrop then
        side:SetBackdrop({ bgFile = IMF.WHITE, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        side:SetBackdropColor(0.02, 0.02, 0.025, 0.9)
        side:SetBackdropBorderColor(0.4, 0.4, 0.43, 1)
    end
    side.title = IMF.Text(side, IMF.FONT_PLAIN, 16)
    side.title:SetPoint("TOPLEFT", 12, -8)
    side.sub = IMF.Text(side, IMF.FONT_PLAIN, 12)
    side.sub:SetPoint("TOPLEFT", side.title, "BOTTOMLEFT", 0, -3)
    side.sub:SetTextColor(0.75, 0.75, 0.75)
    frame.side = side
    -- the foot
    local foot = frame:CreateTexture(nil, "ARTWORK")
    foot:SetTexture(IMF.WHITE)
    foot:SetHeight(1)
    foot:SetVertexColor(0.55, 0.55, 0.6, 0.45)
    foot:SetPoint("BOTTOMLEFT", PAD, FOOT + 2)
    foot:SetPoint("BOTTOMRIGHT", -PAD, FOOT + 2)
    frame.message = IMF.Text(frame, IMF.FONT_PLAIN, 13)
    frame.message:SetPoint("BOTTOM", 0, PAD + 36)
    frame.message:SetTextColor(1, 0.82, 0.2)
    frame.legend = IMF.Text(frame, IMF.FONT_PLAIN, 13)
    frame.legend:SetPoint("BOTTOM", 0, PAD + 18)
    frame.legend2 = IMF.Text(frame, IMF.FONT_PLAIN, 13)
    frame.legend2:SetPoint("BOTTOM", 0, PAD - 2)
    -- L3's options, over the middle
    local o = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    o:SetSize(380, 200)
    o:SetPoint("CENTER", 0, 20)
    o:SetFrameLevel(frame:GetFrameLevel() + 20)
    if o.SetBackdrop then
        o:SetBackdrop({ bgFile = IMF.WHITE, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        o:SetBackdropColor(0.04, 0.035, 0.03, 0.98)
        o:SetBackdropBorderColor(0.8, 0.65, 0.35, 1)
    end
    o.title = IMF.Text(o, IMF.FONT, 15)
    o.title:SetPoint("TOP", 0, -10)
    o.title:SetText("Options")
    o.lines = {}
    o:Hide()
    frame.opts = o
    frame:Hide()
    for key, name in pairs(NAV) do
        local b = CreateFrame("Button", "ImmersedForeverHandbookKey" .. key, frame)
        b:SetScript("OnClick", function() A.Press(name) end)
        buttons[key] = b
    end
    frame:SetScript("OnShow", function()
        if InCombatLockdown() then return end
        for key, b in pairs(buttons) do SetOverrideBindingClick(frame, true, key, b:GetName()) end
    end)
    frame:SetScript("OnHide", function()
        if not InCombatLockdown() then ClearOverrideBindings(frame) end
        A.options, A.alt = nil, nil
        if GameTooltip and GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
        if A.Ways then A.Ways.Apply() end
    end)
end

function A.IsOpen() return frame ~= nil and frame:IsShown() == true end

function A.Open(page, line)
    if not A.On() then IMF.Print("the Handbook is off (its settings page turns it on).") return false end
    if IMF.InCombat() then IMF.Print("the Handbook opens out of a fight.") return false end
    if not frame then Make() end
    -- (no parent: the interface's own size by hand)
    local ok, scale = pcall(UIParent.GetEffectiveScale, UIParent)
    if ok and IMF.Number(scale) and scale > 0 then frame:SetScale(scale) end
    frame.l1:SetText(Glyph("PADLSHOULDER", 14))
    frame.r1:SetText(Glyph("PADRSHOULDER", 14))
    A.Forget()
    local known
    for _, t in ipairs(G.LIST) do if t[1] == S().page then known = t[1] end end
    frame:Show()
    A.Go(page or known or "now", line)
    if A.Ways then A.Ways.Apply() end
    Sound("IG_CHARACTER_INFO_OPEN", 839)
    return true
end
function A.Close()
    if frame and frame:IsShown() then frame:Hide() end
end
function A.Toggle(page)
    if A.IsOpen() and not page then A.Close() else A.Open(page) end
end

---------------------------------------------------------------------------
-- When something changed while it's open: one redraw for a run of events
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_REGEN_DISABLED", "SKILL_LINES_CHANGED", "SPELLS_CHANGED", "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP",
    "PLAYER_MONEY", "GET_ITEM_INFO_RECEIVED", "SPELL_DATA_LOAD_RESULT", "NEW_RECIPE_LEARNED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
local soon, stale = false, false
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then A.Close() return end
    if not A.IsOpen() then return end
    if event ~= "BAG_UPDATE_DELAYED" and event ~= "PLAYER_MONEY" and event ~= "SPELL_DATA_LOAD_RESULT" then stale = true end
    if soon then return end
    soon = true
    C_Timer.After(0.2, function()
        soon = false
        if stale then stale = false A.Forget() end
        A.Redraw()
    end)
end)
