-- Self-buff reminders: a glowing diamond beside your player frame for each
-- buff of your own that isn't on you (an aspect, an armor, a shield, a
-- blessing...), and for Hunter's Mark missing on your target. It stays until
-- the buff is on, with the pad button the spell is under.
-- Out of a fight what's on you (and on your target) is read. In a fight
-- Forever keeps auras secret from addons, so there the game draws the
-- answer: each reminder shows through a window (it clips) that starts at the
-- right edge of an aura container of the game's that looks only for that
-- buff. With the buff on, the container is as wide as the diamond's box and
-- nothing is left of the window; without it, the container is a pixel wide
-- and the diamond shows. We never learn which. The idea is Prepped's (MIT, Excessive).
-- Without containers: what was missing as the fight began, until you cast it.
-- A poison or a shaman's weapon spell can't be asked for in a fight: not said.
local IMF = ImmersedForever
local Secret, Flag = IMF.Secret, IMF.Flag

local R = IMF.Module("Reminders")

local GOLD = { 1, 0.82, 0.45 }
local TILE = 40
local BOX_W, BOX_H = 64, 80          -- (a reminder's window: the diamond, its glow, the button under it)
local STEP, RESCAN, SETTLE = 0.2, 2, 1.5
local MAIN_HAND, WEAPON, FISHING_POLE = 16, 2, 20
local CRITTER = 8                    -- (a creature type)

local defaults = {
    enabled = true, dock = true, x = 0, y = -120, scale = 1.0,
    resting = false, showButton = true, markElite = false,
}

---------------------------------------------------------------------------
-- The buffs. A group is met by any of its spells, whoever cast it. Each
-- spell: its ranks, lowest first; the first spell you know is the one
-- offered until you've used another.
--   target  looked for on your target, not on you
--   fight   only in a fight
--   weapon  on your main hand; items: poisons, one of them in your bags
---------------------------------------------------------------------------
local POISONS = { 6947, 6949, 6950, 8926, 8927, 8928, 2892, 2893, 8984, 8985, 20844, 3775, 3776, 5237, 6951, 9186,
    10918, 10920, 10921, 10922, 226374, 234444 }
R.GROUPS = {
    HUNTER = {
        { key = "aspect", name = "Aspect", spells = {
            { 13165, 14318, 14319, 14320, 14321, 14322, 25296 },              -- the Hawk
            { 13163 }, { 13161, 1299445, 1299446, 1299447 }, { 20043, 20190 }, -- the Monkey, the Beast, the Wild
            { 469145 }, { 415423 }, { 5118 }, { 13159 } } },                   -- the Falcon, the Viper, the Cheetah, the Pack
        { key = "trueshot", name = "Trueshot Aura", spells = { { 19506, 20905, 20906, 1299346, 1299348 } } },
        { key = "mark", name = "Hunter's Mark on your target", target = true,
            spells = { { 1130, 14323, 14324, 14325 } } },
    },
    MAGE = {
        { key = "magearmor", name = "Frost, Ice or Mage Armor", spells = {
            { 6117, 22782, 22783 }, { 7302, 7320, 10219, 10220 }, { 168, 7300, 7301 } } },
        { key = "intellect", name = "Arcane Intellect", spells = { { 1459, 1460, 1461, 10156, 10157 }, { 23028 } } },
    },
    WARLOCK = {
        { key = "demonarmor", name = "Demon Skin or Demon Armor", spells = {
            { 706, 1086, 11733, 11734, 11735 }, { 687, 696 }, { 403619 } } },
    },
    PRIEST = {
        { key = "fortitude", name = "Power Word: Fortitude", spells = {
            { 1243, 1244, 1245, 2791, 10937, 10938 }, { 21562, 21564 } } },
        { key = "innerfire", name = "Inner Fire", spells = { { 588, 7128, 602, 1006, 10951, 10952 } } },
        { key = "spirit", name = "Divine Spirit", spells = { { 14752, 14818, 14819, 27841 }, { 27681 } } },
    },
    PALADIN = {
        { key = "paladinaura", name = "Aura", spells = {
            { 465, 10290, 643, 10291, 1032, 10292, 10293 }, { 7294, 10298, 10299, 10300, 10301 }, { 19746 },
            { 20218 }, { 19876, 19895, 19896 }, { 19888, 19897, 19898 }, { 19891, 19899, 19900 } } },
        { key = "blessing", name = "Blessing", spells = {
            { 19740, 19834, 19835, 19836, 19837, 19838, 25291 }, { 19742, 19850, 19852, 19853, 19854, 25290 },
            { 20217 }, { 20911, 20912, 20913, 20914 }, { 1038 }, { 19977, 19978, 19979 },
            { 25782, 25916 }, { 25894, 25918 }, { 25898 }, { 25895 }, { 25899 }, { 25890 } } },
    },
    SHAMAN = {
        { key = "shield", name = "Lightning Shield", spells = {
            { 324, 325, 905, 945, 8134, 10431, 10432 }, { 408510 } } },
        { key = "imbue", name = "Weapon spell (Rockbiter, Windfury...)", weapon = true, spells = {
            { 8232, 8235, 10486, 16362 }, { 8024, 8027, 8030, 16339, 16341, 16342 },
            { 8017, 8018, 8019, 10399, 16314, 16315, 16316 }, { 8033, 8038, 10456, 16355, 16356 } } },
    },
    DRUID = {
        { key = "wildmark", name = "Mark of the Wild", spells = {
            { 1126, 5232, 6756, 5234, 8907, 9884, 9885 }, { 21849, 21850 } } },
        { key = "thorns", name = "Thorns", spells = { { 467, 782, 1075, 8914, 9756, 9910 } } },
    },
    ROGUE = {
        { key = "poison", name = "Poison on your main hand", weapon = true, items = POISONS },
    },
    WARRIOR = {
        { key = "shout", name = "Battle Shout, in a fight", fight = true, spells = {
            { 6673, 5242, 6192, 11549, 11550, 11551, 25289 } } },
    },
}
for _, groups in pairs(R.GROUPS) do
    for _, g in ipairs(groups) do defaults[g.key] = true end
end
IMF.RegisterDefaults({ reminders = defaults })

local function Words(v) return type(v) == "string" and not Secret(v) and v ~= "" and v or nil end
local function Num(v) return type(v) == "number" and not Secret(v) and v or nil end
local function Ask(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, ...)
    if ok and not Secret(v) then return v end
end

function R.Mine()
    local ok, _, class = pcall(UnitClass, "player")
    return ok and Words(class) and R.GROUPS[class] or {}
end

-- (kept between sessions: ranks met in play that the list above lacks, and
-- the spell you last used of each group)
local kept = {}
local function Kept()
    local db = _G.ImmersedForeverDB
    if type(db) == "table" then
        db.reminderSpells = db.reminderSpells or {}
        kept = db.reminderSpells
    end
    kept.ids, kept.last = kept.ids or {}, kept.last or {}
    return kept
end

local function SpellName(id)
    local n = C_Spell and Ask(C_Spell.GetSpellName, id)
    return Words(n)
end
local function Known(id)
    if Ask(_G.IsPlayerSpell, id) == true then return true end
    return C_SpellBook ~= nil and Ask(C_SpellBook.IsSpellKnown, id) == true
end

-- What a group is on this character: known (ids by spell), every id that
-- meets it, their names (so a rank not listed is recognised), its offer
local info = {}   -- (key -> { known, ids, names, offer })
R.info = info
local function Study(g)
    local i = { ids = {}, names = {}, known = false }
    local k = Kept()
    local first, last
    for _, ranks in ipairs(g.spells or {}) do
        local best
        for _, id in ipairs(ranks) do
            i.ids[id] = true
            if Known(id) then best = id end
        end
        local name = SpellName(ranks[1])
        if name then i.names[name] = true end
        if best then
            first = first or best
            if name and name == k.last[g.key] then last = best end
        end
    end
    for id in pairs(k.ids[g.key] or {}) do i.ids[id] = true end
    i.offer = last or first
    i.known = first ~= nil or g.items ~= nil
    info[g.key] = i
    return i
end

---------------------------------------------------------------------------
-- Is it on? true, false, or nil (can't be read now)
---------------------------------------------------------------------------
-- Every aura's name and id on a unit; nil when they can't be read at all,
-- hidden = true when some of them can't
local function Auras(unit, filter)
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not get then return nil end
    local list = {}
    for i = 1, 80 do
        local ok, a = pcall(get, unit, i, filter)
        if not ok or Secret(a) then return nil end
        if not a then break end
        if Secret(a.name) or Secret(a.spellId) then list.hidden = true
        else list[#list + 1] = { name = Words(a.name), id = Num(a.spellId) } end
    end
    return list
end

local function Meets(g, list)
    if not list then return nil end
    local i = info[g.key]
    for _, a in ipairs(list) do
        if (a.id and i.ids[a.id]) or (a.name and i.names[a.name]) then
            -- (a rank the list lacks: kept, the fight's containers go by id)
            if a.id and not i.ids[a.id] then
                local k = Kept()
                k.ids[g.key] = k.ids[g.key] or {}
                k.ids[g.key][a.id] = true
                i.ids[a.id] = true
                i.stale = true
            end
            return true
        end
    end
    -- (it may be one of the hidden ones)
    if list.hidden then return nil end
    return false
end

local function Poison()
    local c = C_Container
    if not (c and c.GetContainerNumSlots and c.GetContainerItemInfo) then return nil end
    for _, bag in ipairs(IMF.BagIDs()) do
        for slot = 1, Num(Ask(c.GetContainerNumSlots, bag)) or 0 do
            local it = Ask(c.GetContainerItemInfo, bag, slot)
            local id = type(it) == "table" and Num(it.itemID)
            for _, p in ipairs(POISONS) do if id == p then return it end end
            -- (one not listed: by its name, in English)
            local name = id and Words(it.itemName)
            if name and (name:find("Poison$") or name:find("Poison [IVX]+$")) then return it end
        end
    end
end

-- A poison or a weapon spell on the main hand? nil when it can't be read.
-- Forever keeps these ("Imbue") apart from stones and oils ("Temporary"),
-- which can sit on the same weapon; the old GetWeaponEnchantInfo only tells
-- of the second kind there, so it's asked only where the new one is missing.
local MAIN_SLOT, TEMPORARY = 0, 2
local function Imbued()
    if C_Item and C_Item.GetWeaponEnchantInfo then
        local ok, list = pcall(C_Item.GetWeaponEnchantInfo, MAIN_SLOT)
        if not ok or Secret(list) or type(list) ~= "table" then return nil end
        for _, e in ipairs(list) do
            if Secret(e.hasEnchant) or Secret(e.enchantType) then return nil end
            if e.hasEnchant and e.enchantType ~= TEMPORARY then return true end
        end
        return false
    end
    if not GetWeaponEnchantInfo then return nil end
    local ok, has = pcall(GetWeaponEnchantInfo)
    if not ok or Secret(has) then return nil end
    return has and true or false
end

-- (nil also when there's nothing to put it on, or with: a fishing pole, no poison)
local function OnWeapon(g)
    local item = Ask(GetInventoryItemID, "player", MAIN_HAND)
    if not item or not (C_Item and C_Item.GetItemInfoInstant) then return nil end
    local okI, _, _, _, _, _, class, sub = pcall(C_Item.GetItemInfoInstant, item)
    if not okI or class ~= WEAPON or sub == FISHING_POLE then return nil end
    local has = Imbued()
    if has ~= false then return has end
    if g.items then
        local it = Poison()
        if not it then return nil end
        info[g.key].texture = it.iconFileID
    end
    return false
end

-- A target worth a mark: a living foe, not a critter; elites only if you like
function R.Markable()
    if not (Flag(UnitExists, "target") and Flag(UnitCanAttack, "player", "target")) then return false end
    if Flag(UnitIsDeadOrGhost, "target") then return false end
    local kind = Ask(UnitClassification, "target")
    if kind == "minus" or kind == "trivial" then return false end
    local ok, _, creature = pcall(UnitCreatureType, "target")
    if ok and Num(creature) == CRITTER then return false end
    if IMF.DB("reminders").markElite then
        return kind == "elite" or kind == "rareelite" or kind == "worldboss"
    end
    return true
end

-- Not the time to say anything: why, or nil
function R.Quiet()
    if Flag(UnitIsDeadOrGhost, "player") then return "dead" end
    if Flag(UnitOnTaxi, "player") then return "flying" end
    if IMF.InCombat() then return nil end
    if Flag(IsMounted) then return "mounted" end
    if Flag(UnitInVehicle, "player") then return "in a vehicle" end
    if not IMF.DB("reminders").resting and Flag(IsResting) then return "in an inn or city (a setting)" end
end

---------------------------------------------------------------------------
-- What to show: a list of { g, drawn = by the game }. canDraw(g): whether the
-- game can draw that one in a fight (its container was made)
---------------------------------------------------------------------------
local on = {}        -- (key -> on as last read: true, false)
local since = {}     -- (key -> missing since)
R.on = on

function R.List(fight, canDraw)
    local s = IMF.DB("reminders")
    local out = {}
    R.pending = false
    if R.Quiet() then
        for k in pairs(since) do since[k] = nil end
        return out
    end
    local mine, foe
    for _, g in ipairs(R.Mine()) do
        local i = info[g.key] or Study(g)
        local fits = s[g.key] and i.known and (not g.target or R.Markable())
        if not fits then
            since[g.key] = nil
        elseif fight then
            if g.weapon then since[g.key] = nil
            elseif canDraw(g) then out[#out + 1] = { g = g, drawn = true }
            elseif not g.target and on[g.key] == false then out[#out + 1] = { g = g } end
        else
            local state
            if g.weapon then state = OnWeapon(g)
            elseif g.target then
                foe = foe or { Auras("target", "HARMFUL") }
                state = Meets(g, foe[1])
            else
                mine = mine or { Auras("player", "HELPFUL") }
                state = Meets(g, mine[1])
            end
            on[g.key] = state
            if state == false and not g.fight then
                -- (a moment's grace: switching aspects, a loading screen, picking a target)
                since[g.key] = since[g.key] or GetTime()
                if GetTime() - since[g.key] >= SETTLE then out[#out + 1] = { g = g }
                else R.pending = true end
            else
                since[g.key] = nil
            end
        end
    end
    return out
end

-- A cast of yours: the group's spell from now on, and met, as far as a fight tells
function R.Cast(spellID)
    for _, g in ipairs(R.Mine()) do
        local i = info[g.key]
        local name = i and g.spells and SpellName(spellID)
        if i and g.spells and (i.ids[spellID] or (name and i.names[name])) then
            if not g.target then on[g.key] = true end
            if name then Kept().last[g.key] = name end
            Study(g)
            i = info[g.key]
            if not i.ids[spellID] and not g.weapon then
                local k = Kept()
                k.ids[g.key] = k.ids[g.key] or {}
                k.ids[g.key][spellID] = true
                i.ids[spellID] = true
            end
            i.stale = true
            R.Tell(g)
        end
    end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local holder = CreateFrame("Frame", "ImmersedForeverReminders", UIParent)
holder:SetSize(BOX_W, BOX_H)
holder:SetFrameStrata("LOW")
holder:EnableMouse(false)
IMF.Movable(holder, "reminders", "Buff reminders")
IMF.Hushable(holder)

-- A diamond with its button under it, in a window's place
local function Look(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(BOX_W, BOX_H)
    f.d = IMF.BannerDiamond(f, TILE)
    f.d:SetPoint("CENTER", f, "TOP", 0, -BOX_W / 2)
    f.d.glow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    f.d.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    f.button = IMF.Text(f, IMF.FONT_PLAIN, 12, "OUTLINE")
    f.button:SetPoint("BOTTOM", f, "BOTTOM", 0, 3)   -- (the glyph is taller than its line: not clipped)
    return f
end

local function Filters(key)
    local ids = {}
    for id in pairs(info[key].ids) do ids[id] = true end
    return { includeSpellIDs = ids }
end

-- The game's container for a group: one button, a window wide and a pixel
-- more, with nothing drawn on it
local function Container(host, g)
    if not (AuraContainerSortMethod and AuraContainerSortDirection) then return nil end
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, host, "CustomAuraContainerTemplate")
    if not (ok and c) then return nil end
    c:SetPoint("TOPLEFT", host, "TOPLEFT")
    local added = pcall(c.AddAuraGroup, c, "reminder", g.target and "HARMFUL" or "HELPFUL", {
        maxFrameCount = 1,
        sortMethod = AuraContainerSortMethod.Expiration,
        sortDirection = AuraContainerSortDirection.Reverse,
        candidateFilters = Filters(g.key),
        layout = { elementSpacing = 0, lineSpacing = 0, groupSpacing = 0,
            elementWidth = BOX_W + 1, elementHeight = BOX_H },
        initializeFrame = function(b)
            b:SetSize(BOX_W + 1, BOX_H)
            pcall(b.EnableMouse, b, false)
        end,
    })
    if not added then c:Hide() return nil end
    c:Hide()
    return c
end

local tiles = {}   -- (key -> its window)
R.tiles = tiles
local function Tile(g)
    local t = tiles[g.key]
    if t then return t end
    t = CreateFrame("Frame", nil, holder)
    t:SetSize(BOX_W, BOX_H)
    t:SetClipsChildren(true)
    t:EnableMouse(false)
    t.plain = Look(t)
    t.plain:SetPoint("TOPLEFT", t, "TOPLEFT")
    t:Hide()
    tiles[g.key] = t
    if not g.weapon then
        -- (a client that won't have it: the plain diamond still works)
        local ok, err = pcall(function()
            local c = Container(t, g)
            if not c then return end
            local clip = CreateFrame("Frame", nil, t)
            clip:SetClipsChildren(true)
            clip:SetPoint("TOPLEFT", c, "TOPRIGHT", -1, 0)
            clip:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT")
            local look = Look(clip)
            look:SetPoint("TOPLEFT", t, "TOPLEFT")
            clip:Hide()
            t.container, t.drawn, t.clip = c, look, clip
        end)
        if not ok then t.err = tostring(err) end
    end
    return t
end

-- (a container told its ids again, when they changed; kept stale if it won't)
function R.Tell(g)
    local i, t = info[g.key], tiles[g.key]
    if i.stale and t and t.container
        and pcall(t.container.SetAuraGroupCandidateFilters, t.container, "reminder", Filters(g.key)) then
        i.stale = nil
    end
end

local function Dress(t, g)
    local i = info[g.key]
    local tex = i.texture or (i.offer and C_Spell and Ask(C_Spell.GetSpellTexture, i.offer))
        or "Interface\\Icons\\INV_Misc_QuestionMark"
    local words = ""
    if IMF.DB("reminders").showButton and i.offer and IMF.GamepadBar and IMF.GamepadBar.ButtonOf then
        local keys = IMF.GamepadBar.ButtonOf(function(id) return i.ids[id] and SpellName(id) == SpellName(i.offer) end)
        for _, k in ipairs(keys or {}) do words = words .. IMF.Glyphs.Markup(k, 12) end
    end
    for _, look in ipairs({ t.plain, t.drawn }) do
        if look then
            look.d.icon:SetTexture(tex)
            look.button:SetText(words)
        end
    end
end

-- (containers are made and told their ids out of a fight, ready for one)
local function Prepare()
    for _, g in ipairs(R.Mine()) do
        local i = info[g.key] or Study(g)
        if i.known and IMF.DB("reminders")[g.key] then
            Tile(g)
            R.Tell(g)
        end
    end
end

local newTarget = false
local function Draw(list)
    local up = {}
    local side = R.side or "left"
    for n, e in ipairs(list) do
        local g = e.g
        local t = Tile(g)
        up[g.key] = true
        local drawn = e.drawn and t.container ~= nil
        Dress(t, g)
        t.plain:SetShown(not drawn)
        if t.drawn then
            t.clip:SetShown(drawn)
            IMF.AuraShow(t.container, drawn and (g.target and "target" or "player") or nil,
                drawn and g.target and newTarget or nil)
        end
        t:ClearAllPoints()
        if side == "right" then t:SetPoint("RIGHT", holder, "RIGHT", -(n - 1) * BOX_W, 0)
        else t:SetPoint("LEFT", holder, "LEFT", (n - 1) * BOX_W, 0) end
        t:Show()
    end
    newTarget = false
    for key, t in pairs(tiles) do
        if not up[key] then
            if t.container then IMF.AuraShow(t.container, nil) end
            t:Hide()
        end
    end
end

---------------------------------------------------------------------------
-- Keeping up
---------------------------------------------------------------------------
local function CanDraw(g) return Tile(g).container ~= nil end

-- Edit layout: each of your class's reminders, to see where they go
local function Stand()
    local out = {}
    for _, g in ipairs(R.Mine()) do
        if not info[g.key] then Study(g) end
        out[#out + 1] = { g = g }
    end
    return out
end

local dirty, sinceStep, sinceScan = true, 0, 0
function R.Refresh()
    local fight = IMF.InCombat()
    local list
    if IMF.unlocked or (R.testUntil and GetTime() < R.testUntil) then list = Stand()
    else
        if not fight then Prepare() end
        list = R.List(fight, CanDraw)
    end
    if R.testUntil and GetTime() >= R.testUntil then R.testUntil = nil end
    R.shown = #list
    Draw(list)
end

local beat = 0
local guard = IMF.Guard("The buff reminders")
holder:SetScript("OnUpdate", function(_, elapsed)
    beat = (beat + elapsed) % 1.6
    local a = 0.3 + 0.35 * (0.5 + 0.5 * math.cos(beat / 1.6 * 2 * math.pi))
    for _, t in pairs(tiles) do
        t.plain.d.glow:SetAlpha(a)
        if t.drawn then t.drawn.d.glow:SetAlpha(a) end
    end
    sinceStep, sinceScan = sinceStep + elapsed, sinceScan + elapsed
    if sinceStep < STEP then return end
    sinceStep = 0
    -- (something changed, one is about to be said, or it's been a while)
    if dirty or R.pending or R.testUntil or IMF.unlocked or sinceScan >= RESCAN then
        dirty, sinceScan = false, 0
        guard(R.Refresh)
    end
end)

function R.Study()
    for _, g in ipairs(R.Mine()) do
        Study(g).stale = true
    end
    dirty = true
end

local events = CreateFrame("Frame")
pcall(events.RegisterUnitEvent, events, "UNIT_AURA", "player", "target")
pcall(events.RegisterUnitEvent, events, "UNIT_SPELLCAST_SUCCEEDED", "player")
for _, e in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED",
    "SPELLS_CHANGED", "PLAYER_UPDATE_RESTING", "PLAYER_MOUNT_DISPLAY_CHANGED", "UNIT_INVENTORY_CHANGED" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, _, _, spellID)
    dirty = true
    if event == "SPELLS_CHANGED" or event == "PLAYER_ENTERING_WORLD" then guard(R.Study)
    elseif event == "PLAYER_TARGET_CHANGED" then
        newTarget = true
        for _, g in ipairs(R.Mine()) do if g.target then since[g.key], on[g.key] = nil, nil end end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" and Num(spellID) then guard(R.Cast, spellID) end
end)

---------------------------------------------------------------------------
-- Its place: beside the player frame, on the side facing the screen's
-- middle (past your pet when it stands there), or where you put it
---------------------------------------------------------------------------
local lastX, lastY
function R.Apply()
    local s = IMF.DB("reminders")
    -- (its place changed while docked: it leaves the dock to go there)
    if s.dock and lastX ~= nil and (s.x ~= lastX or s.y ~= lastY) then s.dock = false end
    lastX, lastY = s.x, s.y
    local p, player = IMF.DB("player"), _G.ImmersedForeverPlayer
    holder:SetSize(BOX_W * math.max(1, #R.Mine()), BOX_H)
    R.side = "left"
    if s.dock and p.enabled and player then
        local scale = math.max(0.3, math.min(3, s.scale or 1))
        local gap = 12
        if p.showPet and p.petAt == "side" then gap = gap + ((p.petWidth or 240) * (p.petScale or 1) + 18) * (p.scale or 1) end
        holder:SetScale(scale)
        holder:ClearAllPoints()
        if p.align == "right" or (p.align ~= "left" and (p.x or 0) > 80) then
            R.side = "right"
            holder:SetPoint("RIGHT", player, "LEFT", -gap / scale, 0)
        else
            holder:SetPoint("LEFT", player, "RIGHT", gap / scale, 0)
        end
    else
        IMF.Place(holder, "reminders")
    end
    holder:SetShown(s.enabled and true or false)
    dirty = true
end

---------------------------------------------------------------------------
-- /imf reminders: what each one sees, for a fight's check on the Deck
---------------------------------------------------------------------------
local function Whole(fn, ...)
    local v = Num(Ask(fn, ...))
    return v and tostring(math.floor(v + 0.5)) or "?"
end
function R.Probe(say)
    say = say or IMF.Print
    local s = IMF.DB("reminders")
    say(("buff reminders: %s, %s, in a fight: %s, showing now: %d"):format(s.enabled and "on" or "off",
        R.Quiet() and ("quiet, you're " .. R.Quiet()) or "watching", tostring(IMF.InCombat()), R.shown or 0))
    local stopped = IMF.stopped and IMF.stopped["The buff reminders"]
    if stopped then say("stopped after an error: " .. stopped) end
    say(("place: %s, %s from the left, %s up, size %s"):format(s.dock and "beside the player frame" or "where you put it",
        Whole(holder.GetLeft, holder), Whole(holder.GetBottom, holder), tostring(s.scale)))
    local list = Auras("player", "HELPFUL")
    say(("your buffs: %s"):format(list and (#list .. " read" .. (list.hidden and ", others hidden" or "")) or "can't be read now"))
    local groups = R.Mine()
    if #groups == 0 then say("none for your class") end
    for _, g in ipairs(groups) do
        local i = info[g.key] or Study(g)
        local t = tiles[g.key]
        if g.weapon then
            say(("%s: %s, learned %s, on your weapon: %s%s"):format(g.name, s[g.key] and "on" or "switched off",
                tostring(i.known), tostring(Imbued()), g.items and (", carried: " .. tostring(Poison() ~= nil)) or ""))
        else
            say(("%s: %s, %s, last read %s, drawn by the game in a fight: %s%s"):format(g.name,
                s[g.key] and "on" or "switched off",
                i.offer and ("you know " .. (SpellName(i.offer) or "?") .. " " .. i.offer) or "not learned",
                on[g.key] == nil and "unknown" or (on[g.key] and "there" or "missing"),
                tostring(t ~= nil and t.container ~= nil), t and t.err and (" (" .. t.err .. ")") or ""))
        end
    end
end

-- Every one of your class's, for 10 seconds, whatever is on you
function R.Test()
    R.testUntil = GetTime() + 10
    dirty = true
end
IMF.Command("reminders", function(rest)
    if (rest or ""):lower():find("test") then
        if not IMF.DB("reminders").enabled then IMF.Print("the buff reminders are off (Lens page)") return end
        R.Test()
        IMF.Print("Every buff reminder of your class for 10 seconds.")
        return
    end
    R.Probe()
end, "/imf reminders - what the buff reminders see; /imf reminders test - show them all for 10 seconds")
if IMF.ReportPart then IMF.ReportPart("Buff reminders", function(say) R.Probe(say) end) end
