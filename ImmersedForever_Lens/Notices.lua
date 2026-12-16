-- Notices: short cards beside your character, in the sidebar cards' look
-- (Card.lua): a diamond with the picture, a line running down from it in
-- the notice's colour, the name big, a line or two under it. A few at once,
-- one under another, each for a few seconds.
--   * left of your character: a buff or debuff you gain, with its time and
--     what it does (its own tooltip's words)
--   * right of your character: the spell tracker's alerts (Tracker.lua)
-- A buff is read only out of combat: in a fight Forever keeps auras secret
-- from addons, so a gain then isn't told (the first look after the fight
-- takes what's on you as it is, without telling it all again).
-- The idea and the reading of the words come from Improved Forever:
-- Immersion's AuraNotice (MIT, markgravity).
local IMF = ImmersedForever
local Secret = IMF.Secret

local NT = IMF.Module("Notices")

local BUFF, DEBUFF = { 0.35, 0.8, 1 }, { 1, 0.3, 0.25 }
local GREY = { 0.78, 0.78, 0.78 }
local DESC_WIDTH, DESC_LINES = 42, 3

local function Words(v) return type(v) == "string" and not Secret(v) and v ~= "" and v or nil end

---------------------------------------------------------------------------
-- A stack of cards: Push a content, each shown for its hold, then out
---------------------------------------------------------------------------
local Stack = {}
Stack.__index = Stack
IMF.CardStack = Stack

-- side: "left" (the stack left of an anchor, cards' diamonds on their right,
-- nearest you) or "right"; max: how many at once; place: the section its
-- place and size are kept in, when not section's (the tracker's alerts).
-- Two choices a stack can take from its section, when it is given them:
--   * maxField: the section's field for how many show at once (else max)
--   * queue: the ones over that wait their turn, their time not running,
--     and show as one before them goes (else they're dropped, oldest first)
-- and the section's grow ("down", the default, or "up"): which way the
-- cards after the first go from the anchor.
Stack.CAP = 8   -- (the most cards a stack can show at once)

function Stack.New(name, section, side, max, place)
    local self = setmetatable({ name = name, section = section, place = place or section, side = side, max = max or 3,
        items = {}, cards = {} }, Stack)
    self.anchor = CreateFrame("Frame", name, UIParent)
    self.anchor:SetSize(260, 40)
    self.anchor:SetFrameStrata("LOW")
    for i = 1, self.max do self:Card(i) end
    return self
end

function Stack:Card(i)
    local c = self.cards[i]
    if not c then
        c = IMF.Card.New(self.name .. "Card" .. i, { seamless = true })
        c:SetSide(self.side == "left" and "right" or "left")
        self.cards[i] = c
    end
    return c
end

-- How many show at once now
function Stack:Max()
    local n = self.maxField and tonumber(IMF.DB(self.section)[self.maxField]) or self.max
    return math.max(1, math.min(Stack.CAP, math.floor(n or self.max)))
end

-- content: a card's content (Card.lua) with a key; hold in seconds. The same
-- key showing or waiting: changed in place, its time renewed.
function Stack:Push(content, hold)
    hold = hold or 4
    local max = self:Max()
    for i, it in ipairs(self.items) do
        if it.content.key == content.key then
            it.content, it.hold = content, hold
            if not self.queue or i <= max then it.untilT = GetTime() + hold end
            return
        end
    end
    -- (waiting: its time starts once it shows)
    local item = { content = content, hold = hold }
    if not self.queue or #self.items < max then item.untilT = GetTime() + hold end
    table.insert(self.items, item)
    local keep = self.queue and (max + 20) or max * 2
    while #self.items > keep do
        -- (too many: the oldest waiting one goes, or the oldest)
        table.remove(self.items, self.queue and max + 1 or 1)
    end
end

function Stack:Clear() self.items = {} end

function Stack:Update(elapsed)
    local s = IMF.DB(self.section)
    local now = GetTime()
    local max = self:Max()
    for i = #self.items, 1, -1 do
        local t = self.items[i].untilT
        if t and t <= now then table.remove(self.items, i) end
    end
    if self.queue then
        -- (the ones now in view start their time; ones pushed out of view wait)
        for i, it in ipairs(self.items) do
            if i <= max then it.untilT = it.untilT or (now + (it.hold or 4))
            else it.untilT = nil end
        end
    end
    local file = IMF.FontFile(s.font)
    local prev
    local edge = self.side == "left" and "RIGHT" or "LEFT"
    local up = s.grow == "up"
    for i = 1, math.max(max, #self.cards) do
        local c = self:Card(i)
        local it = i <= max and self.items[i] or nil
        -- (a live content: its words may change each frame, as a time running down)
        local content = it and (type(it.content.live) == "function" and it.content.live(it.content) or it.content) or nil
        c:Fonts(file, s.titleSize or 15, IMF.FONT_PLAIN, s.textSize or 12)
        c:Update(elapsed, content)
        local p = c.panel
        p:SetScale(IMF.DB(self.place).scale or 1)
        p:ClearAllPoints()
        if prev and up then p:SetPoint("BOTTOM" .. edge, prev, "TOP" .. edge, 0, s.gap or 8)
        elseif prev then p:SetPoint("TOP" .. edge, prev, "BOTTOM" .. edge, 0, -(s.gap or 8))
        else p:SetPoint("TOP" .. edge, self.anchor, "TOP" .. edge, 0, 0) end
        if c:Active() then prev = p end
    end
end

---------------------------------------------------------------------------
-- Buff and debuff notices
---------------------------------------------------------------------------
local auras = Stack.New("ImmersedForeverAuraNotices", "notices", "left", 3)
auras.maxField, auras.queue = "maxShown", true
NT.stack = auras
IMF.Movable(auras.anchor, "notices", "Buff notices")

local function Left(t)
    if t >= 3600 then return math.ceil(t / 3600) .. " h" end
    if t >= 60 then return math.ceil(t / 60) .. " min" end
    return math.ceil(t) .. " sec"
end

local function Wrap(text, out, color)
    local cur = ""
    for word in text:gmatch("%S+") do
        if #cur + #word + 1 > DESC_WIDTH and cur ~= "" then
            out[#out + 1] = { lt = cur, lr = color[1], lg = color[2], lb = color[3] }
            cur = word
        else
            cur = cur == "" and word or (cur .. " " .. word)
        end
    end
    if cur ~= "" then out[#out + 1] = { lt = cur, lr = color[1], lg = color[2], lb = color[3] } end
end
NT.Wrap = Wrap

local function Clean(text) return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- (what it does: the aura's own tooltip lines, else its spell's description)
local function Describe(aura)
    local out = {}
    local info = C_TooltipInfo
    local call = info and (aura.helpful and info.GetUnitBuffByAuraInstanceID or info.GetUnitDebuffByAuraInstanceID)
    local ok, data = pcall(function() return call and call("player", aura.auraInstanceID) end)
    if ok and type(data) == "table" and not Secret(data) and type(data.lines) == "table" then
        for i, l in ipairs(data.lines) do
            local text = Words(l.leftText)
            if i > 1 and text and not text:lower():find("remaining") then
                local c = l.leftColor
                local color = type(c) == "table" and type(c.r) == "number" and { c.r, c.g, c.b } or GREY
                Wrap(Clean(text), out, color)
            end
        end
    end
    if #out == 0 and C_Spell and C_Spell.GetSpellDescription and type(aura.spellId) == "number" then
        local ok2, text = pcall(C_Spell.GetSpellDescription, aura.spellId)
        text = ok2 and Words(text)
        if text then Wrap(Clean(text), out, GREY) end
    end
    while #out > DESC_LINES do out[#out] = nil end
    return out
end

local function Content(aura)
    local c = aura.helpful and BUFF or DEBUFF
    local kind = aura.helpful and "Buff" or ("Debuff" .. (Words(aura.dispelName) and (" (" .. aura.dispelName .. ")") or ""))
    local timeText = type(aura.duration) == "number" and aura.duration > 0 and Left(aura.duration) or nil
    local name = aura.name .. ((type(aura.applications) == "number" and aura.applications > 1) and (" x" .. aura.applications) or "")
    local lines = { { lt = name, lr = c[1], lg = c[2], lb = c[3], rt = timeText, rr = 0.85, rg = 0.85, rb = 0.85 },
        { lt = kind, lr = c[1] * 0.8, lg = c[2] * 0.8, lb = c[3] * 0.8 } }
    for _, l in ipairs(Describe(aura)) do lines[#lines + 1] = l end
    local icon = aura.icon
    return { key = "aura:" .. tostring(aura.auraInstanceID), sig = "aura:" .. tostring(aura.auraInstanceID) .. ":" .. name,
        lines = lines, tint = c, portrait = function(tex) IMF.Card.Icon(tex, icon) end }
end

local function Scan()
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not get then return nil end
    local all = {}
    for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
        for i = 1, 80 do
            local ok, aura = pcall(get, "player", i, filter)
            if not ok then return nil end
            if not aura then break end
            if Secret(aura.auraInstanceID) or Secret(aura.name) then return nil end
            if Words(aura.name) and type(aura.auraInstanceID) == "number" then
                aura.helpful = filter == "HELPFUL"
                all[aura.auraInstanceID] = aura
            end
        end
    end
    return all
end

local known   -- (what's on you: instance id -> stacks; nil until a first look)
local function Look()
    local s = IMF.DB("notices")
    if not s.enabled or IMF.InCombat() then known = nil return end
    local now = Scan()
    if not now then known = nil return end
    local was = known
    known = {}
    for id, aura in pairs(now) do
        known[id] = aura.applications or 0
        local new = was and was[id] == nil
        local more = was and was[id] and (aura.applications or 0) > was[id]
        local wanted = (aura.helpful and s.buffs) or (not aura.helpful and s.debuffs)
        local long = not (type(aura.duration) == "number" and aura.duration > 0 and aura.duration < (s.minDuration or 0))
        if (new or more) and wanted and long then auras:Push(Content(aura), s.hold) end
    end
end

local events = CreateFrame("Frame")
events:RegisterUnitEvent("UNIT_AURA", "player")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then known = nil end
    pcall(Look)
end)

local guard = IMF.Guard("The notices")
auras.anchor:SetScript("OnUpdate", function(_, elapsed) guard(auras.Update, auras, elapsed) end)

-- The default place: left of your character, a little over the middle
local function DefaultPlace(section, s, dx)
    s.x = dx
    s.y = 60
    s.placed = true
end
NT.DefaultPlace = DefaultPlace

function NT.Apply()
    local s = IMF.DB("notices")
    if not s.placed then DefaultPlace("notices", s, -260) end
    IMF.Place(auras.anchor, "notices")
    auras.anchor:SetShown(s.enabled and true or false)
    if not s.enabled then auras:Clear() end
end

function NT.Demo()
    auras:Push({ key = "demo1", sig = "demo1", tint = BUFF, portrait = function(t) IMF.Card.Icon(t, "Interface\\Icons\\Spell_Holy_WordFortitude") end,
        lines = { { lt = "Power Word: Fortitude", lr = BUFF[1], lg = BUFF[2], lb = BUFF[3], rt = "30 min", rr = 0.85, rg = 0.85, rb = 0.85 },
            { lt = "Buff", lr = BUFF[1] * 0.8, lg = BUFF[2] * 0.8, lb = BUFF[3] * 0.8 },
            { lt = "Increases Stamina by 32.", lr = GREY[1], lg = GREY[2], lb = GREY[3] } } }, 6)
    auras:Push({ key = "demo2", sig = "demo2", tint = DEBUFF, portrait = function(t) IMF.Card.Icon(t, "Interface\\Icons\\Ability_Hunter_Pet_Bear") end,
        lines = { { lt = "Rend", lr = DEBUFF[1], lg = DEBUFF[2], lb = DEBUFF[3], rt = "9 sec", rr = 0.85, rg = 0.85, rb = 0.85 },
            { lt = "Debuff", lr = DEBUFF[1] * 0.8, lg = DEBUFF[2] * 0.8, lb = DEBUFF[3] * 0.8 },
            { lt = "Bleeding for 5 damage every 3 sec.", lr = GREY[1], lg = GREY[2], lb = GREY[3] } } }, 6)
end
