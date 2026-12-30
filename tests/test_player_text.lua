-- The player frame's words with the portrait at a side: none may run into
-- another (the experience used to slide up over the health), long or short
local T = ...
local IMF = T.IMF

-- (font strings that remember their text, size and points; a letter is about
-- 0.55 of its size wide, and an empty string has no height, as in the game)
local function Words()
    local f = CreateFrame("FontString")
    f.text, f.size, f.at = "", 12, {}
    rawset(f, "SetText", function(self, t) self.text = tostring(t or "") end)
    rawset(f, "SetFormattedText", function(self, fmt, ...) self.text = fmt:format(...) end)
    rawset(f, "SetFont", function(self, _, size) self.size = size return true end)
    rawset(f, "GetStringWidth", function(self) return #self.text * self.size * 0.55 end)
    rawset(f, "GetUnboundedStringWidth", f.GetStringWidth)
    rawset(f, "ClearAllPoints", function(self) self.at = {} end)
    rawset(f, "SetPoint", function(self, ...) self.at = { ... } end)
    return f
end

-- Where a string's words are, from the diamond's centre: left, right, top, foot
local function Rect(fs)
    local point, rel, relPoint, x, y = unpack(fs.at)
    local w, h = fs:GetStringWidth(), fs.text == "" and 0 or fs.size
    if rawget(rel, "at") then
        local l, r, t, b = Rect(rel)
        x = x + (relPoint:find("LEFT") and l or r)
        y = y + (relPoint:find("TOP") and t or b)
    end
    local l = point:find("LEFT") and x or point:find("RIGHT") and x - w or x - w / 2
    local top = point:find("TOP") and y or y + h
    return l, l + w, top, top - h
end

local KEYS = { "hpNum", "hpPct", "ppNum", "extra", "more", "name" }
local real = {}
for _, k in ipairs({ "UnitHealth", "UnitHealthMax", "UnitPower", "UnitPowerMax", "UnitPowerType", "UnitXP",
    "UnitXPMax", "GetXPExhaustion", "IsXPUserDisabled", "UnitIsDeadOrGhost", "AbbreviateLargeNumbers" }) do
    real[k] = _G[k]
end
local function Game(hp, power)
    local function Says(...) local v = { ... } return function() return unpack(v) end end
    local now = { UnitHealth = Says(hp), UnitHealthMax = Says(hp), UnitPower = Says(power),
        UnitPowerMax = Says(power), UnitPowerType = Says(0, "MANA"), UnitXP = Says(16894), UnitXPMax = Says(34000),
        GetXPExhaustion = Says(4836), IsXPUserDisabled = Says(false), UnitIsDeadOrGhost = Says(false),
        AbbreviateLargeNumbers = function(v) return tostring(v) end }
    for k, fn in pairs(now) do _G[k] = fn end
end

local function Draw(side, over)
    local s = setmetatable(over, { __index = IMF.DEFAULTS.player })
    local text = IMF.Text
    IMF.Text = Words
    local ok, b = pcall(IMF.UnitBlock.New, CreateFrame("Frame"), 30, { xp = true, plate = true, nameSize = 13 })
    IMF.Text = text
    assert(ok, b)
    -- (twice: the experience's second line gets its room once it's known)
    for _ = 1, 2 do
        b:Layout(side, s.width, s, 14)
        b:Refresh("player", s)
    end
    -- (hidden while there's no second line)
    if not b:MoreLine(s) then b.more:SetText("") end
    return b
end

local function Clear(b, what)
    for i, k in ipairs(KEYS) do
        for j = i + 1, #KEYS do
            local a, c = b[k], b[KEYS[j]]
            if a.text ~= "" and c.text ~= "" then
                local l1, r1, t1, b1 = Rect(a)
                local l2, r2, t2, b2 = Rect(c)
                if l1 < r2 and l2 < r1 and b1 < t2 and b2 < t1 then
                    error(("%s: \"%s\" runs into \"%s\""):format(what, a.text, c.text), 2)
                end
            end
        end
    end
end

T.test("player words: at a side none runs into another", function()
    Game(1616, 1297)
    for _, side in ipairs({ "left", "right" }) do
        for _, style in ipairs({ "full", "short" }) do
            for _, labels in ipairs({ "none", "short", "long" }) do
                for _, pct in ipairs({ "numbers", "end" }) do
                    for _, namePos in ipairs({ "top", "bottom" }) do
                        for _, width in ipairs({ 160, 220, 300, 600 }) do
                            for _, size in ipairs({ 9, 13, 20 }) do
                                Clear(Draw(side, { textStyle = style, numberLabels = labels, hpPctPos = pct,
                                    namePos = namePos, showName = true, width = width, numberSize = size }),
                                    table.concat({ side, style, labels, pct, namePos, width, size }, " "))
                            end
                        end
                    end
                end
            end
        end
    end
end)

T.test("player words: full keeps the whole numbers where they fit", function()
    Game(1616, 1297)
    local b = Draw("left", {})
    T.eq(b.hpNum.text, "HP 1616 / 1616   100%", "health")
    T.eq(b.ppNum.text, "MP 1297 / 1297", "mana")
    T.ok(b.extra.text:find("^XP "), "experience beside the mana")
    T.ok(b.more.text:find("rested"), "rested under it")
end)

T.test("player words: short is the value, the percent, and the experience's percent", function()
    Game(1616, 1297)
    for _, side in ipairs({ "left", "center", "right" }) do
        local b = Draw(side, { textStyle = "short", numberLabels = "long" })
        T.eq(b.hpNum.text, "HP 1616  100%", side .. " health")
        T.eq(b.ppNum.text, "MP 1297", side .. " mana")
        T.eq(b.extra.text, "XP 49%", side .. " experience")
        T.eq(b:MoreLine(setmetatable({ textStyle = "short" }, { __index = IMF.DEFAULTS.player })), false,
            side .. " no second line")
    end
    T.eq(Draw("left", { textStyle = "short", numberLabels = "none" }).hpNum.text, "1616  100%", "labels off")
end)

T.test("player words: a secret maximum in a fight is never measured", function()
    Game(1616, 1297)
    local b = Draw("left", {})
    local secret = {}
    local was = _G.issecretvalue
    _G.issecretvalue = function(v) return v == secret end
    _G.UnitPowerMax = function() return secret end
    local ok, short = pcall(b.Brief, b, "power", IMF.DEFAULTS.player, secret, "MP", "MP", "XP 100%", 12)
    _G.issecretvalue = was
    T.ok(ok, tostring(short))
    T.eq(short, false, "it stays as it last was")
end)

for k, v in pairs(real) do _G[k] = v end
