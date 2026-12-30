-- Satchel's own windows (the bank's, the mailbox's): the parts they share.
-- The game's window frame with its portrait and close button and the bank's
-- dark stone inside, and the rows of their columns.
--   N.Chrome(frame, close)       the window's frame round ours
--   N.Portrait(frame, title, icon)  who you're with: their face, the title
--   N.Row(col, i, click)         a row; N.DrawHeader / N.Rim / N.Band draw
--   N.Foot(frame, height)        the line over the foot
--   N.Panel(frame, w, h)         a small window over the middle
local IMF = ImmersedForever
local S = IMF.Satchel
local N = {}
S.Window = N

local ROW_H, COL_W, PAD = 36, 380, 12
N.ROW_H, N.COL_W, N.PAD, N.HEAD, N.TITLE = ROW_H, COL_W, PAD, 62, 26
local HEAD = N.HEAD

local function Accent() return IMF.Color(IMF.DB("menu").accent, "gold") end
local function QualityColor(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

-- The game's own bank art (its vault look) where this client has it, else
-- a plain stand-in: true when the atlas was set
local function Atlas(tex, name)
    if not (tex.SetAtlas and C_Texture and C_Texture.GetAtlasInfo) then return false end
    local ok, info = pcall(C_Texture.GetAtlasInfo, name)
    if not (ok and type(info) == "table") then return false end
    return pcall(tex.SetAtlas, tex, name) == true
end
local function NewFrame(kind, name, parent, template)
    if template then
        local ok, f = pcall(CreateFrame, kind, name, parent, template)
        if ok and f then return f end
    end
    return CreateFrame(kind, name, parent)
end
-- (a focus band: the accent fading to the right, a bright edge on its left)
local function Band(row, r, g, b, a)
    local ok = a > 0 and CreateColor and pcall(row.bg.SetGradient, row.bg, "HORIZONTAL",
        CreateColor(r, g, b, a), CreateColor(r, g, b, a * 0.1))
    -- (the gradient is the band's colour itself: no vertex colour over it,
    -- which washed the focused row out to a pale grey)
    if not ok then row.bg:SetVertexColor(r, g, b, a) end
    row.edge:SetShown(a >= 0.25)
    row.edge:SetVertexColor(r, g, b, 1)
end

N.Accent, N.QualityColor, N.Atlas, N.NewFrame, N.Band = Accent, QualityColor, Atlas, NewFrame, Band

-- A row of a column (col: rows = {}, side): its parts hidden until drawn;
-- a click is click(side, index, "A" or "X")
function N.Row(col, i, click)
    local row = CreateFrame("Button", nil, col)
    row:SetSize(COL_W, ROW_H)
    row:SetPoint("TOPLEFT", 0, -HEAD - (i - 1) * ROW_H)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.bg:SetTexture(IMF.WHITE)
    row.edge = row:CreateTexture(nil, "BORDER")
    row.edge:SetTexture(IMF.WHITE)
    row.edge:SetWidth(2)
    row.edge:SetPoint("TOPLEFT")
    row.edge:SetPoint("BOTTOMLEFT")
    row.edge:Hide()
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ROW_H - 10, ROW_H - 10)
    row.icon:SetPoint("LEFT", 8, 0)
    -- (the game's bank slot frame round the icon, and its quality's colour)
    -- (under the icon: drawn over it, the frame's grey middle dimmed it)
    row.rim = row:CreateTexture(nil, "BORDER", nil, 2)
    row.rim:SetPoint("TOPLEFT", row.icon, "TOPLEFT", -5, 5)
    row.rim:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 5, -5)
    if not Atlas(row.rim, "bank-frame-item-slotframe") then row.rim:Hide(); row.rim.none = true end
    row.quality = row:CreateTexture(nil, "OVERLAY", nil, 2)
    row.quality:SetAllPoints(row.icon)
    if row.quality:SetTexture("Interface\\Common\\WhiteIconFrame") == false then row.quality.none = true end
    row.quality:Hide()
    row.rule = row:CreateTexture(nil, "BORDER")
    row.rule:SetTexture(IMF.WHITE)
    row.rule:SetHeight(1)
    row.rule:SetPoint("BOTTOMLEFT", 4, 2)
    row.rule:SetPoint("BOTTOMRIGHT", -4, 2)
    row.rule:Hide()
    row.label = IMF.Text(row, IMF.FONT_PLAIN, 14)
    row.label:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, 0)
    row.label:SetPoint("RIGHT", row, "RIGHT", -60, 0)
    row.label:SetJustifyH("LEFT")
    row.why = IMF.Text(row, IMF.FONT_PLAIN, 11)
    row.why:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 10, 0)
    row.why:SetPoint("RIGHT", row, "RIGHT", -60, 0)
    row.why:SetJustifyH("LEFT")
    row.count = IMF.Text(row, IMF.FONT_PLAIN, 14)
    row.count:SetPoint("RIGHT", -8, 0)
    -- (a group's fold button: the game's plus / minus, as in Signet)
    row.toggle = row:CreateTexture(nil, "ARTWORK")
    row.toggle:SetSize(16, 16)
    row.toggle:SetPoint("BOTTOMLEFT", 4, 6)
    row.toggle:Hide()
    row.head = IMF.Text(row, IMF.FONT, 14)
    row.head:SetPoint("BOTTOMLEFT", 26, 7)
    row:SetScript("OnClick", function(self, mouse)
        if not self.index then return end
        click(col.side, self.index, mouse == "RightButton" and "X" or "A")
    end)
    col.rows[i] = row
    return row
end

-- (the icon's frame: the game's slot frame, tinted by its quality)
function N.Rim(row, quality, show)
    if not row.rim.none then row.rim:SetShown(show) end
    local q = show and not row.quality.none and quality and quality > 1
    row.quality:SetShown(q and true or false)
    if q then row.quality:SetVertexColor(QualityColor(quality)) end
end

-- A group's line: its fold button, its words, how many
function N.DrawHeader(row, e, focused, r, g, b)
    row.icon:Hide(); row.label:SetText(""); row.why:SetText("")
    N.Rim(row, nil, false)
    row.rule:Show()
    local ok = CreateColor and pcall(row.rule.SetGradient, row.rule, "HORIZONTAL", CreateColor(r, g, b, 0.8), CreateColor(r, g, b, 0))
    if not ok then row.rule:SetVertexColor(r, g, b, 0.5) end
    row.head:SetText(e.text)
    row.toggle:SetTexture(e.folded and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
    row.toggle:Show()
    row.head:SetTextColor(r, g, b)
    row.count:SetText(e.n and e.n > 0 and ("(%d)"):format(e.n) or "")
    row.count:SetTextColor(0.75, 0.75, 0.75)
    Band(row, r, g, b, focused and 0.3 or 0)
end

-- The vault: the game's own bank window's frame (PortraitFrameTemplate, as
-- the game's BankFrame: its metal border, the banker's portrait, the title
-- and the close button, which does what the game's own does), the dark
-- stone of the game's bank inside, your money at the foot. Where this
-- client lacks that template: its flat panel, else a plain edge.
function N.Chrome(frame, closeFn)
    local chrome = NewFrame("Frame", nil, frame, "PortraitFrameTemplate")
    if not rawget(chrome, "NineSlice") then chrome = NewFrame("Frame", nil, frame, "DefaultPanelFlatTemplate") end
    chrome:SetAllPoints()
    chrome:SetFrameLevel(frame:GetFrameLevel())
    local tc = rawget(chrome, "TitleContainer")
    frame.titleText = type(tc) == "table" and type(tc.TitleText) == "table" and tc.TitleText
        or type(rawget(chrome, "TitleText")) == "table" and chrome.TitleText or nil
    frame.chrome = chrome
    -- (the panel's own flat grey-blue ground hidden; ours goes on the panel
    -- itself: a child frame draws over its parent's textures, so the
    -- panel's ground was laid over the stone and greyed everything out)
    for _, key in ipairs({ "Bg", "TopTileStreaks" }) do
        local t = rawget(chrome, key)
        if type(t) == "table" and t.Hide then t:Hide() end
    end
    -- (the close button: as the game's own window's)
    local close = rawget(chrome, "CloseButton")
    if type(close) == "table" and close.SetScript then
        close:SetScript("OnClick", function() closeFn() end)
        frame.close = close
    end
    local pc = rawget(chrome, "PortraitContainer")
    frame.portrait = type(pc) == "table" and type(pc.portrait) == "table" and pc.portrait or nil
    local ground = chrome:CreateTexture(nil, "BACKGROUND", nil, 2)
    ground:SetPoint("TOPLEFT", 2, -21)
    ground:SetPoint("BOTTOMRIGHT", -2, 2)
    ground:SetColorTexture(0.03, 0.03, 0.035, 0.97)
    local stone = chrome:CreateTexture(nil, "BACKGROUND", nil, 3)
    stone:SetAllPoints(ground)
    -- (the stone darkened: at full strength it washed the window out, as if
    -- it were turned off)
    if Atlas(stone, "bank-frame-background") then
        stone:SetVertexColor(0.42, 0.42, 0.45, 1)
    else
        if stone:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock", "REPEAT", "REPEAT") == false then
            stone:Hide()
        else
            if stone.SetHorizTile then stone:SetHorizTile(true); stone:SetVertTile(true) end
            stone:SetVertexColor(0.4, 0.4, 0.42, 1)
        end
    end
    -- (no flat panel on this client: a plain edge instead)
    if not frame.titleText and frame.SetBackdrop then
        frame:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 })
        frame:SetBackdropBorderColor(0.6, 0.6, 0.62, 1)
        frame.titleText = IMF.Text(frame, IMF.FONT, 14)
        frame.titleText:SetPoint("TOP", 0, -6)
    end
    -- (no portrait of the game's: our own face in a ring)
    local face = frame:CreateTexture(nil, "OVERLAY", nil, 1)
    face:SetSize(52, 52)
    face:SetPoint("TOPLEFT", -14, 14)
    local mask = frame.CreateMaskTexture and frame:CreateMaskTexture()
    if mask then
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(face)
        face:AddMaskTexture(mask)
    end
    local ring = frame:CreateTexture(nil, "OVERLAY", nil, 2)
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetSize(88, 88)
    ring:SetPoint("TOPLEFT", face, "TOPLEFT", -6, 6)
    frame.face, frame.ring = face, ring
    if frame.portrait then face:Hide(); ring:Hide() end
    frame.money = IMF.Text(frame, IMF.FONT_PLAIN, 13)
    frame.money:SetPoint("BOTTOMRIGHT", -PAD - 4, PAD)
end

-- (who you're with: their face and the window's title; no one: the icon)
function N.Portrait(frame, title, icon)
    if frame.titleText then frame.titleText:SetText(title) end
    local npc = UnitExists and UnitExists("npc")
    if frame.portrait then
        local ok = npc and SetPortraitTexture and pcall(SetPortraitTexture, frame.portrait, "npc")
        if not ok then frame.portrait:SetTexture(icon) end
        return
    end
    local shown = npc and SetPortraitTexture and pcall(SetPortraitTexture, frame.face, "npc")
    frame.face:SetShown(shown and true or false)
    frame.ring:SetShown(shown and true or false)
end

-- (a line over the foot: the game's metal edge where it has it)
function N.Foot(frame, height)
    frame.foot = frame:CreateTexture(nil, "ARTWORK")
    frame.foot:SetHeight(8)
    frame.foot:SetPoint("BOTTOMLEFT", PAD, height - 4)
    frame.foot:SetPoint("BOTTOMRIGHT", -PAD, height - 4)
    if not Atlas(frame.foot, "_UI-Frame-DiamondMetal-EdgeTop") then
        frame.foot:SetTexture(IMF.WHITE)
        frame.foot:SetHeight(1)
        frame.foot:SetVertexColor(0.55, 0.55, 0.6, 0.45)
    end
end

-- (a small window over the middle: options, a list to pick from)
function N.Panel(frame, w, h)
    local o = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    o:SetSize(w, h)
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
    o:Hide()
    return o
end
