-- The spell tracker: the game's Cooldown Manager in our look, and alerts.
-- What it shows is what you set in the Cooldown Manager's own settings (its
-- four lists, their order, which spells): read from its frames, which keep
-- running at alpha 0 behind ours, never touched.
--   * Essential cooldowns: a row of diamonds, the time left sweeping round
--     each, its seconds on it, charges in its corner; grey and dim as the
--     game greys and tints its own (not usable, out of range)
--   * Utility cooldowns: a smaller row over them
--   * Tracked buffs: diamonds while the buff is on you, its time sweeping
--   * Tracked bars: bars in the timer bars' look, the buff's name and time
-- Docked over the gamepad bar by default (between its bumper plates), or
-- anywhere (Edit layout).
-- The bar can be hidden (showBar), the game's with it; the alerts go on.
-- Alerts, as cards right of your character (in the notices' look):
--   * a cooldown ready again (Essential, and Utility if you like), for one
--     long enough to matter
--   * a tracked buff worn off
--   * or, picked instead of "ready": a card from the cast with the time
--     running down until it's ready (Improved Forever's "until")
-- In a fight the game keeps cooldown and aura times secret from addons: the
-- sweeps then come from the game's duration objects (made for that), the
-- alerts from those objects running out, the numbers left out where only a
-- secret has them. The Cooldown Manager's own sound alerts keep playing.
-- The alerts' idea is Improved Forever: Immersion's SpellTracker's (MIT).
local IMF = ImmersedForever
local Try, Secret = IMF.Try, IMF.Secret

local TR = IMF.Module("Tracker")

local ROOT2 = math.sqrt(2)
local STEP = 0.1
local READY_C, GONE_C, UNTIL_C = { 0.4, 1, 0.45 }, { 1, 0.45, 0.3 }, { 1, 0.82, 0.45 }
local GREY = { 0.78, 0.78, 0.78 }

local VIEWERS = {
    essential = "EssentialCooldownViewer", utility = "UtilityCooldownViewer",
    buffs = "BuffIconCooldownViewer", bars = "BuffBarCooldownViewer",
}

local holder = CreateFrame("Frame", "ImmersedForeverTracker", UIParent)
holder:SetSize(300, 60)
holder:SetFrameStrata("LOW")
holder:EnableMouse(false)
IMF.Movable(holder, "tracker", "Spell tracker")
IMF.Hushable(holder)   -- (steps back while Creel fishes)

-- (a method of a frame or of the game's objects, called safely: nil if it
-- isn't there or fails)
local function Call(obj, method, ...)
    local t = type(obj)
    if t ~= "table" and t ~= "userdata" then return nil end
    local okF, fn = pcall(function() return obj[method] end)
    if not okF or type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, obj, ...)
    if ok then return a, b, c end
end

---------------------------------------------------------------------------
-- Reading the Cooldown Manager: a list's shown items, in its order
---------------------------------------------------------------------------
local function Items(which)
    local v = _G[VIEWERS[which]]
    if not v then return {}, nil end
    local frames = Call(v, "GetItemFrames")
    local list = {}
    if type(frames) == "table" then
        for _, f in ipairs(frames) do
            if type(f) == "table" and Call(f, "IsShown") then list[#list + 1] = f end
        end
    end
    table.sort(list, function(a, b) return (tonumber(a.layoutIndex) or 0) < (tonumber(b.layoutIndex) or 0) end)
    return list, v
end

local function SpellOf(item)
    local id = Call(item, "GetSpellID")
    if type(id) == "number" and not Secret(id) then return id end
end

local function TextureOf(item)
    local t = Call(item, "GetSpellTexture")
    if t == nil and type(item.Icon) == "table" then
        t = Call(item.Icon, "GetTexture") or (type(item.Icon.Icon) == "table" and Call(item.Icon.Icon, "GetTexture"))
    end
    return t
end

local function NameOf(spellID)
    if not spellID then return nil end
    local name
    if C_Spell and C_Spell.GetSpellName then
        local ok, n = pcall(C_Spell.GetSpellName, spellID)
        name = ok and n or nil
    end
    if type(name) == "string" and not Secret(name) then return name end
end

-- (a spell's cooldown, or its recharge, as the game's duration object)
local function CooldownObject(spellID, charges)
    if not (spellID and C_Spell) then return nil end
    local fn = charges and C_Spell.GetSpellChargeDuration or C_Spell.GetSpellCooldownDuration
    if type(fn) ~= "function" then return nil end
    local ok, d = pcall(fn, spellID, true)
    if ok and (type(d) == "table" or type(d) == "userdata") then return d end
end

local function AuraObject(item)
    local id = item.auraInstanceID
    if type(id) ~= "number" or Secret(id) or not (C_UnitAuras and C_UnitAuras.GetAuraDuration) then return nil end
    local unit = Call(item, "GetAuraDataUnit") or "player"
    local ok, d = pcall(C_UnitAuras.GetAuraDuration, unit, id)
    if ok and d then return d end
end

---------------------------------------------------------------------------
-- Our tiles: a diamond, a sweep, a count
---------------------------------------------------------------------------
local tiles = { essential = {}, utility = {}, buffs = {} }
local function Tile(which, i)
    local t = tiles[which][i]
    if t then return t end
    t = IMF.BannerDiamond(holder, 30)
    t.cd = CreateFrame("Cooldown", nil, t, "CooldownFrameTemplate")
    t.cd:SetPoint("CENTER")
    pcall(t.cd.SetSwipeTexture, t.cd, IMF.DIAMOND)
    pcall(t.cd.SetDrawEdge, t.cd, false)
    pcall(t.cd.SetDrawBling, t.cd, false)
    pcall(t.cd.SetSwipeColor, t.cd, 0, 0, 0, 0.7)
    pcall(t.cd.SetHideCountdownNumbers, t.cd, false)
    t.cd:SetFrameLevel(t:GetFrameLevel() + 2)
    t.count = IMF.Text(t, IMF.FONT_PLAIN, 11, "OUTLINE")
    t.count:SetPoint("CENTER", t, "BOTTOM", 0, 4)
    t.count:SetDrawLayer("OVERLAY", 7)
    tiles[which][i] = t
    return t
end

local function SizeTile(t, size)
    if t.shownSize == size then return end
    t.shownSize = size
    t:Resize(size)
    t.cd:SetSize(size, size)
    IMF.SetFont(t.count, IMF.FONT_PLAIN, math.max(9, math.floor(size * 0.36)), "OUTLINE")
end

-- (copy the game's tint and grey: they say "not usable" / "out of range")
local function MirrorTint(t, item)
    local icon = item.Icon
    if type(icon) == "table" and type(icon.Icon) == "table" then icon = icon.Icon end
    if type(icon) ~= "table" then return end
    local d = Call(icon, "GetDesaturation")
    if d ~= nil then Try(t.icon.SetDesaturation, t.icon, d) end
    local r, g, b = Call(icon, "GetVertexColor")
    if r ~= nil then Try(t.icon.SetVertexColor, t.icon, r, g, b) end
end

local function Fill(t, item, which)
    local tex = TextureOf(item)
    if tex ~= nil then
        Try(t.icon.SetTexture, t.icon, tex)
        t.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    end
    MirrorTint(t, item)
    local d
    if which == "buffs" then
        d = AuraObject(item)
        pcall(t.cd.SetReverse, t.cd, true)
    else
        local info = item.cooldownInfo or Call(item, "GetCooldownInfo")
        local charges = type(info) == "table" and info.charges == true
        d = CooldownObject(SpellOf(item), charges)
        pcall(t.cd.SetReverse, t.cd, false)
    end
    if d and t.cd.SetCooldownFromDurationObject then
        if not pcall(t.cd.SetCooldownFromDurationObject, t.cd, d, true) then t.cd:Clear() end
    else
        t.cd:Clear()
    end
    -- (charges, or a buff's stacks: the game's own text, as it is)
    local fs = which == "buffs" and type(item.Applications) == "table" and item.Applications.Applications
        or (type(item.ChargeCount) == "table" and item.ChargeCount.Current)
    local text = type(fs) == "table" and Call(fs, "GetText") or nil
    if text == nil or not Try(t.count.SetText, t.count, text) then t.count:SetText("") end
end

---------------------------------------------------------------------------
-- Bars: the tracked bars, in the timer bars' look
---------------------------------------------------------------------------
local bars = {}
local function Bar(i)
    local b = bars[i]
    if b then return b end
    b = CreateFrame("Frame", nil, holder)
    b:SetSize(200, 26)
    b.sb = CreateFrame("StatusBar", nil, b)
    b.sb:SetStatusBarTexture(IMF.WHITE)
    b.sb:SetStatusBarColor(1, 0.82, 0.45)
    b.track = b.sb:CreateTexture(nil, "BACKGROUND")
    b.track:SetAllPoints()
    b.track:SetColorTexture(0.05, 0.05, 0.07, 0.75)
    b.diamond = IMF.BannerDiamond(b, 24)
    b.diamond:SetPoint("LEFT", b, "LEFT", 0, 0)
    b.sb:SetPoint("LEFT", b.diamond, "RIGHT", -6, -4)
    b.sb:SetPoint("RIGHT", b, "RIGHT", 0, -4)
    b.sb:SetHeight(4)
    b.diamond:SetFrameLevel(b.sb:GetFrameLevel() + 3)
    b.name = IMF.Text(b, IMF.FONT_PLAIN, 11, "OUTLINE")
    b.name:SetPoint("BOTTOMLEFT", b.sb, "TOPLEFT", 6, 2)
    b.time = IMF.Text(b, IMF.FONT_PLAIN, 11, "OUTLINE")
    b.time:SetPoint("BOTTOMRIGHT", b.sb, "TOPRIGHT", 0, 2)
    b.time:SetTextColor(1, 1, 1)
    b.name:SetTextColor(1, 0.82, 0.45)
    bars[i] = b
    return b
end

local function FillBar(b, item)
    local tex = TextureOf(item)
    if tex ~= nil then
        Try(b.diamond.icon.SetTexture, b.diamond.icon, tex)
        b.diamond.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    end
    local src = item.Bar
    if type(src) == "table" then
        local lo, hi = Call(src, "GetMinMaxValues")
        local v = Call(src, "GetValue")
        if lo ~= nil and hi ~= nil then Try(b.sb.SetMinMaxValues, b.sb, lo, hi) end
        if v ~= nil then Try(b.sb.SetValue, b.sb, v) end
        local r, g, bl = Call(src, "GetStatusBarColor")
        if r ~= nil then Try(b.sb.SetStatusBarColor, b.sb, r, g, bl) end
        local n = type(src.Name) == "table" and Call(src.Name, "GetText")
        if not (n ~= nil and Try(b.name.SetText, b.name, n)) then b.name:SetText("") end
        local t = type(src.Duration) == "table" and Call(src.Duration, "GetText")
        if not (t ~= nil and Try(b.time.SetText, b.time, t)) then b.time:SetText("") end
    end
end

---------------------------------------------------------------------------
-- Alerts, right of your character
---------------------------------------------------------------------------
local alerts = IMF.CardStack.New("ImmersedForeverAlerts", "tracker", "right", 3, "alerts")
TR.alerts = alerts
IMF.Movable(alerts.anchor, "alerts", "Spell alerts")

-- (they were kept as tracker.alertX / alertY: moved once to their own place)
IMF.OnLogin(function()
    local t, a = IMF.DB("tracker"), IMF.DB("alerts")
    if not (t and a) or a.fromTracker then return end
    a.fromTracker = true
    if IMF.Number(t.alertX) and IMF.Number(t.alertY) and (t.alertX ~= 260 or t.alertY ~= 60) then
        a.x, a.y = t.alertX, t.alertY
    end
end)

local function Clock(sec)
    sec = math.max(0, math.ceil(sec))
    if sec < 60 then return sec .. "s" end
    return ("%dm %02ds"):format(math.floor(sec / 60), sec % 60)
end

local function Alert(key, spellID, texture, title, line, color, hold, live)
    local s = IMF.DB("tracker")
    alerts:Push({ key = key, sig = key .. (line or ""), tint = color, live = live,
        portrait = function(tex)
            if texture ~= nil and Try(tex.SetTexture, tex, texture) then tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            else IMF.Card.Icon(tex, nil) end
        end,
        lines = { { lt = title or "?", lr = color[1], lg = color[2], lb = color[3] },
            { lt = line or "", lr = GREY[1], lg = GREY[2], lb = GREY[3] } } }, hold or s.alertHold)
end

-- Watches: each tracked spell's cooldown on a hidden sweep of ours, fed the
-- game's duration object (it runs in a fight too); when that sweep ends,
-- the game says so (OnCooldownDone), and if you cast the spell long enough
-- ago, it's ready: an alert. Nothing compared with a secret.
local watchHost = CreateFrame("Frame", nil, UIParent)
watchHost:SetSize(1, 1)
watchHost:SetPoint("TOPLEFT")
watchHost:SetAlpha(0)
local watches = {}   -- spellID -> { cd, name, tex, castAt, total }
local castAt = {}

local function Watch(spellID, item, which)
    local w = watches[spellID]
    if not w then
        w = { name = NameOf(spellID), tex = TextureOf(item) }
        w.cd = CreateFrame("Cooldown", nil, watchHost, "CooldownFrameTemplate")
        w.cd:SetSize(1, 1)
        w.cd:SetPoint("CENTER")
        w.cd:SetScript("OnCooldownDone", function()
            local s = IMF.DB("tracker")
            local at = castAt[spellID]
            if not at then return end
            castAt[spellID] = nil
            if (GetTime() - at) >= (s.alertMin or 8) and (s.alertStyle == "ready" or s.alertStyle == "until") then
                Alert("cd:" .. spellID, spellID, w.tex, w.name, "Ready", READY_C)
            end
        end)
        watches[spellID] = w
    end
    w.which = which
    local info = item.cooldownInfo or Call(item, "GetCooldownInfo")
    local d = CooldownObject(spellID, type(info) == "table" and info.charges == true)
    if d and w.cd.SetCooldownFromDurationObject then pcall(w.cd.SetCooldownFromDurationObject, w.cd, d, true) end
end

-- (a cast of a tracked spell: when it was; "until" shows its card at once)
local function OnCast(spellID)
    local w = watches[spellID]
    if not w then return end
    local s = IMF.DB("tracker")
    castAt[spellID] = GetTime()
    if s.alertStyle ~= "until" then return end
    local total
    if C_Spell and C_Spell.GetSpellCooldown then
        local ok, info = pcall(C_Spell.GetSpellCooldown, spellID)
        local d = ok and type(info) == "table" and info.duration
        if type(d) == "number" and not Secret(d) and d > 1.6 then total = d end
    end
    if total and total < (s.alertMin or 8) then return end
    local started = GetTime()
    Alert("cd:" .. spellID, spellID, w.tex, w.name, total and Clock(total) or "Cooling down", UNTIL_C,
        (total or 30) + 1, function(c)
            if not total then return c end
            c.lines[2].lt = Clock(math.max(0, total - (GetTime() - started)))
            c.sig = c.key .. c.lines[2].lt
            return c
        end)
end
local castEvents = CreateFrame("Frame")
castEvents:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
castEvents:SetScript("OnEvent", function(_, _, _, _, spellID)
    if type(spellID) == "number" and not Secret(spellID) then pcall(OnCast, spellID) end
end)

-- Tracked buffs: one seen, then gone (while the list itself still shows)
local buffSeen = {}
local function BuffsLook(items, viewer)
    local s = IMF.DB("tracker")
    local now = {}
    local listShown = viewer and Call(viewer, "IsShown")
    for _, item in ipairs(items) do
        local id = SpellOf(item)
        if id then now[id] = { name = NameOf(id), tex = TextureOf(item) } end
    end
    if listShown and s.alertBuffs then
        for id, was in pairs(buffSeen) do
            if not now[id] then Alert("buff:" .. id, id, was.tex, was.name, "Worn off", GONE_C) end
        end
    end
    if listShown then buffSeen = now end
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
local function Row(which, items, size, y, s)
    local step = size * 1.5    -- (the turned border reaches ~1.4 of the diamond)
    local n = #items
    for i, item in ipairs(items) do
        local t = Tile(which, i)
        SizeTile(t, size)
        t:ClearAllPoints()
        t:SetPoint("CENTER", holder, "BOTTOM", (i - (n + 1) / 2) * step, y + size / 2)
        Fill(t, item, which)
        t:Show()
    end
    for i = n + 1, #tiles[which] do tiles[which][i]:Hide() end
    return n > 0 and (size * 1.4 + (s.rowGap or 6)) or 0, n * step
end

local function Refresh()
    local s = IMF.DB("tracker")
    local y, width = 0, 120
    local function Use(which, size)
        local items, viewer = Items(which)
        if which == "buffs" then BuffsLook(items, viewer) end
        if (which == "essential" and s.alertEssential) or (which == "utility" and s.alertUtility) then
            for _, item in ipairs(items) do
                local id = SpellOf(item)
                if id then Watch(id, item, which) end
            end
        end
        if not (s.showBar and s[which]) then
            for _, t in ipairs(tiles[which] or {}) do t:Hide() end
            return
        end
        local h, w = Row(which, items, size, y, s)
        y = y + h
        width = math.max(width, w)
    end
    Use("essential", s.size)
    Use("utility", math.floor(s.size * 0.75))
    Use("buffs", math.floor(s.size * 0.75))
    -- bars, over the rows
    local items = s.showBar and s.bars and select(1, Items("bars")) or {}
    for i, item in ipairs(items) do
        local b = Bar(i)
        b:SetWidth(s.barWidth or 200)
        b:ClearAllPoints()
        b:SetPoint("BOTTOM", holder, "BOTTOM", 0, y + (i - 1) * 30)
        FillBar(b, item)
        b:Show()
    end
    for i = #items + 1, #bars do bars[i]:Hide() end
    y = y + #items * 30
    holder:SetSize(math.max(width, s.barWidth or 200), math.max(20, y))
end

-- (an error is said once and the tracker keeps going, never frozen)
local told = false
local function Safe(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok and not told then
        told = true
        IMF.Print("The spell tracker hit an error (it carries on): " .. tostring(err))
    end
end
local since = STEP
holder:SetScript("OnUpdate", function(_, elapsed)
    Safe(alerts.Update, alerts, elapsed)
    since = since + elapsed
    if since < STEP then return end
    since = 0
    if not IMF.DB("tracker").enabled then return end
    Safe(Refresh)
end)

---------------------------------------------------------------------------
-- Settings applied
---------------------------------------------------------------------------
local function Place(s)
    holder:ClearAllPoints()
    local bar = _G.ImmersedForeverGamepadBar
    if s.dock and bar and IMF.DB("bar").enabled then
        local extra = (IMF.GamepadBar and IMF.GamepadBar.previewHeight) or 0
        holder:SetPoint("BOTTOM", bar, "TOP", 0, (s.dockGap or 26) + extra)
        holder:SetScale(s.scale or 1)
    else
        IMF.Place(holder, "tracker")
    end
    IMF.Place(alerts.anchor, "alerts")
end
TR.Place = function() Place(IMF.DB("tracker")) end

local lastX, lastY
function TR.Apply()
    local s = IMF.DB("tracker")
    -- (its place changed in the settings while docked: it leaves the dock to go there)
    if s.dock and lastX ~= nil and (s.x ~= lastX or s.y ~= lastY) then s.dock = false end
    lastX, lastY = s.x, s.y
    Place(s)
    local on = s.enabled and true or false
    holder:SetShown(on)
    -- (the bar switched off: no cooldown bar at all, so the game's doesn't
    -- come back in its place, whether the tracker is on or not)
    local fade = not s.showBar or (on and s.hideGame) or false
    for _, n in pairs(VIEWERS) do
        local f = _G[n]
        if f then IMF.FadeFor(f, "tracker", fade) end
    end
    if not on then alerts:Clear() end
    since = STEP
end

-- /imf tracker: an alert of each kind, and whether the Cooldown Manager is on
function TR.Demo()
    Alert("demo-ready", nil, "Interface\\Icons\\Ability_Warrior_Charge", "Charge", "Ready", READY_C)
    Alert("demo-gone", nil, "Interface\\Icons\\Spell_Nature_LightningShield", "Lightning Shield", "Worn off", GONE_C)
    local cvar = GetCVar and GetCVar("cooldownViewerEnabled")
    if cvar == "0" then
        IMF.Print("the game's Cooldown Manager is off, so the tracker has nothing to show: turn it on in the "
            .. "game's options (Advanced: Cooldown Manager), and pick its spells in its settings.")
    end
end
