-- Immersed Forever: Creel. Fishing made for the Steam Deck, quiet on a
-- small screen: nothing moves the camera and nothing flies across it.
--
-- Fishing mode starts when you cast Fishing (any bar), or from the quick
-- menu / the "Start or stop fishing" binding, which also puts your best pole
-- in your hands (Gear.lua). In it one button casts and, with the line out,
-- hooks the bobber; Y puts your best lure on; B ends it (Buttons.lua). It
-- ends too when you mount, put the pole away, die, target an enemy (your
-- weapons back, an option) or don't cast for a while. In a fight the cast
-- button puts your weapons back.
-- What it shows: a thin strip with the cast's time, your skill and lure
-- (Strip.lua), a marker over the bobber (Marker.lua), a small stringer of
-- this session's catches (Rope.lua), banners for a rare catch, a lure run
-- out and the session's summary (Lens). While fishing, the HUD pieces you
-- don't need step back (IMF.Hush), the sound can be turned for the splash,
-- and auto loot is on; your own settings come back after.
--
-- Forever gives addons no event when a fish bites: the bobber's splash is
-- the cue. Creel helps you watch it (the marker) and hear it (the sound).
-- Ideas from Improved Forever's Fishing module (MIT, markgravity), Better
-- Fishing, Fishing Mode, Fishie and Angler; no code taken from them.
local IMF = ImmersedForever

local C = IMF.Component({ key = "creel", title = "Creel", addon = "ImmersedForever_Creel",
    icon = 136245, about = "Fishing: one button, your pole, the catch.",   -- (Trade_Fishing)
    notes = "Fishing for the Deck: one button casts and hooks, pole swap, a marker over the bobber, a small stringer." })
IMF.Creel = C

IMF.RegisterDefaults({
    creel = {
        enabled = true, x = 0, y = 0, placed = false, scale = 1.0, dock = true, dockGap = 6,
        castKey = "PADRTRIGGER", poleSwap = true, weaponsBack = true,
        calm = true, calmAlpha = 0.3,
        sound = false, sfx = 1.0, music = 0, ambience = 0.1,
        autoLoot = true, idleStop = 120,
        strip = true, hint = true, marker = true, markerSize = 1.0, markerY = 2,
        rareBanner = true, lureBanner = true, summary = true,
    },
    creelrope = {
        enabled = true, x = 0, y = 0, placed = false, scale = 1.0, dock = true,
        rows = 6, names = true, linger = 8,
    },
})

local M = IMF.Module("CreelMode")
C.M = M

local function S() return IMF.DB("creel") end
local function Num(v) return IMF.Number(v) and v or nil end
local function Words(v) return type(v) == "string" and not IMF.Secret(v) and v ~= "" and v or nil end

-- A game function's answers, or nothing when it's missing or errors
function C.Call(fn, ...)
    if not fn then return nil end
    local r = { pcall(fn, ...) }
    if r[1] then return unpack(r, 2, table.maxn(r)) end
end

C.ICON = "Interface\\Icons\\Trade_Fishing"
C.FISHING = 7620
-- (every rank of Fishing, and the later clients' one spell)
C.FISHING_IDS = { [7620] = true, [7731] = true, [7732] = true, [18248] = true, [33095] = true,
    [51294] = true, [88868] = true, [131474] = true, [110410] = true }
C.KEYS = {
    { "PADRTRIGGER", "R2" }, { "PAD1", "A" }, { "PAD3", "X" },
}
C.LURE_KEY, C.STOP_KEY = "PAD4", "PAD2"

-- The character's own: what was in your hands, the settings changed, the session
function C.Char()
    local db = _G.ImmersedForeverCreelChar
    if type(db) ~= "table" then
        db = {}
        _G.ImmersedForeverCreelChar = db
    end
    if type(db.cvars) ~= "table" then db.cvars = {} end
    return db
end

---------------------------------------------------------------------------
-- Another fishing addon owns the buttons: Creel steps aside
---------------------------------------------------------------------------
local RIVALS = { "ImprovedForever_Fishing", "BetterFishing", "FishingMode" }
function C.Rival()
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded
    if not loaded then return nil end
    for _, name in ipairs(RIVALS) do
        local ok, on = pcall(loaded, name)
        if ok and on then return name end
    end
end

function C.Usable()
    return S().enabled and not C.rival
end

---------------------------------------------------------------------------
-- Listeners: the strip, the stringer and the marker hear what happens
--   "mode" (on), "cast" (start, duration), "line" (false: the cast ended),
--   "catch" (items), "miss" (kind: "escaped" | "early"), "lure", "session"
---------------------------------------------------------------------------
local listeners = {}
function C.Listen(fn) listeners[#listeners + 1] = fn end
function C.Tell(what, ...)
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, what, ...)
        if not ok and IMF.LogError then IMF.LogError("Creel " .. tostring(what), err) end
    end
end

---------------------------------------------------------------------------
-- Fishing itself
---------------------------------------------------------------------------
function C.FishingName()
    local name = C_Spell and C_Spell.GetSpellName and C.Call(C_Spell.GetSpellName, C.FISHING)
    if not Words(name) and GetSpellInfo then name = C.Call(GetSpellInfo, C.FISHING) end
    return Words(name) or "Fishing"
end

function C.IsFishing(spellID, name)
    if Num(spellID) and C.FISHING_IDS[spellID] then return true end
    name = Words(name)
    return name ~= nil and name == C.FishingName()
end

-- Your fishing skill: rank, most, the bonus on top (a lure, a pole), or nil
function C.Skill()
    local want = C.FishingName():lower()
    if GetProfessions and GetProfessionInfo then
        local list = { pcall(GetProfessions) }
        for i = 2, #list do
            if list[i] then
                local ok, name, _, rank, most, _, _, line, bonus = pcall(GetProfessionInfo, list[i])
                if ok and (line == 356 or (Words(name) and name:lower() == want)) and Num(rank) then
                    return rank, Num(most) or rank, Num(bonus) or 0
                end
            end
        end
    end
    if GetNumSkillLines and GetSkillLineInfo then
        local ok, n = pcall(GetNumSkillLines)
        for i = 1, (ok and Num(n)) or 0 do
            local okL, name, header, _, rank, _, bonus, most = pcall(GetSkillLineInfo, i)
            if okL and not header and Words(name) and name:lower() == want and Num(rank) then
                return rank, Num(most) or rank, Num(bonus) or 0
            end
        end
    end
end

-- The lure on your pole: seconds left, or nil
function C.LureLeft()
    if not GetWeaponEnchantInfo then return nil end
    local ok, has, ms = pcall(GetWeaponEnchantInfo)
    if ok and has == true and Num(ms) then return ms / 1000 end
end

---------------------------------------------------------------------------
-- The session: from fishing mode begun to it ended (resumed when begun
-- again within RESUME seconds), what it caught
---------------------------------------------------------------------------
local RESUME = 300
function C.Session() return C.Char().session end

local function NewSession()
    local db = C.Char()
    local old = db.session
    if old and old.ended and (time() - old.ended) <= RESUME then
        old.ended = nil
        return old
    end
    db.session = { start = time(), casts = 0, catches = 0, misses = 0, items = {}, order = {} }
    return db.session
end

-- A catch: the loot window's items, while you fish. items = { { id, name,
-- icon, quality, count } }; each added to the session (marked new when
-- first this session)
function C.Caught(items)
    local s = C.Session()
    if not s or #items == 0 then return end
    s.catches = s.catches + 1
    for _, it in ipairs(items) do
        local key = it.id or it.name
        local have = s.items[key]
        if not have then
            have = { id = it.id, name = it.name, icon = it.icon, quality = it.quality or 1, count = 0 }
            s.items[key] = have
            table.insert(s.order, 1, key)
            it.new = true
        else
            -- (newest at the top of the stringer)
            for i, k in ipairs(s.order) do if k == key then table.remove(s.order, i) break end end
            table.insert(s.order, 1, key)
        end
        have.count = have.count + (it.count or 1)
    end
    C.Tell("catch", items)
    -- (a rare one, or better: a banner)
    local best
    for _, it in ipairs(items) do
        if (it.quality or 1) >= 3 and (not best or it.quality > best.quality) then best = it end
    end
    if best and S().rareBanner and IMF.Banners then
        local r, g, b = C.QualityColor(best.quality)
        IMF.Banners.Show({ key = "creel:rare", title = best.name or "?", titleColor = { r, g, b },
            sub = best.new and "Rare catch, a first this session" or "Rare catch", icon = best.icon or C.ICON,
            ruleColor = { r, g, b } })
    end
end

function C.QualityColor(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if type(c) == "table" and Num(c.r) then return c.r, c.g, c.b end
    local fallback = { [0] = { 0.62, 0.62, 0.62 }, { 1, 1, 1 }, { 0.12, 1, 0 }, { 0, 0.44, 0.87 },
        { 0.64, 0.21, 0.93 }, { 1, 0.5, 0 } }
    local f = fallback[q or 1] or fallback[1]
    return f[1], f[2], f[3]
end

-- (the loot window's items, read once a loot)
local looted = false
function C.ReadLoot()
    if looted then return end
    if IsFishingLoot and not IMF.Flag(IsFishingLoot) then return end
    local n = GetNumLootItems and C.Call(GetNumLootItems) or 0
    local items = {}
    for i = 1, Num(n) or 0 do
        local ok, icon, name, count, _, quality = pcall(GetLootSlotInfo, i)
        local link = GetLootSlotLink and C.Call(GetLootSlotLink, i)
        local id = Words(link) and tonumber(link:match("item:(%d+)"))
        if ok and (id or Words(name)) then
            items[#items + 1] = { id = id, name = Words(name), icon = icon, quality = Num(quality) or 1,
                count = Num(count) or 1, link = Words(link) }
        end
    end
    if #items == 0 then return end
    looted = true
    C.Caught(items)
end

---------------------------------------------------------------------------
-- The game's settings changed while fishing, and given back
---------------------------------------------------------------------------
local function GetC(name)
    local get = C_CVar and C_CVar.GetCVar or _G.GetCVar
    if not get then return nil end
    local ok, v = pcall(get, name)
    return ok and type(v) == "string" and v or nil
end
local function SetC(name, v)
    local set = C_CVar and C_CVar.SetCVar or _G.SetCVar
    if set then pcall(set, name, tostring(v)) end
end

-- What fishing changes: name -> the value while fishing (nil: left alone)
function C.Wanted()
    local s = S()
    local want = {}
    if s.autoLoot then want.autoLootDefault = "1" end
    if s.sound then
        want.Sound_SFXVolume = ("%.2f"):format(s.sfx or 1)
        want.Sound_MusicVolume = ("%.2f"):format(s.music or 0)
        want.Sound_AmbienceVolume = ("%.2f"):format(s.ambience or 0.1)
    end
    return want
end

function C.TakeSettings()
    local kept = C.Char().cvars
    for name, v in pairs(C.Wanted()) do
        local now = GetC(name)
        if now ~= nil then
            if kept[name] == nil then kept[name] = now end
            if now ~= v then SetC(name, v) end
        end
    end
end

function C.GiveSettings()
    local kept = C.Char().cvars
    for name, v in pairs(kept) do SetC(name, v) end
    wipe(kept)
end

---------------------------------------------------------------------------
-- The mode
---------------------------------------------------------------------------
C.on, C.line = false, false
C.lastCast = 0

local function Calm()
    IMF.Hush("creel", (C.on and S().calm) and math.max(0, math.min(1, S().calmAlpha or 0.3)) or nil)
end
C.Calm = Calm

-- Begin (out of a fight). swap: put the best pole in your hands first
function C.Start(swap)
    if not C.Usable() then
        if C.rival then IMF.Print("Creel: " .. C.rival .. " runs fishing; Creel steps aside.") end
        return false
    end
    if IMF.InCombat() then return false end
    if swap and S().poleSwap and C.Gear and not C.Gear.PoleInHand() then
        if not C.Gear.EquipPole() then
            IMF.Print("Creel: no fishing pole in your bags.")
            return false
        end
    end
    if C.on then return true end
    C.on = true
    C.Char().on = true
    C.lastCast = GetTime()
    NewSession()
    C.TakeSettings()
    Calm()
    if C.Buttons then C.Buttons.Update() end
    C.Tell("mode", true)
    return true
end

-- End. why: "stop" (B, the binding), "mount", "pole", "idle", "enemy",
-- "dead", "fight", "off"
function C.Stop(why)
    if not C.on then return end
    if IMF.InCombat() then
        -- (the buttons can't change in a fight: they put your weapons back;
        -- the rest ends once it's over)
        C.stopAfterFight = why or "fight"
        return
    end
    C.on, C.line = false, false
    C.Char().on = nil
    C.stopAfterFight = nil
    C.GiveSettings()
    Calm()
    if C.Buttons then C.Buttons.Update() end
    if why == "pole" then
        -- (you took the pole off yourself: what you hold now is yours)
        C.Char().hands = nil
    elseif C.Gear then
        C.Gear.Restore()
    end
    local s = C.Session()
    if s then s.ended = time() end
    C.Tell("line", false)
    C.Tell("mode", false, why)
    if s and s.casts > 0 and S().summary and IMF.Banners and why ~= "enemy" and why ~= "dead" then
        local mins = math.max(1, math.floor((time() - s.start) / 60 + 0.5))
        local perHour = math.floor(s.catches * 60 / math.max(1, (time() - s.start) / 60) + 0.5)
        IMF.Banners.Show({ key = "creel:summary", minor = true, title = "Done fishing",
            sub = ("%d caught in %d casts, %d min"):format(s.catches, s.casts, mins),
            extra = s.catches > 0 and (perHour .. " an hour") or nil, icon = C.ICON })
    end
end

function C.Toggle()
    if C.on then C.Stop("stop") else C.Start(true) end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local ESCAPED = { "ERR_FISH_ESCAPED", "FISH_ESCAPED" }
local EARLY = { "ERR_FISH_NOT_HOOKED", "FISH_NOT_HOOKED" }
local function Is(msg, names)
    if not Words(msg) then return false end
    for _, n in ipairs(names) do
        if Words(_G[n]) and msg == _G[n] then return true end
    end
    return false
end
C.IsMiss = function(msg)
    if Is(msg, ESCAPED) then return "escaped" end
    if Is(msg, EARLY) then return "early" end
end

local lureWarned
local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_CHANNEL_STOP", "LOOT_READY", "LOOT_OPENED", "LOOT_CLOSED", "UI_ERROR_MESSAGE",
    "UI_INFO_MESSAGE", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED",
    "PLAYER_DEAD", "PLAYER_MOUNT_DISPLAY_CHANGED", "UNIT_INVENTORY_CHANGED" }) do
    events:RegisterEvent(e)
end
local guard = IMF.Guard("Creel")

function C.OnEvent(event, a1, a2, a3)
    if event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        C.rival = C.Rival()
        -- (a /reload or a crash while fishing: your settings back)
        if not C.on and next(C.Char().cvars) then C.GiveSettings() end
        if not C.on and C.Char().on then C.Char().on = nil end
        return
    end
    if not C.Usable() then return end
    if event == "UNIT_SPELLCAST_CHANNEL_START" then
        if a1 ~= "player" or not C.IsFishing(a3, UnitChannelInfo and C.Call(UnitChannelInfo, "player")) then return end
        if not C.on and not C.Start(false) then return end
        local s = C.Session()
        if s then s.casts = s.casts + 1 end
        C.line, C.lastCast, looted = true, GetTime(), false
        local duration = 20
        if UnitChannelInfo then
            local ok, _, _, _, startMs, endMs = pcall(UnitChannelInfo, "player")
            if ok and Num(startMs) and Num(endMs) and endMs > startMs then duration = (endMs - startMs) / 1000 end
        end
        if C.Buttons then C.Buttons.Update() end
        C.Tell("cast", GetTime(), duration)
    elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        if a1 ~= "player" or not C.line then return end
        C.line = false
        C.lastCast = GetTime()
        if C.Buttons then C.Buttons.Update() end
        C.Tell("line", false)
    elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
        if C.on then C.ReadLoot() end
    elseif event == "LOOT_CLOSED" then
        looted = false
    elseif event == "UI_ERROR_MESSAGE" or event == "UI_INFO_MESSAGE" then
        local kind = C.on and (C.IsMiss(a2) or C.IsMiss(a1))
        if kind then
            local s = C.Session()
            if s and kind == "escaped" then s.misses = s.misses + 1 end
            C.Tell("miss", kind)
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        C.Tell("fight", true)
    elseif event == "PLAYER_REGEN_ENABLED" then
        C.Tell("fight", false)
        if C.stopAfterFight then C.Stop(C.stopAfterFight)
        elseif C.on and S().weaponsBack then C.Stop("fight") end
        if C.Gear then C.Gear.AfterFight() end
    elseif event == "PLAYER_TARGET_CHANGED" then
        if C.on and S().weaponsBack and not IMF.InCombat() and IMF.Flag(UnitCanAttack, "player", "target")
            and not IMF.Flag(UnitIsDead, "target") then
            C.Stop("enemy")
        end
    elseif event == "PLAYER_DEAD" then
        C.Stop("dead")
    elseif event == "PLAYER_MOUNT_DISPLAY_CHANGED" then
        if C.on and IMF.Flag(IsMounted) then C.Stop("mount") end
    elseif event == "UNIT_INVENTORY_CHANGED" then
        if a1 == "player" then C.Tell("lure") end
    end
end
events:SetScript("OnEvent", function(_, event, ...)
    local args = { ... }
    guard(function() C.OnEvent(event, unpack(args)) end)
end)

-- A few times a second: the pole still in hand, idle too long, the lure
local wait = 0
function C.Tick(now)
    if not C.on then return end
    local s = S()
    if C.Gear and not C.Gear.PoleInHand() and not C.Gear.Busy() and not IMF.InCombat() then
        C.Stop("pole")
        return
    end
    if not C.line and (s.idleStop or 0) > 0 and now - C.lastCast > s.idleStop then
        C.Stop("idle")
        return
    end
    local left = C.LureLeft()
    if left then
        lureWarned = false
    elseif lureWarned == false then
        lureWarned = true
        if s.lureBanner and IMF.Banners and not IMF.InCombat() then
            local best = C.Gear and C.Gear.BestLure()
            IMF.Banners.Show({ key = "creel:lure", minor = true, title = "Lure ran out",
                sub = best and ("Y puts on " .. (C.Gear.ItemName(best) or "your best lure")) or "No lure left in your bags",
                icon = C.ICON })
        end
        C.Tell("lure")
    end
end
events:SetScript("OnUpdate", function(_, elapsed)
    wait = wait - elapsed
    if wait > 0 then return end
    wait = 0.25
    guard(C.Tick, GetTime())
end)

function M.Apply()
    C.rival = C.Rival()
    if not C.Usable() and C.on then C.Stop("off") end
    if C.on then
        C.GiveSettings()
        C.TakeSettings()
    end
    Calm()
    if C.Buttons then C.Buttons.Update() end
end

---------------------------------------------------------------------------
-- /imf fish [probe | stop], the quick menu, the report
---------------------------------------------------------------------------
local function Lookup(path)
    local v = _G
    for part in path:gmatch("[^%.]+") do
        if type(v) ~= "table" then return nil end
        v = v[part]
    end
    return v
end
local PROBE_API = { "EquipItemByName", "C_Item.EquipItemByName", "GetWeaponEnchantInfo", "IsFishingLoot",
    "GetLootSlotInfo", "UnitChannelInfo", "C_NamePlate.GetNamePlateForUnit", "UnitIsGameObject",
    "GetProfessions", "GetSkillLineInfo", "RegisterStateDriver", "C_GamePad.SetVibration" }

function C.Probe(say)
    say = say or IMF.Print
    local have, missing = {}, {}
    for _, name in ipairs(PROBE_API) do
        if Lookup(name) ~= nil then have[#have + 1] = name else missing[#missing + 1] = name end
    end
    say("Creel probe. API: " .. table.concat(have, ", "))
    if #missing > 0 then say("No API: " .. table.concat(missing, ", ")) end
    local rank, most, bonus = C.Skill()
    say(("Fishing %s / %s +%s, pole in hand %s, best pole %s, best lure %s, lure left %s"):format(
        tostring(rank), tostring(most), tostring(bonus), tostring(C.Gear and C.Gear.PoleInHand()),
        tostring(C.Gear and C.Gear.BestPole()), tostring(C.Gear and C.Gear.BestLure()), tostring(C.LureLeft())))
    local key = GetBindingKey and C.Call(GetBindingKey, "INTERACTTARGET")
    say(("Interact binding: %s. Miss lines: %s / %s"):format(tostring(key), tostring(Words(_G.ERR_FISH_ESCAPED)),
        tostring(Words(_G.ERR_FISH_NOT_HOOKED))))
    for _, cv in ipairs({ "autoLootDefault", "Sound_SFXVolume", "Sound_MusicVolume", "Sound_AmbienceVolume",
        "SoftTargetInteract", "SoftTargetIconGameObject" }) do
        say(cv .. " = " .. tostring(GetC(cv)))
    end
    local seen = C.Marker and C.Marker.seen or {}
    say(("Last cast: bobber's plate seen %s, its name %s, channel time %s, rival %s, on %s"):format(
        tostring(seen.plate), tostring(seen.name), tostring(seen.duration), tostring(C.rival), tostring(C.on)))
end

if IMF.ReportPart then IMF.ReportPart("Creel probe", function(say) C.Probe(say) end) end

if IMF.QuickAction then
    IMF.QuickAction({ key = "fishing", order = 40, label = "Fishing", close = true,
        shown = function() return S().enabled and not C.rival end,
        state = function() return C.on and "Stop" or "Start" end,
        run = function() C_Timer.After(0, C.Toggle) end })
end

IMF.Command({ "fish", "creel" }, function(rest)
    local word = (rest or ""):match("^(%S*)")
    if word == "probe" then C.Probe()
    elseif word == "stop" then C.Stop("stop")
    elseif word == "start" then C.Start(true)
    else C.Toggle() end
end, "/imf fish [start | stop | probe] - fishing mode on or off (your pole swapped in); probe: what the game has for fishing")

BINDING_HEADER_IMMERSEDFOREVER_CREEL = "Immersed Forever: Creel"
BINDING_NAME_IMMERSEDFOREVER_CREEL_TOGGLE = "Start or stop fishing"
