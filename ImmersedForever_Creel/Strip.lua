-- Creel's strip: one thin line of what matters while you fish, in the
-- banners' look, docked over Lens's gamepad bar (or where you put it in
-- Edit layout). Shown only in fishing mode.
--   * a diamond with Fishing's picture on a rule; the rule is the cast's
--     time, burning down from both ends to the diamond as the line's time
--     runs out (water blue), gold again between casts
--   * under it, left: your skill ("Fishing 142 / 225 +75"); right: your
--     lure's time, orange in its last minute, or "No lure" and what Y puts on
--   * under those, what the buttons do now, with your glyphs; a catch or a
--     miss shows there for a moment instead ("Got away", in red), and the
--     diamond flashes the catch's colour
-- No animation runs while the line is out but the burning rule, so nothing
-- pulls your eyes off the bobber.
local IMF = ImmersedForever
local C = IMF.Creel

local ST = {}
C.Strip = ST

local W, RULE_H = 320, 3
local DIAMOND = 30
local GOLD = { 1, 0.82, 0.45 }
local WATER = { 0.35, 0.72, 1 }
local RED = { 1, 0.32, 0.25 }
local GREY = { 0.7, 0.7, 0.7 }
local FLASH = 2.2

local function S() return IMF.DB("creel") end
local function Glyph(key) return IMF.Glyphs and IMF.Glyphs.Markup(key, 16) or ("[" .. key .. "]") end

local frame = CreateFrame("Frame", "ImmersedForeverCreel", UIParent)
frame:SetSize(W, 62)
frame:SetFrameStrata("LOW")
frame:EnableMouse(false)
frame:SetAlpha(0)
frame:Hide()
ST.frame = frame

local band = IMF.Band(frame)
band:SetPoint("TOPLEFT", frame, "TOPLEFT", -20, -DIAMOND / 2 + 2)
band:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 20, 0)

-- The rule: the banners' when Lens is there, else a plain line
local rule
if IMF.BannerRule then
    rule = IMF.BannerRule(frame, "ARTWORK")
else
    local t = frame:CreateTexture(nil, "ARTWORK")
    t:SetTexture(IMF.WHITE)
    rule = { width = W / 2 }
    function rule:Place(anchor, y, width, height)
        t:ClearAllPoints()
        t:SetPoint("CENTER", anchor, "CENTER", 0, y)
        t:SetSize(width * 2, height)
        self.width = width
    end
    function rule:Draw(r, g, b, a, fill)
        t:SetWidth(self.width * 2 * (fill and math.max(0.01, math.min(1, fill)) or 1))
        t:SetVertexColor(r, g, b, a)
        t:Show()
    end
end
local RULE_Y = 62 / 2 - DIAMOND / 2
rule:Place(frame, RULE_Y, W / 2 - 10, RULE_H)

local diamond
if IMF.BannerDiamond then
    diamond = IMF.BannerDiamond(frame, DIAMOND)
else
    diamond = CreateFrame("Frame", nil, frame)
    diamond:SetSize(DIAMOND * 0.7, DIAMOND * 0.7)
    diamond.icon = diamond:CreateTexture(nil, "ARTWORK")
    diamond.icon:SetAllPoints()
    diamond.glow = diamond:CreateTexture(nil, "BACKGROUND")
    diamond.glow:SetTexture(IMF.WHITE)
    diamond.glow:SetPoint("CENTER")
    diamond.glow:SetSize(DIAMOND, DIAMOND)
    diamond.glow:SetAlpha(0)
end
diamond:SetPoint("CENTER", frame, "CENTER", 0, RULE_Y)
diamond:SetFrameLevel(frame:GetFrameLevel() + 2)
diamond.icon:SetTexture(C.ICON)
if diamond.icon.SetTexCoord then diamond.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
ST.diamond = diamond

local skill = IMF.Text(frame, IMF.FONT_PLAIN, 13, "OUTLINE")
skill:SetPoint("TOPRIGHT", diamond, "BOTTOMLEFT", -2, DIAMOND / 2 - 6)
skill:SetJustifyH("RIGHT")
local lure = IMF.Text(frame, IMF.FONT_PLAIN, 13, "OUTLINE")
lure:SetPoint("TOPLEFT", diamond, "BOTTOMRIGHT", 2, DIAMOND / 2 - 6)
lure:SetJustifyH("LEFT")
local hint = IMF.Text(frame, IMF.FONT_PLAIN, 13, "OUTLINE")
hint:SetPoint("TOP", diamond, "BOTTOM", 0, -6)
ST.skill, ST.lure, ST.hint = skill, lure, hint

---------------------------------------------------------------------------
-- What it says
---------------------------------------------------------------------------
local function Clock(secs)
    secs = math.max(0, math.floor(secs + 0.5))
    if secs >= 60 then return ("%d:%02d"):format(math.floor(secs / 60), secs % 60) end
    return secs .. " s"
end

function ST.SkillText()
    local rank, most, bonus = C.Skill()
    if not rank then return C.FishingName() end
    local text = ("%s %d / %d"):format(C.FishingName(), rank, most)
    if bonus and bonus > 0 then text = text .. "  |cff8fd18f+" .. bonus .. "|r" end
    return text
end

function ST.LureText()
    local left = C.LureLeft()
    if left then
        local color = left < 60 and "|cffff9933" or "|cffffd173"
        return color .. "Lure " .. Clock(left) .. "|r"
    end
    local best = C.Gear and C.Gear.BestLure()
    if best then return "|cffb3b3b3No lure|r  " .. Glyph(C.LURE_KEY) end
    return "|cff8c8c8cNo lure|r"
end

function ST.HintText()
    local cast = C.Buttons and C.Buttons.Keys() or "PADRTRIGGER"
    if C.line then return Glyph(cast) .. "  Hook it when the bobber splashes" end
    local parts = { Glyph(cast) .. " Cast" }
    if C.Gear and C.Gear.BestLure() and not C.LureLeft() then parts[#parts + 1] = Glyph(C.LURE_KEY) .. " Lure" end
    parts[#parts + 1] = Glyph(C.STOP_KEY) .. " Stop"
    return table.concat(parts, "     ")
end

---------------------------------------------------------------------------
-- State: the cast's time, a flash
---------------------------------------------------------------------------
local cast = { start = 0, duration = 0 }
local flash = { text = nil, color = nil, at = 0, glow = nil }
local shownAlpha = 0
ST.cast, ST.flash = cast, flash

function ST.Flash(text, color, glow)
    flash.text, flash.color, flash.at, flash.glow = text, color, GetTime(), glow
end

C.Listen(function(what, a, b)
    if what == "mode" then
        if a then frame:Show() end
        cast.start, cast.duration = 0, 0
    elseif what == "cast" then
        cast.start, cast.duration = a, b
        flash.text = nil
    elseif what == "line" then
        cast.start, cast.duration = 0, 0
    elseif what == "catch" then
        local best
        for _, it in ipairs(a) do
            if not best or (it.quality or 1) > (best.quality or 1) then best = it end
        end
        if best then
            local r, g, bl = C.QualityColor(best.quality)
            local more = #a > 1 and ("  +" .. (#a - 1) .. " more") or ""
            local count = (best.count or 1) > 1 and (best.count .. " ") or ""
            ST.Flash(count .. (best.name or "?") .. more, { r, g, bl }, { r, g, bl })
        end
    elseif what == "miss" then
        if a == "escaped" then ST.Flash("Got away", RED, RED)
        else ST.Flash("Nothing on the line yet", GREY, nil) end
    end
end)

---------------------------------------------------------------------------
-- Placing: docked over the gamepad bar (Lens), else where you put it
---------------------------------------------------------------------------
local placedKey
function ST.Place(force)
    local s = S()
    local bar = _G.ImmersedForeverGamepadBar
    local docked = s.dock and bar and bar.IsShown and bar:IsShown() and IMF.DB("bar").enabled
    local key = table.concat({ tostring(docked), s.x, s.y, s.scale, s.dockGap }, "|")
    if key == placedKey and not force then return end
    placedKey = key
    if docked then
        frame:SetScale(math.max(0.3, math.min(3, s.scale or 1)))
        frame:ClearAllPoints()
        frame:SetPoint("BOTTOM", bar, "TOP", 0, (s.dockGap or 6) / frame:GetScale())
    else
        if not s.placed then
            local uh = IMF.Number(UIParent:GetHeight()) and UIParent:GetHeight() or 800
            s.x, s.y = 0, math.floor(-uh / 2 + 190)
            s.placed = true
        end
        IMF.Place(frame, "creel")
    end
end

IMF.Movable(frame, "creel", "Creel: fishing strip", { moved = function(s) s.placed = true end })

---------------------------------------------------------------------------
-- Drawing, each frame while it shows
---------------------------------------------------------------------------
local textWait = 0
function ST.Step(elapsed, now)
    local s = S()
    local want = (C.on and s.strip and C.Usable()) or IMF.unlocked
    local goal = want and 1 or 0
    if goal > shownAlpha then shownAlpha = math.min(goal, shownAlpha + elapsed / 0.2)
    elseif goal < shownAlpha then shownAlpha = math.max(goal, shownAlpha - elapsed / 0.5) end
    frame:SetAlpha(shownAlpha)
    if shownAlpha <= 0 and not want then frame:Hide() return end
    ST.Place()

    -- (the rule: the cast's time left, else plain gold)
    if cast.duration > 0 and C.line then
        local left = 1 - (now - cast.start) / cast.duration
        rule:Draw(WATER[1], WATER[2], WATER[3], 0.95, math.max(0, math.min(1, left)))
    else
        rule:Draw(GOLD[1], GOLD[2], GOLD[3], 0.8, nil)
    end

    -- (a flash: the line under, and the diamond's glow)
    local since = now - flash.at
    if diamond.glow then
        local g = flash.glow
        if g and since < 0.9 then
            diamond.glow:SetVertexColor(g[1], g[2], g[3])
            diamond.glow:SetAlpha(0.55 * (1 - since / 0.9))
        else
            diamond.glow:SetAlpha(0)
        end
    end

    textWait = textWait - elapsed
    if textWait > 0 then return end
    textWait = 0.2
    skill:SetText(ST.SkillText())
    lure:SetText(ST.LureText())
    skill:SetShown(s.strip)
    if flash.text and since < FLASH then
        hint:SetText(flash.text)
        hint:SetTextColor(flash.color[1], flash.color[2], flash.color[3])
    else
        flash.text = nil
        hint:SetText(s.hint and ST.HintText() or "")
        hint:SetTextColor(1, 1, 1)
    end
end

frame:SetScript("OnUpdate", function(_, elapsed)
    ST.Step(elapsed, GetTime())
end)
-- (the editor can show it while fishing's off)
function ST.Show() frame:Show() end
C.Listen(function(what) if what == "mode" then ST.Place(true) end end)
IMF.OnLogin(function() ST.Place(true) end)
