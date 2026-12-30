-- The sidebar: Immersion's quest cards and world tooltip as one stack you can
-- put anywhere. From its anchor the cards stack one after another, growing up
-- or down, lined up on the left or the right:
-- * the focused quest: its title, the yards to it, the waypoint's words, its
--   objectives (done ones greyed, "Ready to turn in" in green), its level;
-- * your other tracked quests as a list, in the order you pick (S.ORDERS),
--   said over it: each its own small diamond, its level, its title and its
--   next objective, "+N more" when they don't fit;
--   (a note's the icon of a quest under way, the game's "?" only of one ready
--   to turn in)
-- * the Handbook's next step (what to train, learn or make), when it's
--   installed;
-- * the world tooltip (the unit or object under the cursor or your soft
--   target), with its portrait and level, in place of the game's.
-- By default: bottom right, growing up. Built on Improved Forever's
-- Immersion sidebar (QuestPeek.lua, Tooltip.lua; MIT, markgravity).
local IMF = ImmersedForever
local Card, Geo = IMF.Card, IMF.Geo
local Secret = IMF.Secret

local S = IMF.Module("Sidebar")

local GOLD, DONE, GREY, WHITE = Card.GOLD, { 0.35, 0.9, 0.35 }, { 0.6, 0.6, 0.6 }, { 1, 1, 1 }
local CREAM, DIST = { 1, 0.95, 0.8 }, { 0.45, 0.9, 0.8 }
local READY_ICON = "Interface\\GossipFrame\\ActiveQuestIcon"
local QUEST_ICON = "Interface\\Icons\\INV_Misc_Note_01"
local BLANK = " "
local QUEST_STEP = 0.25
local NEAR_STEP = 3      -- (how often "nearest first" looks again, so rows don't jump about)
local TIP_LINES = 9
local TAB_GAP = 2

-- The anchor: where the stack starts (moved in Edit layout or with the sliders)
local anchor = CreateFrame("Frame", "ImmersedForeverSidebar", UIParent)
anchor:SetSize(300, 16)
anchor:EnableMouse(false)
IMF.Movable(anchor, "sidebar", "Sidebar")

local focusCard = Card.New("ImmersedForeverQuestCard", { seamless = true })
local groupCard = Card.New("ImmersedForeverQuestGroup", { seamless = true, list = true })
local tipCard = Card.New("ImmersedForeverTooltip", { seamless = true, grace = 0.15 })
local stepCard = Card.New("ImmersedForeverStepCard", { seamless = true })
local cards = { focusCard, groupCard, stepCard, tipCard }
-- (the quest cards step back while Creel fishes)
for _, c in ipairs(cards) do IMF.Hushable(c.panel) end

---------------------------------------------------------------------------
-- Collapsing: a small tab at the anchor (click it), the controller's View
-- button (double-tapped, held, or with Menu; watched with IsKeyDown, never
-- taken from the game), or a key binding (Options > Key Bindings > AddOns).
---------------------------------------------------------------------------
S.CHORDS = {
    { key = "view_double", name = "Double-tap View" },
    { key = "view_hold", name = "Hold View (half a second)" },
    { key = "view_menu", name = "View + Menu together" },
    { key = "none", name = "None (tab or key binding only)" },
}
local VIEW, MENU = "PADBACK", "PADFORWARD"
local DOUBLE_TAP, HOLD = 0.35, 0.5

local tab = CreateFrame("Button", "ImmersedForeverSidebarTab", UIParent)
tab:SetSize(120, 22)
tab:SetFrameStrata("LOW")
tab:RegisterForClicks("LeftButtonUp")
local tabBg = tab:CreateTexture(nil, "BACKGROUND")
tabBg:SetAllPoints()
tabBg:SetColorTexture(0, 0, 0, 0.55)
local tabHi = tab:CreateTexture(nil, "HIGHLIGHT")
tabHi:SetAllPoints()
tabHi:SetColorTexture(1, 0.82, 0, 0.15)
local tabGem = tab:CreateTexture(nil, "ARTWORK")
tabGem:SetTexture(IMF.WHITE)
tabGem:SetSize(7, 7)
tabGem:SetRotation(math.rad(45))
tabGem:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
local tabText = IMF.Text(tab, IMF.FONT_PLAIN, 11)
tabText:SetTextColor(GOLD[1], GOLD[2], GOLD[3])

function S.Toggle()
    local s = IMF.DB("sidebar")
    s.collapsed = not s.collapsed
end

---------------------------------------------------------------------------
-- Quests
---------------------------------------------------------------------------
-- (one line per text: the card wraps it or cuts it to its width)
local function Wrap(text, out, c)
    out[#out + 1] = { lt = text, lr = c[1], lg = c[2], lb = c[3] }
end

local function Title(id)
    local index = C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(id)
    local info = index and C_QuestLog.GetInfo(index)
    local name = info and info.title or (C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)) or ""
    if Secret(name) then name = "" end
    return name, info
end

-- Its objectives as lines: every one (done ones grey), or only the next open one
local function Objectives(id, all, sig)
    local out = {}
    if C_QuestLog.IsComplete and C_QuestLog.IsComplete(id) then
        out[1] = { lt = _G.QUEST_WATCH_QUEST_READY or "Ready to turn in", lr = DONE[1], lg = DONE[2], lb = DONE[3] }
        sig[#sig + 1] = "done"
        if not all then return out end
    end
    local ok, list = pcall(C_QuestLog.GetQuestObjectives, id)
    for _, o in ipairs(ok and type(list) == "table" and list or {}) do
        if type(o.text) == "string" and o.text ~= "" and not Secret(o.text) and (all or not o.finished) then
            Wrap(o.text, out, o.finished and GREY or WHITE)
            sig[#sig + 1] = o.text
            if not all then
                while #out > 1 do out[#out] = nil end
                return out
            end
        end
    end
    return out
end

local function Done(id)
    return C_QuestLog.IsComplete and C_QuestLog.IsComplete(id) and true or false
end

-- (the level the game's own tracker shows)
local function LevelNumber(info)
    if not info then return nil end
    for _, v in ipairs({ info.difficultyLevel or 0, info.level or 0 }) do
        if IMF.Number(v) and v > 0 then return v end
    end
end

local function LevelOf(info)
    local level = LevelNumber(info)
    if not level then return nil end
    local c = GetQuestDifficultyColor and GetQuestDifficultyColor(level)
    local r, g, b = GOLD[1], GOLD[2], GOLD[3]
    if c then r, g, b = c.r or r, c.g or g, c.b or b end
    return { text = tostring(level), color = { r, g, b } }
end

-- "[12] ", "[12+] " (elite) in its difficulty's colour, for the list
local function LevelTag(id, info)
    local level = LevelOf(info)
    if not level then return "" end
    local c = level.color
    return ("|cff%02x%02x%02x[%s%s]|r "):format(math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5),
        math.floor(c[3] * 255 + 0.5), level.text, IMF.Flag(C_QuestLog.IsEliteQuest, id) and "+" or "")
end

local function ReadyPortrait(icon)
    icon:SetTexture(READY_ICON)
    icon:SetTexCoord(0, 1, 0, 1)
end
local function UnderWayPortrait(icon) Card.Icon(icon, QUEST_ICON) end
local function PortraitOf(done) return done and ReadyPortrait or UnderWayPortrait end

---------------------------------------------------------------------------
-- The other quests' order
---------------------------------------------------------------------------
S.ORDERS = {
    { key = "near", name = "Nearest first", says = "nearest first" },
    { key = "level", name = "Lowest level first", says = "lowest level first" },
    { key = "progress", name = "Closest to done first", says = "closest to done first" },
    { key = "zone", name = "By zone (each zone named)", says = "by zone" },
    { key = "game", name = "The game's order" },
}

-- How far along: 0 to 1, each objective counting the same
local function Progress(id)
    if Done(id) then return 1 end
    local ok, list = pcall(C_QuestLog.GetQuestObjectives, id)
    local sum, n = 0, 0
    for _, o in ipairs(ok and type(list) == "table" and list or {}) do
        n = n + 1
        local have, need = o.numFulfilled, o.numRequired
        if o.finished then sum = sum + 1
        elseif IMF.Number(have) and IMF.Number(need) and need > 0 then
            sum = sum + math.max(0, math.min(1, have / need))
        end
    end
    -- (only a quest that's done counts as whole)
    return n > 0 and math.min(0.999, sum / n) or 0
end

-- The quest log's heading over it (its zone, or "Dungeons", a class...)
local function Zone(id)
    if not C_QuestLog.GetHeaderIndexForQuest then return nil end
    local ok, index = pcall(C_QuestLog.GetHeaderIndexForQuest, id)
    local info = ok and IMF.Number(index) and C_QuestLog.GetInfo(index)
    local name = info and info.title
    if type(name) == "string" and not Secret(name) and name ~= "" then return name end
end

-- ids in the order asked for (ties, and what isn't known, in the game's
-- order), and whether anything was known to order them by
function S.Sort(ids, order)
    local by, known = {}, false
    local here = order == "zone" and GetRealZoneText and GetRealZoneText()
    for i, id in ipairs(ids) do
        local v
        if order == "near" then v = Geo.Yards(id)
        elseif order == "level" then v = LevelNumber(select(2, Title(id)))
        elseif order == "progress" then v = -Progress(id)
        elseif order == "zone" then
            v = Zone(id)
            -- (the zone you're in before the others)
            if v then v = (v == here and "0" or "1") .. v end
        end
        by[id] = { v = v, i = i }
        known = known or v ~= nil
    end
    local out = {}
    for i, id in ipairs(ids) do out[i] = id end
    table.sort(out, function(a, b)
        local x, y = by[a], by[b]
        if x.v ~= y.v then
            if x.v == nil or y.v == nil then return y.v == nil end
            return x.v < y.v
        end
        return x.i < y.i
    end)
    return out, known
end

local nearKey, nearAt, nearIds, nearKnown = nil, 0, nil, false
local function Sorted(ids, order)
    if order ~= "near" then return S.Sort(ids, order) end
    local key, now = table.concat(ids, ","), GetTime()
    if key ~= nearKey or now - nearAt >= NEAR_STEP then
        nearKey, nearAt = key, now
        nearIds, nearKnown = S.Sort(ids, order)
    end
    return nearIds, nearKnown
end

-- The yards to the focused quest and its waypoint's words, when known
local function Way(id)
    if not Geo.me.ok then return nil end
    local t = Geo.Quests()
    if not (t and t.quest == id) then return nil end
    local east, north = Geo.FromMe(t.continent, t.wx, t.wy)
    if not east then return nil end
    return { distance = IMF.Distance(math.sqrt(east * east + north * north)), words = t.text }
end

local function BuildFocus(id, s)
    local name, info = Title(id)
    local sig = { id }
    local lines = { { lt = name, lr = GOLD[1], lg = GOLD[2], lb = GOLD[3] } }
    local way = s.showDistance and Way(id)
    if way then
        lines[#lines + 1] = { lt = way.distance, lr = DIST[1], lg = DIST[2], lb = DIST[3] }
        sig[#sig + 1] = way.distance
        if way.words then
            Wrap(way.words, lines, GOLD)
            sig[#sig + 1] = way.words
        end
    end
    for _, l in ipairs(Objectives(id, s.allObjectives, sig)) do lines[#lines + 1] = l end
    local level = LevelOf(info)
    return { key = "q" .. id, sig = table.concat(sig, "|") .. "|" .. tostring(level and level.text), lines = lines,
        tint = GOLD, level = level, portrait = PortraitOf(Done(id)) }
end

local function OrderWords(order, known, count)
    if count > 1 and known then
        for _, o in ipairs(S.ORDERS) do
            if o.key == order and o.says then return "Other quests, " .. o.says end
        end
    end
    return "Other quests"
end

local function BuildGroup(ids, s)
    local order = s.order or "near"
    local known
    ids, known = Sorted(ids, order)
    local lines, sig = {}, { "group" }
    local shown, extra, zone = 0, 0, nil
    local budget = math.max(4, s.maxLines or 16)
    if s.sayOrder then
        lines[1] = { lt = OrderWords(order, known, #ids), lr = GREY[1], lg = GREY[2], lb = GREY[3] }
        sig[2] = lines[1].lt
        extra = 1    -- (not counted in the lines you allow)
    end
    for i, id in ipairs(ids) do
        local name, info = Title(id)
        local done = Done(id)
        local goal = Objectives(id, false, sig)
        local heading = order == "zone" and (Zone(id) or "Elsewhere") or nil
        if heading == zone then heading = nil end
        local need = 1 + #goal + (shown > 0 and 1 or 0) + (heading and 1 or 0)
        if #lines - extra + need > budget - 2 and i < #ids then break end
        if shown > 0 then lines[#lines + 1] = { lt = BLANK } end
        if heading then
            zone = heading
            lines[#lines + 1] = { lt = heading, lr = GOLD[1], lg = GOLD[2], lb = GOLD[3] }
            sig[#sig + 1] = heading
        end
        local title = (s.questLevels and LevelTag(id, info) or "") .. name
        local line = { lt = title, lr = CREAM[1], lg = CREAM[2], lb = CREAM[3], node = PortraitOf(done) }
        -- (nearest first: the yards that say so)
        local yards = order == "near" and s.showDistance and Geo.Yards(id)
        if yards then line.rt, line.rr, line.rg, line.rb = IMF.Distance(yards), DIST[1], DIST[2], DIST[3] end
        lines[#lines + 1] = line
        sig[#sig + 1] = id .. title .. (line.rt or "")
        for _, l in ipairs(goal) do lines[#lines + 1] = l end
        shown = shown + 1
    end
    if shown < #ids then
        lines[#lines + 1] = { lt = BLANK }
        lines[#lines + 1] = { lt = ("+%d more"):format(#ids - shown), lr = GREY[1], lg = GREY[2], lb = GREY[3] }
        sig[#sig + 1] = "more" .. (#ids - shown)
    end
    if shown == 0 then return nil end
    return { key = "group", sig = table.concat(sig, "|"), lines = lines, tint = GOLD }
end

local focusContent, groupContent
local doneBefore, focusId = nil, nil

-- A quest that turns done since the last look: its card shines, the arrow
-- flares when it's the one it points at (the first look only learns)
local function Flourish(s, focus, others)
    local now = {}
    local function Check(id, card)
        local done = Done(id)
        now[id] = done
        if done and doneBefore and doneBefore[id] == false and s.flourish then
            card:Flash()
            if id == focus and IMF.QuestArrow and IMF.QuestArrow.Flash then IMF.QuestArrow.Flash() end
        end
    end
    if focus then Check(focus, focusCard) end
    for _, id in ipairs(others) do Check(id, groupCard) end
    doneBefore = now
end

local function BuildQuests(s)
    focusContent, groupContent = nil, nil
    if not (s.quests and C_QuestLog) then return end
    local focus = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID()
    if not IMF.Number(focus) or focus == 0 or not (C_QuestLog.GetLogIndexForQuestID
        and C_QuestLog.GetLogIndexForQuestID(focus)) then focus = nil end
    Geo.Update()
    local watched, lead = {}, nil
    local n = C_QuestLog.GetNumQuestWatches and C_QuestLog.GetNumQuestWatches() or 0
    local arrow, rest
    if not focus then arrow, rest = Geo.Quests() end
    -- (a pin or the Handbook's step has the arrow: the quest it had before)
    if arrow and not arrow.quest then arrow = rest and rest[1] end
    for i = 1, n do
        local id = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
        if IMF.Number(id) then
            watched[#watched + 1] = id
            if arrow and arrow.quest == id then lead = id end
        end
    end
    -- (none focused: the one the arrow points to, else the first)
    focus = focus or lead or watched[1]
    local others = {}
    for _, id in ipairs(watched) do
        if id ~= focus then others[#others + 1] = id end
    end
    if focus then focusContent = BuildFocus(focus, s) end
    if #others > 0 then groupContent = BuildGroup(others, s) end
    Flourish(s, focus, others)
end

---------------------------------------------------------------------------
-- The Handbook's next step
---------------------------------------------------------------------------
local stepContent
local function BuildStep()
    stepContent = nil
    if not IMF.NextStep then return end
    local ok, step = pcall(IMF.NextStep)
    if not (ok and step) then return end
    local lines, sig = { { lt = step.title, lr = GOLD[1], lg = GOLD[2], lb = GOLD[3] } }, { step.key, step.title }
    local function Add(l)
        lines[#lines + 1] = l
        sig[#sig + 1] = l.lt .. "|" .. (l.rt or "")
    end
    local pl = step.place
    if pl then
        Add({ lt = pl.name, lr = 1, lg = 1, lb = 1, rt = step.yards and IMF.Distance(step.yards) or step.zone,
            rr = DIST[1], rg = DIST[2], rb = DIST[3] })
    end
    for _, w in ipairs(step.words or {}) do Add({ lt = w, lr = CREAM[1], lg = CREAM[2], lb = CREAM[3] }) end
    for _, n in ipairs(step.needs or {}) do
        Add({ lt = n.text, rt = n.right, rr = n.color[1], rg = n.color[2], rb = n.color[3] })
    end
    stepContent = { key = step.key, sig = table.concat(sig, "|"), lines = lines, tint = DIST,
        portrait = function(icon) Card.Icon(icon, step.icon) end }
end

---------------------------------------------------------------------------
-- The world tooltip
---------------------------------------------------------------------------
local function Yes(fn, unit)
    local ok, v = pcall(fn, unit)
    return ok and not Secret(v) and v and true or false
end

local function TipUnit()
    local ok, _, unit = pcall(GameTooltip.GetUnit, GameTooltip)
    if ok and type(unit) == "string" and not Secret(unit) and Yes(UnitExists, unit) then return unit end
end

local function TipPortrait(icon, tile)
    local unit = TipUnit()
    for _, token in pairs({ unit, "mouseover", "softinteract" }) do
        if UnitIsGameObject and Yes(UnitIsGameObject, token) and SetUnitCursorTexture then
            local drawn, done = pcall(SetUnitCursorTexture, icon, token, nil, nil, false)
            if drawn and done and not Secret(done) then return end
        end
    end
    if unit then
        SetPortraitTexture(icon, unit)
        icon:SetTexCoord(0, 1, 0, 1)
    else
        Card.Icon(icon, nil)
    end
end

local function TipLevel(unit)
    if not unit then return nil end
    local ok, v = pcall(UnitLevel, unit)
    if not ok or Secret(v) or type(v) ~= "number" then return nil end
    if v <= 0 then return { color = { 1, 0, 0 } } end
    local c = GetCreatureDifficultyColor and UnitCanAttack("player", unit) and GetCreatureDifficultyColor(v)
    return { text = tostring(v), color = c and { c.r, c.g, c.b } or { 1, 0.82, 0 } }
end

local function WithoutLevel(lines)
    local word = _G.LEVEL
    if type(word) ~= "string" then return lines end
    local out = {}
    for _, l in ipairs(lines) do
        local text = l.lt
        if text and text:find("^" .. word .. "%s+[%d%?]") then
            text = text:gsub("^" .. word .. "%s+[%d%?]+%s*", ""):gsub("^%?%?%s*", "")
        end
        if text ~= "" or l.rt then
            local copy = {}
            for k, v in pairs(l) do copy[k] = v end
            copy.lt = text ~= "" and text or nil
            out[#out + 1] = copy
        end
    end
    return #out > 0 and out or lines
end

local function ReadLine(fs)
    if not fs then return nil end
    local ok, text, r, g, b = pcall(function()
        local t = fs:GetText()
        local cr, cg, cb = fs:GetTextColor()
        return t, cr, cg, cb
    end)
    if not ok or Secret(text) or type(text) ~= "string" or text == "" then return nil end
    if Secret(r) or Secret(g) or Secret(b) or type(r) ~= "number" then r, g, b = 1, 1, 1 end
    return text, r, g, b
end

local function TipLines()
    local ok, n = pcall(GameTooltip.NumLines, GameTooltip)
    if not ok or Secret(n) or type(n) ~= "number" then return nil end
    local out = {}
    for i = 1, n do
        local lt, lr, lg, lb = ReadLine(_G["GameTooltipTextLeft" .. i])
        local rt, rr, rg, rb = ReadLine(_G["GameTooltipTextRight" .. i])
        if lt or rt then
            out[#out + 1] = { lt = lt, lr = lr, lg = lg, lb = lb, rt = rt, rr = rr, rg = rg, rb = rb }
        end
    end
    for i = #out, TIP_LINES + 1, -1 do out[i] = nil end
    return #out > 0 and out or nil
end

local function Signature(lines)
    local parts = {}
    for i, l in ipairs(lines) do
        parts[i] = (l.lt or "") .. "|" .. (l.rt or "") .. ("|%.2f%.2f%.2f"):format(l.lr or 0, l.lg or 0, l.lb or 0)
    end
    return table.concat(parts, "\n")
end

-- (the game's tooltip is the world one: shown, owned by the screen)
local function WorldTip()
    if not (GameTooltip and GameTooltip:IsShown()) then return false end
    local ok, owner = pcall(GameTooltip.GetOwner, GameTooltip)
    return ok and owner == UIParent
end

local tipFaded = false
local function FadeGameTip(on)
    if on == tipFaded then return end
    tipFaded = on
    IMF.FadeFor(GameTooltip, "sidebar", on)
end

local function TipContent(s, off)
    local lines = not off and s.tooltip and WorldTip() and TipLines() or nil
    FadeGameTip(lines ~= nil)
    if not lines then return nil end
    local level = TipLevel(TipUnit())
    if level then lines = WithoutLevel(lines) end
    return { key = lines[1].lt or "", sig = Signature(lines) .. "#" .. (level and level.text or ""),
        lines = lines, portrait = TipPortrait, level = level }
end

---------------------------------------------------------------------------
-- The game's quest tracker, drawn at 0 while ours shows
---------------------------------------------------------------------------
local trackerFaded = false
local function FadeGameTracker(on)
    if on == trackerFaded then return end
    trackerFaded = on
    local native = _G.ObjectiveTrackerFrame
    if native then
        local parts = { native.Header, native.NineSlice }
        for _, module in ipairs(native.modules or {}) do parts[#parts + 1] = module end
        for _, part in pairs(parts) do IMF.Fade(part, on) end
    elseif _G.QuestWatchFrame then
        IMF.Fade(_G.QuestWatchFrame, on)
    end
end

---------------------------------------------------------------------------
-- The stack: each showing card after the one before, from the anchor
---------------------------------------------------------------------------
-- The cards from the anchor outward: the tooltip at the top or the bottom of
-- the stack as you see it, whichever way it grows
local function Order(s)
    local up = s.grow ~= "down"
    local tipFirst = (s.tooltipAt == "bottom") == up
    if tipFirst then return { tipCard, focusCard, groupCard, stepCard } end
    return { focusCard, groupCard, stepCard, tipCard }
end

local stackKey
local function Dock(s)
    local right = s.align ~= "left"
    local up = s.grow ~= "down"
    local stack = Order(s)
    local key = (right and "r" or "l") .. (up and "u" or "d") .. s.gap .. s.scale .. tostring(s.tooltipAt)
        .. (tab:IsShown() and "t" or "")
    for _, c in ipairs(stack) do key = key .. tostring(c) .. (c:Active() and 1 or 0) end
    if key == stackKey then return end
    stackKey = key
    local side = right and "RIGHT" or "LEFT"
    -- (the tab sits at the anchor, the cards start past it)
    tab:ClearAllPoints()
    tab:SetPoint((up and "BOTTOM" or "TOP") .. side, anchor, (up and "BOTTOM" or "TOP") .. side, 0, 0)
    local prev = tab:IsShown() and tab or nil
    for _, c in ipairs(stack) do
        local p = c.panel
        p:SetScale(math.max(0.5, math.min(2, s.scale or 1)))
        p:ClearAllPoints()
        -- (right after the tab: a small gap; between cards: the setting's)
        local gap = (prev == tab) and TAB_GAP or s.gap
        if up then
            if prev then p:SetPoint("BOTTOM" .. side, prev, "TOP" .. side, 0, gap)
            else p:SetPoint("BOTTOM" .. side, anchor, "BOTTOM" .. side, 0, 0) end
        else
            if prev then p:SetPoint("TOP" .. side, prev, "BOTTOM" .. side, 0, -gap)
            else p:SetPoint("TOP" .. side, anchor, "TOP" .. side, 0, 0) end
        end
        if c:Active() then prev = p end
    end
end

local function Demo()
    return {
        { key = "demo", sig = "demo", tint = GOLD, level = { text = "12", color = { 1, 1, 0 } },
            portrait = UnderWayPortrait, lines = {
                { lt = "Your focused quest", lr = GOLD[1], lg = GOLD[2], lb = GOLD[3] },
                { lt = IMF.Distance(135), lr = DIST[1], lg = DIST[2], lb = DIST[3] },
                { lt = "Kobold Vermin slain: 4/10" } } },
        { key = "demog", sig = "demog", tint = GOLD, lines = {
            { lt = "Other quests", lr = GREY[1], lg = GREY[2], lb = GREY[3] },
            { lt = "|cffffff00[12]|r Another tracked quest", lr = CREAM[1], lg = CREAM[2], lb = CREAM[3],
                node = UnderWayPortrait },
            { lt = "Gold Dust: 3/10" },
            { lt = BLANK },
            { lt = "|cff40bf40[9]|r One to hand in", lr = CREAM[1], lg = CREAM[2], lb = CREAM[3],
                node = ReadyPortrait },
            { lt = "Ready to turn in", lr = DONE[1], lg = DONE[2], lb = DONE[3] } } },
    }
end

-- The tab: "+ Quests (n)" while collapsed, a small "-" while open (or hidden
-- in its settings while open)
local function Tab(s, hidden)
    local want = s.showTab and (hidden or not s.tabOnlyCollapsed) and true or false
    if IMF.unlocked then want = false end
    if tab:IsShown() ~= want then tab:SetShown(want) end
    if not want then return end
    local count = (focusContent and 1 or 0)
    local n = C_QuestLog and C_QuestLog.GetNumQuestWatches and C_QuestLog.GetNumQuestWatches()
    if IMF.Number(n) and n > count then count = n end
    local size = s.tabSize or 15
    if tab.size ~= size then
        tab.size = size
        IMF.SetFont(tabText, IMF.FONT_PLAIN, size)
        tab:SetHeight(math.floor(size * 2 + 0.5))
        tabGem:SetSize(size * 0.6, size * 0.6)
        tabText:SetText("")
    end
    local text = hidden and (("Show quests (%d)"):format(count)) or "Hide quests"
    -- (the View button's glyph first, as big as the bar's glyphs, and how to
    -- press it: twice, held, or with Menu; the diamond only with no button)
    local chord = s.toggleChord
    local pad = chord ~= "none" and IMF.Glyphs ~= nil
    if pad then
        local g = math.floor(math.max(size * 2, (IMF.DB("bar").glyphSize or 36) * 0.85) + 0.5)
        local how
        if chord == "view_hold" then how = "|cffffd173hold|r"
        elseif chord == "view_menu" then how = "+ " .. IMF.Glyphs.Sized("PADFORWARD", g)
        else how = "|cffffd173x2|r" end
        text = IMF.Glyphs.Sized("PADBACK", g) .. " " .. how .. "    " .. text
    else
        text = (hidden and "+  " or "-  ") .. text
    end
    tab:SetHeight(math.floor(math.max(size * 2, pad and (math.max(size * 2, (IMF.DB("bar").glyphSize or 36) * 0.85) + 6) or 0) + 0.5))
    if tabText:GetText() ~= text then
        tabText:SetText(text)
        local w = (tabText:GetStringWidth() or 60) + size * 2.6
        tab:SetWidth(math.max(80, w))
    end
    local right = s.align ~= "left"
    tabGem:ClearAllPoints()
    tabText:ClearAllPoints()
    if pad then
        tabGem:SetShown(false)
        tabText:SetPoint("LEFT", tab, "LEFT", size * 0.6, 0)
    else
        tabGem:SetShown(true)
        tabGem:SetPoint("LEFT", tab, "LEFT", size * 0.7, 0)
        tabText:SetPoint("LEFT", tabGem, "RIGHT", size * 0.5, 0)
    end
end

-- The controller: View double-tapped, held, or pressed with Menu (each once
-- per press)
local viewDown, menuDown, lastTap, heldSince, heldFired = false, false, 0, nil, false
local function Chord(s)
    local mode = s.toggleChord
    if not IsKeyDown or mode == "none" then return end
    local view, menu = IsKeyDown(VIEW) and true or false, IsKeyDown(MENU) and true or false
    local now = GetTime()
    if mode == "view_double" then
        if view and not viewDown then
            if now - lastTap <= DOUBLE_TAP then
                S.Toggle()
                lastTap = 0
            else
                lastTap = now
            end
        end
    elseif mode == "view_hold" then
        if view then
            heldSince = heldSince or now
            if not heldFired and now - heldSince >= HOLD then
                heldFired = true
                S.Toggle()
            end
        else
            heldSince, heldFired = nil, false
        end
    elseif mode == "view_menu" then
        if view and menu and not (viewDown and menuDown) then S.Toggle() end
    end
    viewDown, menuDown = view, menu
end

-- One width for the whole stack: the widest card's (within the sidebar's
-- least and most width), so the tooltip lines up with the quests
local function Share(s)
    local w
    if s.sameWidth ~= false then
        for _, c in ipairs(cards) do
            if c:Active() and c.dir ~= -1 and c.natural then w = math.max(w or 0, c.natural) end
        end
    end
    for _, c in ipairs(cards) do c:SetShared(w) end
end

local since = QUEST_STEP
local guard = IMF.Guard("The sidebar")

local function Tick(elapsed)
    local s = IMF.DB("sidebar")
    if not s.enabled then return end
    since = since + elapsed
    if since >= QUEST_STEP then
        since = 0
        BuildQuests(s)
        BuildStep()
        if IMF.unlocked and not focusContent then
            local d = Demo()
            focusContent, groupContent = d[1], d[2]
        end
    end
    Chord(s)
    local fonts = { IMF.FontFile(s.titleFont), s.titleSize or 20, IMF.FontFile(s.textFont), s.textSize or 13 }
    for _, c in ipairs(cards) do
        c:Fonts(fonts[1], fonts[2], fonts[3], fonts[4])
        c:SetSide(s.deco)
        c:SetMinWidth(s.minWidth)
        c:SetMaxWidth(s.maxWidth, s.overflow)
    end
    local hidden = s.collapsed or (s.collapseInCombat and IMF.InCombat())
    hidden = hidden and not IMF.unlocked
    local tip = TipContent(s, hidden and not s.tooltipWhenCollapsed)
    focusCard:Update(elapsed, not hidden and focusContent or nil)
    groupCard:Update(elapsed, not hidden and groupContent or nil)
    stepCard:Update(elapsed, not hidden and stepContent or nil)
    tipCard:Update(elapsed, tip)
    FadeGameTracker(s.quests and s.hideGameTracker and true or false)
    Share(s)
    Tab(s, hidden)
    Dock(s)
end

anchor:SetScript("OnUpdate", function(_, elapsed) guard(Tick, elapsed) end)
tab:SetScript("OnClick", function() S.Toggle() end)

-- The default place: the screen's bottom right corner, over the chat's
-- height; over Sextant's minimap when it sits in that corner
local function DefaultSpot()
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    local top = IMF.Sextant and IMF.Sextant.Top and IMF.Sextant.Top() or 0
    return math.floor(w / 2 - 40 - anchor:GetWidth() / 2), math.floor(-h / 2 + math.max(200, top + 30))
end
local function DefaultPlace(s)
    s.x, s.y = DefaultSpot()
    s.placed = true
end

-- Sextant's minimap arrived: a sidebar still where it started (the corner,
-- 200 up) moves up over the map; one you moved stays put
function S.MakeRoom()
    local s = IMF.DB("sidebar")
    if not s.placed then return end
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    local oldX, oldY = math.floor(w / 2 - 40 - anchor:GetWidth() / 2), math.floor(-h / 2 + 200)
    local x, y = DefaultSpot()
    if s.x == oldX and s.y == oldY and (x ~= s.x or y ~= s.y) then
        s.x, s.y = x, y
        S.Apply()
    end
end

function S.Apply()
    local s = IMF.DB("sidebar")
    if not s.placed then DefaultPlace(s) end
    anchor:ClearAllPoints()
    anchor:SetPoint("CENTER", UIParent, "CENTER", s.x or 0, s.y or 0)
    anchor:SetScale(1)
    stackKey = nil
    since = QUEST_STEP
    local on = s.enabled and true or false
    anchor:SetShown(on)
    if not on then
        for _, c in ipairs(cards) do
            c.panel:Hide()
            c.T, c.sig, c.key, c.dir, c.pending = 0, nil, nil, 0, nil
        end
        FadeGameTip(false)
        FadeGameTracker(false)
        tab:Hide()
    end
end
