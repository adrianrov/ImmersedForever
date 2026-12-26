-- A card in Immersion's look, for the sidebar's quests and tooltip: a diamond
-- with a picture at the top left, a gold line running down from it, the words
-- to its right (the first line large), on a dark band. It plays its own little
-- cinematic: in (the band, the diamond popping, the line drawing down, each
-- line sliding in), out (the same backwards), and moves smoothly to a new size.
-- Ported from Improved Forever's Card.lua (MIT, markgravity), made standalone.
--
-- card:Update(elapsed, content) each frame. content = { key, sig, lines,
-- portrait = fn(icon), tint, level = { text, color } } or nil (nothing to show).
-- lines: { lt, lr, lg, lb, rt, rr, rg, rb } (left and right text and colour).
-- opts.list: a card that's a list. No large diamond or large first line; a
-- line with node = fn(icon) has a small diamond of its own beside it, on the
-- gold line.
local IMF = ImmersedForever

local Card = {}
Card.__index = Card
IMF.Card = Card

local IN_TIME, OUT_TIME, SWAP_TIME = 0.6, 0.3, 0.2
local ROW_SLIDE = 12
local PAD_Y = 6
local MAX_W = 360
local GAP = 10            -- (between the diamond and the words)
local TILE = 24
local NODE = 13             -- (a list's small diamonds)
local BADGE = 18
local GOLD = { 1, 0.82, 0 }
Card.GOLD = GOLD
local OBJECT_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local SPOKEN_BAND = "Interface\\AddOns\\Spoken\\Textures\\SubtitleBand"
local BAND_REACH = 40

local function Ease(x, a, b)
    local t = math.min(1, math.max(0, (x - (a or 0)) / ((b or 1) - (a or 0))))
    return t * t * (3 - 2 * t)
end
local function Pop(t)
    local c = 1.7
    return 1 + (c + 1) * (t - 1) ^ 3 + c * (t - 1) ^ 2
end
local function Toward(cur, goal, k)
    local d = goal - cur
    if math.abs(d) < 0.15 then return goal end
    return cur + d * k
end

-- The diamond: the gamepad bar's square slot turned, a picture cut to the diamond
local TURN, ROOT2 = math.pi / 4, math.sqrt(2)
local function Tile(parent, size)
    local tile = CreateFrame("Frame", nil, parent)
    tile:SetSize(size, size)
    local side = size * 1.2
    tile.across = side * ROOT2
    local bg = tile:CreateTexture(nil, "BACKGROUND")
    if not pcall(bg.SetAtlas, bg, "gamepad-actionbar-squareslot-bg") then bg:SetColorTexture(0.05, 0.05, 0.05, 1) end
    bg:SetPoint("CENTER")
    bg:SetSize(side, side)
    bg:SetRotation(TURN)
    local icon = tile:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("CENTER")
    pcall(function()
        local mask = tile:CreateMaskTexture()
        mask:SetAtlas("progress-bar-diamond-pip-mask")
        mask:SetPoint("CENTER")
        mask:SetSize(tile.across * 0.94, tile.across * 0.94)
        icon:AddMaskTexture(mask)
    end)
    local border = tile:CreateTexture(nil, "OVERLAY")
    if not pcall(border.SetAtlas, border, "gamepad-actionbar-squareslot-border-normal") then
        border:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.6)
    end
    border:SetPoint("CENTER")
    border:SetSize(size * 64 / 46, size * 64 / 46)
    border:SetRotation(TURN)
    tile.icon, tile.bg, tile.border = icon, bg, border
    return tile
end

-- The band behind the words: Spoken's subtitle band when Spoken is installed
-- (as Immersion draws it), else a dark band fading at top and bottom
local function Band(panel)
    local band = CreateFrame("Frame", nil, panel)
    band:SetPoint("TOPLEFT", -BAND_REACH, 10)
    band:SetPoint("BOTTOMRIGHT", BAND_REACH, -4)
    band:SetFrameLevel(math.max(0, panel:GetFrameLevel() - 1))
    local spoken = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Spoken")
    local function Slice(top, bottom)
        local t = band:CreateTexture(nil, "BACKGROUND")
        if spoken then
            t:SetTexture(SPOKEN_BAND)
            t:SetTexCoord(0, 1, top, bottom)
        else
            t:SetTexture(IMF.WHITE)
        end
        return t
    end
    local head = Slice(0, 28 / 64)
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head:SetHeight(40)
    local foot = Slice(56 / 64, 1)
    foot:SetPoint("BOTTOMLEFT")
    foot:SetPoint("BOTTOMRIGHT")
    foot:SetHeight(12)
    local middle = Slice(28 / 64, 56 / 64)
    middle:SetPoint("TOPLEFT", head, "BOTTOMLEFT")
    middle:SetPoint("BOTTOMRIGHT", foot, "TOPRIGHT")
    if not spoken then
        local a = 0.55
        middle:SetVertexColor(0, 0, 0, a)
        if not pcall(function()
            head:SetGradient("VERTICAL", CreateColor(0, 0, 0, a), CreateColor(0, 0, 0, 0))
            foot:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, a))
        end) then
            head:SetVertexColor(0, 0, 0, a * 0.5)
            foot:SetVertexColor(0, 0, 0, a * 0.5)
        end
    end
    return band
end

function Card.New(name, opts)
    local self = setmetatable({}, Card)
    self.opts = opts or {}
    local panel = CreateFrame("Frame", name, UIParent)
    panel:SetFrameStrata(self.opts.strata or "LOW")
    panel:EnableMouse(false)
    panel:Hide()
    self.panel = panel
    local tile = Tile(panel, TILE)
    self.tile, self.across, self.textX = tile, tile.across, tile.across + GAP
    self.side, self.minWidth = "left", 0
    tile.icon:SetSize(tile.across * 0.72, tile.across * 0.72)
    local line = panel:CreateTexture(nil, "ARTWORK")
    line:SetWidth(1)
    line:SetHeight(0.001)
    line:SetColorTexture(1, 1, 1, 1)
    self.line = line
    self:SetTint(GOLD)
    self.band = Band(panel)
    -- (a gold shine over the band, for a quest just done: Card:Flash)
    self.shine = self.band:CreateTexture(nil, "ARTWORK")
    self.shine:SetAllPoints()
    self.shine:SetTexture(IMF.WHITE)
    self.shine:SetBlendMode("ADD")
    self.shine:SetVertexColor(1, 0.75, 0.2)
    self.shine:SetAlpha(0)
    self.flash = 0
    local badge = tile:CreateTexture(nil, "OVERLAY", nil, 2)
    badge:SetAtlas("UI-HUD-UnitFrame-SmallCircle")
    badge:SetSize(BADGE, BADGE)
    badge:SetPoint("CENTER", tile, "CENTER", 0, -tile.across / 2)
    local level = tile:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    level:SetDrawLayer("OVERLAY", 3)
    level:SetPoint("CENTER", badge, "CENTER", 0, -0.5)
    local skull = tile:CreateTexture(nil, "OVERLAY", nil, 4)
    skull:SetAtlas("UI-HUD-UnitFrame-Target-HighLevelTarget_Icon", true)
    skull:SetPoint("CENTER", badge, "CENTER")
    badge:Hide()
    skull:Hide()
    self.badge, self.level, self.skull = badge, level, skull
    self.rows, self.lineH, self.T, self.dir, self.width = {}, 0, 0, 0, 0
    if self.opts.list then tile:Hide() end
    return self
end

-- Where the diamond and the line go: "left", "right" or "none" (words only)
function Card:SetSide(side)
    if side ~= "right" and side ~= "none" then side = "left" end
    if self.side == side then return end
    self.side = side
    local deco = side ~= "none"
    self.tile:SetShown(deco and not self.opts.list)
    self.line:SetShown(deco)
    self.textX = side == "left" and (self.across + GAP) or 0
    for _, r in ipairs(self.rows) do
        r.left:SetJustifyH(side == "right" and "RIGHT" or "LEFT")
    end
end

-- The least width of the words, so every card in a stack lines up
function Card:SetMinWidth(w)
    w = math.max(0, w or 0)
    if self.minWidth == w then return end
    self.minWidth = w
    if self.shownContent then self:Layout(self.shownContent.lines) end
end

-- (the decoration's room beside the words)
function Card:DecoWidth()
    return self.side == "none" and 0 or (self.across + GAP)
end

function Card:SetTint(c)
    local t = self.tint
    if t and t[1] == c[1] and t[2] == c[2] and t[3] == c[3] then return end
    self.tint = c
    if not pcall(self.line.SetGradient, self.line, "VERTICAL", CreateColor(c[1], c[2], c[3], 0),
        CreateColor(c[1], c[2], c[3], 0.9)) then
        self.line:SetVertexColor(c[1], c[2], c[3], 0.6)
    end
end

function Card.Icon(icon, texture)
    icon:SetTexture(texture or OBJECT_ICON)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

-- The fonts: the first line in the title font, the rest in the text font
function Card:Fonts(titleFile, titleSize, textFile, textSize)
    local key = tostring(titleFile) .. titleSize .. tostring(textFile) .. textSize
    if self.fontKey == key then return end
    self.fontKey = key
    self.fonts = { titleFile, titleSize, textFile, textSize }
    for i, r in ipairs(self.rows) do self:StyleRow(i, r) end
    if self.shownContent then
        self.snap = true
        self:Layout(self.shownContent.lines)
        self.snap = nil
    end
end

function Card:StyleRow(i, r)
    local f = self.fonts or { IMF.FONT, 20, STANDARD_TEXT_FONT, 13 }
    for _, fs in ipairs({ r.left, r.right }) do
        if i == 1 and not self.opts.list then IMF.SetFont(fs, f[1], f[2]) else IMF.SetFont(fs, f[3], f[4]) end
    end
end

function Card:Row(i)
    local r = self.rows[i]
    if r then return r end
    r = {}
    r.left = self.panel:CreateFontString(nil, "OVERLAY")
    r.left:SetJustifyH(self.side == "right" and "RIGHT" or "LEFT")
    r.right = self.panel:CreateFontString(nil, "OVERLAY")
    r.right:SetJustifyH("RIGHT")
    for _, fs in ipairs({ r.left, r.right }) do
        fs:SetWordWrap(false)
        fs:SetShadowColor(0, 0, 0, 1)
        fs:SetShadowOffset(1, -1)
    end
    self:StyleRow(i, r)
    self.rows[i] = r
    return r
end

-- A list line's own small diamond (made the first time it needs one)
function Card:Node(r, paint)
    r.hasNode = paint ~= nil
    if not paint then return end
    if not r.node then
        r.node = Tile(self.panel, NODE)
        r.node.icon:SetSize(r.node.across * 0.72, r.node.across * 0.72)
    end
    paint(r.node.icon, r.node)
end

-- Where each line, the width and the height should be; shown from nothing they
-- are taken at once, while showing Draw eases to them
function Card:Layout(lines)
    local snap = self.snap
    local maxW = math.max(self.minWidth or 0, self.maxWidth or MAX_W)
    local wrap = self.overflow ~= "ellipsis"
    -- (first the words' own widths, unbounded: the card is as wide as its
    -- widest line, between the least and the most width)
    local width = 0
    for i, l in ipairs(lines) do
        local r = self:Row(i)
        r.left:SetWidth(0)
        r.left:SetWordWrap(false)
        r.left:SetText(l.lt or "")
        r.left:SetTextColor(l.lr or 1, l.lg or 1, l.lb or 1)
        r.right:SetText(l.rt or "")
        r.right:SetTextColor(l.rr or 1, l.rg or 1, l.rb or 1)
        r.rw = l.rt and ((r.right:GetStringWidth() or 0) + 16) or 0
        width = math.max(width, (r.left:GetStringWidth() or 0) + r.rw)
        r.has, r.hasRight = true, l.rt ~= nil
        self:Node(r, l.node)
    end
    -- (its own width: what the stack compares; the stack's: what it's drawn at)
    self.natural = math.max(self.minWidth or 0, math.min(maxW, width))
    local tw = math.max(self.natural, math.min(maxW, self.shared or 0))
    -- (then each line held to that width: too long, it wraps onto more lines
    -- or ends in "...", and the rows below make room)
    local short = self.side == "none" or self.opts.list
    local y = short and -4 or -(self.across / 2 - 10)
    for i = 1, #lines do
        local r = self.rows[i]
        r.left:SetWidth(math.max(20, tw - r.rw))
        r.left:SetWordWrap(wrap)
        if r.left.SetMaxLines then r.left:SetMaxLines(wrap and 4 or 1) end
        r.ty = y
        if snap or not r.y then r.y = y end
        if snap or not r.a then r.a = snap and 1 or 0 end
        r.h = r.left:GetStringHeight() or 14
        y = y - r.h - (i == 1 and 5 or 3)
    end
    for i = #lines + 1, #self.rows do
        local r = self.rows[i]
        r.has = false
        if snap then r.a = 0 end
    end
    self.count = #lines
    self.tw = tw
    self.th = math.max(-y + PAD_Y, short and 0 or (self.across + 24))
    if snap or not self.height then self.width, self.height = self.tw, self.th end
end

-- The stack's width: every card drawn as wide as the widest (nil: its own)
function Card:SetShared(w)
    if self.shared == w then return end
    self.shared = w
    if self.shownContent then self:Layout(self.shownContent.lines) end
end

-- The most width of the words, and what a longer line does: "wrap" onto more
-- lines, or "ellipsis" (cut with "...")
function Card:SetMaxWidth(w, overflow)
    w = math.max(80, w or MAX_W)
    if self.maxWidth == w and self.overflow == overflow then return end
    self.maxWidth, self.overflow = w, overflow
    if self.shownContent then self:Layout(self.shownContent.lines) end
end

function Card:Flash()
    self.flash = 1.6
end

-- (how far down a small diamond's centre is: the middle of its line's first row)
function Card:NodeY(r)
    return -(r.y or 0) + (self.fonts and self.fonts[4] or 13) / 2
end

function Card:Draw(T)
    local k = 1 - math.exp(-(self.dt or 0) * 14)
    if self.flash > 0 then
        self.flash = math.max(0, self.flash - (self.dt or 0))
        -- (two soft pulses, fading)
        local t = 1.6 - self.flash
        self.shine:SetAlpha(0.35 * math.abs(math.sin(t * math.pi / 0.8)) * (self.flash / 1.6))
    else
        self.shine:SetAlpha(0)
    end
    self.width, self.height = Toward(self.width, self.tw, k), Toward(self.height, self.th, k)
    local deco = self:DecoWidth()
    self.panel:SetSize(deco + self.width, self.height)
    -- (the line starts under the diamond; in a list, at the first small one)
    local lineTop = self.across + 4
    if self.opts.list then
        lineTop = 4
        for _, r in ipairs(self.rows) do
            if r.has and r.hasNode then
                lineTop = self:NodeY(r)
                break
            end
        end
    end
    self.lineH = math.max(0, self.height - lineTop)
    -- (the diamond's centre, and the line under it: at the left, or after the words)
    local cx = self.side == "right" and (self.width + GAP + self.across / 2) or self.across / 2
    self.band:SetAlpha(Ease(T, 0, 0.5))
    local pop = Ease(T, 0, 0.4)
    local scale = math.max(0.01, 0.5 + 0.5 * Pop(pop))
    local tile, across = self.tile, self.across
    tile:SetScale(scale)
    tile:ClearAllPoints()
    tile:SetPoint("CENTER", self.panel, "TOPLEFT", cx / scale, -across / 2 / scale)
    tile:SetAlpha(pop)
    self.line:ClearAllPoints()
    self.line:SetPoint("TOPLEFT", self.panel, "TOPLEFT", cx, -lineTop)
    self.line:SetHeight(math.max(0.001, self.lineH * Ease(T, 0.2, 0.75)))
    local beat = math.min(0.07, 0.3 / math.max(1, (self.count or 1) - 1))
    for i, r in ipairs(self.rows) do
        local from = 0.3 + beat * (i - 1)
        r.y = Toward(r.y or 0, r.ty or 0, k)
        r.a = Toward(r.a or 0, r.has and 1 or 0, k)
        local e = Ease(T, from, from + 0.4) * r.a
        local slide = ROW_SLIDE * (1 - Ease(T, from, from + 0.4))
        r.left:ClearAllPoints()
        r.right:ClearAllPoints()
        if self.side == "right" then
            -- (the words lean on the diamond at their right, sliding in from it)
            local x = self.width + slide
            r.left:SetPoint("TOPRIGHT", self.panel, "TOPLEFT", x, r.y or 0)
            r.right:SetPoint("TOPLEFT", self.panel, "TOPLEFT", slide, r.y or 0)
        else
            local x = self.textX - slide
            r.left:SetPoint("TOPLEFT", self.panel, "TOPLEFT", x, r.y or 0)
            r.right:SetPoint("TOPRIGHT", self.panel, "TOPLEFT", x + self.width, r.y or 0)
        end
        r.left:SetAlpha(e)
        r.right:SetAlpha(e)
        r.left:SetShown(e > 0.01)
        r.right:SetShown(r.hasRight and e > 0.01 or false)
        if r.node then
            r.node:ClearAllPoints()
            r.node:SetPoint("CENTER", self.panel, "TOPLEFT", cx, -self:NodeY(r))
            r.node:SetAlpha(e)
            r.node:SetShown(r.has and r.hasNode and self.side ~= "none" and e > 0.01 or false)
        end
    end
end

function Card:Apply(content)
    self.snap = self.T <= 0 or not self.panel:IsShown()
    self:Layout(content.lines)
    self.snap = nil
    self:SetTint(content.tint or GOLD)
    if content.portrait then content.portrait(self.tile.icon, self.tile) end
    local lv = content.level
    self.badge:SetShown(lv ~= nil)
    self.skull:SetShown(lv ~= nil and lv.text == nil)
    if lv and lv.text then
        self.level:SetText(lv.text)
        self.level:SetTextColor(lv.color[1], lv.color[2], lv.color[3])
    else
        self.level:SetText("")
    end
    self.key, self.sig = content.key, content.sig
    self.shownContent = content
end

-- Showing anything (in, or on its way out)?
function Card:Active()
    return self.panel:IsShown()
end

function Card:Update(elapsed, content)
    self.dt = elapsed
    local grace = self.opts.grace
    if content then
        self.gone = 0
    elseif grace and self.sig and self.dir == 1 then
        self.gone = (self.gone or 0) + elapsed
        if self.gone < grace then
            self:Draw(self.T)
            return
        end
    end
    if content then
        if not self.sig then
            self:Apply(content)
            self.dir = 1
        elseif content.sig ~= self.sig then
            if content.key == self.key or self.opts.seamless then
                self:Apply(content)
                self.pending = nil
                self.dir, self.swapping = 1, false
            elseif not self.pending or self.pending.sig ~= content.sig then
                self.pending = content
                self.dir, self.swapping = -1, true
            end
        elseif not self.pending then
            self.dir, self.swapping = 1, false
        end
    else
        self.pending, self.swapping, self.dir = nil, false, -1
    end
    if self.dir == 1 then
        self.T = math.min(1, self.T + elapsed / IN_TIME)
    elseif self.dir == -1 then
        self.T = math.max(0, self.T - elapsed / (self.swapping and SWAP_TIME or OUT_TIME))
    end
    if self.T <= 0 then
        if self.pending then
            self:Apply(self.pending)
            self.pending, self.swapping, self.dir = nil, false, 1
        else
            if self.panel:IsShown() then self.panel:Hide() end
            self.key, self.sig, self.dir = nil, nil, 0
            return
        end
    end
    self:Draw(self.T)
    if not self.panel:IsShown() then self.panel:Show() end
end
