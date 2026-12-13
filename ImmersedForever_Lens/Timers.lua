-- The game's timer bars (its "mirror timers": your breath under water,
-- fatigue out in deep water, feign death) in the banners' look, under the
-- header: a diamond with the timer's picture on a rule that is the bar,
-- draining in to the middle from both ends, its name over it and the seconds
-- left under it. Blue for breath, orange for fatigue, gold for the rest.
-- The game's bars are drawn at 0 while these show (never touched). A time
-- the game keeps secret (in a fight) is passed straight to the bars, so
-- they still run; only the seconds are left out then.
-- While your breath runs down, the player frame lets bubbles rise
-- (PlayerFrame.lua reads IMF.underwater).
local IMF = ImmersedForever
local Secret = IMF.Secret

local TM = IMF.Module("Timers")

local ROOT2 = math.sqrt(2)
local KINDS = {
    BREATH = { name = "Breath", color = { 0.35, 0.65, 1 }, icon = "Interface\\Icons\\Spell_Shadow_DemonBreath" },
    EXHAUSTION = { name = "Fatigue", color = { 1, 0.55, 0.15 }, icon = "Interface\\Icons\\Ability_Rogue_Sprint" },
    FEIGNDEATH = { name = "Feign Death", color = { 1, 0.82, 0.45 }, icon = "Interface\\Icons\\Ability_Rogue_FeignDeath" },
}
KINDS.FLIGHT = { name = "Flight", color = { 0.95, 0.8, 0.4 }, icon = "Interface\\Icons\\Ability_Mount_Gryphon_01" }
local OTHER = { name = nil, color = { 1, 0.82, 0.45 }, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01" }
local BAR_W, BAR_H, DIAMOND = 150, 5, 30

local holder = CreateFrame("Frame", "ImmersedForeverTimers", UIParent)
-- (as tall as one bar: the box Edit layout shows)
holder:SetSize(BAR_W * 2 + DIAMOND, 40)
holder:SetFrameStrata("LOW")
IMF.Movable(holder, "timers", "Timer bars")
holder:EnableMouse(false)

IMF.underwater = false

local bars = {}
-- What the game has running: timer name -> { value, max, scale, paused, label }
-- (and our flight: custom, its value and words set by us)
local running = {}
local function NewBar()
    local b = CreateFrame("Frame", nil, holder)
    b:SetSize(BAR_W * 2 + DIAMOND, 58)
    b:SetAlpha(0)
    -- (the bar: two halves, each draining in to the diamond)
    local function Half(reverse)
        local sb = CreateFrame("StatusBar", nil, b)
        sb:SetStatusBarTexture(IMF.WHITE)
        sb:SetSize(BAR_W, BAR_H)
        pcall(sb.SetReverseFill, sb, reverse)
        sb.track = sb:CreateTexture(nil, "BACKGROUND")
        sb.track:SetAllPoints()
        sb.track:SetColorTexture(0.05, 0.05, 0.07, 0.75)
        sb.edge = sb:CreateTexture(nil, "OVERLAY")
        sb.edge:SetTexture(IMF.WHITE)
        sb.edge:SetHeight(1)
        sb.edge:SetPoint("BOTTOMLEFT", sb, "TOPLEFT", 0, 0)
        sb.edge:SetPoint("BOTTOMRIGHT", sb, "TOPRIGHT", 0, 0)
        sb.edge:SetVertexColor(1, 0.82, 0.45, 0.35)
        return sb
    end
    -- (left half fills from the middle out to the left: reverse; the right one plain)
    b.left, b.right = Half(true), Half(false)
    b.left:SetPoint("RIGHT", b, "CENTER", -DIAMOND * 0.35, 4)
    b.right:SetPoint("LEFT", b, "CENTER", DIAMOND * 0.35, 4)
    b.diamond = IMF.BannerDiamond(b, DIAMOND)
    b.diamond:SetPoint("CENTER", b, "CENTER", 0, 4)
    b.diamond:SetFrameLevel(b.left:GetFrameLevel() + 3)
    b.label = IMF.Text(b, IMF.FONT, 14)
    b.label:SetPoint("BOTTOM", b.diamond, "TOP", 0, 4)
    b.seconds = IMF.Text(b, IMF.FONT_PLAIN, 12, "OUTLINE")
    b.seconds:SetPoint("TOP", b.diamond, "BOTTOM", 0, -3)
    b.seconds:SetTextColor(1, 1, 1)
    b.alpha = 0
    return b
end


-- (seconds with their unit: "42s", "1m 05s")
local function MinSec(sec)
    sec = math.max(0, math.floor(sec + 0.5))
    return ("%dm %02ds"):format(math.floor(sec / 60), sec % 60)
end
local function Clock(sec)
    sec = math.max(0, math.ceil(sec))
    if sec < 60 then return sec .. "s" end
    return ("%dm %02ds"):format(math.floor(sec / 60), sec % 60)
end

---------------------------------------------------------------------------
-- The flight: where you're flying to, picked at the flight master (the
-- game's TakeTaxiNode, read after it), and how far: a route flown before
-- by its time (learned on landing, kept), a new one by how much nearer
-- its end you are, the time left guessed from your pace so far
---------------------------------------------------------------------------
local flight          -- { key, dest, mapID, sx, sy, dx, dy, start, known, near }
local function Pos(mapID)
    if not (C_Map and C_Map.GetPlayerMapPosition and mapID) then return end
    local ok, p = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
    if ok and p and p.GetXY then
        local x, y = p:GetXY()
        if type(x) == "number" and not Secret(x) and type(y) == "number" and not Secret(y) then return x, y end
    end
end
local function OnTakeTaxi(slot)
    if not IMF.DB("timers").flight then return end
    local ok, dest = pcall(TaxiNodeName, slot)
    if not ok or type(dest) ~= "string" or Secret(dest) then return end
    local from
    for i = 1, (NumTaxiNodes and NumTaxiNodes() or 0) do
        local okT, kind = pcall(TaxiNodeGetType, i)
        if okT and kind == "CURRENT" then from = TaxiNodeName(i) break end
    end
    local mapID = GetTaxiMapID and GetTaxiMapID()
    local okP, dx, dy = false, nil, nil
    if C_TaxiMap and C_TaxiMap.GetAllTaxiNodes and mapID then
        local okN, nodes = pcall(C_TaxiMap.GetAllTaxiNodes, mapID)
        if okN and type(nodes) == "table" then
            for _, n in ipairs(nodes) do
                if n.slotIndex == slot and n.position and n.position.GetXY then
                    dx, dy = n.position:GetXY()
                    okP = true
                end
            end
        end
    end
    if not okP then okP, dx, dy = pcall(TaxiNodePosition, slot) end
    local sx, sy = Pos(mapID)
    local key = tostring(from or "?") .. " > " .. dest
    flight = { key = key, dest = dest:match("^([^,]+)") or dest, mapID = mapID, sx = sx, sy = sy,
        dx = okP and dx or nil, dy = okP and dy or nil, start = nil, known = IMF.DB("timers").flights[key], near = 1 }
end
if hooksecurefunc and _G.TakeTaxiNode then pcall(hooksecurefunc, "TakeTaxiNode", OnTakeTaxi) end

local wasOnTaxi = false
local function FlightTick()
    local on = UnitOnTaxi and UnitOnTaxi("player") and true or false
    if on and not wasOnTaxi and flight then flight.start = GetTime() end
    if not on and flight and flight.start and (GetTime() - flight.start) > 1 then
        -- (landed: the route's time kept for next time)
        local took = GetTime() - flight.start
        if took > 5 then IMF.DB("timers").flights[flight.key] = math.floor(took + 0.5) end
        flight = nil
    end
    wasOnTaxi = on
    if not (on and flight and flight.start and IMF.DB("timers").flight) then
        running.FLIGHT = nil
        return
    end
    local gone = GetTime() - flight.start
    local left, frac, text
    if flight.known then
        left = math.max(0, flight.known - gone)
        frac = left / flight.known
        text = MinSec(left) .. " left of " .. MinSec(flight.known)
    else
        local x, y = Pos(flight.mapID)
        if x and flight.dx and flight.sx then
            local d0 = math.sqrt((flight.dx - flight.sx) ^ 2 + (flight.dy - flight.sy) ^ 2)
            local d = math.sqrt((flight.dx - x) ^ 2 + (flight.dy - y) ^ 2)
            if d0 > 0 then flight.near = math.min(flight.near, math.max(0, d / d0)) end
        end
        frac = flight.near
        if frac < 0.95 and gone > 3 then
            local est = gone * frac / (1 - frac)
            text = "~" .. MinSec(est) .. " left of ~" .. MinSec(gone + est)
        else
            -- (no reading yet: how long you've flown, a first trip timed for next time)
            text = MinSec(gone) .. " (first trip: timing it)"
        end
    end
    local kind = KINDS.FLIGHT
    kind.icon = (UnitFactionGroup and UnitFactionGroup("player") == "Horde") and "Interface\\Icons\\Ability_Mount_Wyvern_01"
        or "Interface\\Icons\\Ability_Mount_Gryphon_01"
    running.FLIGHT = running.FLIGHT or { custom = true, max = 1000 }
    running.FLIGHT.value = frac * 1000
    running.FLIGHT.label = flight.dest
    running.FLIGHT.text = text
end

local function Read(name)
    for i = 1, (_G.MIRRORTIMER_NUMTIMERS or 3) do
        if GetMirrorTimerInfo then
            local ok, timer, value, max, scale, paused, label = pcall(GetMirrorTimerInfo, i)
            if ok and timer == name then return value, max, scale, paused, label end
        end
    end
end

local function Ordered()
    local list = {}
    for name in pairs(running) do list[#list + 1] = name end
    table.sort(list, function(a, b)
        if a == "BREATH" then return true elseif b == "BREATH" then return false end
        if a == "FLIGHT" then return false elseif b == "FLIGHT" then return true end
        return a < b
    end)
    return list
end

local function Tick(elapsed)
    local s = IMF.DB("timers")
    FlightTick()
    local list = Ordered()
    local k = math.min(1, elapsed * 6)
    local under = false
    for i = 1, math.max(#list, #bars) do
        local name = list[i]
        local b = bars[i]
        if name and not b then
            b = NewBar()
            bars[i] = b
        end
        if b then
            b:ClearAllPoints()
            b:SetPoint("TOP", holder, "TOP", 0, -(i - 1) * 62)
            local goal = name and 1 or 0
            b.alpha = b.alpha + (goal - b.alpha) * k
            if b.alpha < 0.01 and goal == 0 then b.alpha = 0 end
            b:SetAlpha(b.alpha)
            if name then
                local r = running[name]
                local kind = KINDS[name] or OTHER
                if b.kind ~= name then
                    b.kind = name
                    b.diamond.icon:SetTexture(kind.icon)
                    b.diamond.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
                    local c = kind.color
                    b.left:SetStatusBarColor(c[1], c[2], c[3])
                    b.right:SetStatusBarColor(c[1], c[2], c[3])
                    b.label:SetTextColor(c[1], c[2], c[3])
                end
                local label = (r.custom and r.label) or kind.name or (type(r.label) == "string" and not Secret(r.label) and r.label) or ""
                b.label:SetText(label)
                -- (the value straight from the game: a secret is fine for the bars)
                -- (the game's own timers only: it errors on a name it doesn't run)
                local value, max = nil, r.max
                if not (r.demo or r.custom) and GetMirrorTimerProgress then
                    local ok, v = pcall(GetMirrorTimerProgress, name)
                    if ok then value = v end
                end
                if value == nil then value = r.value end
                for _, half in ipairs({ b.left, b.right }) do
                    IMF.Try(half.SetMinMaxValues, half, 0, max or 1)
                    IMF.Try(half.SetValue, half, value or 0)
                end
                if r.custom then
                    b.seconds:SetText(r.text or "")
                elseif type(value) == "number" and not Secret(value) then
                    b.seconds:SetText(Clock(value / 1000))
                else
                    b.seconds:SetText("")
                end
                -- (running down, and fast when it's nearly gone: the diamond beats)
                local low = not r.custom and type(value) == "number" and not Secret(value) and type(max) == "number" and not Secret(max)
                    and max > 0 and value / max < 0.25
                b.diamond.glow:SetVertexColor(1, 0.25, 0.2)
                b.diamond.glow:SetAlpha(low and (0.35 + 0.35 * math.sin(GetTime() * 9)) or 0)
                if name == "BREATH" and not r.paused and (type(r.scale) ~= "number" or Secret(r.scale) or r.scale < 0) then
                    under = true
                end
            end
        end
    end
    IMF.underwater = under
end

-- (an error says so once and the bars keep going, rather than freezing on screen)
local told = false
holder:SetScript("OnUpdate", function(_, elapsed)
    if not IMF.DB("timers").enabled then return end
    local ok, err = pcall(Tick, elapsed)
    if not ok then
        running.FLIGHT, flight = nil, nil
        if not told then
            told = true
            IMF.Print("The timer bars hit an error (they carry on): " .. tostring(err))
        end
    end
end)

local function Start(name, value, max, scale, paused, label)
    if type(name) ~= "string" then return end
    running[name] = { value = value, max = max, scale = scale, paused = (paused == 1 or paused == true), label = label }
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "MIRROR_TIMER_START", "MIRROR_TIMER_STOP", "MIRROR_TIMER_PAUSE", "PLAYER_ENTERING_WORLD" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, a, ...)
    if event == "MIRROR_TIMER_START" then
        Start(a, ...)
    elseif event == "MIRROR_TIMER_STOP" then
        if type(a) == "string" then running[a] = nil end
    elseif event == "MIRROR_TIMER_PAUSE" then
        if type(a) == "string" and running[a] then running[a].paused = (... == 1 or ... == true) end
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- (timers already running: a /reload under water)
        running = {}
        for i = 1, (_G.MIRRORTIMER_NUMTIMERS or 3) do
            if GetMirrorTimerInfo then
                local ok, timer, value, max, scale, paused, label = pcall(GetMirrorTimerInfo, i)
                if ok and type(timer) == "string" and timer ~= "UNKNOWN" and not Secret(timer) and type(max) == "number"
                    and not Secret(max) and max > 0 then
                    Start(timer, value, max, scale, paused, label)
                end
            end
        end
    end
end)

-- (the game's own bars: MirrorTimer1-3, or the newer container)
local GAME_BARS = { "MirrorTimer1", "MirrorTimer2", "MirrorTimer3", "MirrorTimerContainer" }
function TM.Apply()
    local s = IMF.DB("timers")
    local banner = _G.ImmersedForeverBanner
    holder:ClearAllPoints()
    if banner and s.dock then
        holder:SetScale(s.scale or 1)
        holder:SetPoint("TOP", banner, "CENTER", 0, -(s.offset or 70))
    else
        IMF.Place(holder, "timers")
    end
    for _, n in ipairs(GAME_BARS) do
        local f = _G[n]
        if f then IMF.FadeFor(f, "timers", (s.enabled and s.hideGame) and true or false) end
    end
    holder:SetShown(s.enabled and true or false)
    if not s.enabled then IMF.underwater = false end
end

-- /imf timers: a breath bar for a few seconds, to see it
function TM.Demo()
    running.BREATH = { value = 60000, max = 60000, scale = -1, paused = false, label = "Breath", demo = GetTime() }
    local t0 = GetTime()
    local f = CreateFrame("Frame")
    f:SetScript("OnUpdate", function(self)
        local left = 60000 - (GetTime() - t0) * 6000
        if left <= 0 or not running.BREATH or not running.BREATH.demo then
            running.BREATH = nil
            self:SetScript("OnUpdate", nil)
            return
        end
        running.BREATH.value = left
    end)
end
