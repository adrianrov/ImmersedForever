-- Food and elixirs: a banner as your Well Fed, an elixir or a flask is about
-- to run out (a minute ahead, a setting) and again when it has. In the
-- banners' look and queue (Banners.lua).
-- Auras are read only out of combat (in a fight Forever keeps them secret
-- from addons): what's on you is noted then, with when it ends, and the
-- clock alone says it in a fight. Taken off early (cancelled, dispelled) or
-- lost to a death: nothing said.
-- What is an elixir or a flask is learned from your bags (the spell an
-- Elixir or Flask item casts is the buff it gives), kept between sessions,
-- with the English names as a fallback. Food's buff is the game's "Well Fed".
local IMF = ImmersedForever
local Secret, Flag = IMF.Secret, IMF.Flag
local BN = IMF.Banners

local U = IMF.Module("Upkeep")

local ORANGE = { 1, 0.6, 0.2 }
local GRACE = 3           -- (gone this close to its end: it ran out, not taken off)
local CONSUMABLE, ELIXIR, FLASK = 0, 2, 3   -- (item class and subclasses)
local WELL_FED_SPELL = 19705

local function Words(v) return type(v) == "string" and not Secret(v) and v ~= "" and v or nil end
local function Num(v) return type(v) == "number" and not Secret(v) and v or nil end

local wellFed
local function WellFed()
    if wellFed then return wellFed end
    local name
    if C_Spell and C_Spell.GetSpellName then
        local ok, n = pcall(C_Spell.GetSpellName, WELL_FED_SPELL)
        name = ok and Words(n)
    end
    if not name and GetSpellInfo then
        local ok, n = pcall(GetSpellInfo, WELL_FED_SPELL)
        name = ok and Words(n)
    end
    wellFed = name or "Well Fed"
    return wellFed
end

-- (learned: buff spell id -> { item id, "elixir" or "flask" }, kept in the saved variables)
local learned = {}
local function Learned()
    local db = _G.ImmersedForeverDB
    if type(db) == "table" then
        db.upkeep = db.upkeep or {}
        if learned ~= db.upkeep then
            for k, v in pairs(learned) do db.upkeep[k] = db.upkeep[k] or v end
            learned = db.upkeep
        end
    end
    return learned
end
U.Learned = Learned

local function BagItems(fn)
    local c = C_Container
    if not (c and c.GetContainerNumSlots and c.GetContainerItemInfo) then return end
    for _, bag in ipairs(IMF.BagIDs()) do
        local okN, n = pcall(c.GetContainerNumSlots, bag)
        for slot = 1, (okN and Num(n) or 0) do
            local ok, info = pcall(c.GetContainerItemInfo, bag, slot)
            local id = ok and type(info) == "table" and Num(info.itemID)
            if id then fn(id, Num(info.stackCount) or 1) end
        end
    end
end

-- Looks through your bags for elixirs and flasks, to know their buffs
function U.Learn()
    if not (C_Item and C_Item.GetItemInfoInstant and C_Item.GetItemSpell) then return end
    local known = Learned()
    BagItems(function(id)
        local ok, _, _, _, _, _, class, subclass = pcall(C_Item.GetItemInfoInstant, id)
        if not (ok and class == CONSUMABLE and (subclass == ELIXIR or subclass == FLASK)) then return end
        local okS, _, spellID = pcall(C_Item.GetItemSpell, id)
        spellID = okS and Num(spellID)
        if spellID then known[spellID] = { item = id, kind = subclass == FLASK and "flask" or "elixir" } end
    end)
end

function U.BagCount(itemID)
    local n = 0
    BagItems(function(id, count) if id == itemID then n = n + count end end)
    return n
end

-- (what kind of upkeep a buff is: "food", "elixir", "flask" or nil)
function U.Kind(name, spellID)
    if name == WellFed() then return "food" end
    local k = spellID and Learned()[spellID]
    if k then return k.kind end
    if name:find("^Flask of") then return "flask" end
    if name:find("^Elixir of") or name:find(" Elixir$") then return "elixir" end
    return nil
end

-- (your food, elixir and flask buffs now, by key; nil when they can't be read)
local function Scan()
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not get then return nil end
    local out = {}
    for i = 1, 80 do
        local ok, aura = pcall(get, "player", i, "HELPFUL")
        if not ok then return nil end
        if not aura then break end
        if Secret(aura.name) or Secret(aura.expirationTime) then return nil end
        local name, id = Words(aura.name), Num(aura.spellId)
        local kind = name and U.Kind(name, id)
        if kind then
            local ends, dur = Num(aura.expirationTime), Num(aura.duration)
            out[id or name] = { name = name, spellID = id, kind = kind, icon = aura.icon,
                expires = (ends and ends > 0) and ends or nil, duration = dur }
        end
    end
    return out
end

local function Left(secs)
    if secs >= 60 then return ("%d min"):format(math.ceil(secs / 60 - 0.01)) end
    return ("%d sec"):format(math.max(1, math.floor(secs + 0.5)))
end

local KIND_NAME = { food = "Food", elixir = "Elixir", flask = "Flask" }

-- (what you still have to renew it with: the elixir's or flask's own item)
local function Hint(a)
    local k = a.spellID and Learned()[a.spellID]
    if not (k and k.item) then return nil end
    local n = U.BagCount(k.item)
    if n == 0 then return "None left in your bags" end
    return ("%d more in your bags"):format(n)
end

local function Said(a)
    BN.Show({ key = "upkeep:" .. a.name, title = a.name, titleColor = ORANGE,
        sub = KIND_NAME[a.kind] .. " buff ran out", extra = Hint(a),
        icon = a.icon or "Interface\\Icons\\INV_Misc_Food_15", ruleColor = ORANGE })
end

local function Warn(a, secs)
    BN.Show({ key = "upkeep:" .. a.name, minor = true, title = a.name,
        sub = ("%s buff: %s left"):format(KIND_NAME[a.kind], Left(secs)), extra = Hint(a),
        icon = a.icon or "Interface\\Icons\\INV_Misc_Food_15" })
end

local held   -- (what's on you: key -> { name, kind, icon, expires, warned }; nil until a first look)

local function On()
    local s = IMF.DB("banners")
    return s.enabled and s.upkeep and true or false
end

-- Out of combat: what's on you now, and what ran out since
function U.Look()
    if not On() then held = nil return end
    if IMF.InCombat() then return end
    if Flag(UnitIsDeadOrGhost, "player") then held = {} return end
    local now = Scan()
    if not now then return end
    local t = GetTime()
    local was = held
    held = {}
    for key, a in pairs(now) do
        local old = was and was[key]
        -- (drunk or eaten again: a new end, warned afresh)
        a.warned = old and old.warned and not (a.expires and old.expires and a.expires > old.expires + 1) or false
        held[key] = a
    end
    if was then
        for key, old in pairs(was) do
            if not now[key] and old.expires and t >= old.expires - GRACE then Said(old) end
        end
    end
    U.Tick(true)
end

-- Every few seconds, by the clock: a warning ahead, and the end in a fight
-- (out of one, a look says the end: from a look, it waits for the game's word)
function U.Tick(fromLook)
    if not held or not On() then return end
    local warnAt = IMF.DB("banners").upkeepWarn or 0
    local t = GetTime()
    for key, a in pairs(held) do
        if a.expires then
            if t >= a.expires then
                if not IMF.InCombat() then
                    if not fromLook then return U.Look() end
                    break
                end
                if not Flag(UnitIsDeadOrGhost, "player") then Said(a) end
                held[key] = nil
            elseif not a.warned and warnAt > 0 and a.expires - t <= warnAt
                and (a.duration or warnAt * 2) > warnAt * 2 then
                a.warned = true
                Warn(a, a.expires - t)
            end
        end
    end
end

function U.Reset() held = nil end

local guard = IMF.Guard("The food and elixir banners")
local events = CreateFrame("Frame")
pcall(events.RegisterUnitEvent, events, "UNIT_AURA", "player")
for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event)
    if event == "BAG_UPDATE_DELAYED" or event == "PLAYER_ENTERING_WORLD" then guard(U.Learn) end
    guard(U.Look)
end)
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(2, function() guard(U.Tick) end)
end

function U.Apply()
    if not On() then held = nil end
end

-- (/imf banner shows these two as well)
local demo = BN.Demo
function BN.Demo()
    demo()
    BN.Show({ key = "demo-upkeep-warn", minor = true, title = "Elixir of the Mongoose", sub = "Elixir buff: 1 min left",
        extra = "2 more in your bags", icon = "Interface\\Icons\\INV_Potion_32" })
    BN.Show({ key = "demo-upkeep", title = "Well Fed", titleColor = ORANGE, sub = "Food buff ran out",
        icon = "Interface\\Icons\\Spell_Misc_Food", ruleColor = ORANGE })
end
