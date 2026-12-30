-- What there is to do with a unit, as small icons with a word or a count:
--
--   skull         far above your level (the game won't say its level): stay away
--   sword  3/8    one of your quests wants it killed
--   bag    2/6    it drops something one of your quests wants
--   !             it's part of a quest in some other way (talk, use...)
--   bag    Loot   it's dead and there's loot on it for you
--   lock   Taken  someone else's: no loot, experience or quest credit
--   shield        flagged for PvP (its faction's; crossed blades: everyone's)
--
-- For any unit, so every frame that shows them (the target frame, ...) says
-- it the same way:
--   IMF.Signs.Read(unit)    the list, first things first: { kind, text } each
--   IMF.Signs.Row(parent)   a row that draws one (row:Set below)
-- Read is cheap to call again and again: a unit's quest lines are kept until
-- the quest log changes. They're kept by unit token: the target and the
-- nameplates are dropped here when the token gets someone else; for another
-- token, call Signs.Forget(unit) then.
--
-- The quests come from the unit's own tooltip, the one place the game says
-- which objective a creature counts for. In a fight the game can hide it
-- (secret): what was read before stays, else a plain "!" when the game still
-- says it's a quest's.
local IMF = ImmersedForever
local Flag, Secret = IMF.Flag, IMF.Secret

local S = IMF.Module("Signs")

local QUIET = 0.5     -- (the quest log changes in bursts: one read for each)
local RETRY = 1       -- (couldn't be read: asked again this often)
-- (the tooltip's line types, should the game's list be missing)
local LINE = Enum and Enum.TooltipDataLineType
local function LineType(name, fallback)
    local v = LINE and LINE[name]
    return type(v) == "number" and v or fallback
end
local OBJECTIVE, TITLE, PLAYER = LineType("QuestObjective", 8), LineType("QuestTitle", 17), LineType("QuestPlayer", 18)

-- (w: its width for a height of 1; lit: drawn again over itself this much,
-- as light: the bag and the lock are too dark to tell on the plate otherwise)
S.ART = {
    danger = { atlas = "DungeonSkull", w = 1 },
    kill = { atlas = "Crosshair_Attack_64", w = 1 },
    loot = { atlas = "Crosshair_lootall_64", w = 1, lit = 0.7 },
    quest = { atlas = "Crosshair_Quest_64", w = 1 },
    taken = { atlas = "groupfinder-icon-lock", w = 0.83, lit = 0.8 },
    alliance = { atlas = "UI-HUD-UnitFrame-Player-PVP-AllianceIcon", w = 0.68 },
    horde = { atlas = "UI-HUD-UnitFrame-Player-PVP-HordeIcon", w = 1 },
    ffa = { atlas = "UI-HUD-UnitFrame-Player-PVP-FFAIcon", w = 0.64 },
}
local LOOT, TAKEN = { kind = "loot", text = "Loot" }, { kind = "taken", text = "Taken" }
local ALLIANCE, HORDE, FFA = { kind = "alliance" }, { kind = "horde" }, { kind = "ffa" }
local DANGER = { kind = "danger" }
local QUEST = { kind = "quest" }
local ORDER = { "kill", "loot", "quest" }
-- (to place the frames by, with the layout editor open)
S.SAMPLE = { { kind = "kill", text = "3/8" }, { kind = "loot", text = "2/6" } }

---------------------------------------------------------------------------
-- The unit's quests
---------------------------------------------------------------------------
-- (an objective as the tooltip and the quest log both say it: no dash
-- before it, no colours)
local function Plain(text)
    if type(text) ~= "string" or Secret(text) then return nil end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return (text:gsub("^[%s%-]+", ""):gsub("%s+$", ""))
end

-- "3/8", "40%", or nothing for a thing done once
local function Count(text, have, need)
    if not (IMF.Number(have) and IMF.Number(need)) then
        have, need = text:match("(%d+)%s*/%s*(%d+)")
        have, need = tonumber(have), tonumber(need)
    end
    if have and need and need > 1 then return ("%d/%d"):format(have, need), have, need end
    local pct = text:match("(%d+)%%")
    return pct and (pct .. "%") or nil, have, need
end

-- The quest log's word for it: the same text, else its only open objective
local function LogObjective(questID, text)
    if not (IMF.Number(questID) and C_QuestLog and C_QuestLog.GetQuestObjectives) then return nil end
    local ok, list = pcall(C_QuestLog.GetQuestObjectives, questID)
    if not ok or type(list) ~= "table" then return nil end
    local open, count
    count = 0
    for _, o in ipairs(list) do
        if Plain(o.text) == text then return o end
        if not o.finished then open, count = o, count + 1 end
    end
    return count == 1 and open or nil
end

local KINDS = { monster = "kill", player = "kill", item = "loot" }

-- (lines: the tooltip's; who: the unit's name, when known; foe: you can
-- attack it; me: your name.) Returns the signs, or nil when the game hid a line
function S.FromTooltip(lines, who, foe, me)
    local found, questID, mine = {}, nil, true
    for _, line in ipairs(lines) do
        local kind = line.type
        if Secret(kind) then return nil end
        if kind == TITLE then
            questID, mine = line.id, true
            if Secret(questID) then questID = nil end
        elseif kind == PLAYER then
            -- (in a group: whose objectives come next)
            local name = Plain(line.leftText)
            if not name then return nil end
            mine = me ~= nil and (name == me or name:find(me .. "-", 1, true) == 1)
        elseif kind == OBJECTIVE and mine then
            local text = Plain(line.leftText)
            if not text or Secret(line.completed) then return nil end
            local o = LogObjective(questID, text)
            local count, have, need = Count(text, o and o.numFulfilled, o and o.numRequired)
            local done = line.completed == true or (o and o.finished == true)
                or (have and need and need > 0 and have >= need)
            if not done then
                local sign = o and KINDS[o.type]
                if not o and ((who and text:find(who, 1, true)) or text:find("slain")) then sign = "kill" end
                -- (you don't kill a friend: that one's talked to, healed...)
                if not sign or (sign == "kill" and not foe) then sign = "quest" end
                if not found[sign] then found[sign] = { kind = sign, text = count } end
            end
        end
    end
    local signs = {}
    for _, k in ipairs(ORDER) do signs[#signs + 1] = found[k] end
    return signs
end

local function CanAttack(unit)
    return Flag(function(u) return UnitCanAttack("player", u) end, unit)
end

local function Quests(unit, entry)
    local ok, signs = pcall(function()
        local data = C_TooltipInfo.GetUnit(unit)
        if type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
        local id = data.dataInstanceID
        entry.instance = not Secret(id) and id or nil
        return S.FromTooltip(data.lines, Plain(UnitName(unit)), CanAttack(unit), Plain(UnitName("player")))
    end)
    if ok and signs then return signs end
end

---------------------------------------------------------------------------
-- Everything about it
---------------------------------------------------------------------------
local cache, version = {}, 0

function S.Forget(unit)
    if unit then cache[unit] = nil else wipe(cache) end
end

local function QuestSigns(unit)
    local now = GetTime()
    local e = cache[unit]
    if not e then
        e = { at = -1000, signs = {}, out = {} }
        cache[unit] = e
    end
    local wait = e.version ~= version and (e.hidden and RETRY or QUIET) or (e.hidden and RETRY) or nil
    if wait and now - e.at >= wait then
        local signs = Quests(unit, e)
        e.at, e.version, e.hidden = now, version, signs == nil
        if signs then
            e.signs = signs
        elseif #e.signs == 0 and Flag(C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest, unit) then
            e.signs = { QUEST }
        end
    end
    return e
end

-- (the game answers -1 for a level too far above yours: its own target frame
-- shows a skull then)
local function Danger(unit)
    local ok, level = pcall(UnitLevel, unit)
    return ok and IMF.Number(level) and level < 0 and CanAttack(unit)
end

local function PvP(unit)
    if Flag(UnitIsPVPFreeForAll, unit) then return FFA end
    if not Flag(UnitIsPVP, unit) then return nil end
    -- (a city's own guards and vendors are flagged too: only those that matter)
    if not (Flag(UnitIsPlayer, unit) or CanAttack(unit)) then return nil end
    local ok, side = pcall(UnitFactionGroup, unit)
    if not ok or Secret(side) then return nil end
    return side == "Alliance" and ALLIANCE or side == "Horde" and HORDE or nil
end

-- The unit's signs, the most telling first. The list is reused by the next
-- call for the same unit: read it, don't keep it. pvp: the PvP shield too
function S.Read(unit, pvp)
    local e = QuestSigns(unit)
    local out = e.out
    for i = #out, 1, -1 do out[i] = nil end
    if Flag(UnitIsDead, unit) then
        -- (nothing left to do with it but this)
        if Flag(UnitHasLootInteraction, unit) then out[1] = LOOT end
        return out
    end
    if Danger(unit) then out[1] = DANGER end
    if Flag(UnitIsTapDenied, unit) and not Flag(UnitPlayerControlled, unit) then
        out[#out + 1] = TAKEN
    else
        for _, sign in ipairs(e.signs) do out[#out + 1] = sign end
    end
    if pvp then out[#out + 1] = PvP(unit) end
    return out
end

---------------------------------------------------------------------------
-- A row of them
---------------------------------------------------------------------------
local GAP, INNER = 8, 3
local Row = {}

-- Draws the signs left to right from the row's left edge and returns how
-- wide it got (0: nothing to show). size: the icons' height; font: a file;
-- words: how many of those with one say their word or count (nil: every one)
function Row:Set(signs, size, font, fontSize, words)
    words = words or #signs
    local key = size .. "|" .. tostring(font) .. "|" .. fontSize .. "|" .. words
    for _, sign in ipairs(signs) do key = key .. "|" .. sign.kind .. ":" .. (sign.text or "") end
    if self.key == key then return self.wide end
    self.key = key
    local x, said = 0, 0
    for i, sign in ipairs(signs) do
        local it = self.items[i]
        if not it then
            it = { icon = self:CreateTexture(nil, "ARTWORK"), lit = self:CreateTexture(nil, "ARTWORK", nil, 1),
                text = IMF.Text(self, font, fontSize, "OUTLINE") }
            it.lit:SetAllPoints(it.icon)
            it.lit:SetBlendMode("ADD")
            self.items[i] = it
        end
        local art = S.ART[sign.kind]
        local w = size * art.w
        pcall(it.icon.SetAtlas, it.icon, art.atlas)
        it.icon:SetSize(w, size)
        it.icon:ClearAllPoints()
        it.icon:SetPoint("LEFT", self, "LEFT", x, 0)
        it.icon:Show()
        it.lit:SetShown(art.lit ~= nil)
        if art.lit then
            pcall(it.lit.SetAtlas, it.lit, art.atlas)
            it.lit:SetAlpha(art.lit)
        end
        x = x + w
        local text = said < words and sign.text or ""
        if text ~= "" then said = said + 1 end
        IMF.SetFont(it.text, font, fontSize, "OUTLINE")
        it.text:SetText(text)
        it.text:ClearAllPoints()
        it.text:SetPoint("LEFT", self, "LEFT", x + INNER, 0)
        it.text:SetShown(text ~= "")
        if text ~= "" then x = x + INNER + (it.text:GetStringWidth() or 0) end
        if signs[i + 1] then x = x + GAP end
    end
    for i = #signs + 1, #self.items do
        self.items[i].icon:Hide()
        self.items[i].lit:Hide()
        self.items[i].text:Hide()
    end
    self:SetSize(math.max(1, x), size)
    self:SetShown(x > 0)
    self.wide = x
    return x
end

function S.Row(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:EnableMouse(false)
    row.items, row.wide = {}, 0
    row.key = nil
    row.Set = Row.Set
    return row
end

---------------------------------------------------------------------------
-- When to read again
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
    "QUEST_LOG_UPDATE", "TOOLTIP_DATA_UPDATE" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, arg)
    if event == "PLAYER_TARGET_CHANGED" then
        cache.target = nil
    elseif event == "QUEST_LOG_UPDATE" then
        version = version + 1
    elseif event == "TOOLTIP_DATA_UPDATE" then
        -- (a name the game had to look up came in)
        if arg == nil or Secret(arg) then return end
        for _, e in pairs(cache) do
            if e.instance == arg then e.version = nil end
        end
    elseif arg and not Secret(arg) then
        cache[arg] = nil
    end
end)

-- /imf signs: what the game says about your target, and what comes of it
function S.Probe()
    if not Flag(UnitExists, "target") then return IMF.Print("signs: target something first.") end
    local ok, data = pcall(C_TooltipInfo.GetUnit, "target")
    local lines = ok and type(data) == "table" and data.lines
    if type(lines) ~= "table" then
        IMF.Print("signs: the game gave no tooltip for it.")
    else
        for i, line in ipairs(lines) do
            local function Say(v) return Secret(v) and "(hidden)" or tostring(v) end
            IMF.Print(("line %d, type %s, id %s, done %s: %s"):format(i, Say(line.type), Say(line.id),
                Say(line.completed), Say(line.leftText)))
        end
    end
    local function Yes(fn) return Flag(fn, "target") and "yes" or "no" end
    IMF.Print(("part of a quest %s, loot on it %s, dead %s, taken by others %s, PvP %s"):format(
        Yes(C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest), Yes(UnitHasLootInteraction), Yes(UnitIsDead),
        Yes(UnitIsTapDenied), Yes(UnitIsPVP)))
    S.Forget("target")
    local said = {}
    for _, sign in ipairs(S.Read("target", true)) do
        said[#said + 1] = sign.kind .. (sign.text and (" " .. sign.text) or "")
    end
    IMF.Print("signs shown: " .. (#said > 0 and table.concat(said, ", ") or "none"))
end
