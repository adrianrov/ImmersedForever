-- Banners and notices, in the quest arrow's place (the header): a gold rule
-- across, a diamond on it with a picture, a name big under it and a line or
-- two small under that. One at a time, in turn: the arrow steps out (fades)
-- while one shows and comes back after.
--   * the zone's name as you enter it (and the subzone's, smaller)
--   * your level up, with what it gave
--   * quest progress ("Raptor Horn: 3/5"), the rule filling to the count
--   * a quest accepted, a quest turned in (with its experience and money)
--   * a skill up ("Cooking 75")
-- The game's own zone text is drawn at 0 while banners show zones; its
-- error and info line (UIErrorsFrame) too while ours copies it, under the
-- header, so quest progress isn't said twice. Nothing of the game's is
-- touched: read only (events, a post-hook on that line's AddMessage).
-- The idea and the look come from Improved Forever: Immersion's header
-- banners (ZoneBanner, LevelBanner, QuestProgress; MIT, markgravity),
-- written again here for Immersed Forever.
local IMF = ImmersedForever
local Secret = IMF.Secret

local BN = IMF.Module("Banners")

local ROOT2 = math.sqrt(2)
local GOLD = { 1, 0.82, 0.45 }
local RULE_W = 170          -- (each side of the middle)
local COVER_TIME = 0.3      -- (the arrow out, before a banner comes in)
local IN_TIME, OUT_TIME = 0.35, 0.45
local SLIDE = 10

local function Words(v) return type(v) == "string" and not Secret(v) and v ~= "" and v or nil end
local function Num(v) return type(v) == "number" and not Secret(v) and v or nil end

-- The header's cover: 0 (the arrow shown) to 1 (a banner has the place);
-- the quest arrow multiplies its alpha by 1 - this
IMF.headerCover = 0

---------------------------------------------------------------------------
-- A diamond: a dark tile turned, a gold border, a picture cut to it (or a
-- number, for a level)
---------------------------------------------------------------------------
local function Diamond(parent, size)
    local d = CreateFrame("Frame", nil, parent)
    d.bg = d:CreateTexture(nil, "BACKGROUND")
    d.bg:SetColorTexture(0.03, 0.03, 0.04, 0.92)
    d.bg:SetPoint("CENTER")
    d.bg:SetRotation(math.pi / 4)
    d.icon = d:CreateTexture(nil, "ARTWORK")
    d.icon:SetPoint("CENTER")
    pcall(function()
        d.mask = d:CreateMaskTexture()
        d.mask:SetAtlas("progress-bar-diamond-pip-mask")
        d.mask:SetPoint("CENTER")
        d.icon:AddMaskTexture(d.mask)
    end)
    d.border = d:CreateTexture(nil, "OVERLAY")
    local ok, set = pcall(d.border.SetAtlas, d.border, "gamepad-actionbar-squareslot-border-normal")
    if not ok or set == false then d.border:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.6) end
    d.border:SetPoint("CENTER")
    d.border:SetRotation(math.pi / 4)
    d.text = IMF.Text(d, IMF.FONT, 16, "OUTLINE")
    d.text:SetPoint("CENTER", 0, 1)
    d.glow = d:CreateTexture(nil, "BACKGROUND", nil, -1)
    d.glow:SetTexture(IMF.WHITE)
    d.glow:SetBlendMode("ADD")
    d.glow:SetPoint("CENTER")
    d.glow:SetRotation(math.pi / 4)
    d.glow:SetAlpha(0)
    -- (every part sized from the diamond's width, point to point)
    function d:Resize(w)
        if self.size == w then return end
        self.size = w
        local side = w / ROOT2
        self:SetSize(w, w)
        self.bg:SetSize(side, side)
        self.icon:SetSize(w * 0.66, w * 0.66)
        if self.mask then self.mask:SetSize(w * 0.94, w * 0.94) end
        self.border:SetSize(side * 64 / 46, side * 64 / 46)
        self.glow:SetSize(side * 1.5, side * 1.5)
        IMF.SetFont(self.text, IMF.FONT, math.floor(w * 0.42), "OUTLINE")
    end
    d:Resize(size)
    return d
end
IMF.BannerDiamond = Diamond

-- A rule: from the middle out both ways, fading at its ends; with a track
-- and a fill when it shows progress (filled from the middle out)
local function Rule(parent, layer)
    local r = {}
    local function Half(dir)
        local h = {}
        h.track = parent:CreateTexture(nil, layer or "ARTWORK", nil, 0)
        h.track:SetTexture(IMF.WHITE)
        h.fill = parent:CreateTexture(nil, layer or "ARTWORK", nil, 1)
        h.fill:SetTexture(IMF.WHITE)
        h.dir = dir
        return h
    end
    r.left, r.right = Half(-1), Half(1)
    function r:Place(anchor, y, width, height)
        for _, h in ipairs({ self.left, self.right }) do
            local point, rel = h.dir < 0 and "RIGHT" or "LEFT", "CENTER"
            h.track:ClearAllPoints()
            h.track:SetPoint(point, anchor, rel, 0, y)
            h.track:SetSize(width, height)
            h.fill:ClearAllPoints()
            h.fill:SetPoint(point, anchor, rel, 0, y)
            h.fill:SetHeight(height)
        end
        self.width = width
    end
    -- (colour, and how far it's filled: nil = a plain rule, all in colour)
    function r:Draw(cr, cg, cb, alpha, fill)
        for _, h in ipairs({ self.left, self.right }) do
            local outA = 0
            local inner, outer = h.dir < 0 and "RIGHT" or "LEFT", h.dir < 0 and "LEFT" or "RIGHT"
            local function Fade(tex, a, r_, g_, b_)
                local c1 = CreateColor and CreateColor(r_, g_, b_, a)
                local c2 = CreateColor and CreateColor(r_, g_, b_, a * outA)
                if c1 and tex.SetGradient then
                    if h.dir < 0 then tex:SetGradient("HORIZONTAL", c2, c1) else tex:SetGradient("HORIZONTAL", c1, c2) end
                else
                    tex:SetVertexColor(r_, g_, b_, a)
                end
            end
            if fill then
                Fade(h.track, alpha * 0.55, 0.08, 0.08, 0.1)
                h.track:Show()
                local w = math.max(0.5, self.width * math.min(1, math.max(0, fill)))
                h.fill:SetWidth(w)
                Fade(h.fill, alpha, cr, cg, cb)
                h.fill:Show()
            else
                h.track:Hide()
                h.fill:SetWidth(self.width)
                Fade(h.fill, alpha, cr, cg, cb)
                h.fill:Show()
            end
        end
    end
    function r:Hide()
        for _, h in ipairs({ self.left, self.right }) do h.track:Hide() h.fill:Hide() end
    end
    return r
end
IMF.BannerRule = Rule

---------------------------------------------------------------------------
-- The banner frame, in the header (centred on the quest arrow's place)
---------------------------------------------------------------------------
local frame = CreateFrame("Frame", "ImmersedForeverBanner", UIParent)
frame:SetSize(RULE_W * 2, 120)
frame:SetFrameStrata("LOW")
frame:EnableMouse(false)
frame:SetAlpha(0)
IMF.Movable(frame, "banners", "Banners", { labelAt = "BOTTOM" })

local DIAMOND = 40
local rule = Rule(frame)
local diamond = Diamond(frame, DIAMOND)
local title = IMF.Text(frame, IMF.FONT, 22)
local sub = IMF.Text(frame, IMF.FONT_PLAIN, 13)
local extra = IMF.Text(frame, IMF.FONT_PLAIN, 12)
local extra2 = IMF.Text(frame, IMF.FONT_PLAIN, 12)
sub:SetTextColor(1, 1, 1)
extra:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
extra2:SetTextColor(GOLD[1], GOLD[2], GOLD[3])

local function Layout(minor)
    local s = IMF.DB("banners")
    DIAMOND = math.floor(math.max(36, s.titleSize * 1.6))
    local d = minor and DIAMOND * 0.75 or DIAMOND
    diamond:Resize(d)
    diamond:ClearAllPoints()
    diamond:SetPoint("CENTER", frame, "CENTER", 0, 20)
    rule:Place(frame, 20, minor and RULE_W * 0.7 or RULE_W, minor and 2 or 3)
    local file = IMF.FontFile(s.font)
    IMF.SetFont(title, file, minor and math.floor(s.titleSize * 0.75) or s.titleSize)
    IMF.SetFont(sub, IMF.FONT_PLAIN, s.textSize)
    IMF.SetFont(extra, IMF.FONT_PLAIN, s.textSize - 1)
    IMF.SetFont(extra2, IMF.FONT_PLAIN, s.textSize - 1)
end

---------------------------------------------------------------------------
-- The queue: one banner at a time
---------------------------------------------------------------------------
local queue = {}
local current           -- (the banner showing)
local phase = "idle"    -- idle, cover, in, hold, out, uncover
local clock = 0
local presence = 0

local function Same(a, b) return a and b and a.key and a.key == b.key end

-- Put a banner up (or, the same one showing or waiting, change it in place)
function BN.Show(b)
    local s = IMF.DB("banners")
    if not s.enabled then return end
    b.hold = b.hold or s.hold
    if Same(current, b) and phase ~= "out" and phase ~= "uncover" then
        b.fromFill = current.fill or current.fromFill
        current = b
        BN.Draw(current, true)
        if phase == "hold" then clock = 0 end
        return
    end
    for i, q in ipairs(queue) do
        if Same(q, b) then queue[i] = b return end
    end
    -- (a level up first, then the rest in order)
    if b.urgent then table.insert(queue, 1, b) else queue[#queue + 1] = b end
    if #queue > 6 then table.remove(queue, #queue) end
end

function BN.Draw(b, again)
    Layout(b.minor)
    diamond.icon:SetTexture(nil)
    diamond.text:SetText("")
    if b.iconText then
        diamond.text:SetText(b.iconText)
        diamond.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    elseif b.atlas then
        diamond.icon:SetAtlas(b.atlas)
        diamond.icon:SetTexCoord(0, 1, 0, 1)
    elseif b.icon then
        diamond.icon:SetTexture(b.icon)
        if b.iconRaw then diamond.icon:SetTexCoord(0, 1, 0, 1) else diamond.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
    end
    title:SetText(b.title or "")
    local tc = b.titleColor or GOLD
    title:SetTextColor(tc[1], tc[2], tc[3])
    sub:SetText(b.sub or "")
    local sc = b.subColor or { 1, 1, 1 }
    sub:SetTextColor(sc[1], sc[2], sc[3])
    extra:SetText(b.extra or "")
    local ec = b.extraColor or GOLD
    extra:SetTextColor(ec[1], ec[2], ec[3])
    extra2:SetText(b.extra2 or "")
    if not again then b.shownFill = b.fromFill or b.fill end
end

local function Place()
    local d = DIAMOND
    local y = 20 - d * 0.5 - 6
    local slide = (1 - presence) * -SLIDE
    title:ClearAllPoints()
    title:SetPoint("TOP", frame, "CENTER", 0, y + slide)
    sub:ClearAllPoints()
    sub:SetPoint("TOP", title, "BOTTOM", 0, -3)
    extra:ClearAllPoints()
    extra:SetPoint("TOP", (sub:GetText() or "") ~= "" and sub or title, "BOTTOM", 0, -3)
    extra2:ClearAllPoints()
    extra2:SetPoint("TOP", extra, "BOTTOM", 0, -2)
end

local function Paint(elapsed)
    local b = current
    if not b then
        frame:SetAlpha(0)
        rule:Hide()
        return
    end
    frame:SetAlpha(1)
    local p = presence
    local ease = 1 - (1 - p) * (1 - p)
    -- (the diamond pops in, a touch over, then settles)
    local pop = p < 1 and (0.35 + 0.65 * ease + math.sin(p * math.pi) * 0.12) or 1
    diamond:SetScale(math.max(0.05, pop))
    diamond:SetAlpha(ease)
    local color = b.ruleColor or GOLD
    if b.fill then
        b.shownFill = (b.shownFill or 0) + (b.fill - (b.shownFill or 0)) * math.min(1, elapsed * 4)
    end
    rule:Draw(color[1], color[2], color[3], ease, b.fill and b.shownFill or nil)
    -- (a flare on the diamond as it lands, or as progress completes)
    local flare = (b.flare and phase == "hold" and clock < 0.8) and math.sin(clock / 0.8 * math.pi) or 0
    diamond.glow:SetVertexColor(color[1], color[2], color[3])
    diamond.glow:SetAlpha(flare * 0.6)
    local ta = phase == "in" and math.max(0, (p - 0.3) / 0.7) or ease
    title:SetAlpha(ta)
    sub:SetAlpha(ta)
    extra:SetAlpha(ta)
    extra2:SetAlpha(ta)
    Place()
end

local function Tick(elapsed)
    local s = IMF.DB("banners")
    clock = clock + elapsed
    if phase == "idle" then
        if #queue > 0 then
            current = table.remove(queue, 1)
            BN.Draw(current)
            phase, clock, presence = "cover", 0, 0
        else
            IMF.headerCover = math.max(0, IMF.headerCover - elapsed / COVER_TIME)
        end
    end
    if phase == "cover" then
        IMF.headerCover = math.min(1, IMF.headerCover + elapsed / COVER_TIME)
        if IMF.headerCover >= 1 then phase, clock = "in", 0 end
    elseif phase == "in" then
        presence = math.min(1, clock / IN_TIME)
        if presence >= 1 then phase, clock = "hold", 0 end
    elseif phase == "hold" then
        presence = 1
        local hold = (current and current.hold or s.hold) * ((#queue > 0) and 0.7 or 1)
        if clock >= hold then phase, clock = "out", 0 end
    elseif phase == "out" then
        presence = math.max(0, 1 - clock / OUT_TIME)
        if presence <= 0 then
            current = nil
            -- (straight to the next, the arrow left out; else the arrow back)
            phase, clock = (#queue > 0) and "idle" or "uncover", 0
            if #queue > 0 then
                current = table.remove(queue, 1)
                BN.Draw(current)
                phase = "in"
            end
        end
    elseif phase == "uncover" then
        IMF.headerCover = math.max(0, IMF.headerCover - elapsed / COVER_TIME)
        if IMF.headerCover <= 0 then phase = "idle" end
        if #queue > 0 then phase = "idle" end
    end
    Paint(elapsed)
end

local guard = IMF.Guard("The banners")
frame:SetScript("OnUpdate", function(_, elapsed) guard(Tick, elapsed) end)

---------------------------------------------------------------------------
-- The banners
---------------------------------------------------------------------------
local PVP = {
    sanctuary = { "Sanctuary", { 0.41, 0.8, 0.94 } },
    friendly = { "Friendly territory", { 0.1, 1, 0.1 } },
    hostile = { "Hostile territory", { 1, 0.1, 0.1 } },
    contested = { "Contested territory", { 1, 0.7, 0 } },
    combat = { "Combat zone", { 1, 0.1, 0.1 } },
    arena = { "Free-for-all PvP zone", { 1, 0.1, 0.1 } },
}

local lastZone, lastSub, lastSubAt = nil, nil, 0
local function ZoneBanner(minor)
    local s = IMF.DB("banners")
    local zone = Words(GetZoneText and GetZoneText())
    local subzone = Words(GetSubZoneText and GetSubZoneText())
    if not zone then return end
    if minor then
        if not s.subzones or not subzone or subzone == zone then return end
        if subzone == lastSub and GetTime() - lastSubAt < 60 then return end
        lastSub, lastSubAt = subzone, GetTime()
        BN.Show({ key = "zone", minor = true, title = subzone, sub = zone, icon = "Interface\\Icons\\INV_Misc_Map_01",
            hold = s.hold * 0.7 })
        return
    end
    if not s.zones then return end
    lastZone, lastSub, lastSubAt = zone, subzone, GetTime()
    local kind = GetZonePVPInfo and select(1, GetZonePVPInfo())
    local pvp = Words(kind) and PVP[kind]
    local icon = "Interface\\Icons\\INV_Misc_Map_01"
    local inInstance = IsInInstance and IsInInstance()
    if inInstance == true then icon = "Interface\\Icons\\INV_Misc_Key_03"
    elseif kind == "sanctuary" or (IsResting and IsResting()) then icon = "Interface\\Icons\\INV_Misc_Bag_10" end
    BN.Show({ key = "zone", title = zone, sub = (subzone and subzone ~= zone) and subzone or nil, icon = icon,
        extra = pvp and pvp[1] or nil, extraColor = pvp and pvp[2] or nil })
end

local STAT_NAMES = { "Strength", "Agility", "Stamina", "Intellect", "Spirit" }
local function LevelBanner(level, hp, mana, talents, ...)
    local s = IMF.DB("banners")
    if not s.levels then return end
    level = Num(level) or (UnitLevel and UnitLevel("player"))
    local gains = {}
    if Num(hp) and hp > 0 then gains[#gains + 1] = ("+%d Health"):format(hp) end
    if Num(mana) and mana > 0 then gains[#gains + 1] = ("+%d %s"):format(mana, "Mana") end
    local stats = {}
    for i, v in ipairs({ ... }) do
        if STAT_NAMES[i] and Num(v) and v > 0 then stats[#stats + 1] = ("+%d %s"):format(v, STAT_NAMES[i]) end
    end
    local new
    if Num(talents) and talents > 0 then new = talents == 1 and "1 talent point" or (talents .. " talent points") end
    BN.Show({ key = "level", urgent = true, title = ("Level %s"):format(tostring(level or "?")),
        iconText = tostring(level or "?"), sub = #gains > 0 and table.concat(gains, "   ") or nil,
        extra = #stats > 0 and table.concat(stats, "   ") or nil, extra2 = new, flare = true, hold = s.hold * 1.4 })
end

-- (the quest an objective belongs to: its title, found in the quest log)
local function QuestOf(objective)
    local n = GetNumQuestLogEntries and GetNumQuestLogEntries() or 0
    if not Num(n) then return nil end
    for i = 1, n do
        local qtitle, _, _, header = GetQuestLogTitle(i)
        if Words(qtitle) and not header then
            local count = GetNumQuestLeaderBoards and GetNumQuestLeaderBoards(i) or 0
            for j = 1, (Num(count) or 0) do
                local text = GetQuestLogLeaderBoard and GetQuestLogLeaderBoard(j, i)
                if Words(text) and text:find(objective, 1, true) then return qtitle end
            end
        end
    end
end

local function ProgressBanner(objective, have, need)
    local s = IMF.DB("banners")
    have, need = tonumber(have), tonumber(need)
    if not (have and need and need > 0) then return end
    local done = have >= need
    BN.Show({ key = "progress:" .. objective, title = objective, sub = ("%d / %d"):format(have, need),
        subColor = done and { 0.3, 1, 0.3 } or nil, extra = QuestOf(objective),
        icon = done and "Interface\\RaidFrame\\ReadyCheck-Ready" or "Interface\\GossipFrame\\ActiveQuestIcon", iconRaw = true,
        fill = have / need, fromFill = math.max(0, have - 1) / need, flare = done,
        ruleColor = done and { 0.4, 1, 0.4 } or nil })
end

local function QuestTitle(id, index)
    local t = id and C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)
    if Words(t) then return t end
    if index and GetQuestLogTitle then
        local ok, q = pcall(GetQuestLogTitle, index)
        if ok and Words(q) then return q end
    end
end

-- (a skill up: the game's sentence turned into a pattern)
local SKILL_PATTERN
do
    local fmt = _G.SKILL_RANK_UP
    if type(fmt) == "string" then
        SKILL_PATTERN = "^" .. fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)"):gsub("%%%%d", "(%%d+)") .. "$"
    end
end
local function SkillBanner(msg)
    local s = IMF.DB("banners")
    if not (s.skills and SKILL_PATTERN and Words(msg)) then return end
    local skill, rank = msg:match(SKILL_PATTERN)
    if not skill then return end
    BN.Show({ key = "skill:" .. skill, minor = true, title = skill, sub = ("Skill increased to %s"):format(rank),
        icon = "Interface\\Icons\\INV_Misc_Book_11", hold = s.hold * 0.8 })
end

---------------------------------------------------------------------------
-- Gear and bags: a banner as your gear wears down past a point (and again
-- when a piece breaks), and as your bags run down to a few free slots (and
-- again when they're full). Said once each time it gets worse; a repair or
-- room in the bags lets it be said again. With Satchel, its pick of what to
-- throw away is named under the bags' banner.
---------------------------------------------------------------------------
local RED, ORANGE = { 1, 0.3, 0.25 }, { 1, 0.6, 0.2 }

-- (the lowest of your worn gear, in %, the piece it is and how many are low or broken)
function BN.Durability(below)
    local lowest, which, low, broken = nil, nil, 0, 0
    if not GetInventoryItemDurability then return nil end
    for slot = 1, 19 do
        local ok, cur, max = pcall(GetInventoryItemDurability, slot)
        cur, max = ok and Num(cur), ok and Num(max)
        if cur and max and max > 0 then
            local pct = cur / max * 100
            if cur == 0 then broken = broken + 1 end
            if pct <= (below or 0) then low = low + 1 end
            if not lowest or pct < lowest then lowest, which = pct, slot end
        end
    end
    return lowest, which, low, broken
end

-- (free slots in your bags: special bags, as for herbs or soul shards, don't count)
function BN.FreeSlots()
    if not (C_Container and C_Container.GetContainerNumFreeSlots) then return nil end
    local free, any = 0, false
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        local ok, n, family = pcall(C_Container.GetContainerNumFreeSlots, bag)
        if ok and Num(n) and (family == 0 or family == nil) then free, any = free + n, true end
    end
    return any and free or nil
end

local function PieceName(slot)
    local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
    local name = Words(link) and link:match("%[(.-)%]")
    return name or "A piece of gear"
end

local gearLevel, bagLevel = 0, 0   -- (0 fine, 1 low, 2 broken / full: what was last said)
function BN.CheckGear(quiet)
    local s = IMF.DB("banners")
    if not s.repair then gearLevel = 0 return end
    local at = s.repairAt or 20
    local lowest, slot, low, broken = BN.Durability(at)
    if not lowest then return end
    local level = broken > 0 and 2 or (lowest <= at and 1 or 0)
    if level > gearLevel and not quiet then
        local icon = slot and GetInventoryItemTexture and GetInventoryItemTexture("player", slot)
        local extra
        if level == 2 then
            extra = broken == 1 and "Broken: it gives nothing until it's repaired" or (broken .. " pieces broken")
        elseif low > 1 then
            extra = ("%d pieces under %d%%"):format(low, at)
        end
        BN.Show({ key = "gear", urgent = level == 2, title = level == 2 and "Gear broken" or "Gear needs repair",
            titleColor = level == 2 and RED or ORANGE,
            sub = ("%s: %d%%"):format(PieceName(slot), math.floor(lowest + 0.5)),
            extra = extra, extra2 = "Any merchant with an anvil repairs it",
            icon = Words(icon) or Num(icon) or "Interface\\Icons\\INV_Hammer_20", ruleColor = level == 2 and RED or ORANGE })
    end
    gearLevel = level
end

function BN.CheckBags(quiet)
    local s = IMF.DB("banners")
    if not s.bags then bagLevel = 0 return end
    local free = BN.FreeSlots()
    if not free then return end
    local level = free == 0 and 2 or (free <= (s.bagsAt or 2) and 1 or 0)
    if level > bagLevel and not quiet then
        local extra
        local sat = IMF.Satchel and IMF.Satchel.Discard
        local pick = sat and sat.list and sat.list[1]
        if pick and pick.name then
            extra = ("Least worth keeping: %s (marked in your bags)"):format(pick.name)
        end
        BN.Show({ key = "bags", urgent = level == 2, title = level == 2 and "Bags full" or "Bags almost full",
            titleColor = level == 2 and RED or ORANGE,
            sub = level == 2 and "Nothing more can be looted" or (free == 1 and "1 slot free" or (free .. " slots free")),
            extra = extra, icon = "Interface\\Icons\\INV_Misc_Bag_08", ruleColor = level == 2 and RED or ORANGE })
    end
    bagLevel = level
end

---------------------------------------------------------------------------
-- The game's error and info line, copied under the header (its quest
-- progress taken out: a banner says that)
---------------------------------------------------------------------------
local notices = CreateFrame("MessageFrame", "ImmersedForeverNotices", UIParent)
notices:SetSize(512, 60)
notices:SetFrameStrata("LOW")
notices:EnableMouse(false)
IMF.Movable(notices, "errline", "Error and info line")
pcall(notices.SetInsertMode, notices, "TOP")
pcall(notices.SetTimeVisible, notices, 3)
pcall(notices.SetFadeDuration, notices, 1)
pcall(notices.SetJustifyH, notices, "CENTER")
local copying = false

local PROGRESS = "^(.-):%s*(%d+)%s*/%s*(%d+)$"
local function OnGameLine(_, msg, r, g, b)
    local s = IMF.DB("banners")
    if not s.enabled then return end
    local text = Words(msg)
    if text and s.quests then
        local objective, have, need = text:match(PROGRESS)
        if objective and objective ~= "" then
            ProgressBanner(objective, have, need)
            if copying then return end
        end
    end
    if copying then
        local ok = pcall(notices.AddMessage, notices, msg, Num(r) or 1, Num(g) or 0.1, Num(b) or 0.1, 1)
        if not ok then
            -- (that line can't be copied: the game's own back)
            copying = false
            IMF.FadeFor(UIErrorsFrame, "banners", false)
        end
    end
end
if UIErrorsFrame and hooksecurefunc then
    pcall(hooksecurefunc, UIErrorsFrame, "AddMessage", OnGameLine)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS",
    "PLAYER_LEVEL_UP", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "CHAT_MSG_SKILL",
    "UPDATE_INVENTORY_DURABILITY", "BAG_UPDATE_DELAYED" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, ...)
    if not IMF.DB("banners").enabled then return end
    guard(function(...)
        if event == "PLAYER_ENTERING_WORLD" then
            -- (logging in, or through a portal or into an instance; not a /reload)
            local login, reload = ...
            if login or not reload then ZoneBanner(false) end
            -- (already worn down or full as you log in: said once, after the zone)
            BN.CheckGear(not login)
            BN.CheckBags(not login)
        elseif event == "UPDATE_INVENTORY_DURABILITY" then
            BN.CheckGear(false)
        elseif event == "BAG_UPDATE_DELAYED" then
            -- (a moment later: Satchel's pick of what to throw away is in by then)
            if not BN.bagsPending then
                BN.bagsPending = true
                C_Timer.After(0.6, function() BN.bagsPending = false; guard(BN.CheckBags, false) end)
            end
        elseif event == "ZONE_CHANGED_NEW_AREA" then
            ZoneBanner(false)
        elseif event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS" then
            ZoneBanner(true)
        elseif event == "PLAYER_LEVEL_UP" then
            LevelBanner(...)
        elseif event == "QUEST_ACCEPTED" then
            local s = IMF.DB("banners")
            if not s.questLog then return end
            local index, id = ...
            if Num(index) and index > 1000 and not id then id, index = index, nil end   -- (the newer form: the id alone)
            local name = QuestTitle(Num(id), Num(index))
            if name then
                BN.Show({ key = "accept:" .. name, minor = true, title = name, sub = "Quest accepted",
                    icon = "Interface\\GossipFrame\\AvailableQuestIcon", iconRaw = true })
            end
        elseif event == "QUEST_TURNED_IN" then
            local s = IMF.DB("banners")
            if not s.questLog then return end
            local id, xp, money = ...
            local name = QuestTitle(Num(id)) or "Quest"
            local gains = {}
            if Num(xp) and xp > 0 then gains[#gains + 1] = ("+%d experience"):format(xp) end
            if Num(money) and money > 0 and GetCoinTextureString then gains[#gains + 1] = GetCoinTextureString(money) end
            BN.Show({ key = "done:" .. name, title = name, sub = "Quest complete", subColor = { 0.3, 1, 0.3 },
                extra = #gains > 0 and table.concat(gains, "   ") or nil,
                icon = "Interface\\RaidFrame\\ReadyCheck-Ready", iconRaw = true, flare = true })
            if IMF.QuestArrow and IMF.QuestArrow.Flash then IMF.QuestArrow.Flash() end
        elseif event == "CHAT_MSG_SKILL" then
            SkillBanner(...)
        end
    end, ...)
end)

---------------------------------------------------------------------------
-- Settings applied
---------------------------------------------------------------------------
local ZONE_FRAMES = { "ZoneTextFrame", "SubZoneTextFrame" }
function BN.Apply()
    local s = IMF.DB("banners")
    -- (in the quest arrow's place, wherever that's been moved; or where you
    -- put them in Edit layout)
    local arrow = _G.ImmersedForeverQuestArrow
    if s.dock and arrow then
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", arrow, "CENTER", 0, 0)
        frame:SetScale(s.scale or 1)
    else
        IMF.Place(frame, "banners")
    end
    -- (the error line: under the banners, or where you put it)
    local e = IMF.DB("errline")
    if e.dock then
        notices:ClearAllPoints()
        notices:SetScale(e.scale or 1)
        notices:SetPoint("TOP", frame, "CENTER", 0, -(s.noticeOffset or 120) / (e.scale or 1))
    else
        IMF.Place(notices, "errline")
    end
    local font = IMF.FontFile(s.noticeFont or "plain")
    pcall(notices.SetFont, notices, font, s.noticeSize or 15, "OUTLINE")
    pcall(notices.SetShadowOffset, notices, 1, -1)
    for _, n in ipairs(ZONE_FRAMES) do
        local f = _G[n]
        if f then IMF.FadeFor(f, "banners", (s.enabled and s.zones) and true or false) end
    end
    copying = (s.enabled and s.copyErrors and UIErrorsFrame) and true or false
    if UIErrorsFrame then IMF.FadeFor(UIErrorsFrame, "banners", copying) end
    notices:SetShown(copying)
    frame:SetShown(s.enabled and true or false)
    if not s.enabled then
        queue, current, phase, presence = {}, nil, "idle", 0
        IMF.headerCover = 0
    end
end

-- /imf banner: one of each, to see them
function BN.Demo()
    local lvl = (UnitLevel and Num(UnitLevel("player")) or 10) + 1
    BN.Show({ key = "demo-zone", title = Words(GetZoneText and GetZoneText()) or "The Barrens",
        sub = Words(GetSubZoneText and GetSubZoneText()) or "The Crossroads", icon = "Interface\\Icons\\INV_Misc_Map_01",
        extra = "Contested territory" })
    BN.Show({ key = "demo-level", title = ("Level %d"):format(lvl), iconText = tostring(lvl),
        sub = "+18 Health   +20 Mana", extra = "+1 Strength   +2 Stamina", extra2 = "1 talent point", flare = true })
    BN.Show({ key = "demo-progress", title = "Intact Raptor Horn", sub = "3 / 5", extra = "Raptor Horns",
        icon = "Interface\\GossipFrame\\ActiveQuestIcon", iconRaw = true, fill = 0.6, fromFill = 0.4 })
    BN.Show({ key = "demo-skill", minor = true, title = "Cooking", sub = "Skill increased to 75",
        icon = "Interface\\Icons\\INV_Misc_Book_11" })
    BN.Show({ key = "demo-gear", title = "Gear needs repair", titleColor = ORANGE, sub = "Ironforge Breastplate: 18%",
        extra = "3 pieces under 20%", extra2 = "Any merchant with an anvil repairs it",
        icon = "Interface\\Icons\\INV_Hammer_20", ruleColor = ORANGE })
    BN.Show({ key = "demo-bags", title = "Bags almost full", titleColor = ORANGE, sub = "2 slots free",
        extra = "Least worth keeping: Broken Fang (marked in your bags)",
        icon = "Interface\\Icons\\INV_Misc_Bag_08", ruleColor = ORANGE })
end
