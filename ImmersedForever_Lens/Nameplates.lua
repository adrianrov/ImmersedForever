-- Nameplates with two looks.
-- * The tag (walking around, friends): the level, the name and what there is
--   to do with it, on a small dark backing.
-- * The plate (in a fight, on what you can attack; your target at any time):
--   the name over a health bar with the percent and level on it, and the cast
--   bar under it, on one dark panel. Your target's is bigger, in a white
--   frame between two arrows, with your debuffs over it.
-- Made to be read on the Deck: words on the panel, never under 15 of
-- the screen's own pixels however far the enemy, and nothing told by colour
-- alone ("!" on what attacks you, a shield on a cast you can't stop, a white
-- line where the health ends).
-- It stands on the game's plate's bottom edge, over the head, and only grows
-- up from there; the cast bar's room is kept, so the health never jumps.
-- Each plate is a frame of ours anchored to the game's plate (only as an
-- anchor: the plate itself is never measured or changed); the game's own look
-- of it is drawn at alpha 0 (IMF.Fade). Health and casts can be secret: they
-- go to the bars as they are, never compared. Auras come from the game's own
-- aura container, which the game fills itself, so it works in a fight too.
-- Built on Improved Forever's Immersion nameplates (MIT, markgravity).
local IMF = ImmersedForever
local Try, Flag, Secret = IMF.Try, IMF.Flag, IMF.Secret
-- (Plate.lua loads after this file: looked up when it's used)
local Plate = setmetatable({}, { __index = function(_, k) return IMF.UnitPlate[k] end })

local N = IMF.Module("Nameplates")

local GOLD = { 1, 0.82, 0.45 }
local TITLE_COLOR = { 0.85, 0.82, 0.7 }
local DARK = { 0.02, 0.02, 0.03 }
local TRACK = { 0.04, 0.04, 0.04, 1 }
-- (sizes at scale 1, where a unit is never less than a pixel: N.Floor)
local PAD, NAME_ROW, HEALTH_H, CAST_H, GAP = 4, 24, 18, 18, 3
local NAME_SIZE, WORD_SIZE = 18, 15
local BODY_H = PAD + NAME_ROW + HEALTH_H + PAD
local CAST_ROOM = GAP + CAST_H
local RIM = 2                  -- the target's frame
local ICON = 20
local OTHER_ALPHA = 0.9
local FADE_SPEED = 8
local STEP = 0.1
local CAST_HOLD = 0.6
local DEBUFF_SIZE, DEBUFF_MAX = 26, 6
local CROWD_SIZE, CROWD_MAX = 32, 2
local ARROW = "Interface\\AddOns\\ImmersedForever_Lens\\Media\\Arrow"
local ON_YOU = "Interface\\AddOns\\ImmersedForever_Lens\\Media\\OnYou"
-- Bars dark enough for white words on them. "safe" keeps apart for red- and
-- green-blind players (from Okabe and Ito's set).
local PALETTES = {
    standard = { hostile = { 0.78, 0.12, 0.12 }, neutral = { 0.52, 0.42, 0.04 }, friendly = { 0.1, 0.5, 0.15 },
        cast = { 0.66, 0.4, 0 }, channel = { 0.1, 0.5, 0.2 }, interrupted = { 0.78, 0.12, 0.12 } },
    safe = { hostile = { 0.75, 0.33, 0 }, neutral = { 0.6, 0.35, 0.5 }, friendly = { 0, 0.45, 0.33 },
        cast = { 0, 0.42, 0.68 }, channel = { 0, 0.42, 0.68 }, interrupted = { 0.75, 0.33, 0 } },
}
N.PALETTES = PALETTES
local GREY = { 0.42, 0.42, 0.42 }
-- The game's own colours for what a unit is to you, for its name (lightened
-- until they read: Plate.Readable)
local SIDES = {
    standard = { friendly = { 0, 1, 0 }, neutral = { 1, 1, 0 }, hostile = { 1, 0, 0 } },
    safe = { friendly = { 0, 0.62, 0.45 }, neutral = { 0.95, 0.9, 0.25 }, hostile = { 0.84, 0.37, 0 } },
}
local function Palette() return PALETTES[IMF.DB("plates").palette] or PALETTES.standard end

local function Same(other)
    return function(unit) return UnitIsUnit(unit, other) end
end
local IsTarget, IsSoft, IsNext = Same("target"), Same("softinteract"), Same("softenemy")

local function CanAttack(unit)
    return Flag(function(u) return UnitCanAttack("player", u) end, unit)
end

local function Teammate(unit)
    return Flag(function(u) return UnitInParty(u) == true or (UnitInRaid(u) or nil) ~= nil end, unit)
end

---------------------------------------------------------------------------
-- Building a plate
---------------------------------------------------------------------------
local pool = {}

local function Bar(parent)
    local b = CreateFrame("StatusBar", nil, parent)
    b:SetStatusBarTexture(IMF.WHITE)
    b:SetMinMaxValues(0, 1)
    b:SetValue(1)
    b.track = b:CreateTexture(nil, "BACKGROUND")
    b.track:SetAllPoints()
    b.track:SetColorTexture(TRACK[1], TRACK[2], TRACK[3], TRACK[4])
    return b
end

-- (a white line where a bar's fill ends, wherever that is: the bar can be
-- told from what's missing without its colour)
local function EndLine(b, side)
    b.line = b.line or b:CreateTexture(nil, "ARTWORK", nil, 2)
    b.line:SetColorTexture(1, 1, 1, 0.95)
    b.line:SetWidth(2)
    b.line:ClearAllPoints()
    b.line:SetPoint("TOP" .. side, b:GetStatusBarTexture(), "TOP" .. side)
    b.line:SetPoint("BOTTOM" .. side, b:GetStatusBarTexture(), "BOTTOM" .. side)
end

local function Dark(p)
    local t = p:CreateTexture(nil, "BACKGROUND", nil, -6)
    t:SetTexture(IMF.WHITE)
    return t
end

local function Build()
    local p = CreateFrame("Frame", nil, UIParent)
    p:SetFrameStrata("BACKGROUND")   -- (under the target frame and the rest of the HUD)
    p:EnableMouse(false)
    p:Hide()
    p.back, p.titleBack = Dark(p), Dark(p)
    -- the target's frame: white, with a dark line outside it for snow
    p.rim = {}
    local function Edges(from, to, white)
        for _, e in ipairs({ { "TOPLEFT", -to, to, "TOPRIGHT", to, from }, { "BOTTOMLEFT", -to, -from, "BOTTOMRIGHT", to, -to },
            { "TOPLEFT", -to, from, "BOTTOMLEFT", -from, -from }, { "TOPRIGHT", from, from, "BOTTOMRIGHT", to, -from } }) do
            local t = p:CreateTexture(nil, "BACKGROUND", nil, -5)
            t:SetColorTexture(white, white, white, 1)
            t:SetPoint("TOPLEFT", p.back, e[1], e[2], e[3])
            t:SetPoint("BOTTOMRIGHT", p.back, e[4], e[5], e[6])
            p.rim[#p.rim + 1] = t
        end
    end
    Edges(0, RIM, 1)
    Edges(RIM, RIM + 1, 0)
    p.arrows = {}
    for i, side in ipairs({ "LEFT", "RIGHT" }) do
        local t = p:CreateTexture(nil, "OVERLAY")
        t:SetTexture(ARROW)
        t:SetSize(16, 16)
        if i == 2 then t:SetTexCoord(1, 0, 0, 1) end
                p.arrows[i] = t
    end
    p.health = Bar(p)
    p.health:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", PAD, PAD)
    p.health:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -PAD, PAD)
    p.health:SetHeight(HEALTH_H)
    EndLine(p.health, "RIGHT")
    -- (a shield that takes the damage first: a pale strip along the top of the
    -- health, as long as the shield is against the whole of its health)
    p.shield = Bar(p)
    p.shield.track:Hide()
    p.shield:SetStatusBarColor(0.55, 0.9, 1, 1)
    p.shield:SetPoint("BOTTOMLEFT", p.health, "TOPLEFT", 0, 0)
    p.shield:SetPoint("BOTTOMRIGHT", p.health, "TOPRIGHT", 0, 0)
    p.shield:SetHeight(4)
    p.shield:Hide()
    p.pct = IMF.Text(p.health, IMF.FONT_PLAIN, WORD_SIZE, "OUTLINE")
    p.pct:SetPoint("LEFT", p.health, "LEFT", 4, 0)
    p.level = IMF.Text(p.health, IMF.FONT_PLAIN, WORD_SIZE, "OUTLINE")
    p.level:SetPoint("RIGHT", p.health, "RIGHT", -4, 0)
    p.skull = p.health:CreateTexture(nil, "OVERLAY")
    p.skull:SetAtlas("UI-HUD-UnitFrame-Target-HighLevelTarget_Icon")
    p.skull:SetSize(HEALTH_H, HEALTH_H)
    p.skull:SetPoint("RIGHT", p.health, "RIGHT", -3, 0)
    p.name = IMF.Text(p, IMF.FONT_PLAIN, NAME_SIZE, "OUTLINE")
    p.tagLevel = IMF.Text(p, IMF.FONT_PLAIN, NAME_SIZE, "OUTLINE")
    p.title = IMF.Text(p, IMF.FONT_PLAIN, WORD_SIZE, "OUTLINE")
    p.title:SetTextColor(TITLE_COLOR[1], TITLE_COLOR[2], TITLE_COLOR[3])
    p.elite = p:CreateTexture(nil, "OVERLAY")
    p.elite:SetSize(ICON + 2, ICON + 2)
    p.onYou = p.health:CreateTexture(nil, "OVERLAY", nil, 5)
    p.onYou:SetTexture(ON_YOU)
    p.onYou:SetSize(24, 24)
    p.onYou:SetPoint("CENTER", p, "TOPRIGHT", 0, 0)
    p.onYou:Hide()
    p.mark = p:CreateTexture(nil, "OVERLAY", nil, 5)
    p.mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    p.mark:SetSize(16, 16)
    p.mark:Hide()
    -- the cast bar, its spell's name on it, a shield when you can't stop it
    local cb = Bar(p)
    cb:SetPoint("TOPLEFT", p.health, "BOTTOMLEFT", 0, -GAP)
    cb:SetPoint("TOPRIGHT", p.health, "BOTTOMRIGHT", 0, -GAP)
    cb:SetHeight(CAST_H)
    cb.shield = cb:CreateTexture(nil, "ARTWORK", nil, 1)
    cb.shield:SetAllPoints(cb:GetStatusBarTexture())
    cb.shield:SetColorTexture(GREY[1], GREY[2], GREY[3], 1)
    cb.shield:SetAlpha(0)
    cb.lock = cb:CreateTexture(nil, "OVERLAY")
    pcall(cb.lock.SetAtlas, cb.lock, "nameplates-InterruptShield")
    cb.lock:SetSize(13, 15)
    cb.lock:SetPoint("RIGHT", cb, "RIGHT", -3, 0)
    cb.lock:SetAlpha(0)
    EndLine(cb, "RIGHT")
    cb.text = IMF.Text(cb, IMF.FONT_PLAIN, WORD_SIZE, "OUTLINE")
    cb.text:SetPoint("LEFT", cb, "LEFT", 4, 0)
    cb.text:SetPoint("RIGHT", cb, "RIGHT", -16, 0)
    cb.text:SetJustifyH("LEFT")
    cb:Hide()
    p.cast = cb
    p.alpha, p.goalAlpha, p.scale, p.goalScale, p.seen, p.size = 0, 1, 1, 1, 1, 1
    p.on, p.signs, p.crowd, p.crowdAsked = {}, false, false, false
    return p
end

---------------------------------------------------------------------------
-- Looks
---------------------------------------------------------------------------
-- The plate rather than the tag
local function FullLook(unit, target)
    local mode = IMF.DB("plates").combatLook
    if not CanAttack(unit) then return IMF.DB("plates").friendlyBars and true or false end
    if mode == "never" then return false end
    return mode == "always" or target or IMF.InCombat()
end

local function Title(unit)
    local ok, t = pcall(function()
        local v
        if Flag(UnitIsPlayer, unit) then
            v = GetGuildInfo(unit)
        else
            local data = C_TooltipInfo and C_TooltipInfo.GetUnit and C_TooltipInfo.GetUnit(unit)
            local line = data and data.lines and data.lines[2]
            v = line and line.leftText
            if type(v) == "string" and not Secret(v) and v:find("%d") then v = nil end
        end
        if Secret(v) or type(v) ~= "string" or v == "" then return nil end
        return "<" .. v .. ">"
    end)
    return ok and t or nil
end

-- (white words on it: any colour darkened until they read)
local grounds = {}
local function Ground(r, g, b)
    local key = ("%.2f %.2f %.2f"):format(r, g, b)
    local c = grounds[key]
    if not c then
        local k = 1
        while k > 0.2 and Plate.Contrast(1, 1, 1, { r * k, g * k, b * k }) < Plate.LC do k = k - 0.02 end
        c = { r * k, g * k, b * k }
        grounds[key] = c
    end
    return c[1], c[2], c[3]
end
N.Ground = Ground

local function BarColor(unit)
    local c = Palette()
    local player = Flag(UnitIsPlayer, unit)
    if Flag(UnitIsDead, unit) and not player then return unpack(GREY) end
    if player and IMF.DB("plates").classColors then
        local r, g, b = IMF.ClassColor(unit)
        if r then return Ground(r, g, b) end
    end
    if Flag(UnitIsTapDenied, unit) then return unpack(GREY) end
    if Flag(function(u) return UnitIsFriend("player", u) end, unit) then return unpack(c.friendly) end
    if Flag(function(u) return UnitThreatSituation("player", u) ~= nil end, unit) then return unpack(c.hostile) end
    -- (what it would do to you, as the game colours it: yellow, neutral)
    local ok, r, g = pcall(UnitSelectionColor, unit, true)
    if ok and IMF.Number(r) and IMF.Number(g) and r > 0.8 and g > 0.7 then return unpack(c.neutral) end
    return unpack(c.hostile)
end

local function NameColor(unit)
    if Flag(UnitIsDeadOrGhost, unit) then return Plate.Readable(0.5, 0.5, 0.5) end
    if Flag(UnitIsPlayer, unit) then
        if Teammate(unit) then return Plate.Readable(0.2, 1, 0.6) end
        if IMF.DB("plates").classColors then
            local r, g, b = IMF.ClassColor(unit)
            if r then return Plate.Readable(r, g, b) end
        end
    end
    if not IMF.DB("plates").nameColors then return 1, 1, 1 end
    if Flag(UnitIsTapDenied, unit) then return Plate.Readable(0.6, 0.6, 0.6) end
    local sides = SIDES[IMF.DB("plates").palette] or SIDES.standard
    local side
    if Flag(function(u) return UnitIsFriend("player", u) end, unit) then side = "friendly"
    elseif Flag(function(u) return UnitThreatSituation("player", u) ~= nil end, unit) then side = "hostile"
    else
        local ok, r, g = pcall(UnitSelectionColor, unit, true)
        side = ok and IMF.Number(r) and IMF.Number(g) and r > 0.8 and g > 0.7 and "neutral" or "hostile"
    end
    return Plate.Readable(unpack(sides[side]))
end

local function Width() return math.max(110, math.min(300, IMF.DB("plates").width)) end

-- The plate's width: yours, or as much wider as a player's whole name needs
-- (up to 1.6 times; past that it's cut short)
local WIDER = 1.6
local function Fit(p, unit, full, on)
    local w = Width()
    if not (full and Flag(UnitIsPlayer, unit)) then return w end
    local ok, words = pcall(p.name.GetUnboundedStringWidth, p.name)
    if not ok or not IMF.Number(words) then return w end
    local need = words + PAD * 2 + 6 + (on.elite and ICON + 3 or 0) + (on.signs and (p.signs.wide or 0) + 4 or 0)
    return math.ceil(math.max(w, math.min(w * WIDER, need)))
end

-- Places the pieces for the look (only when the look or the pieces change)
local function Layout(p, full, target, on, width)
    local s = IMF.DB("plates")
    local key = table.concat({ full and "f" or "t", target and 1 or 0, on.title and 1 or 0, on.cast and 1 or 0,
        on.level and 1 or 0, on.elite and 1 or 0, on.signs and 1 or 0, on.next and 1 or 0, width, s.lift, s.backing,
        tostring(s.font), tostring(s.healthText) }, "|")
    if p.layoutKey == key then return end
    p.layoutKey = key
    local file = IMF.FontFile(s.font)
    IMF.SetFont(p.name, file, NAME_SIZE, "OUTLINE")
    IMF.SetFont(p.title, file, WORD_SIZE, "OUTLINE")
    p:SetSize(width, full and BODY_H or NAME_ROW)
    if p.game then
        p:ClearAllPoints()
        p:SetPoint("BOTTOM", p.game, "BOTTOM", 0, s.lift + (full and CAST_ROOM or on.title and WORD_SIZE + 3 or 0))
    end
    local dark = math.max(0, math.min(1, s.backing))
    p.back:SetVertexColor(DARK[1], DARK[2], DARK[3], dark)
    p.titleBack:SetVertexColor(DARK[1], DARK[2], DARK[3], dark)
    p.back:ClearAllPoints()
    p.name:ClearAllPoints()
    p.elite:ClearAllPoints()
    if p.signs then p.signs:ClearAllPoints() end
    if full then
        p.back:SetPoint("TOPLEFT", p, "TOPLEFT")
        p.back:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, on.cast and -CAST_ROOM or 0)
        local row = -(PAD + NAME_ROW) / 2
        p.elite:SetPoint("LEFT", p, "TOPLEFT", PAD - 1, row)
        if p.signs then p.signs:SetPoint("RIGHT", p, "TOPRIGHT", -PAD - 4, row) end
        p.name:SetJustifyH("LEFT")
        p.name:SetPoint("LEFT", p, "TOPLEFT", PAD + (on.elite and ICON + 3 or 0), row)
        if on.signs then p.name:SetPoint("RIGHT", p.signs, "LEFT", -4, 0)
        else p.name:SetPoint("RIGHT", p, "TOPRIGHT", -PAD - 4, row) end
    else
        -- (as wide as its words: hung on the name's two ends, not measured)
        p.name:SetWidth(0)
        p.name:SetJustifyH("CENTER")
        p.name:SetPoint("CENTER", p, "CENTER")
        p.tagLevel:SetPoint("RIGHT", p.name, "LEFT", -5, 0)
        p.elite:SetPoint("RIGHT", on.level and p.tagLevel or p.name, "LEFT", -3, 0)
        if p.signs then p.signs:SetPoint("LEFT", p.name, "RIGHT", 6, 0) end
        p.back:SetPoint("LEFT", on.elite and p.elite or on.level and p.tagLevel or p.name, "LEFT", -6, 0)
        p.back:SetPoint("RIGHT", on.signs and p.signs or p.name, "RIGHT", 6, 0)
        p.back:SetPoint("TOP", p, "TOP")
        p.back:SetPoint("BOTTOM", p, "BOTTOM")
        p.title:SetPoint("TOP", p, "BOTTOM", 0, -1)
        p.titleBack:SetPoint("TOPLEFT", p.title, "TOPLEFT", -6, 1)
        p.titleBack:SetPoint("BOTTOMRIGHT", p.title, "BOTTOMRIGHT", 6, -1)
    end
    p.titleBack:SetShown(on.title and true or false)
    p.elite:SetShown(on.elite and true or false)
    p.health:SetShown(full)
    if not full then p.shield:Hide() end
    p.pct:SetShown(s.healthText and true or false)
    for _, t in ipairs(p.rim) do t:SetShown(full and target) end
    -- (your target's; smaller on who your next attack goes to when you have none)
    for i, t in ipairs(p.arrows) do
        local side = i == 1 and "LEFT" or "RIGHT"
        t:ClearAllPoints()
        t:SetPoint(i == 1 and "RIGHT" or "LEFT", full and p or p.back, side, i == 1 and -5 or 5, 0)
        t:SetSize(on.next and 12 or 18, on.next and 12 or 18)
        t:SetShown((full and target) or on.next or false)
    end
    if p.debuffs then
        p.debuffs:ClearAllPoints()
        p.debuffs:SetPoint("TOPLEFT", p, "TOPLEFT", 0, DEBUFF_SIZE + 5)
    end
    -- (beside the plate, past the arrow and the "!")
    if p.crowd then
        p.crowd:ClearAllPoints()
        p.crowd:SetPoint("TOPLEFT", p, "BOTTOMRIGHT", (target or on.next) and 28 or 16, CROWD_SIZE + 2)
    end
end

---------------------------------------------------------------------------
-- Auras
---------------------------------------------------------------------------
local function Auras(p, unit, wanted, foe)
    local s = IMF.DB("plates")
    -- What holds it (a stun, a fear, a sheep), anyone's, with the time left
    local hold = unit and foe and s.crowd
    if hold and not p.crowdAsked then
        p.crowdAsked = true
        p.crowd = IMF.AuraRow(p, "HARMFUL|CROWD_CONTROL", CROWD_SIZE, CROWD_MAX, nil, WORD_SIZE) or false
        p.layoutKey = nil
    end
    IMF.AuraShow(p.crowd or nil, hold and unit or nil)
    local want = unit and wanted and s.debuffs
    local filter = (s.debuffsMineOnly and "HARMFUL|PLAYER" or "HARMFUL") .. (s.crowd and "|!CROWD_CONTROL" or "")
    if want and (p.debuffs == nil or p.debuffFilter ~= filter) then
        if p.debuffs then IMF.AuraShow(p.debuffs, nil) end
        p.debuffs = IMF.AuraRow(p, filter, DEBUFF_SIZE, DEBUFF_MAX, nil, WORD_SIZE) or false
        p.debuffFilter = filter
        p.layoutKey = nil
    end
    IMF.AuraShow(p.debuffs or nil, want and unit or nil)
end

---------------------------------------------------------------------------
-- Casts
---------------------------------------------------------------------------
local demo
local function Casting(unit)
    if demo then
        local now = GetTime() * 1000
        if now < demo.endMs then return "cast", demo.text, demo.startMs, demo.endMs, false end
        demo = nil
    end
    local cname, text, _, startMs, endMs, _, _, notInterruptible = UnitCastingInfo(unit)
    if Secret(cname) or cname ~= nil then return "cast", text, startMs, endMs, notInterruptible end
    local chname, ctext, _, cstart, cend, _, cnot = UnitChannelInfo(unit)
    if Secret(chname) or chname ~= nil then return "channel", ctext, cstart, cend, cnot end
end

local function CastStop(p)
    p.castKind, p.castHold = nil, nil
    p.cast:Hide()
end

local function CastStart(p)
    local unit = p.unit
    if not (unit and IMF.DB("plates").cast) then return CastStop(p) end
    if not (p.full or p.demoCast) then return CastStop(p) end
    local kind, text, startMs, endMs, notInterruptible = Casting(unit)
    if not kind then
        if not p.castHold then CastStop(p) end
        return
    end
    local cb = p.cast
    if not Try(cb.SetMinMaxValues, cb, startMs, endMs) then return CastStop(p) end
    p.castKind, p.castHold = kind, nil
    local c = Palette()[kind]
    cb:SetReverseFill(kind == "channel")
    EndLine(cb, kind == "channel" and "LEFT" or "RIGHT")
    cb:SetStatusBarColor(c[1], c[2], c[3], 1)
    cb:SetValue(GetTime() * 1000)
    for _, t in ipairs({ cb.shield, cb.lock }) do
        if not Try(t.SetAlphaFromBoolean, t, notInterruptible, 1, 0) then t:SetAlpha(0) end
    end
    if not Try(cb.text.SetText, cb.text, text) then cb.text:SetText("") end
    cb:Show()
end

local function CastInterrupted(p)
    if not p.castKind or Casting(p.unit) then return end
    local cb = p.cast
    local c = Palette().interrupted
    p.castKind, p.castHold = nil, GetTime() + CAST_HOLD
    cb:SetReverseFill(false)
    EndLine(cb, "RIGHT")
    cb:SetMinMaxValues(0, 1)
    cb:SetValue(1)
    cb:SetStatusBarColor(c[1], c[2], c[3], 1)
    cb.shield:SetAlpha(0)
    cb.lock:SetAlpha(0)
    cb.text:SetText(INTERRUPTED or "Interrupted")
    cb:Show()
end

local function CastTick(p)
    if p.castKind then
        p.cast:SetValue(GetTime() * 1000)
        if p.demoCast and (not demo or GetTime() * 1000 > demo.endMs) then
            p.demoCast = nil
            CastStop(p)
        end
    elseif not p.castHold or GetTime() > p.castHold then
        if p.cast:IsShown() then CastStop(p) end
    end
end

---------------------------------------------------------------------------
-- Refresh: everything that can change, a few times a second
---------------------------------------------------------------------------
-- Elite (a gold dragon) or rare (a silver one), as the game's own plates
local ELITE = { elite = "nameplates-icon-elite-gold", worldboss = "nameplates-icon-elite-gold",
    rare = "nameplates-icon-elite-silver", rareelite = "nameplates-icon-elite-silver" }
local function Elite(p, unit)
    local ok, kind = pcall(UnitClassification, unit)
    local atlas = ok and not Secret(kind) and type(kind) == "string" and ELITE[kind] or nil
    if atlas and p.eliteAtlas ~= atlas then pcall(p.elite.SetAtlas, p.elite, atlas) end
    p.eliteAtlas = atlas
    return atlas ~= nil
end

-- The level (white on the bar; on the tag in the colour of how hard it is),
-- an elite's with a +, or a skull when it's too far over yours for the
-- game to say
local function Level(p, unit, full)
    local ok, l, r, g, b = pcall(function()
        local v = UnitLevel(unit)
        if Secret(v) then error("secret") end
        if not v or v <= 0 then return nil end
        if not UnitCanAttack("player", unit) then return v, GOLD[1], GOLD[2], GOLD[3] end
        local color = (GetCreatureDifficultyColor or GetQuestDifficultyColor)(v)
        return v, color.r, color.g, color.b
    end)
    local known = ok and l and (l .. (p.eliteAtlas == ELITE.elite and "+" or ""))
    p.skull:SetShown(ok and not l)
    p.level:SetText(full and known or "")
    p.tagLevel:SetShown(not full)
    if full then return false end
    local text = known or ok and "??" or ""
    p.tagLevel:SetText(text)
    if known then p.tagLevel:SetTextColor(Plate.Readable(r, g, b)) else p.tagLevel:SetTextColor(1, 1, 1) end
    return text ~= ""
end

-- What there is to do with it: the target frame's own icons (Signs.lua)
-- (its skull, for an enemy far over your level, is in the level's place on
-- the bar already: only the tag shows it here)
local function Signs(p, unit, full)
    local S = IMF.Signs
    if not (S and S.Read and IMF.DB("plates").signs) then
        if p.signs then
            p.signs:Hide()
            p.signs.key = nil   -- (drawn anew when it's back)
        end
        return false
    end
    if not p.signs then
        p.signs = S.Row(p)
        p.layoutKey = nil
    end
    local signs = S.Read(unit)
    if full and signs[1] and signs[1].kind == "danger" then
        -- (a copy: the list is the reader's own)
        local rest = {}
        for i = 2, #signs do rest[i - 1] = signs[i] end
        signs = rest
    end
    return p.signs:Set(signs, ICON, IMF.FONT_PLAIN, WORD_SIZE, 1) > 0
end

-- It's on you: you're the one it attacks
local function OnYou(unit)
    return Flag(function(u)
        local v = UnitThreatSituation("player", u)
        return IMF.Number(v) and v >= 2
    end, unit)
end

-- The game's raid marker, in the size you pick: held there as the plate gets
-- smaller far away, so it still reads
local function Mark(p, unit)
    local set = IMF.RaidMark(p.mark, unit)
    p.mark:SetShown(set)
    if not set then return end
    local size = math.max(12, math.min(64, IMF.DB("plates").markSize or 24)) / math.max(0.1, p.shrink or 1)
    if p.markSize ~= size then
        p.markSize = size
        p.mark:SetSize(size, size)
    end
    p.mark:ClearAllPoints()
    p.mark:SetPoint("RIGHT", p.arrows[1]:IsShown() and p.arrows[1] or p.back, "LEFT", -4, 0)
end

local function Percent(p, unit)
    local curve = CurveConstants and CurveConstants.ScaleTo100
    if curve and UnitHealthPercent then
        local ok, pct = pcall(UnitHealthPercent, unit, true, curve)
        if ok and Try(p.pct.SetFormattedText, p.pct, "%.0f%%", pct) then return end
    end
    local v, m = UnitHealth(unit), UnitHealthMax(unit)
    if IMF.Number(v) and IMF.Number(m) and m > 0 then
        p.pct:SetFormattedText("%.0f%%", v / m * 100)
    else
        p.pct:SetText("")
    end
end

-- The least a plate may be drawn at: a unit of ours no smaller than one of
-- the screen's own pixels, so 15-point words are never under 15 of them
function N.Floor()
    local ok, f = pcall(function()
        local _, high = GetPhysicalScreenSize()
        local perUnit = UIParent:GetEffectiveScale() * high / 768
        return perUnit > 0 and 1 / perUnit
    end)
    if not ok or not IMF.Number(f) then return 1 end
    return math.max(0.4, math.min(2, f))
end
local floor = 1

-- (asked for, far away or not your target; your target is always this much
-- bigger than the rest)
function N.Scale(want, target, size, least)
    return math.max(want * size, least) * target
end

local function Refresh(p)
    local unit = p.unit
    if not unit then return end
    local s = IMF.DB("plates")
    local target = Flag(IsTarget, unit)
    local full = FullLook(unit, target)
    if p.full ~= full then
        p.full = full
        CastStart(p)
    end
    if p.titleUnit ~= unit then p.titleUnit, p.titleText = unit, Title(unit) or false end
    local on = p.on
    on.title = not full and p.titleText ~= false
    on.cast = full and p.cast:IsShown()
    on.next = not target and Flag(IsNext, unit) and not (Flag(UnitExists, "target") and not Flag(UnitIsDead, "target"))
    on.elite = Elite(p, unit)
    on.level = Level(p, unit, full)
    on.signs = Signs(p, unit, full)
    Auras(p, unit, full and CanAttack(unit) and (target or s.othersDebuffs), full and CanAttack(unit))
    Try(p.name.SetText, p.name, IMF.DisplayName(unit, s.nameFormat))
    Layout(p, full, target, on, Fit(p, unit, full, on))
    p.name:SetTextColor(NameColor(unit))
    p.title:SetText(on.title and p.titleText or "")
    p.title:SetShown(on.title)
    Mark(p, unit)
    if full then
        local value, max = UnitHealth(unit), UnitHealthMax(unit)
        if not Try(p.health.SetMinMaxValues, p.health, 0, max) or not Try(p.health.SetValue, p.health, value) then
            p.health:SetMinMaxValues(0, 1)
            p.health:SetValue(0)
        end
        p.health:SetStatusBarColor(BarColor(unit))
        p.shield:SetShown(s.shields and UnitGetTotalAbsorbs ~= nil and Try(p.shield.SetMinMaxValues, p.shield, 0, max)
            and Try(function(u) p.shield:SetValue(UnitGetTotalAbsorbs(u)) end, unit) or false)
        if s.healthText then Percent(p, unit) end
        p.onYou:SetShown(s.onYou and OnYou(unit))
    end
    p.goalAlpha = (target or on.next) and 1 or OTHER_ALPHA
    if IMF.PartyTags.Stranger(unit) then p.goalAlpha = 0 end
    p.goalScale = target and math.max(1, math.min(2, s.targetSize)) or 1
end

---------------------------------------------------------------------------
-- The game's plates in play: unit -> { game, ours }
---------------------------------------------------------------------------
local active = {}

local function HideGame(game, on)
    local ok, unitFrame = pcall(function() return game.UnitFrame end)
    if ok and type(unitFrame) == "table" then pcall(IMF.Fade, unitFrame, on) end
end

local function IsCreature(unit)
    local ok, kind = pcall(function()
        local guid = UnitGUID(unit)
        if Secret(guid) or type(guid) ~= "string" then return false end
        return guid:find("^Creature") or guid:find("^Player") or guid:find("^Vehicle") or guid:find("^Pet")
    end)
    return ok and kind and true or false
end

local function EditMode()
    return EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive
        and EditModeManagerFrame:IsEditModeActive() or false
end

local function Wanted(unit)
    if not IMF.DB("plates").enabled or EditMode() then return false end
    if Flag(UnitNameplateShowsWidgetsOnly, unit) then return false end
    -- (the fishing bobber and other soft-interact objects stay the game's)
    if Flag(IsSoft, unit) and not Flag(IsTarget, unit) and not IsCreature(unit) then return false end
    return true
end

-- The room the game keeps free for a plate when it stacks them: ours, the
-- cast bar's place too. A frame of ours on each of the game's plates, laid
-- over its plate again when ours leaves it. (Not tried in the game yet: the
-- "Keep plates apart" setting turns it off.)
local bounds = setmetatable({}, { __mode = "k" })
local function Bounds(game, p)
    local b = bounds[game]
    if p and not b and IMF.DB("plates").apart and type(game.SetStackingBoundsFrame) == "function" then
        b = CreateFrame("Frame", nil, game)
        b:EnableMouse(false)
        if not pcall(game.SetStackingBoundsFrame, game, b) then return end
        bounds[game] = b
    end
    if not b then return end
    b:ClearAllPoints()
    if p and IMF.DB("plates").apart then
        b:SetPoint("TOPLEFT", p, "TOPLEFT")
        b:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, -CAST_ROOM)
    else
        b:SetAllPoints(game)
    end
end

local function Release(unit)
    local a = active[unit]
    if not a then return end
    active[unit] = nil
    HideGame(a.game, false)
    local p = a.ours
    if p then
        pcall(Bounds, a.game, nil)
        Auras(p, nil, false)
        CastStop(p)
        p:Hide()
        p.unit, p.game, p.layoutKey, p.full = nil, nil, nil, nil
        pool[#pool + 1] = p
    end
end

local function Add(unit)
    Release(unit)
    local game = C_NamePlate.GetNamePlateForUnit(unit)
    if not game then return end
    local a = { game = game }
    active[unit] = a
    if not Wanted(unit) then return end
    local p = table.remove(pool) or Build()
    a.ours = p
    p.unit, p.game = unit, game
    p.titleUnit, p.layoutKey = nil, nil
    p.alpha, p.scale, p.seen, p.size = 0, 1, 1, 1
    HideGame(game, true)
    Refresh(p)
    pcall(Bounds, game, p)
    CastStart(p)
end

local guard = IMF.Guard("The nameplates")
local function Safe(fn, ...)
    local ok = guard(fn, ...)
    if ok == false then
        for u in pairs(active) do pcall(Release, u) end
    end
end

-- Behind an object the game dims its plate: ours fades out then; far away the
-- game shrinks it: ours gets a little smaller (only read, in a pcall)
local OCCLUDED_LOW, OCCLUDED_HIGH = 0.25, 0.45
local NEAR_SCALE, FAR_MIN = 0.57, 0.6
local function Seen(game)
    local ok, a, sc = pcall(function() return game:GetAlpha(), game:GetScale() end)
    if not ok or type(a) ~= "number" or type(sc) ~= "number" or Secret(a) or Secret(sc) then return 1, 1 end
    local size = math.max(FAR_MIN, math.min(1, sc / NEAR_SCALE))
    if sc < NEAR_SCALE * 0.8 then return 1, size end
    return math.max(0, math.min(1, (a - OCCLUDED_LOW) / (OCCLUDED_HIGH - OCCLUDED_LOW))), size
end

local function Ease(p, elapsed)
    local k = math.min(1, elapsed * FADE_SPEED)
    local seen, size = Seen(p.game)
    p.seen = p.seen + (seen - p.seen) * k
    p.size = p.size + (size - p.size) * k
    p.alpha = p.alpha + (p.goalAlpha - p.alpha) * k
    p.scale = p.scale + (p.goalScale - p.scale) * k
    local a = p.alpha * p.seen
    local want = math.max(0.5, math.min(2, IMF.DB("plates").scale or 1))
    local scale = N.Scale(want, p.scale, p.size, floor)
    -- (how much smaller than up close, for what keeps its size: the marker)
    p.shrink = scale / math.max(want, floor)
    p:SetScale(scale)
    p:SetAlpha(a)
    p:SetShown(a > 0.01)
end

local events = CreateFrame("Frame")
local CAST_EVENTS = {
    UNIT_SPELLCAST_START = CastStart, UNIT_SPELLCAST_STOP = CastStart, UNIT_SPELLCAST_FAILED = CastStart,
    UNIT_SPELLCAST_DELAYED = CastStart, UNIT_SPELLCAST_CHANNEL_START = CastStart,
    UNIT_SPELLCAST_CHANNEL_STOP = CastStart, UNIT_SPELLCAST_CHANNEL_UPDATE = CastStart,
    UNIT_SPELLCAST_INTERRUPTIBLE = CastStart, UNIT_SPELLCAST_NOT_INTERRUPTIBLE = CastStart,
    UNIT_SPELLCAST_INTERRUPTED = CastInterrupted,
}
for e in pairs(CAST_EVENTS) do pcall(events.RegisterEvent, events, e) end
for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "RAID_TARGET_UPDATE", "UNIT_NAME_UPDATE" }) do
    pcall(events.RegisterEvent, events, e)
end

events:SetScript("OnEvent", function(_, event, unit)
    local onCast = CAST_EVENTS[event]
    if onCast then
        local a = unit and active[unit]
        if a and a.ours then Safe(onCast, a.ours) end
        return
    end
    if event == "NAME_PLATE_UNIT_ADDED" then
        Safe(Add, unit)
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        Safe(Release, unit)
    else
        for _, a in pairs(active) do
            if a.ours then Safe(Refresh, a.ours) end
        end
    end
end)

-- Our plate on one of the game's, or nil (the interact prompt stands on it)
function N.On(game)
    for _, a in pairs(active) do
        if a.game == game then return a.ours end
    end
end

---------------------------------------------------------------------------
-- The game's settings for who gets a nameplate
---------------------------------------------------------------------------
-- Friendly NPCs have none to start with, and with "Always Show Nameplates"
-- off nobody has one outside a fight. Both are turned on for the NPCs' names,
-- and put back when that's turned off. In dungeons and raids addons can't
-- touch friendly nameplates, so the NPCs' are put back there.
local NPC_CVAR, ALWAYS_CVAR = "nameplateShowFriendlyNpcs", "nameplateShowAll"

local function HoldOn(were, name, want)
    local ok, now = pcall(C_CVar.GetCVar, name)
    if not ok or now == nil then return end
    if want and tostring(now) == "0" then
        were[name] = "0"
        pcall(C_CVar.SetCVar, name, "1")
    elseif not want and were[name] then
        pcall(C_CVar.SetCVar, name, were[name])
        were[name] = nil
    end
end

function N.FriendlyNpcs()
    local db = _G.ImmersedForeverDB
    if type(db) ~= "table" or not C_CVar then return end
    if InCombatLockdown and InCombatLockdown() then return end   -- (asked again after the fight)
    if type(db.plateCVars) ~= "table" then db.plateCVars = {} end
    local s = IMF.DB("plates")
    local want = s.enabled and s.friendlyNpcs
    HoldOn(db.plateCVars, ALWAYS_CVAR, want)
    HoldOn(db.plateCVars, NPC_CVAR, want and not (IsInInstance and Flag(IsInInstance)))
end

local settings = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }) do
    pcall(settings.RegisterEvent, settings, e)
end
settings:SetScript("OnEvent", function() Safe(N.FriendlyNpcs) end)

local since = 0
events:SetScript("OnUpdate", function(_, elapsed)
    since = since + elapsed
    local data = since >= STEP
    if data then
        since = 0
        floor = N.Floor()
    end
    for _, a in pairs(active) do
        local p = a.ours
        if p then
            if data then Safe(Refresh, p) end
            Safe(Ease, p, elapsed)
            Safe(CastTick, p)
        end
    end
end)

-- The redesign after 1.24: settings saved with the old look's default width
-- move up to the new one, once
function N.Upgrade(s)
    if not s.panel then
        if s.width == 130 then s.width = 150 end
        s.panel = true
    end
    -- (bigger words after 1.26: the default width once more)
    if not s.words then
        if s.width == 150 then s.width = 180 end
        s.words = true
    end
end

-- Settings changed: every plate in play taken again
function N.Apply()
    if _G.ImmersedForeverDB then N.Upgrade(IMF.DB("plates")) end
    Safe(N.FriendlyNpcs)
    local units = {}
    for u in pairs(active) do units[#units + 1] = u end
    for _, u in ipairs(units) do Safe(Release, u) end
    for _, p in ipairs(pool) do p.layoutKey = nil end
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
    for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
        local ok, u = pcall(function() return plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit) end)
        if ok and type(u) == "string" and not Secret(u) then Safe(Add, u) end
    end
end

-- /imf test: a made-up cast on every plate in play
function N.Demo()
    local now = GetTime() * 1000
    demo = { text = "Fireball", startMs = now, endMs = now + 2500 }
    for _, a in pairs(active) do
        if a.ours then
            a.ours.demoCast = true
            Safe(CastStart, a.ours)
        end
    end
end
