-- The gamepad action bar, centred as the game keeps it (your eyes stay on
-- the world), in Improved Forever's diamond look: the D-pad's four as a
-- diamond on the left, the face buttons' four as a bigger one on the right,
-- a gap between them where your cast's icon rises from your portrait. By
-- default it docks right over your player frame and follows it.
--
-- Ours only shows (as Improved Forever's GamepadBar.lua, MIT, markgravity):
-- the game's bar (Blizzard_GamepadActionBars) does every press and keeps
-- every slot, so bindings and the game's own editor stay as they are. Its
-- crosses are drawn at 0 (IMF.Fade: an animation of ours, the game's frames
-- never changed), and ours mirrors the buttons of whichever bar it has up
-- (no trigger, L2, R2, both, or one standing in: a vehicle's, a stance's):
-- the icon and its tint (unusable, out of range), the count, the cooldown,
-- lit while active, pressed while held; the class actions (L1 + L2,
-- R1 + R2) beside the diamonds; four pips saying which set is up. Glyphs in
-- the style you choose (Glyphs.lua).
local IMF = ImmersedForever
local Secret, Number, Try = IMF.Secret, IMF.Number, IMF.Try

local B = IMF.Module("GamepadBar")
IMF.GamepadBar = B

-- /imf test cooldown: every tile on an 8-second cooldown, to see the sweep
function B.TestCooldown()
    B.previewUntil = GetTime() + 8
    for _, c in ipairs(B.clusters or {}) do
        for _, t in ipairs(c.tiles or {}) do
            if t.cd then pcall(t.cd.SetCooldown, t.cd, GetTime(), 8) end
        end
    end
end

local ROOT2 = math.sqrt(2)
local VISIBLE = 1.2
-- (a tile's footprint for spacing, past its diamond: its ring and a little
-- air; it was 64 / 46 when the game's border atlas sat over the icon at full
-- size, which reached far past the slot and hid the icon's edge)
local BORDER = 1.17
local RING_ATLAS = "gamepad-actionbar-squareslot-border-normal"
local DIRS = { { -1, 0 }, { 0, 1 }, { 1, 0 }, { 0, -1 } }   -- (the game's cluster order: left, up, right, down)
local FACE_KEYS = { "PAD3", "PAD4", "PAD2", "PAD1" }
local DPAD_KEYS = { "PADDLEFT", "PADDUP", "PADDRIGHT", "PADDDOWN" }
local GOLD = { 1, 0.82, 0.3 }
-- The game bar's own empty-slot art (Blizzard_GamepadActionBars,
-- ActionBarButton.lua): the D-pad's arrows, the face buttons' letters or
-- shapes, in the cluster order left, up, right, down
local EMPTY_DPAD = { "gamepad-actionbar-squareslot-generic-dpadleft-normal",
    "gamepad-actionbar-squareslot-generic-dpadup-normal",
    "gamepad-actionbar-squareslot-generic-dpadright-normal",
    "gamepad-actionbar-squareslot-generic-dpaddown-normal" }
local EMPTY_FACE = {
    xbox = { "x", "y", "b", "a" },
    playstation = { "ps-square", "ps-triangle", "ps-circle", "ps-cross" },
    switch = { "y", "x", "a", "b" },     -- (Nintendo's order: the game's "Reverse" set)
}
local function EmptyArt(cluster, i)
    if cluster == "dpad" then return EMPTY_DPAD[i] end
    local set = EMPTY_FACE[IMF.Glyphs.Style()] or EMPTY_FACE.xbox
    local name = set[i]
    if not name:find("^ps%-") then name = "xbox-" .. name end
    return "gamepad-actionbar-circleslot-" .. name .. "-normal"
end
-- The bumpers: the game bar's target plates (friendly left, hostile right)
local SHOULDER = {
    { bg = "gamepad-targeting-left-shoulder-bg", lit = "gamepad-targeting-left-shoulder-pressed",
      icon = "gamepad-targeting-friendly", native = "LeftShoulder", key = "PADLSHOULDER" },
    { bg = "gamepad-targeting-right-shoulder-bg", lit = "gamepad-targeting-right-shoulder-pressed",
      icon = "gamepad-targeting-hostile", native = "RightShoulder", key = "PADRSHOULDER" },
}
local function AtlasSize(name, h)
    local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name)
    if type(info) == "table" and type(info.width) == "number" and type(info.height) == "number" and info.height > 0 then
        return h * info.width / info.height, h
    end
    return h * 1.3, h
end
local GCD = 1.6          -- (a cooldown this short is the global one: not shown)
local STEP = 0.05

local holder = CreateFrame("Frame", "ImmersedForeverGamepadBar", UIParent)
holder:SetSize(320, 130)
holder:SetFrameStrata("MEDIUM")
holder:EnableMouse(false)
holder:Hide()
IMF.Movable(holder, "bar", "Gamepad bar")

local function PageUnit()
    local main = _G.GamepadMainActionBarFrame
    return main and main.PageUnit, main
end

---------------------------------------------------------------------------
-- A tile: the game's square slot turned into a diamond, the icon cut to it
---------------------------------------------------------------------------
-- A diamond ring from the game's border atlas (a soft gold where the atlas
-- is missing), on the BACKGROUND layer at the given sublevel
local function Ring(parent, sub, size, lit)
    local r = parent:CreateTexture(nil, "BACKGROUND", nil, sub)
    if not pcall(r.SetAtlas, r, RING_ATLAS) then
        if lit then r:SetColorTexture(1, 1, 1, 0.5) else r:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.5) end
    end
    if lit then r:SetBlendMode("ADD") end
    r:SetPoint("CENTER")
    if size then r:SetSize(size, size) end
    r:SetRotation(math.pi / 4)
    return r
end

local function Tile(size, glyph, fit)
    local b = CreateFrame("Frame", nil, holder)
    local side = size * VISIBLE
    b.size, b.side, b.width = size, side, side * ROOT2
    b:SetSize(b.width, b.width)
    -- (the ring: the game's border atlas, in its own colours, sized to the
    -- tile's footprint and kept behind the face, so it rims the diamond
    -- without covering the icon)
    b.border = Ring(b, 0, side * BORDER)
    -- (pressed: the ring lit in a colour of your choice)
    b.press = Ring(b, 1, side * BORDER, true)
    b.press:SetAlpha(0)
    b.bg = b:CreateTexture(nil, "BACKGROUND", nil, 2)
    b.bg:SetColorTexture(0.03, 0.03, 0.04, 0.85)
    b.bg:SetPoint("CENTER")
    b.bg:SetSize(side, side)
    b.bg:SetRotation(math.pi / 4)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("CENTER")
    b.icon:SetSize(b.width * fit, b.width * fit)
    -- (an empty button: the game bar's own empty-slot art, cut to the diamond)
    b.empty = b:CreateTexture(nil, "ARTWORK", nil, 1)
    b.empty:SetPoint("CENTER")
    b.empty:SetSize(b.width * 0.66, b.width * 0.66)
    b.empty:SetAlpha(0)
    pcall(function()
        local mask = b:CreateMaskTexture()
        mask:SetAtlas("progress-bar-diamond-pip-mask")
        mask:SetPoint("CENTER")
        mask:SetSize(b.width * 0.94, b.width * 0.94)
        b.icon:AddMaskTexture(mask)
        b.empty:AddMaskTexture(mask)
    end)
    -- (lit: active, toggled on; a soft gold over the icon)
    b.lit = b:CreateTexture(nil, "ARTWORK", nil, 2)
    b.lit:SetTexture(IMF.WHITE)
    b.lit:SetBlendMode("ADD")
    b.lit:SetPoint("CENTER")
    b.lit:SetSize(side * 0.86, side * 0.86)
    b.lit:SetRotation(math.pi / 4)
    b.lit:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    b.lit:SetAlpha(0)
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.count:SetPoint("BOTTOM", b, "BOTTOM", 0, b.width * 0.14)
    b.timer = IMF.Text(b, IMF.FONT_PLAIN, math.max(10, math.floor(size * 0.42)), "OUTLINE")
    b.timer:SetPoint("CENTER")
    -- (the cooldown: the diamond darkened, refilling clockwise as it runs
    -- down, its seconds on it; from the game's duration object, which works
    -- in a fight too)
    b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cd:SetPoint("CENTER")
    -- (the whole dark diamond, to the border's inner edge)
    b.cd:SetSize(b.width, b.width)
    pcall(b.cd.SetSwipeTexture, b.cd, IMF.DIAMOND)
    pcall(b.cd.SetDrawEdge, b.cd, false)
    pcall(b.cd.SetDrawBling, b.cd, false)
    pcall(b.cd.SetSwipeColor, b.cd, 0, 0, 0, 0.7)
    b.cd:SetFrameLevel(b:GetFrameLevel() + 2)
    b.glyph = b:CreateTexture(nil, "OVERLAY", nil, 3)
    b.glyph:SetSize(glyph, glyph)
    return b
end

-- A diamond of four tiles, `spacing` between their facing sides; each glyph
-- just past its tile's outer point (never over a tile)
local function Cluster(size, keys, s)
    local c = { tiles = {}, size = size, keys = keys }
    local G = s.glyphSize
    for i = 1, 4 do c.tiles[i] = Tile(size, G, s.iconFit) end
    local t = c.tiles[1]
    -- (spaced by the border's edge, not the slot's: borders never overlap)
    c.spread = (t.side * BORDER * 0.94 + s.spacing) / ROOT2
    c.glyphAt = c.spread + t.width / 2 + G * 0.45 + 1
    c.reach = c.glyphAt + G / 2                 -- (centre to a glyph's far edge)
    -- (a class action in the upper outer corner, clear of the side glyphs)
    local cs = size * 0.8
    local cside, cwidth = cs * VISIBLE, cs * VISIBLE * ROOT2
    c.classAt = (c.spread / ROOT2 + (t.side + cside) * BORDER * 0.47 + s.spacing + G * 0.25) / ROOT2
    c.classSize, c.classWidth = cs, cwidth
    c.classTop = c.classAt + cwidth / 2 + G * 0.85  -- (with its prompt over it)
    -- (the corners: bumper plate upper outer, trigger lower outer, class action upper inner)
    c.plateH = G * 1.38
    c.plateW = select(1, AtlasSize(SHOULDER[1].bg, c.plateH))
    c.cornerAt = c.classAt
    c.plateTop = c.cornerAt + c.plateH / 2
    c.triggerBottom = c.cornerAt + G * 0.6
    c.outer = math.max(c.reach, c.cornerAt + c.plateW / 2 + G * 1.2, c.cornerAt + c.classWidth / 2)
    return c
end

local dpad, face
local classL, classR
local pips = {}
local triggers, bumpers = {}, {}
for i, sh in ipairs(SHOULDER) do
    local bp = CreateFrame("Frame", nil, holder)
    bp.info = sh
    bp.bg = bp:CreateTexture(nil, "BACKGROUND")
    bp.bg:SetPoint("CENTER")
    bp.icon = bp:CreateTexture(nil, "ARTWORK")
    bp.icon:SetPoint("CENTER")
    bp.lit = bp:CreateTexture(nil, "OVERLAY")
    bp.lit:SetPoint("CENTER")
    bp.lit:SetAlpha(0)
    bp.glyph = bp:CreateTexture(nil, "OVERLAY", nil, 2)
    bumpers[i] = bp
end
for i, key in ipairs({ "PADLTRIGGER", "PADRTRIGGER" }) do
    local tr = CreateFrame("Frame", nil, holder)
    tr.keyName = key
    tr.glow = tr:CreateTexture(nil, "BACKGROUND")
    tr.glow:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    tr.glow:SetPoint("CENTER")
    tr.glow:SetBlendMode("ADD")
    tr.glow:SetAlpha(0)
    tr.tex = tr:CreateTexture(nil, "ARTWORK")
    tr.tex:SetAllPoints()
    triggers[i] = tr
end
-- The page picker (LB + RB, then the D-pad): the game's page tracker
-- redrawn as small numbered diamonds over the bar, the D-pad's arrows either side
local pager = CreateFrame("Frame", nil, holder)
pager:SetPoint("CENTER", holder, "TOP", 0, -4)
pager:SetAlpha(0)
pager:SetFrameLevel(holder:GetFrameLevel() + 20)
pager.pages = {}
for i = 1, 4 do
    local pg = CreateFrame("Frame", nil, pager)
    pg.border = Ring(pg, 0)
    pg.bg = pg:CreateTexture(nil, "BACKGROUND", nil, 1)
    pg.bg:SetColorTexture(0.03, 0.03, 0.04, 0.9)
    pg.bg:SetPoint("CENTER")
    pg.bg:SetRotation(math.pi / 4)
    pg.lit = pg:CreateTexture(nil, "ARTWORK")
    pg.lit:SetTexture(IMF.WHITE)
    pg.lit:SetBlendMode("ADD")
    pg.lit:SetPoint("CENTER")
    pg.lit:SetRotation(math.pi / 4)
    pg.lit:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    pg.num = IMF.Text(pg, IMF.FONT, 14, "OUTLINE")
    pg.num:SetPoint("CENTER", 0, 1)
    pg.num:SetText(i == 4 and "+" or tostring(i))
    pager.pages[i] = pg
end
pager.left = pager:CreateTexture(nil, "OVERLAY")
pager.right = pager:CreateTexture(nil, "OVERLAY")

-- (what your pet's open menu is, over the bar)
local petTitle = IMF.Text(holder, IMF.FONT, 16, "OUTLINE")
petTitle:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
petTitle:Hide()

for i = 1, 4 do
    local p = holder:CreateTexture(nil, "ARTWORK")
    p:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    p:SetSize(6, 6)
    pips[i] = p
end

-- Builds (or rebuilds, the size changed) the tiles and places them: the
-- D-pad's diamond left of the middle, the face buttons' right, `gap` apart
local built
local function Build(s)
    local key = table.concat({ s.faceSize, s.dpadSize, s.gap, s.spacing, s.glyphSize, s.iconFit }, "|")
    if built == key then return end
    built = key
    for _, c in ipairs({ dpad, face }) do
        if c then for _, t in ipairs(c.tiles) do t:Hide() end end
    end
    if classL then classL:Hide() classR:Hide() end
    dpad, face = Cluster(s.dpadSize, DPAD_KEYS, s), Cluster(s.faceSize, FACE_KEYS, s)
    B.clusters = { dpad, face }
    classL, classR = Tile(dpad.classSize, s.glyphSize, s.iconFit), Tile(face.classSize, s.glyphSize, s.iconFit)
    -- (both diamonds share one centre line; room over it for the tallest part)
    local top = math.max(dpad.reach, face.reach, dpad.classTop, face.classTop, dpad.plateTop, face.plateTop)
    local bottom = math.max(dpad.reach, face.reach, dpad.triggerBottom, face.triggerBottom)
    local W = dpad.outer + dpad.reach + s.gap + face.reach + face.outer
    holder:SetSize(W, top + bottom + 4)
    local cy = -top - 2
    local function Place(c, cx)
        for i, t in ipairs(c.tiles) do
            local d = DIRS[i]
            t:ClearAllPoints()
            t:SetPoint("CENTER", holder, "TOP", cx + d[1] * c.spread, cy + d[2] * c.spread)
            -- (each glyph at its tile's outer point)
            t.glyph:ClearAllPoints()
            t.glyph:SetPoint("CENTER", t, "CENTER", d[1] * (c.glyphAt - c.spread), d[2] * (c.glyphAt - c.spread))
            t.keyName = c.keys[i]
            t.emptyArt = EmptyArt(c == dpad and "dpad" or "face", i)
            t:Show()
        end
        c.cx, c.cy = cx, cy
    end
    Place(dpad, -(s.gap / 2 + dpad.reach))
    Place(face, s.gap / 2 + face.reach)
    -- (the class actions in the diamonds' inner upper corners)
    classL:ClearAllPoints()
    classL:SetPoint("CENTER", holder, "TOP", dpad.cx + dpad.classAt, dpad.cy + dpad.classAt)
    classR:ClearAllPoints()
    classR:SetPoint("CENTER", holder, "TOP", face.cx - face.classAt, face.cy + face.classAt)
    classL.glyph:ClearAllPoints()
    classL.glyph:SetPoint("BOTTOM", classL, "TOP", 0, -4)
    classR.glyph:ClearAllPoints()
    classR.glyph:SetPoint("BOTTOM", classR, "TOP", 0, -4)
    classL.combo, classR.combo = { "LB", "LT" }, { "RB", "RT" }
    -- (the bumpers: the game's target plates in the outer upper corners,
    -- their glyph on the outside; the triggers in the outer lower corners)
    for i, bp in ipairs(bumpers) do
        local c = i == 1 and dpad or face
        local out = i == 1 and -1 or 1
        bp:ClearAllPoints()
        bp:SetPoint("CENTER", holder, "TOP", c.cx + out * c.cornerAt, c.cy + c.cornerAt)
        bp:SetSize(c.plateW, c.plateH)
        bp.bg:SetSize(c.plateW, c.plateH)
        bp.lit:SetSize(AtlasSize(bp.info.lit, c.plateH))
        bp.glyph:SetSize(s.glyphSize * 1.15, s.glyphSize * 1.15)
        bp.glyph:ClearAllPoints()
        bp.glyph:SetPoint(i == 1 and "RIGHT" or "LEFT", bp, i == 1 and "LEFT" or "RIGHT", -out * 2, 0)
        bp.iconH = c.plateH * 0.6
    end
    for i, tr in ipairs(triggers) do
        local c = i == 1 and dpad or face
        local out = i == 1 and -1 or 1
        tr:ClearAllPoints()
        tr:SetPoint("CENTER", holder, "TOP", c.cx + out * c.cornerAt, c.cy - c.cornerAt)
        tr:SetSize(s.glyphSize * 1.15, s.glyphSize * 1.15)
        tr.glow:SetSize(s.glyphSize * 2, s.glyphSize * 2)
    end
    -- (the page picker: diamonds the size of a glyph and a bit)
    local ps = s.glyphSize * 1.1
    local pside = ps / ROOT2
    for _, pg in ipairs(pager.pages) do
        pg:SetSize(ps, ps)
        pg.border:SetSize(pside * BORDER, pside * BORDER)
        pg.bg:SetSize(pside, pside)
        pg.lit:SetSize(pside * 0.86, pside * 0.86)
        IMF.SetFont(pg.num, IMF.FONT, math.floor(ps * 0.45 + 0.5), "OUTLINE")
    end
    pager.size = ps
    pager.left:SetSize(s.glyphSize * 0.8, s.glyphSize * 0.8)
    pager.right:SetSize(s.glyphSize * 0.8, s.glyphSize * 0.8)
    pager.layoutKey = nil
    -- (the pips: at the top of the middle, over where your cast rises)
    B.promptSize = math.floor(s.glyphSize * 0.8 + 0.5)
    for i, p in ipairs(pips) do
        p:ClearAllPoints()
        p:SetPoint("CENTER", holder, "TOP", (i - 2.5) * 12, -6)
    end
    for _, t in ipairs({ classL, classR }) do
        if t.prompt then t.prompt:Hide() end
        t.prompt = nil
    end
    B.glyphsDirty = true
end

---------------------------------------------------------------------------
-- Mirroring the game's buttons
---------------------------------------------------------------------------
local function Native(bar, i)
    local side = bar and (i <= 4 and bar.Left or bar.Right)
    return side and side["ActionButton" .. ((i - 1) % 4 + 1)]
end

local function Has(v) return Secret(v) or (v ~= nil and v ~= "") end

-- The unit a targeting button stands for (L1's party page: party1-4 on
-- the D-pad, you on A, your pet on X, your target's target on B; the game
-- draws their portraits, which can't be copied, only drawn again)
local function TargetUnit(native)
    -- (your pet's menu, L1 + L2: its portrait)
    if IMF.PetBar.IsMenu(native) then return "pet" end
    if not native.GetAttribute then return nil end
    local ok, kind, unit = pcall(function() return native:GetAttribute("type"), native:GetAttribute("unit") end)
    if not ok or kind ~= "target" or type(unit) ~= "string" or Secret(unit) then return nil end
    local okE, exists = pcall(UnitExists, unit)
    if okE and exists and not Secret(exists) then return unit end
end

-- What a button shows: has, texture, atlas, the game's icon (an action),
-- a unit (a portrait), the game's special icon (its crop: a raid marker
-- is one corner of a sheet of them)
local function Picture(native)
    if not (native and native:IsShown()) then return false end
    local special = native.SpecialActionIcon
    if type(special) == "table" and special.IsShown and special:IsShown() then
        local atlas = special.GetAtlas and special:GetAtlas()
        if Has(atlas) then return true, nil, atlas end
        local unit = TargetUnit(native)
        if unit then return true, nil, nil, nil, unit, special end
        local texture = special:GetTexture()
        if Has(texture) then return true, texture, nil, nil, nil, special end
    end
    local icon = native.icon
    if not (type(icon) == "table" and icon:IsShown()) then return false end
    local texture = icon:GetTexture()
    if Has(texture) then return true, texture, nil, icon end
    return false
end

-- The interact button (X by default): the same choice the game makes for
-- its own (Blizzard_GamepadActionBars, ResolveNonBindableInteract), redone
-- here because its picture can't be handed on: a unit's cursor (talk, loot,
-- the gear on objects), or your attack, i.e. your weapon. Reads only.
local function Try1(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, ...)
    if ok and not Secret(v) then return v end
end
local function CursorIcon(unit, name)
    local near = Try1(UnitIsInInteractRange, unit)
    return "Interface\\Cursor\\" .. (near and "" or "Unable") .. name
end
local function AttackIcon()
    local melee = _G.AUTO_ATTACK_SPELL_ID or 6603
    local ranged = _G.AUTO_RANGED_ATTACK_SPELL_ID or 75
    local id = melee
    if Try1(UnitClassBase, "player") == "HUNTER" and C_Spell and Try1(C_Spell.IsAutoRepeatSpell, ranged) then
        local cvar = C_CVar and C_CVar.GetCVarBool
        local auto = not (GetBuildOption and Try1(GetBuildOption, "CanChangeAutoRangedCombatSpell"))
            or (cvar and Try1(cvar, "autoRangedCombat"))
        if auto then id = ranged end
    end
    local get = (C_Spell and C_Spell.GetSpellTexture) or _G.GetSpellTexture
    return Try1(get, id)
end
local function InteractIcon(t)
    -- (X shoots the wand at this target: core Shoot.lua)
    if IMF.Shoot then
        local ok, tex, firing = pcall(IMF.Shoot.Icon)
        if ok and tex then
            t.icon:SetTexture(tex)
            t.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            t.shooting = firing
            return true
        end
    end
    t.shooting = nil
    local softExists = Try1(UnitExists, "softinteract") or Try1(UnitIsGameObject, "softinteract")
    local softNear = Try1(UnitIsInInteractRange, "softinteract")
    local target = Try1(UnitExists, "target")
    local cursorUnit, texture
    if C_PetInfo and Try1(C_PetInfo.IsPetOrderMoveToPending) then
        texture = _G.PET_MOVE_TO_TEXTURE
    elseif softExists and softNear and Try1(UnitHasLootInteraction, "softinteract") then
        texture = CursorIcon("softinteract", "LootAll")
    elseif softExists and softNear then
        cursorUnit, texture = "softinteract", CursorIcon("softinteract", "Interact")
    elseif target and Try1(UnitHasLootInteraction, "target") then
        texture = CursorIcon("target", "LootAll")
    elseif target and Try1(UnitIsInteractable, "target") then
        cursorUnit, texture = "target", CursorIcon("target", "Interact")
    else
        texture = AttackIcon()
    end
    t.icon:SetTexCoord(0, 1, 0, 1)
    if cursorUnit and SetUnitCursorTexture then
        local ok, drawn = pcall(SetUnitCursorTexture, t.icon, cursorUnit, nil, nil, false)
        if ok and drawn and not Secret(drawn) then return true end
    end
    if not texture then return false end
    t.icon:SetTexture(texture)
    if not tostring(texture):find("Cursor") then t.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
    return true
end

local function Cooldown(t, native)
    local action = native.action
    if not action or action == 0 then return nil end
    local start, duration
    if C_ActionBar and C_ActionBar.GetActionCooldown then
        local ok, info = pcall(C_ActionBar.GetActionCooldown, action)
        if ok and type(info) == "table" then start, duration = info.startTime, info.duration end
    elseif GetActionCooldown then
        local ok, s1, d1 = pcall(GetActionCooldown, action)
        if ok then start, duration = s1, d1 end
    end
    -- (a secret one: the game hides it in a fight; nothing shown)
    if not (Number(start) and Number(duration)) or duration <= GCD or start <= 0 then return nil end
    return start + duration - GetTime()
end

local function Short(left)
    if left >= 3600 then return ("%dh"):format(math.ceil(left / 3600)) end
    if left >= 60 then return ("%dm"):format(math.ceil(left / 60)) end
    if left >= 10 then return ("%d"):format(math.ceil(left)) end
    return ("%.1f"):format(left)
end

local function Flag(fn, ...)
    if not fn then return false end
    local ok, v = pcall(fn, ...)
    return ok and not Secret(v) and v and true or false
end

-- A portrait drawn again only when the unit (or who it is) changes, or
-- every few seconds (a portrait is a small render, not a texture)
local function Portrait(t, unit)
    local okG, guid = pcall(UnitGUID, unit)
    local who = unit .. "|" .. ((okG and type(guid) == "string" and not Secret(guid)) and guid or "?")
    local now = GetTime()
    if t.portrait == who and now - (t.portraitAt or 0) < 3 then return end
    t.portrait, t.portraitAt = who, now
    t.icon:SetTexCoord(0, 1, 0, 1)
    if not (SetPortraitTexture and pcall(SetPortraitTexture, t.icon, unit)) then t.icon:SetTexture(nil) end
end

-- The icon's crop: the game's own where it set one (a raid marker, one
-- corner of the sheet), else an icon's border trimmed
local function Crop(tex, special)
    if special and special.GetTexCoord then
        local ok, a, b, c, d, e, f, g, h = pcall(special.GetTexCoord, special)
        if ok and Number(a) and Number(h) and not (a == 0 and b == 0 and c == 0 and d == 1 and e == 1 and f == 0
            and g == 1 and h == 1) then
            tex:SetTexCoord(a, b, c, d, e, f, g, h)
            return
        end
    end
    tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
end

-- A pet bar slot's state on a tile (PetBar.lua's P.Slot): its colour, its
-- cooldown, "auto" while it casts by itself, lit while it's on
local function PetState(t, look)
    t.icon:SetDesaturated(not look.usable)
    if not look.usable then t.icon:SetVertexColor(0.45, 0.45, 0.45)
    elseif look.far then t.icon:SetVertexColor(1, 0.35, 0.35)
    else t.icon:SetVertexColor(1, 1, 1) end
    t.timer:SetText("")
    if not (B.previewUntil and GetTime() < B.previewUntil) then
        pcall(t.cd.SetHideCountdownNumbers, t.cd, not IMF.DB("bar").cooldownText)
        local start, duration = look.start, look.duration
        -- (a secret one the game's own widget may still draw)
        if Secret(start) or Secret(duration) or (Number(start) and Number(duration) and start > 0 and duration > GCD) then
            pcall(t.cd.SetCooldown, t.cd, start, duration)
        else
            t.cd:Clear()
        end
    end
    t.count:SetText(look.auto and "auto" or "")
    t.lit:SetAlpha(look.active and 0.35 or 0)
end

local function Mirror(t, native, interact)
    if interact and native and native:IsShown() and InteractIcon(t) then
        if t.empty then t.empty:SetAlpha(0) end
        t:SetAlpha(1)
        t.portrait = nil
        t.icon:SetVertexColor(1, 1, 1)
        t.icon:SetDesaturated(false)
        t.timer:SetText("")
        t.count:SetText("")
        -- (lit while you auto-attack, as the game flashes its own)
        local checked = native.CheckedTexture
        local on = t.shooting or (type(checked) == "table" and checked.IsShown and checked:IsShown())
        t.lit:SetAlpha(on and 0.35 or 0)
        return
    end
    local has, texture, atlas, icon, unit, special = Picture(native)
    if t.empty then t.empty:SetAlpha(has and 0 or 0.7) end
    -- (a button the game turned off: dimmed as the game dims it, e.g. an
    -- empty party seat, no pet, no target to mark)
    local okA, alpha = pcall(function() return native and native:GetAlpha() end)
    t:SetAlpha((okA and Number(alpha) and alpha < 0.9) and 0.35 or 1)
    if not unit then t.portrait = nil end
    if not has then
        t.icon:SetTexture(nil)
        if t.cd then t.cd:Clear() end
        t.count:SetText("")
        t.timer:SetText("")
        t.lit:SetAlpha(0)
        return
    end
    if atlas then
        t.icon:SetAtlas(atlas)
    elseif unit then
        Portrait(t, unit)
    else
        t.icon:SetTexture(texture)
        Crop(t.icon, special)
    end
    -- its colour: the game's (unusable), red out of range, dark cooling down
    if icon then
        local ok, r, g, b = pcall(icon.GetVertexColor, icon)
        if ok and Number(r) then t.icon:SetVertexColor(r, g, b) else t.icon:SetVertexColor(1, 1, 1) end
        local okd, desat = pcall(icon.IsDesaturated, icon)
        t.icon:SetDesaturated(okd and desat == true)
    else
        t.icon:SetVertexColor(1, 1, 1)
        t.icon:SetDesaturated(false)
    end
    -- (a slot of the pet bar: the pet's own state, not the action bar's)
    local petSlot = IMF.PetBar.SlotOf(native)
    local look = petSlot and IMF.PetBar.Slot(petSlot)
    if look then PetState(t, look) return end
    -- (0: the class actions, L1 + L2 and R1 + R2, which stand for no action;
    -- asked about it, the game says "not usable" and they went grey)
    local action = native.action
    if action == 0 then action = nil end
    if action then
        -- not usable: grey; short of mana / energy: blue; out of range: red
        local isUsable = C_ActionBar and C_ActionBar.IsUsableAction or IsUsableAction
        local okU, usable, noPower = pcall(isUsable, action)
        if okU and not Secret(usable) and not Secret(noPower) then
            if noPower then t.icon:SetVertexColor(0.45, 0.55, 1) t.icon:SetDesaturated(false)
            elseif usable == false then t.icon:SetVertexColor(0.45, 0.45, 0.45) t.icon:SetDesaturated(true)
            else t.icon:SetVertexColor(1, 1, 1) t.icon:SetDesaturated(false) end
        end
        local inRange = C_ActionBar and C_ActionBar.IsActionInRange or IsActionInRange
        local ok, v = pcall(inRange, action)
        if ok and not Secret(v) and v == false then t.icon:SetVertexColor(1, 0.35, 0.35) end
    end
    -- the sweep (and its seconds), from the game's duration object; left
    -- alone while /imf test cooldown shows one
    local shown = false
    local previewing = B.previewUntil and GetTime() < B.previewUntil
    if not previewing then
    if action and C_ActionBar and C_ActionBar.GetActionCooldownDuration and t.cd.SetCooldownFromDurationObject then
        local okD, d = pcall(C_ActionBar.GetActionCooldownDuration, action, true)
        if okD and d then
            shown = pcall(t.cd.SetCooldownFromDurationObject, t.cd, d, true)
        end
    end
    pcall(t.cd.SetHideCountdownNumbers, t.cd, not IMF.DB("bar").cooldownText)
    if shown then
        t.timer:SetText("")
    else
        -- (an older client: the numbers, when the game lets us read them)
        local left = Cooldown(t, native)
        if left and left > 0 then
            t.icon:SetVertexColor(0.4, 0.4, 0.4)
            t.timer:SetText(IMF.DB("bar").cooldownText and Short(left) or "")
        else
            t.timer:SetText("")
            if not action then t.cd:Clear() end
        end
    end
    end
    -- the count (charges, stacks of an item)
    local c = native.Count
    local okc, text = pcall(function() return c and c:IsShown() and c:GetText() end)
    if okc and type(text) == "string" and not Secret(text) then t.count:SetText(text) else t.count:SetText("") end
    -- lit while active or toggled on
    local on = action and (Flag(IsCurrentAction, action) or Flag(IsAutoRepeatAction, action))
        or (unit == "pet" and IMF.PetBar.IsMenu(native) and IMF.PetBar.Attacking())
    t.lit:SetAlpha(on and 0.35 or 0)
end

-- A place of your pet's open menu (PetBar.lua): its icon, lit while it's on
-- or the right stick points at it; an empty place dim
local function MirrorPet(t, look, picked)
    t.portrait, t.shooting = nil, nil
    if t.empty then t.empty:SetAlpha(look and 0 or 0.7) end
    t:SetAlpha(look and 1 or 0.35)
    if not look then
        t.icon:SetTexture(nil)
        t.cd:Clear()
        t.count:SetText("")
        t.timer:SetText("")
        t.lit:SetAlpha(0)
        return
    end
    Try(t.icon.SetTexture, t.icon, look.icon)
    t.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    PetState(t, look)
    if picked then t.lit:SetAlpha(0.6) end
end

B.Picture, B.Mirror, B.MirrorPet = Picture, Mirror, MirrorPet   -- (for the tests)

-- Pressed: the tile dips while its button is held (only watched)
-- Pressed: the tile shrinks or grows (or neither), and its border lights
local PRESS_SCALE = { shrink = 0.88, grow = 1.14, none = 1 }
local function Pressed(t, s)
    local down = IsKeyDown and t.keyName and IsKeyDown(t.keyName) and true or false
    local goal = down and (PRESS_SCALE[s.pressAnim] or 0.88) or 1
    t.scale = (t.scale or 1) + (goal - (t.scale or 1)) * 0.5
    if math.abs(t.scale - goal) < 0.005 then t.scale = goal end
    t:SetScale(math.max(0.5, t.scale))
    -- (a grown tile over its neighbours while it's down)
    if t.raised ~= down then
        t.raised = down
        t:SetFrameLevel(holder:GetFrameLevel() + (down and 5 or 1))
    end
    local glow = (down and s.pressGlow) and 1 or 0
    t.glowA = (t.glowA or 0) + (glow - (t.glowA or 0)) * 0.45
    if t.glowA < 0.01 then t.glowA = 0 end
    t.press:SetAlpha(t.glowA)
    if t.glowA > 0 then t.press:SetVertexColor(IMF.Color(s.pressColor, "gold")) end
end

local function Glyphs()
    local show = IMF.DB("bar").glyphs
    for _, c in ipairs({ dpad, face }) do
        for _, t in ipairs(c.tiles) do
            local atlas = show and IMF.Glyphs.Atlas(t.keyName)
            if atlas then t.glyph:SetAtlas(atlas) else t.glyph:SetTexture(nil) end
            t.empty:SetTexture(nil)
            if IMF.DB("bar").emptyGlyphs then
                if t.emptyArt and pcall(t.empty.SetAtlas, t.empty, t.emptyArt) and t.empty:GetAtlas() then
                    t.empty:SetDesaturated(false)
                    t.empty:SetVertexColor(1, 1, 1)
                else
                    -- (that art missing from this client: our glyph, faint)
                    local g = IMF.Glyphs.Atlas(t.keyName)
                    if g then t.empty:SetAtlas(g) end
                    t.empty:SetDesaturated(true)
                    t.empty:SetVertexColor(0.8, 0.8, 0.8)
                end
            end
        end
    end
    for i, bp in ipairs(bumpers) do
        local on = IMF.DB("bar").bumpers
        bp:SetShown(on and true or false)
        if on then
            pcall(bp.bg.SetAtlas, bp.bg, bp.info.bg)
            pcall(bp.lit.SetAtlas, bp.lit, bp.info.lit)
            local g = show and IMF.Glyphs.Atlas(i == 1 and "LB" or "RB")
            if g then bp.glyph:SetAtlas(g) else bp.glyph:SetTexture(nil) end
            bp.iconAtlas = nil
        end
    end
    for _, tr in ipairs(triggers) do
        local atlas = IMF.DB("bar").triggers and IMF.Glyphs.Atlas(tr.keyName)
        if atlas then tr.tex:SetAtlas(atlas) tr:Show() else tr.tex:SetTexture(nil) tr:Hide() end
    end
    local l, r = IMF.Glyphs.Atlas("PADDLEFT"), IMF.Glyphs.Atlas("PADDRIGHT")
    if l then pager.left:SetAtlas(l) else pager.left:SetTexture(nil) end
    if r then pager.right:SetAtlas(r) else pager.right:SetTexture(nil) end
    -- (the class actions: their two buttons as one prompt)
    for _, t in ipairs({ classL, classR }) do
        local a, b = IMF.Glyphs.Atlas(t.combo[1]), IMF.Glyphs.Atlas(t.combo[2])
        t.glyph:SetTexture(nil)
        if show and a and b then
            if not t.prompt then
                t.prompt = IMF.Text(t, IMF.FONT_PLAIN, 10, "OUTLINE")
                t.prompt:SetPoint("BOTTOM", t, "TOP", 0, 1)
            end
            local n = B.promptSize or 22
            t.prompt:SetText(("|A:%s:%d:%d|a|A:%s:%d:%d|a"):format(a, n, n, b, n, n))
            t.prompt:Show()
        elseif t.prompt then
            t.prompt:SetText("")
        end
    end
    B.glyphsDirty = false
end

-- The pips: the action bar pages, the current one gold, a page with
-- nothing on it dim (the game's own page tracker read, not touched)
local PAGE_ACTIVE, PAGE_EMPTY_OK, PAGE_DISABLED = 1, 2, 3
local function PageStates(pu)
    local tr = type(pu.PageTracker) == "table" and pu.PageTracker or nil
    local cur = tr and (tr.tempCurrentPage or tr.currentPage)
    if type(cur) ~= "number" then cur = nil end
    local slots = tr and type(tr.slots) == "table" and tr.slots or nil
    local list = {}
    for i = 1, 4 do
        local slot = slots and type(slots[i]) == "table" and slots[i] or nil
        local shown
        if slot and type(slot.IsShown) == "function" then shown = slot:IsShown() else shown = i <= 3 end
        if i <= 3 and not slot then shown = true end
        if shown then
            local st = slot and type(slot.currentState) == "number" and slot.currentState or nil
            if i == cur then st = PAGE_ACTIVE
            elseif st == PAGE_ACTIVE then st = PAGE_EMPTY_OK end
            list[#list + 1] = { i = i, state = st or (i == (cur or 1) and PAGE_ACTIVE or PAGE_EMPTY_OK) }
        end
    end
    return list, tr
end

local function Pips(pu)
    local list, tr = PageStates(pu)
    -- (the picker eases in while LB + RB is held, the game's shortcuts bar up,
    -- whose D-pad left and right turn the pages; or the game's page tracker shown)
    local sc = type(pu.actionBars) == "table" and pu.actionBars.shortcutsBar
    if type(sc) ~= "table" then sc = nil end
    local picking = (sc ~= nil and (pu.activeBar == sc or (sc.IsVisible and sc:IsVisible())))
        or (tr and type(tr.IsShown) == "function" and tr:IsShown()) or false
    local goal = picking and 1 or 0
    pager.alpha = (pager.alpha or 0) + (goal - (pager.alpha or 0)) * 0.35
    if math.abs(pager.alpha - goal) < 0.02 then pager.alpha = goal end
    pager:SetAlpha(pager.alpha)
    local key = #list
    for _, e in ipairs(list) do key = key .. e.i .. e.state end
    if pager.layoutKey ~= key then
        pager.layoutKey = key
        local ps = pager.size or 34
        local step = ps * 1.42    -- (the turned border reaches ~1.4 of the diamond: just clear)
        local w = step * #list
        pager:SetSize(w + ps * 2, ps)
        for _, pg in ipairs(pager.pages) do pg:Hide() end
        for n, e in ipairs(list) do
            local pg = pager.pages[e.i]
            pg:ClearAllPoints()
            pg:SetPoint("CENTER", pager, "CENTER", (n - (#list + 1) / 2) * step, 0)
            pg:Show()
            local active, disabled = e.state == PAGE_ACTIVE, e.state == PAGE_DISABLED
            pg.lit:SetAlpha(active and 0.45 or 0)
            pg.num:SetTextColor(active and 1 or (disabled and 0.45 or 0.85), active and 0.9 or (disabled and 0.45 or 0.85),
                active and 0.6 or (disabled and 0.45 or 0.85))
            pg:SetAlpha(disabled and 0.55 or 1)
            pg:SetScale(active and 1.12 or 1)
        end
        pager.left:ClearAllPoints()
        pager.left:SetPoint("RIGHT", pager, "CENTER", -(w / 2) - 4, 0)
        pager.right:ClearAllPoints()
        pager.right:SetPoint("LEFT", pager, "CENTER", (w / 2) + 4, 0)
    end
    -- (the pips, while not picking: one per page; shown when the page
    -- changes, then faded out after a few seconds, so the character shows)
    local bs = IMF.DB("bar")
    local pipKey = ""
    for _, e in ipairs(list) do pipKey = pipKey .. e.i .. e.state end
    if pager.pipKey ~= pipKey or picking then
        pager.pipKey = pipKey
        pager.pipsAt = GetTime()
    end
    local fade = 1
    if bs.pipsFade then
        local since = GetTime() - (pager.pipsAt or 0) - (bs.pipsHold or 3)
        fade = since <= 0 and 1 or math.max(0, 1 - since / 0.6)
    end
    for n, p in ipairs(pips) do
        local e = list[n]
        if e and not picking and fade > 0 then
            local on, off = e.state == PAGE_ACTIVE, e.state == PAGE_DISABLED
            p:Show()
            -- (a texture's vertex alpha and SetAlpha are the same value: the
            -- fade goes into the colour, or the colour would undo it)
            local a = (on and 1 or (off and 0.3 or 0.75)) * fade
            p:SetVertexColor(on and GOLD[1] or 0.6, on and GOLD[2] or 0.6, on and GOLD[3] or 0.6, a)
            p:SetAlpha(a)
            p:SetSize(on and 8 or 6, on and 8 or 6)
            p:ClearAllPoints()
            p:SetPoint("CENTER", holder, "TOP", (n - (#list + 1) / 2) * 12, -6)
        else
            p:Hide()
        end
    end
end

---------------------------------------------------------------------------
-- The game's crosses at 0 while ours shows
---------------------------------------------------------------------------
local function NativeParts(pu)
    return { pu.TopCenteredAnchor, pu.LeftCenteredAnchor, pu.RightCenteredAnchor, pu.BottomCenteredAnchor,
        pu.PageTracker, pu.LeftShoulderBackground, pu.RightShoulderBackground, pu.LeftShoulderIcon,
        pu.RightShoulderIcon, pu.LeftShoulderHighlight, pu.RightShoulderHighlight, pu.LeftClassAction,
        pu.RightClassAction, pu.LeftInputPrompt, pu.RightInputPrompt }
end

local faded = false
local function FadeGame(pu, on)
    if faded == on then return end
    faded = on
    if not pu then return end
    for _, part in ipairs(NativeParts(pu)) do IMF.Fade(part, on) end
end

local function EditMode()
    return EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive
        and EditModeManagerFrame:IsEditModeActive() or false
end

-- Docked over the player frame (it follows it), or where you've put it
local placedKey
local function Place(s)
    local player = _G.ImmersedForeverPlayer
    local docked = s.dock and IMF.DB("player").enabled and player and player:IsShown()
    local key = table.concat({ tostring(docked), s.x, s.y, s.scale, s.dockGap }, "|")
    if placedKey == key then return end
    placedKey = key
    if docked then
        holder:SetScale(math.max(0.3, math.min(3, s.scale or 1)))
        holder:ClearAllPoints()
        holder:SetPoint("BOTTOM", player, "TOP", 0, s.dockGap / holder:GetScale())
    else
        IMF.Place(holder, "bar")
    end
    B.docked = docked and true or false
end

-- The buttons a spell of yours is under (glyph keys: "LT", "PAD1"), the first
-- found from the main set to L2 + R2's, on the page up now; nil when it's on none.
-- match(spellID): is it the one
local SPOTS = { { "topBar" }, { "leftBar", "LT" }, { "rightBar", "RT" }, { "bottomBar", "LT", "RT" } }
function B.ButtonOf(match)
    local pu = PageUnit()
    local bars = pu and pu.actionBars
    if type(bars) ~= "table" then return nil end
    for _, spot in ipairs(SPOTS) do
        for i = 1, 8 do
            local native = Native(bars[spot[1]], i)
            local action = native and native.action
            if Number(action) then
                local ok, kind, id = pcall(GetActionInfo, action)
                if ok and kind == "spell" and Number(id) and match(id) then
                    local keys = { spot[2], spot[3] }
                    keys[#keys + 1] = i <= 4 and DPAD_KEYS[i] or FACE_KEYS[i - 4]
                    return keys
                end
            end
        end
    end
end

---------------------------------------------------------------------------
-- The other sets, small, over the bar (an option): what L2, L2 + R2 and R2
-- hold, as the game's own bar shows them round its main set; the one up lit
---------------------------------------------------------------------------
local previews = CreateFrame("Frame", nil, holder)
previews:SetPoint("BOTTOM", holder, "TOP", 0, 4)
previews:SetSize(1, 1)
previews:Hide()
local SETS = { { key = "leftBar", tag = { "LT" } }, { key = "bottomBar", tag = { "LT", "RT" } },
    { key = "rightBar", tag = { "RT" } } }
local panels = {}
for n, set in ipairs(SETS) do
    local p = CreateFrame("Frame", nil, previews)
    p.set = set
    p.tiles = {}
    for i = 1, 8 do p.tiles[i] = IMF.BannerDiamond(p, 12) end
    p.tags = {}
    for j = 1, #set.tag do p.tags[j] = p:CreateTexture(nil, "OVERLAY") end
    p.plus = IMF.Text(p, IMF.FONT_PLAIN, 11, "OUTLINE")
    p.plus:SetText(#set.tag > 1 and "+" or "")
    panels[n] = p
end
B.previewHeight = 0

local function LayoutPreviews(s)
    local m = s.previewSize or 12
    local spread = m * 0.78
    local cw = 2 * spread + m           -- (a little diamond of four, point to point)
    local pw = cw * 2 + m * 0.7         -- (the D-pad's and the face buttons' side by side)
    local gap = m * 1.6
    local tagH = m * 1.1
    local total = pw * 3 + gap * 2
    previews:SetSize(total, cw + tagH + 4)
    for n, p in ipairs(panels) do
        p:ClearAllPoints()
        p:SetSize(pw, cw + tagH + 4)
        p:SetPoint("BOTTOMLEFT", previews, "BOTTOMLEFT", (n - 1) * (pw + gap), 0)
        for i, t in ipairs(p.tiles) do
            t:Resize(m)
            local d = DIRS[(i - 1) % 4 + 1]
            local cx = (i <= 4) and (cw / 2) or (pw - cw / 2)
            t:ClearAllPoints()
            t:SetPoint("CENTER", p, "BOTTOMLEFT", cx + d[1] * spread, cw / 2 + d[2] * spread)
        end
        local tw = #p.tags * tagH + (#p.tags > 1 and tagH * 0.6 or 0)
        for j, tg in ipairs(p.tags) do
            tg:SetSize(tagH, tagH)
            tg:ClearAllPoints()
            tg:SetPoint("BOTTOMLEFT", p, "BOTTOM", -tw / 2 + (j - 1) * tagH * 1.6, cw + 3)
            local atlas = IMF.Glyphs.Atlas(p.set.tag[j])
            if atlas then tg:SetAtlas(atlas) else tg:SetTexture(nil) end
        end
        p.plus:ClearAllPoints()
        p.plus:SetPoint("CENTER", p, "BOTTOM", 0, cw + 3 + tagH / 2)
    end
    B.previewHeight = cw + tagH + 8
end

local function FillPreviews(pu, s)
    local barsT = pu.actionBars or {}
    for _, p in ipairs(panels) do
        local bar = barsT[p.set.key]
        local up = bar ~= nil and pu.activeBar == bar
        p:SetAlpha(up and 1 or 0.7)
        for i, t in ipairs(p.tiles) do
            local has, texture, atlas, _, unit, special = Picture(Native(bar, i))
            t.icon:SetTexture(nil)
            if has and atlas then pcall(t.icon.SetAtlas, t.icon, atlas)
            elseif has and unit then
                t.icon:SetTexCoord(0, 1, 0, 1)
                if SetPortraitTexture then pcall(SetPortraitTexture, t.icon, unit) end
            elseif has then IMF.Try(t.icon.SetTexture, t.icon, texture) Crop(t.icon, special) end
            t.glow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
            t.glow:SetAlpha(up and 0.25 or 0)
        end
    end
end

---------------------------------------------------------------------------
-- Faded while idle (an option): no D-pad, face, bumper or trigger press for
-- a while and the bar eases down to see more of the world; the next press
-- brings it straight back
---------------------------------------------------------------------------
local WATCHED = { "PADLSHOULDER", "PADRSHOULDER", "PADLTRIGGER", "PADRTRIGGER" }
for _, k in ipairs(DPAD_KEYS) do WATCHED[#WATCHED + 1] = k end
for _, k in ipairs(FACE_KEYS) do WATCHED[#WATCHED + 1] = k end
local FADE_OUT, FADE_IN = 0.8, 0.12   -- (seconds from full to faded, and back)

local function AnyPressed()
    return IMF.PadPressed(WATCHED)
end

B.alpha, B.lastPress = 1, 0
-- The bar's alpha this frame: full while pressed and for `idleDelay`
-- seconds after, then eased to `idleAlpha`
function B.IdleAlpha(s, elapsed, pressed)
    local now = GetTime()
    local goal = 1
    if s.idleFade and not IMF.unlocked then
        -- (in a fight it stays up, an option: as if pressed all along)
        if pressed or (s.idleCombat and IMF.InCombat()) then B.lastPress = now end
        if now - B.lastPress >= (s.idleDelay or 8) then
            goal = math.max(0, math.min(1, s.idleAlpha or 0.35))
        end
    end
    local a = B.alpha
    if goal < a then a = math.max(goal, a - (elapsed or 0) * (1 - goal) / FADE_OUT)
    elseif goal > a then a = math.min(goal, a + (elapsed or 0) / FADE_IN) end
    B.alpha = a
    return a
end

-- Full again (and the wait restarted): the bar just came up, or a setting changed
function B.Wake()
    B.alpha, B.lastPress = 1, GetTime()
end

---------------------------------------------------------------------------
-- The watch: a few dozen times a second
---------------------------------------------------------------------------
local guard = IMF.Guard("The gamepad bar")
local since = 0
local function Tick(elapsed)
    local s = IMF.DB("bar")
    local pu, main = PageUnit()
    local on = s.enabled and pu ~= nil and main:IsVisible() and not EditMode()
    FadeGame(pu, (on and s.hideGame) and true or false)
    if pu then IMF.PetBar.FadeWheels(pu, faded) end
    if not on then
        holder:SetAlpha(0)
        B.shown = false
        return
    end
    if not B.shown then B.shown = true B.Wake() end
    local petPage, petPicked = IMF.PetBar.Open()
    holder:SetAlpha(B.IdleAlpha(s, elapsed, s.idleFade and (petPage ~= nil or AnyPressed())))
    Build(s)
    Place(s)
    if B.glyphsDirty then Glyphs() end
    for _, c in ipairs({ dpad, face }) do
        for _, t in ipairs(c.tiles) do Pressed(t, s) end
    end
    since = since + elapsed
    if since < STEP then return end
    since = 0
    local bar = pu.activeBar
    local top = pu.actionBars and pu.actionBars.topBar
    local interactBtn = top and top.Right and top.Right.ActionButton1
    for i = 1, 8 do
        local c = i <= 4 and dpad or face
        local t = c.tiles[(i - 1) % 4 + 1]
        local native = Native(bar, i)
        if petPage then
            local look, slot = IMF.PetBar.Look(petPage, i)
            MirrorPet(t, look, slot ~= nil and slot == petPicked)
        elseif native then Mirror(t, native, native == interactBtn) else Mirror(t, nil) end
    end
    if B.petPage ~= petPage then
        B.petPage = petPage
        petTitle:SetShown(petPage ~= nil)
        if petPage then
            petTitle:SetText(petPage.title)
            petTitle:ClearAllPoints()
            petTitle:SetPoint("BOTTOM", holder, "TOP", 0, 4 + (B.previewHeight or 0))
        end
    end
    if previews:IsShown() then FillPreviews(pu, s) end
    for _, pair in ipairs({ { classL, pu.LeftClassAction }, { classR, pu.RightClassAction } }) do
        local t, native = pair[1], pair[2]
        local shown = native ~= nil and native:IsShown() and s.classActions
        t:SetShown(shown and true or false)
        if shown then Mirror(t, native) end
    end
    Pips(pu)
    -- (a bumper: the game's own icon on its plate, lit while the game lights it or it's held)
    for _, bp in ipairs(bumpers) do
        if bp:IsShown() then
            local nativeIcon = pu[bp.info.native .. "Icon"]
            local atlas = type(nativeIcon) == "table" and nativeIcon.GetAtlas and nativeIcon:GetAtlas()
            if not Has(atlas) or Secret(atlas) then atlas = bp.info.icon end
            if atlas ~= bp.iconAtlas then
                bp.iconAtlas = atlas
                if pcall(bp.icon.SetAtlas, bp.icon, atlas) then bp.icon:SetSize(AtlasSize(atlas, bp.iconH or 24)) end
            end
            local nativeLit = pu[bp.info.native .. "Highlight"]
            local on = (type(nativeLit) == "table" and nativeLit.IsShown and nativeLit:IsShown())
                or (IsKeyDown and IsKeyDown(bp.info.key))
            bp.lit:SetAlpha(on and 1 or 0)
            bp:SetAlpha(on and 1 or 0.8)
        end
    end
    -- (a trigger lit: held, or its set up: L2 the left bar, R2 the right, both the bottom)
    local bars = pu.actionBars or {}
    local up = { bar ~= nil and (bar == bars.leftBar or bar == bars.bottomBar),
                 bar ~= nil and (bar == bars.rightBar or bar == bars.bottomBar) }
    for i, tr in ipairs(triggers) do
        local on = up[i] or (IsKeyDown and IsKeyDown(tr.keyName))
        tr:SetAlpha(on and 1 or 0.5)
        tr.tex:SetDesaturated(not on)
        tr.glow:SetAlpha(on and 0.35 or 0)
        tr.glow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    end
end

holder:SetScript("OnUpdate", function(_, elapsed) guard(Tick, elapsed) end)

function B.Apply()
    local s = IMF.DB("bar")
    built, placedKey = nil, nil
    B.glyphsDirty = true
    B.Wake()
    local show = s.enabled and s.previews and true or false
    previews:SetShown(show)
    if show then LayoutPreviews(s) else B.previewHeight = 0 end
    holder:SetShown(s.enabled and true or false)
    if not s.enabled then
        local pu = PageUnit()
        FadeGame(pu, false)
    end
end

IMF.Glyphs.OnChange(function() B.glyphsDirty = true end)
