-- Your party, in the player frame's look (PlayerFrame.lua's blocks): each
-- member a portrait in a diamond on a health line, the power line under it,
-- the name over it, the level on its badge; a party member's pet smaller
-- under them. Top left by default, one under another; or a row, growing
-- either way, the portrait at either end.
-- What the game's party frames tell, told here too:
--   * low health: the diamond beats red (as yours does) and the portrait
--     reddens; dead or a ghost: grey or blue, the words say so
--   * offline: faded, "Offline"; out of range: faded
--   * the leader's crown (and an assistant's), the role, the raid marker
--     set on them, the ready check's answer, phased, a summon coming or a
--     resurrection on its way
--   * pulling a monster's attention: the rim red
--   * the debuffs you can dispel (or all, or none), beside the frame
-- Each member is a secure unit button (a click targets, a right click opens
-- the unit's menu), shown and hidden by the game's own unit watch, so it
-- keeps working in a fight; everything about them is placed out of combat
-- only (a change in a fight waits for its end). The game's party frames are
-- drawn at 0. /imf party previews the frames with you in every place.
-- Built from what Blizzard's PartyMemberFrame shows; the card idea in
-- Improved Forever: Immersion's PartyCards (MIT, markgravity) was the start.
local IMF = ImmersedForever
local Try, Flag, Secret, Number = IMF.Try, IMF.Flag, IMF.Secret, IMF.Number

local PF = IMF.Module("PartyFrames")

local STEP = 0.1
local TILE, PET_TILE = 22, 15
local PET_GAP = 4
local THREAT = { 1, 0.25, 0.2 }

local holder = CreateFrame("Frame", "ImmersedForeverParty", UIParent)
holder:SetSize(120, 300)
holder:SetFrameStrata("MEDIUM")
IMF.Movable(holder, "party", "Your party")

local preview = false

---------------------------------------------------------------------------
-- A member: a secure button holding a block, its icons, its debuffs
---------------------------------------------------------------------------
local function Icon(parent, size, layer)
    local t = parent:CreateTexture(nil, layer or "OVERLAY", nil, 4)
    t:SetSize(size, size)
    t:Hide()
    return t
end

local function Member(unit, petUnit, index)
    local m = { unit = unit, petUnit = petUnit }
    local b = CreateFrame("Button", "ImmersedForeverParty" .. index, holder, "SecureUnitButtonTemplate")
    b:SetAttribute("unit", unit)
    b:SetAttribute("type1", "target")
    b:SetAttribute("*type2", "togglemenu")
    b:RegisterForClicks("AnyUp")
    b:SetSize(120, 50)
    m.button = b
    m.block = IMF.UnitBlock.New(b, TILE, { lineH = 4, powerH = 2, level = true, nameSize = 11, party = true, top = 8 })
    m.beat = IMF.LowHealthGlow(m.block.tile, TILE)
    -- (the portrait reddening, as the game's does, through the same curve)
    local tile = m.block.tile
    m.tint = tile:CreateTexture(nil, "OVERLAY", nil, 1)
    m.tint:SetTexture(IMF.WHITE)
    m.tint:SetPoint("CENTER")
    m.tint:SetSize(TILE * 1.15, TILE * 1.15)
    m.tint:SetRotation(math.pi / 4)
    m.tint:SetVertexColor(1, 0, 0)
    m.tint:SetBlendMode("ADD")
    m.tint:SetAlpha(0)
    -- (the icons on the diamond: crown top left, role top right, marker over
    -- it, the ready check or a status in its middle)
    local a = tile.across
    m.crown = Icon(tile, 12)
    m.crown:SetPoint("CENTER", tile, "CENTER", -a * 0.36, a * 0.36)
    m.role = Icon(tile, 12)
    m.role:SetPoint("CENTER", tile, "CENTER", a * 0.36, a * 0.36)
    m.mark = Icon(tile, 14)
    m.mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    m.mark:SetPoint("BOTTOM", tile, "TOP", 0, a * 0.18)
    m.status = Icon(tile, 20)
    m.status:SetPoint("CENTER")
    m.ready = Icon(tile, 20)
    m.ready:SetPoint("CENTER")
    -- (debuffs beside the frame, at the lines' far end)
    m.debuffs = IMF.AuraRow(b, "HARMFUL|RAID", 16, 4, 2)
    m.debuffsAll = IMF.AuraRow(b, "HARMFUL", 16, 4, 2)
    RegisterUnitWatch(b)
    -- the pet, smaller, under its owner
    local p = CreateFrame("Button", "ImmersedForeverPartyPet" .. index, holder, "SecureUnitButtonTemplate")
    p:SetAttribute("unit", petUnit)
    p:SetAttribute("type1", "target")
    p:SetAttribute("*type2", "togglemenu")
    p:RegisterForClicks("AnyUp")
    p:SetSize(80, 30)
    m.petButton = p
    m.pet = IMF.UnitBlock.New(p, PET_TILE, { lineH = 3, powerH = 2, nameSize = 10, pet = true, top = 4 })
    m.petBeat = IMF.LowHealthGlow(m.pet.tile, PET_TILE)
    RegisterUnitWatch(p)
    return m
end

local members = {}
for i = 1, 4 do members[i] = Member("party" .. i, "partypet" .. i, i) end

---------------------------------------------------------------------------
-- Settings in the shape the blocks read (PlayerFrame's names)
---------------------------------------------------------------------------
local function Shape(s)
    return {
        font = s.font, outline = s.outline, showPower = s.showPower, powerNumbers = false,
        healthNumbers = s.healthNumbers, healthPercent = s.healthPercent, hpPctPos = s.healthNumbers and "end" or "numbers",
        numberLabels = "none", showName = true, nameFormat = s.nameFormat, namePos = "top", showXP = false,
    }
end

---------------------------------------------------------------------------
-- Layout (out of combat only: the buttons are secure)
---------------------------------------------------------------------------
local pending = false
local function Side(s) return s.portrait == "right" and "right" or "left" end

local function Layout()
    if InCombatLockdown and InCombatLockdown() then pending = true return end
    pending = false
    local s = IMF.DB("party")
    local side = Side(s)
    local W = math.max(90, math.min(300, s.width))
    local shape = Shape(s)
    local slotH, memberH, petH = 0, 0, 0
    for _, m in ipairs(members) do
        m.block.key = nil
        m.block:Layout(side, W, shape, 8)
        memberH = m.block.height
        m.pet.key = nil
        local pw = math.max(70, math.floor(W * 0.7))
        m.pet:Layout(side, pw, shape, 4)
        petH = m.pet.height
        m.petW = pw
    end
    slotH = memberH + ((s.showPets and (PET_GAP + petH)) or 0)
    local vertical = s.orientation ~= "horizontal"
    local gap = s.spacing
    for i, m in ipairs(members) do
        local b = m.button
        b:ClearAllPoints()
        local x, y = 0, 0
        if vertical then
            y = (i - 1) * (slotH + gap)
            if s.growY == "up" then b:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 0, y + (s.showPets and (PET_GAP + petH) or 0))
            else b:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -y) end
        else
            x = (i - 1) * (W + gap)
            if s.growX == "left" then b:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -x, 0)
            else b:SetPoint("TOPLEFT", holder, "TOPLEFT", x, 0) end
        end
        b:SetSize(W, memberH)
        m.block.root:ClearAllPoints()
        m.block.root:SetPoint("TOPLEFT", b, "TOPLEFT")
        m.block.root:SetSize(W, memberH)
        local p = m.petButton
        p:ClearAllPoints()
        local px = side == "right" and (W - m.petW) or 0
        p:SetPoint("TOPLEFT", b, "BOTTOMLEFT", px, -PET_GAP)
        p:SetSize(m.petW, petH)
        m.pet.root:ClearAllPoints()
        m.pet.root:SetPoint("TOPLEFT", p, "TOPLEFT")
        -- (the debuffs past the lines' far end, growing away from the frame)
        for _, row in ipairs({ m.debuffs, m.debuffsAll }) do
            if row then
                row:ClearAllPoints()
                local corner = IMF.AuraFlow(row, "horizontal", side == "right" and "left" or "right", "down", 4, 16, 2)
                if side == "right" then row:SetPoint(corner, b, "TOPLEFT", -4, -10)
                else row:SetPoint(corner, b, "TOPRIGHT", 4, -10) end
            end
        end
    end
    if vertical then holder:SetSize(W, 4 * slotH + 3 * gap)
    else holder:SetSize(4 * W + 3 * gap, slotH) end
    -- (in a raid the game's raid frames take over, unless you'd keep these)
    local show = s.enabled and (s.inRaid and "show" or "[group:raid] hide; show") or "hide"
    if preview then show = "show" end
    RegisterStateDriver(holder, "visibility", show)
    for _, m in ipairs(members) do
        if s.showPets and not preview then RegisterUnitWatch(m.petButton)
        else UnregisterUnitWatch(m.petButton) m.petButton:Hide() end
    end
end

---------------------------------------------------------------------------
-- Refresh: what each shown member says
---------------------------------------------------------------------------
local READY = {
    ready = _G.READY_CHECK_READY_TEXTURE or "Interface\\RaidFrame\\ReadyCheck-Ready",
    notready = _G.READY_CHECK_NOT_READY_TEXTURE or "Interface\\RaidFrame\\ReadyCheck-NotReady",
    waiting = _G.READY_CHECK_WAITING_TEXTURE or "Interface\\RaidFrame\\ReadyCheck-Waiting",
}
local ROLE_ATLAS = { TANK = "roleicon-tiny-tank", HEALER = "roleicon-tiny-healer", DAMAGER = "roleicon-tiny-dps" }

local function Bool(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, ...)
    if ok and not Secret(v) then return v end
end

local function Icons(m, unit, s)
    -- crown: the leader, or an assistant
    if Bool(UnitIsGroupLeader, unit) then
        m.crown:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
        m.crown:Show()
    elseif Bool(UnitIsGroupAssistant, unit) then
        m.crown:SetTexture("Interface\\GroupFrame\\UI-Group-AssistantIcon")
        m.crown:Show()
    else
        m.crown:Hide()
    end
    -- role
    local role = s.roles and Bool(UnitGroupRolesAssigned, unit)
    if role and ROLE_ATLAS[role] and pcall(m.role.SetAtlas, m.role, ROLE_ATLAS[role]) then m.role:Show() else m.role:Hide() end
    -- raid marker
    local mark = Bool(GetRaidTargetIndex, unit)
    if type(mark) == "number" and mark >= 1 and mark <= 8 and SetRaidTargetIconTexture then
        SetRaidTargetIconTexture(m.mark, mark)
        m.mark:Show()
    else
        m.mark:Hide()
    end
    -- the ready check
    local answer = Bool(GetReadyCheckStatus, unit)
    if answer and READY[answer] then
        m.ready:SetTexture(READY[answer])
        m.ready:Show()
    else
        m.ready:Hide()
    end
    -- a status: a resurrection on its way, a summon, phased elsewhere
    local status
    if Bool(UnitHasIncomingResurrection, unit) then
        status = { tex = "Interface\\RaidFrame\\Raid-Icon-Rez" }
    elseif C_IncomingSummon and Bool(C_IncomingSummon.HasIncomingSummon, unit) then
        local st = Bool(C_IncomingSummon.IncomingSummonStatus, unit)
        local S = Enum and Enum.SummonStatus or {}
        local atlas = (st == S.Accepted and "Raid-Icon-SummonAccepted") or (st == S.Declined and "Raid-Icon-SummonDeclined")
            or "Raid-Icon-SummonPending"
        status = { atlas = atlas }
    elseif Bool(UnitIsConnected, unit) and Bool(UnitPhaseReason, unit) then
        status = { tex = "Interface\\TargetingFrame\\UI-PhasingIcon", coords = { 0.15625, 0.84375, 0.15625, 0.84375 } }
    end
    if status and not m.ready:IsShown() then
        if status.atlas then pcall(m.status.SetAtlas, m.status, status.atlas)
        else m.status:SetTexture(status.tex) end
        local c = status.coords
        if c then m.status:SetTexCoord(c[1], c[2], c[3], c[4]) else m.status:SetTexCoord(0, 1, 0, 1) end
        m.status:Show()
    else
        m.status:Hide()
    end
end

-- (low health: the portrait reddens; through the curve the heartbeat uses)
local tintCurve
pcall(function()
    local c = C_CurveUtil.CreateCurve()
    c:SetType(Enum.LuaCurveType.Linear)
    c:AddPoint(0, 0.5)
    c:AddPoint(0.29, 0.5)
    c:AddPoint(0.31, 0)
    c:AddPoint(1, 0)
    tintCurve = c
end)
local function Tint(m, unit, on)
    if not on or Flag(UnitIsDeadOrGhost, unit) then m.tint:SetAlpha(0) return end
    if tintCurve and UnitHealthPercent then
        local ok, v = pcall(UnitHealthPercent, unit, true, tintCurve)
        if ok and Try(m.tint.SetAlpha, m.tint, v) then return end
    end
    local v, mx = UnitHealth(unit), UnitHealthMax(unit)
    m.tint:SetAlpha((Number(v) and Number(mx) and mx > 0 and v / mx < 0.3) and 0.5 or 0)
end

-- (out of range: faded; the answer can be secret, so it goes to the alpha as it is)
local function Range(m, unit, s)
    local root = m.block.root
    if not s.rangeFade or unit == "player" then root:SetAlpha(1) return end
    local ok, inRange, checked = pcall(UnitInRange, unit)
    if not ok then root:SetAlpha(1) return end
    if Secret(inRange) or Secret(checked) then
        if root.SetAlphaFromBoolean and Try(root.SetAlphaFromBoolean, root, inRange, 1, 0.45) then return end
        root:SetAlpha(1)
        return
    end
    root:SetAlpha((checked and not inRange) and 0.45 or 1)
end

local function RefreshMember(m, s, shape, i)
    local unit = preview and "player" or m.unit
    if not m.button:IsVisible() then return end
    m.block:Refresh(unit, shape)
    if preview then m.block.name:SetText(("Party %d"):format(i)) end
    -- offline / a ghost: said in words, the line grey or blue
    if not preview and Bool(UnitIsConnected, unit) == false then
        m.block.hpNum:SetText(PLAYER_OFFLINE or "Offline")
        m.block.hpNum:SetTextColor(0.6, 0.6, 0.6)
        m.block.hpPct:SetText("")
        m.block.root:SetAlpha(0.5)
    else
        if Bool(UnitIsGhost, unit) then
            m.block.hpNum:SetText(_G.GHOST or "Ghost")
            m.block.hpNum:SetTextColor(0.5, 0.6, 1)
        end
        Range(m, unit, s)
    end
    -- someone's attention on them: the rim red
    local threat = Bool(UnitThreatSituation, unit)
    if type(threat) == "number" and threat >= 2 then
        m.block.tile.rim:SetVertexColor(THREAT[1], THREAT[2], THREAT[3], 1)
    end
    m.beat:Update(unit, s.lowHealth)
    Tint(m, unit, s.lowHealth)
    Icons(m, unit, s)
    -- debuffs: the ones you can dispel, all, or none
    IMF.AuraShow(m.debuffs, s.debuffs == "dispel" and unit or nil)
    IMF.AuraShow(m.debuffsAll, s.debuffs == "all" and unit or nil)
    -- the pet
    if s.showPets and m.petButton:IsVisible() then
        m.pet:Refresh(m.petUnit, shape)
        m.petBeat:Update(m.petUnit, s.lowHealth)
    end
end

local guard = IMF.Guard("The party frames")
local since = STEP
holder:SetScript("OnUpdate", function(_, elapsed)
    since = since + elapsed
    if since < STEP then return end
    since = 0
    guard(function()
        local s = IMF.DB("party")
        if pending then Layout() end
        local shape = Shape(s)
        for i, m in ipairs(members) do RefreshMember(m, s, shape, i) end
    end)
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function()
    if pending then guard(Layout) end
end)

---------------------------------------------------------------------------
-- Settings applied
---------------------------------------------------------------------------
local GAME_PARTY = { "PartyFrame", "CompactPartyFrame", "PartyMemberFrame1", "PartyMemberFrame2", "PartyMemberFrame3",
    "PartyMemberFrame4" }
-- The raid frames' manager (the tab on the screen's left edge, its toggle in
-- its middle) and their container show as soon as you're in a party, even
-- with raid-style party frames off: drawn at 0 with the party frames, but
-- only while you're not in a raid (ours don't draw a raid, and the manager
-- holds the raid's markers and ready check).
local GAME_RAID = { "CompactRaidFrameManager", "CompactRaidFrameContainer" }

local function HideRaidBits()
    local s = IMF.DB("party")
    local inRaid = IsInRaid and IsInRaid() or false
    local hide = (s.enabled and s.hideGame and not inRaid) and true or false
    for _, n in ipairs(GAME_RAID) do
        local f = _G[n]
        if f then IMF.FadeFor(f, "party", hide) end
    end
end

-- (fading isn't protected, so this follows the group in a fight too)
local roster = CreateFrame("Frame")
roster:RegisterEvent("GROUP_ROSTER_UPDATE")
roster:RegisterEvent("PLAYER_ENTERING_WORLD")
roster:SetScript("OnEvent", function() guard(HideRaidBits) end)

-- The default place: the screen's top left
local function DefaultPlace(s)
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    s.x = math.floor(-w / 2 + 40 + (s.width or 120) / 2)
    s.y = math.floor(h / 2 - 120 - 150)
    s.placed = true
end

function PF.Apply()
    local s = IMF.DB("party")
    if not s.placed then DefaultPlace(s) end
    if InCombatLockdown and InCombatLockdown() then pending = true return end
    IMF.Place(holder, "party")
    for _, n in ipairs(GAME_PARTY) do
        local f = _G[n]
        if f then IMF.FadeFor(f, "party", (s.enabled and s.hideGame) and true or false) end
    end
    HideRaidBits()
    Layout()
    since = STEP
end

-- /imf party: every place filled with you, to see and arrange them
function PF.Preview()
    if InCombatLockdown and InCombatLockdown() then IMF.Print("not in a fight.") return end
    preview = not preview
    for _, m in ipairs(members) do
        if preview then
            UnregisterUnitWatch(m.button)
            m.button:SetAttribute("unit", "player")
            m.button:Show()
        else
            m.button:SetAttribute("unit", m.unit)
            RegisterUnitWatch(m.button)
        end
    end
    Layout()
    IMF.Print(preview and "party preview on (/imf party again to end it)." or "party preview off.")
end
