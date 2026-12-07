-- The quest arrow: the gem pointing the way to your focused quest (or, with
-- none focused, your first tracked quest with a place), the quest's name over
-- it and the yards left under it. Green when you head its way, through
-- yellow and orange to red turned away (or one colour of your choice). In a
-- fight: the gem alone, small and plain. Gone on a flight path, while dead,
-- in an instance, and once you're there.
local IMF = ImmersedForever
local Geo, Gem = IMF.Geo, IMF.Gem

local QA = IMF.Module("QuestArrow")

local ARRIVED = 8                 -- yards: there
local ON_COURSE = math.rad(20)    -- headed its way within this
local TURN, FADE, POLL = 10, 4, 0.1
local CALM_SIZE = 0.6             -- the gem's size in a fight
-- (the game's colours of a monster's level: green on course, yellow, orange, red turned away)
local WAY_COLORS = { { 0.25, 0.75, 0.25 }, { 1, 0.82, 0 }, { 1, 0.5, 0.25 }, { 1, 0.1, 0.1 } }

local frame = CreateFrame("Frame", "ImmersedForeverQuestArrow", UIParent)
frame:SetSize(240, 130)
frame:SetFrameStrata("LOW")
frame:EnableMouse(false)
frame:SetAlpha(0)
frame:Hide()

local holder = CreateFrame("Frame", nil, frame)
holder:SetSize(1, 1)
holder:SetPoint("CENTER", frame, "CENTER", 0, -Gem.RAISE * 0.5)
local gem = Gem.New(holder)

local name = IMF.Text(frame, IMF.FONT, 15)
name:SetPoint("BOTTOM", frame, "CENTER", 0, 34)
name:SetWidth(420)
local yards = IMF.Text(frame, IMF.FONT, 14)
yards:SetPoint("TOP", frame, "CENTER", 0, -26)
local words = IMF.Text(frame, IMF.FONT, 12)
words:SetPoint("TOP", yards, "BOTTOM", 0, -2)
words:SetWidth(420)

IMF.Movable(frame, "arrow", "Quest arrow")

local shown = { angle = nil, alpha = 0, on = 0, calm = 0 }
local goalAngle, info
local since = POLL
local guard = IMF.Guard("The quest arrow")
local probe

local function Quiet()
    return IMF.Flag(UnitOnTaxi, "player") or IMF.Flag(UnitIsDeadOrGhost, "player")
end

local function Read()
    goalAngle, info = nil, nil
    if IMF.unlocked then
        goalAngle = 0.5
        info = { name = "Your focused quest", yards = "142" }
        return
    end
    if Quiet() or not Geo.Update() then return end
    local t = Geo.Quests()
    if not t then return end
    local east, north = Geo.FromMe(t.continent, t.wx, t.wy)
    if not east then return end
    local yd = math.sqrt(east * east + north * north)
    local inside = Geo.InQuestArea(t.quest)
    if probe then
        probe = nil
        IMF.Print(("Arrow: quest %d (%s), %d yds, turn %.0f deg, in its area: %s"):format(t.quest,
            t.name or "?", yd, math.deg(Geo.Turn(east, north)), tostring(inside)))
    end
    if yd < ARRIVED or inside then return end
    goalAngle = Geo.Turn(east, north)
    local r = math.floor(yd / 5 + 0.5) * 5
    info = { name = t.name, yards = (r < 1000 and tostring(r) or ("%.1fk"):format(r / 1000)), text = t.text }
end

local wayColor = { 1, 1, 1 }
local function WayColor(off)
    local n = #WAY_COLORS
    local at = math.min(1, off / math.pi) * (n - 1)
    local i = math.min(n - 1, math.floor(at) + 1)
    local f = at - (i - 1)
    local a, b = WAY_COLORS[i], WAY_COLORS[i + 1]
    for k = 1, 3 do wayColor[k] = a[k] + (b[k] - a[k]) * f end
    return wayColor[1], wayColor[2], wayColor[3]
end

local function Turn(a, b, k)
    local d = (b - a + math.pi) % (2 * math.pi) - math.pi
    return a + d * k
end

local function Tick(elapsed)
    local s = IMF.DB("arrow")
    since = since + elapsed
    if since >= POLL then
        since = 0
        Read()
    end
    local goal = goalAngle and 1 or 0
    local k = math.min(1, elapsed * FADE)
    shown.alpha = shown.alpha + (goal - shown.alpha) * k
    if goalAngle then
        shown.angle = shown.angle and Turn(shown.angle, goalAngle, math.min(1, elapsed * TURN)) or goalAngle
        local off = math.abs((shown.angle + math.pi) % (2 * math.pi) - math.pi)
        shown.on = shown.on + ((off < ON_COURSE and 1 or 0) - shown.on) * k
    end
    local fight = (s.combatSmall and IMF.InCombat() and not IMF.unlocked) and 1 or 0
    shown.calm = shown.calm + (fight - shown.calm) * k
    if math.abs(shown.calm - fight) < 0.005 then shown.calm = fight end
    if shown.angle then
        local calm = shown.calm
        local breath = math.sin(GetTime() * 2.5) * (1 - calm)
        local off = math.abs((shown.angle + math.pi) % (2 * math.pi) - math.pi)
        local r, g, b
        if s.colorMode == "fixed" then r, g, b = IMF.Color(s.color, "gold") else r, g, b = WayColor(off) end
        local size = 1 + (CALM_SIZE - 1) * calm
        gem:Draw(shown.angle, Gem.BOB * breath, shown.on * (0.8 + 0.2 * breath), r, g, b, size, calm)
    end
    -- (the words, faded out in a fight)
    local textA = 1 - shown.calm
    if info then
        name:SetText(s.showName and info.name or "")
        yards:SetText(s.showYards and info.yards and (info.yards .. " yds") or "")
        words:SetText(s.showName and info.text or "")
    end
    local tr, tg, tb = IMF.Color(s.textColor, "gold")
    name:SetTextColor(tr, tg, tb, textA)
    yards:SetTextColor(tr, tg, tb, textA)
    words:SetTextColor(tr, tg, tb, textA * 0.85)
    frame:SetAlpha(shown.alpha)
    if shown.alpha < 0.01 and goal == 0 then
        frame:SetAlpha(0)
        shown.angle = nil
    end
end

frame:SetScript("OnUpdate", function(_, elapsed) guard(Tick, elapsed) end)

function QA.Apply()
    local s = IMF.DB("arrow")
    IMF.Place(frame, "arrow")
    Geo.Refresh()
    since = POLL
    frame:SetShown(s.enabled and true or false)
    if not s.enabled then
        shown.alpha, shown.angle = 0, nil
        frame:SetAlpha(0)
    end
end

-- /imf arrow: what it points at and why, once
function QA.Probe()
    Geo.Refresh()
    if not Geo.Update() then
        IMF.Print("Arrow: your position or facing can't be read here (an instance, or a flight).")
        return
    end
    local t = Geo.Quests()
    if not t then
        IMF.Print("Arrow: no focused or tracked quest with a place on the map.")
        return
    end
    probe = true
    Read()
    if probe then
        probe = nil
        IMF.Print(("Arrow: quest %d (%s) is on another continent or can't be reached from here.")
            :format(t.quest, t.name or "?"))
    end
end
