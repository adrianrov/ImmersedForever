-- The compass: a slim strip that turns with you. The cardinal points and
-- ticks slide past its middle; diamonds mark your focused quest (with the
-- yards to it) and your other tracked quests; dots in your party's class
-- colours mark your group, their names over them (a raid marker in place of
-- the dot for a member who has one; the game gives no place for anything
-- else that's marked). Something behind you waits at the nearer edge, dimmed. Gone where the game hides your position
-- (instances).
local IMF = ImmersedForever
local Geo = IMF.Geo

local C = IMF.Module("Compass")

local H = 30
local PAD = 14                 -- markers stop this far inside the ends
local EDGE_FADE = 70           -- the strip fades out over this much at each end
local POLL = 0.1
local FADE = 5

local frame = CreateFrame("Frame", "ImmersedForeverCompass", UIParent)
frame:SetSize(IMF.DEFAULTS.compass.width, H)
frame:SetFrameStrata("LOW")
frame:EnableMouse(false)
frame:SetAlpha(0)
frame:Hide()

-- (the strip: a dark band fading at both ends)
local bgL = frame:CreateTexture(nil, "BACKGROUND")
local bgM = frame:CreateTexture(nil, "BACKGROUND")
local bgR = frame:CreateTexture(nil, "BACKGROUND")
for _, t in ipairs({ bgL, bgM, bgR }) do t:SetTexture(IMF.WHITE) end
bgL:SetPoint("TOPLEFT")
bgL:SetPoint("BOTTOMLEFT")
bgL:SetWidth(EDGE_FADE)
bgR:SetPoint("TOPRIGHT")
bgR:SetPoint("BOTTOMRIGHT")
bgR:SetWidth(EDGE_FADE)
bgM:SetPoint("TOPLEFT", bgL, "TOPRIGHT")
bgM:SetPoint("BOTTOMRIGHT", bgR, "BOTTOMLEFT")

-- (a thin rule along its foot, and a notch over its middle: where you face)
local rule = frame:CreateTexture(nil, "BORDER")
rule:SetTexture(IMF.WHITE)
rule:SetHeight(1)
rule:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", EDGE_FADE * 0.5, 0)
rule:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -EDGE_FADE * 0.5, 0)
local notch = frame:CreateTexture(nil, "OVERLAY", nil, 6)
notch:SetTexture(IMF.WHITE)
notch:SetSize(7, 7)
notch:SetRotation(math.rad(45))
notch:SetPoint("CENTER", frame, "TOP", 0, 0)

-- (a soft glow behind the notch while you face your focused quest)
local aim = frame:CreateTexture(nil, "BORDER", nil, 1)
aim:SetSize(70, 34)
aim:SetPoint("CENTER", frame, "CENTER", 0, 0)
aim:SetBlendMode("ADD")
if not pcall(aim.SetTexture, aim, "Interface\\CharacterFrame\\TempPortraitAlphaMask") then aim:SetTexture(IMF.WHITE) end
aim:SetAlpha(0)
local aimA = 0

local function SetBand(alpha)
    local ok = pcall(function()
        bgL:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, alpha))
        bgR:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, alpha), CreateColor(0, 0, 0, 0))
    end)
    if not ok then
        bgL:SetVertexColor(0, 0, 0, alpha * 0.5)
        bgR:SetVertexColor(0, 0, 0, alpha * 0.5)
    end
    bgM:SetVertexColor(0, 0, 0, alpha)
end

-- (the ticks every 15 degrees, the eight points' letters every 45)
local LETTERS = { [0] = "N", [45] = "NE", [90] = "E", [135] = "SE", [180] = "S", [225] = "SW", [270] = "W", [315] = "NW" }
local ticks = {}
for deg = 0, 345, 15 do
    local t = { deg = deg, bearing = math.rad(deg) }
    t.mark = frame:CreateTexture(nil, "ARTWORK")
    t.mark:SetTexture(IMF.WHITE)
    local major = deg % 90 == 0
    t.mark:SetSize(1, (deg % 45 == 0) and 7 or 4)
    -- (between the letters: a tiny cut rune, a diamond, in place of the tick)
    if deg % 45 ~= 0 then
        t.rune = frame:CreateTexture(nil, "ARTWORK")
        t.rune:SetTexture(IMF.WHITE)
        t.rune:SetSize(3, 3)
        t.rune:SetRotation(math.rad(45))
    end
    if LETTERS[deg] then
        t.text = IMF.Text(frame, IMF.FONT, major and 15 or 11)
        t.text:SetText(LETTERS[deg])
    end
    ticks[#ticks + 1] = t
end

-- (markers: pooled)
local markers = {}
local function Marker(i)
    local m = markers[i]
    if m then return m end
    m = CreateFrame("Frame", nil, frame)
    m:SetSize(16, 16)
    m:SetFrameLevel(frame:GetFrameLevel() + 2)
    m.rim = m:CreateTexture(nil, "ARTWORK", nil, 1)
    m.rim:SetTexture(IMF.WHITE)
    m.rim:SetPoint("CENTER")
    m.rim:SetVertexColor(0, 0, 0, 0.85)
    m.fill = m:CreateTexture(nil, "ARTWORK", nil, 2)
    m.fill:SetTexture(IMF.WHITE)
    m.fill:SetPoint("CENTER")
    m.dot = m:CreateTexture(nil, "ARTWORK", nil, 2)
    m.dot:SetPoint("CENTER")
    m.dotRim = m:CreateTexture(nil, "ARTWORK", nil, 1)
    -- (a raid marker set on a party member: star, circle... skull, in place of the dot)
    m.mark = m:CreateTexture(nil, "ARTWORK", nil, 3)
    m.mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    m.mark:SetPoint("CENTER")
    m.mark:Hide()
    -- (your own tag on them, PartyTags.lua: over the raid marker's claim)
    m.tag = m:CreateTexture(nil, "ARTWORK", nil, 3)
    m.tag:SetPoint("CENTER")
    m.tag:Hide()
    m.dotRim:SetPoint("CENTER")
    local ok = pcall(function()
        m.dot:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        m.dotRim:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    end)
    if not ok then
        m.dot:SetTexture(IMF.WHITE)
        m.dotRim:SetTexture(IMF.WHITE)
    end
    m.dotRim:SetVertexColor(0, 0, 0, 0.9)
    m.over = IMF.Text(m, IMF.FONT_PLAIN, 10, "OUTLINE")
    m.over:SetPoint("BOTTOM", m, "TOP", 0, 1)
    m.under = IMF.Text(m, IMF.FONT_PLAIN, 10, "OUTLINE")
    m.under:SetPoint("TOP", m, "BOTTOM", 0, -1)
    markers[i] = m
    return m
end

local function Diamond(m, size, r, g, b, a)
    m.dot:Hide()
    m.dotRim:Hide()
    m.rim:Show()
    m.fill:Show()
    m.rim:SetSize(size + 3, size + 3)
    m.rim:SetRotation(math.rad(45))
    m.fill:SetSize(size, size)
    m.fill:SetRotation(math.rad(45))
    m.fill:SetVertexColor(r, g, b, a)
end

local function Dot(m, size, r, g, b, a)
    m.rim:Hide()
    m.fill:Hide()
    m.dot:Show()
    m.dotRim:Show()
    m.dotRim:SetSize(size + 3, size + 3)
    m.dot:SetSize(size, size)
    m.dot:SetVertexColor(r, g, b, a)
end

---------------------------------------------------------------------------
-- Reading and drawing
---------------------------------------------------------------------------
local since = POLL
local shownFacing   -- (the facing drawn: eased toward the game's, Facing below)
local alpha = 0
local ready = false
local items = {}   -- this tick's markers: { kind, east, north, yards, name, unit, dead }
local guard = IMF.Guard("The compass")

local function Short(yards)
    local n, metric = IMF.DistanceNumber(yards)
    return metric and (n .. "m") or n
end

local function Read(s)
    for i = #items, 1, -1 do items[i] = nil end
    ready = Geo.Update()
    if not ready then shownFacing = nil end
    if IMF.unlocked and not ready then
        ready = true
        Geo.me.facing = Geo.me.facing or 0
    end
    if not ready then return end
    if not Geo.me.ok then
        -- (unlocked with nothing to read: sample markers to place it by)
        items[1] = { kind = "focus", east = 60, north = 120, yards = 135 }
        items[2] = { kind = "party", east = -40, north = 30, yards = 50, name = "Buddy" }
        return
    end
    local focus, others = Geo.Quests()
    local function Add(kind, t, extra)
        local east, north = Geo.FromMe(t.continent, t.wx, t.wy)
        if east then
            local it = extra or {}
            it.kind, it.east, it.north, it.quest = kind, east, north, t.quest
            it.yards = math.sqrt(east * east + north * north)
            items[#items + 1] = it
        end
    end
    if s.showOtherQuests then
        for _, t in ipairs(others) do Add("quest", t) end
    end
    if s.showParty then
        for _, p in ipairs(Geo.Party()) do
            items[#items + 1] = { kind = "party", east = p.east, north = p.north, yards = p.yards,
                name = IMF.DisplayName(p.unit, s.nameFormat) or p.name, unit = p.unit, dead = p.dead }
        end
    end
    if focus then Add("focus", focus) end   -- (last: drawn on top)
end

local function Draw(s)
    local W = frame:GetWidth()
    local half = math.rad(math.max(60, math.min(360, s.fov)) / 2)
    local reach = W / 2 - PAD
    local function X(turn)
        local edge = math.abs(turn) > half
        local t = math.max(-half, math.min(half, turn))
        return t / half * reach, edge
    end
    local function EdgeAlpha(x)
        local d = W / 2 - math.abs(x)
        return math.max(0, math.min(1, (d - 8) / EDGE_FADE))
    end
    -- ticks and letters
    local tr, tg, tb = IMF.Color(s.tickColor, "white")
    local lr, lg, lb = IMF.Color(s.letterColor, "gold")
    for _, t in ipairs(ticks) do
        local turn = Geo.TurnToBearing(t.bearing)
        local visible = math.abs(turn) <= half
        if visible then
            local x = turn / half * reach
            local a = EdgeAlpha(x)
            local rune = t.rune and s.runes
            t.mark:ClearAllPoints()
            t.mark:SetPoint("BOTTOM", frame, "BOTTOM", x, 1)
            t.mark:SetVertexColor(tr, tg, tb, 0.7 * a)
            t.mark:SetShown(not rune)
            if t.rune then
                t.rune:SetShown(rune and true or false)
                if rune then
                    t.rune:ClearAllPoints()
                    t.rune:SetPoint("CENTER", frame, "BOTTOM", x, 5)
                    t.rune:SetVertexColor(tr, tg, tb, 0.8 * a)
                end
            end
            if t.text then
                t.text:ClearAllPoints()
                t.text:SetPoint("CENTER", frame, "CENTER", x, 2)
                t.text:SetTextColor(lr, lg, lb, a)
                t.text:Show()
            end
        else
            t.mark:Hide()
            if t.rune then t.rune:Hide() end
            if t.text then t.text:Hide() end
        end
    end
    rule:SetVertexColor(tr, tg, tb, 0.35)
    notch:SetVertexColor(lr, lg, lb, 0.9)
    -- markers
    local qr, qg, qb = IMF.Color(s.questColor, "gold")
    local orr, og, ob = IMF.Color(s.otherQuestColor, "white")
    local n = 0
    local k = math.min(1, (frame.dt or 0.016) * 16)
    for _, it in ipairs(items) do
        n = n + 1
        local m = Marker(n)
        local x, edge = X(Geo.Turn(it.east, it.north))
        local a = edge and 0.55 or 1
        -- (eased toward its spot: the positions come a few times a second; a new
        -- target for this marker jumps straight there)
        local key = it.kind .. (it.unit or it.quest or "")
        if m.key ~= key or not m.x or math.abs(x - m.x) > W / 2 then
            m.key, m.x = key, x
        else
            m.x = m.x + (x - m.x) * k
        end
        x = m.x
        if m.px == nil or math.abs(m.px - x) > 0.05 then
            m.px = x
            m:ClearAllPoints()
            m:SetPoint("CENTER", frame, "CENTER", x, 0)
        end
        m.over:SetText("")
        m.under:SetText("")
        m.tag:Hide()
        if it.kind ~= "party" then m.mark:Hide() end
        if it.kind == "focus" then
            Diamond(m, 11, qr, qg, qb, a)
            if s.showDistance then
                m.under:SetText(Short(it.yards))
                m.under:SetTextColor(qr, qg, qb, a)
            end
        elseif it.kind == "quest" then
            Diamond(m, 7, orr, og, ob, 0.8 * a)
        else
            local r, g, b
            if s.partyColor == "class" and it.unit then r, g, b = IMF.ClassColor(it.unit) end
            if not r then r, g, b = IMF.Color(s.partyColor ~= "class" and s.partyColor or "teal", "teal") end
            if it.dead then r, g, b = 0.5, 0.5, 0.5 end
            local tag = it.unit and IMF.DB("tags").compass and IMF.PartyTags.For(it.unit)
            if tag and IMF.PartyTags.Draw(m.tag, tag) then
                m.rim:Hide()
                m.fill:Hide()
                m.dot:Hide()
                m.dotRim:Hide()
                m.mark:Hide()
                m.tag:SetSize(20, 20)
                m.tag:SetAlpha(a)
                m.tag:Show()
            elseif s.raidMarks and it.unit and IMF.RaidMark(m.mark, it.unit) then
                m.rim:Hide()
                m.fill:Hide()
                m.dot:Hide()
                m.dotRim:Hide()
                m.mark:SetSize(18, 18)
                m.mark:SetAlpha(a)
                m.mark:Show()
            else
                m.mark:Hide()
                Dot(m, 9, r, g, b, a)
            end
            if s.showPartyNames and it.name then
                m.over:SetText(it.name)
                m.over:SetTextColor(r, g, b, a)
            end
            if s.showDistance then
                m.under:SetText(Short(it.yards))
                m.under:SetTextColor(1, 1, 1, 0.8 * a)
            end
        end
        m:Show()
    end
    for i = n + 1, #markers do
        markers[i]:Hide()
        markers[i].key = nil
    end
    -- the glow: facing the focused quest within a few degrees
    local facing = false
    if s.facingGlow then
        for _, it in ipairs(items) do
            if it.kind == "focus" and math.abs(Geo.Turn(it.east, it.north)) < math.rad(10) then facing = true end
        end
    end
    aimA = aimA + ((facing and 0.35 or 0) - aimA) * k
    aim:SetVertexColor(qr, qg, qb)
    aim:SetAlpha(aimA)
end

-- Where you face, read every frame (the positions only change a few times a
-- second, the facing every frame: reading it with them made the strip step)
-- and eased a touch so a quick turn of the stick glides instead of snapping
local SMOOTH_TURN = 22
local function Facing(elapsed)
    local raw = GetPlayerFacing and GetPlayerFacing()
    if not IMF.Number(raw) then return end
    if not shownFacing then
        shownFacing = raw
    else
        local d = (raw - shownFacing + math.pi) % (2 * math.pi) - math.pi
        shownFacing = shownFacing + d * math.min(1, elapsed * SMOOTH_TURN)
    end
    Geo.me.facing = shownFacing
end

local function Tick(elapsed)
    local s = IMF.DB("compass")
    since = since + elapsed
    if since >= POLL then
        since = 0
        Read(s)
    end
    if ready then Facing(elapsed) end
    local want = ready and not (s.hideInCombat and IMF.InCombat() and not IMF.unlocked)
        and not (IMF.Flag(UnitOnTaxi, "player") and not IMF.unlocked)
    alpha = alpha + ((want and 1 or 0) - alpha) * math.min(1, elapsed * FADE)
    frame:SetAlpha(alpha)
    frame.dt = elapsed
    if ready and alpha > 0.01 then Draw(s) end
end

frame:SetScript("OnUpdate", function(_, elapsed) guard(Tick, elapsed) end)

IMF.Movable(frame, "compass", "Compass")

function C.Apply()
    local s = IMF.DB("compass")
    frame:SetWidth(math.max(200, math.min(1200, s.width or 440)))
    IMF.Place(frame, "compass")
    SetBand(math.max(0, math.min(1, s.bgAlpha or 0.55)))
    since = POLL
    frame:SetShown(s.enabled and true or false)
end
