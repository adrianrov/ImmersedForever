-- What a consumable does, read off its tooltip, and what each class and
-- talent tree needs from one: Signet's Consumables page puts the two
-- together (an elixir of mana regeneration is nothing to a rogue).
--   N.Read(lines)       what the tooltip says it does
--   N.For(profile)      what the profile's class and tree want, weighed
--   N.Fit(effect, profile, needs) -> how it suits it, and a number for "suits":
--     "suits"  gives stats the spec wants (the number: how much)
--     "basic"  what anyone uses: health back, mana back (with mana to
--              spend), an explosive's damage
--     "other"  no stats, or none Signet understands: a free action potion, a
--              fishing lure; listed after the rest, never recommended
--     "none"   does nothing for the spec
--     nil      its tooltip hasn't come yet
-- The needs follow the Forever class guides (mobalytics, icy-veins;
-- December 2026): what each spec's own list of elixirs, flasks, oils and
-- food gives.
local IMF = ImmersedForever
local SG = IMF.Signet
local N = {}
SG.Needs = N

---------------------------------------------------------------------------
-- What each spec wants. A point of the main stat (the first) is worth 1.
-- crit, spellcrit, hit, haste: worth of one percent. fire, frost, shadow,
-- nature, arcane, holy: damage of that school alone. wdmg: a sharpening
-- stone's weapon damage. (hp and mp, maximum health and mana, follow
-- stamina and intellect.)
---------------------------------------------------------------------------
local function Spec(main, w) w.main = main w[main] = w[main] or 1 return w end
local function Fury()
    return Spec("str", { agi = 0.6, ap = 0.5, sta = 0.3, crit = 12, hit = 12, haste = 8, wdmg = 3 })
end
local function Rogue()
    return Spec("agi", { str = 0.5, ap = 0.5, sta = 0.3, crit = 12, hit = 12, haste = 8, wdmg = 3 })
end
local function Hunter()
    return Spec("agi", { rap = 0.5, ap = 0.4, int = 0.3, mp5 = 1, sta = 0.3, crit = 12, hit = 12, haste = 8 })
end
local function Caster(schools)
    local w = Spec("sp", { int = 0.6, mp5 = 1.5, spi = 0.3, sta = 0.3, spellcrit = 8, hit = 8, haste = 8 })
    for k, v in pairs(schools) do w[k] = v end
    return w
end
local function Healer()
    return Spec("heal", { int = 0.8, mp5 = 2.5, spi = 0.5, sp = 0.3, sta = 0.3, spellcrit = 8, haste = 8 })
end

-- (by class, then talent tree; [0]: no points spent yet)
local NEEDS = {
    WARRIOR = { [0] = Fury(), [1] = Fury(), [2] = Fury(),
        [3] = Spec("sta", { str = 0.6, agi = 0.6, ap = 0.3, armor = 0.04, hp5 = 0.5, crit = 5, hit = 10, wdmg = 2 }) },
    ROGUE = { [0] = Rogue(), [1] = Rogue(), [2] = Rogue(), [3] = Rogue() },
    HUNTER = { [0] = Hunter(), [1] = Hunter(), [2] = Hunter(), [3] = Hunter() },
    MAGE = { [0] = Caster({ fire = 0.6, frost = 0.6 }), [1] = Caster({ arcane = 1 }), [2] = Caster({ fire = 1 }),
        [3] = Caster({ frost = 1 }) },
    WARLOCK = { [0] = Caster({ shadow = 1 }), [1] = Caster({ shadow = 1 }), [2] = Caster({ shadow = 1 }),
        [3] = Caster({ shadow = 1, fire = 0.6 }) },
    PRIEST = { [0] = Caster({ shadow = 0.6, holy = 0.6, heal = 0.4, spi = 0.5 }), [1] = Healer(), [2] = Healer(),
        [3] = Caster({ shadow = 1 }) },
    PALADIN = {
        [0] = Spec("str", { agi = 0.4, ap = 0.5, sta = 0.4, int = 0.3, mp5 = 1, crit = 10, hit = 10, wdmg = 3 }),
        [1] = Healer(),
        [2] = Spec("sta", { str = 0.5, agi = 0.4, sp = 0.4, holy = 0.4, int = 0.2, mp5 = 0.8, armor = 0.04, hp5 = 0.5,
            crit = 4, hit = 8, wdmg = 1 }),
        [3] = Spec("str", { agi = 0.6, ap = 0.5, sp = 0.4, holy = 0.4, sta = 0.3, int = 0.2, mp5 = 1, crit = 12, hit = 12,
            haste = 8, wdmg = 3 }),
    },
    SHAMAN = {
        [0] = Spec("str", { agi = 0.6, ap = 0.5, sta = 0.4, int = 0.4, mp5 = 1, sp = 0.4, nature = 0.4, crit = 8, wdmg = 3 }),
        [1] = Caster({ nature = 1, fire = 0.3, frost = 0.3 }),
        [2] = Spec("str", { agi = 0.8, ap = 0.5, sp = 0.4, nature = 0.3, fire = 0.3, sta = 0.3, int = 0.3, mp5 = 1, crit = 12,
            hit = 12, haste = 8, wdmg = 3 }),
        [3] = Healer(),
    },
    DRUID = {
        [0] = Spec("agi", { str = 0.8, ap = 0.4, sta = 0.4, int = 0.5, mp5 = 1, spi = 0.4, sp = 0.5, nature = 0.5 }),
        [1] = Caster({ nature = 0.8, arcane = 0.8 }),
        [2] = Spec("agi", { str = 1, ap = 0.5, sta = 0.6, armor = 0.02, hp5 = 0.3, crit = 12, hit = 12, haste = 8 }),
        [3] = Healer(),
    },
}
-- (who has rage or energy to be given back; druids in their forms)
local RAGE, ENERGY = { WARRIOR = true, DRUID = true }, { ROGUE = true, DRUID = true }

-- The weights for a profile: its spec's, with Pawn's values for the stats
-- its scale counts when one is chosen. Pawn can say how much a stat the
-- spec wants is worth, not bring in one it has no use for.
function N.For(p)
    p = p or IMF.Items.Me()
    local class = (p.class or ""):upper()
    local byTree = NEEDS[class]
    local w = {}
    if byTree then
        for k, v in pairs(byTree[p.tree or 0] or byTree[0]) do w[k] = v end
        local pawn = p.pawn and IMF.Items.PawnWeights(p.pawn)
        local unit = pawn and pawn[w.main]
        if unit and unit > 0 then
            for k, v in pairs(pawn) do if w[k] then w[k] = v / unit end end
        end
    else
        -- (a class not listed: the gear weights)
        for k, v in pairs(IMF.Items.Weights(p)) do w[k] = v end
    end
    w.main = nil
    if w.sta and not w.hp then w.hp = w.sta / 10 end
    if w.int and not w.mp then w.mp = w.int / 15 end
    return w
end

---------------------------------------------------------------------------
-- Reading a tooltip
---------------------------------------------------------------------------
local SCHOOLS = { "fire", "frost", "shadow", "nature", "arcane", "holy" }

-- What "Strength and Stamina", "spell damage", "chance to get a critical
-- hit" stand for: a list of our keys
local function Keys(s, percent)
    local out = {}
    local function has(w) return s:find(w, 1, true) ~= nil end
    if has("reduc") or has("decreas") or has("taken") or has("resist") or has("threat") or has("skill") or has("regen") then return out end
    if percent then
        if has("critical") then
            out[1] = has("spell") and "spellcrit" or (has("melee") or has("weapon") or has("ranged")) and "crit" or "anycrit"
        elseif has("to hit") then out[1] = "hit"
        elseif has("haste") or has("attack speed") or has("casting speed") then out[1] = "haste" end
        return out
    end
    if has("all stats") or has("all attributes") then return { "str", "agi", "sta", "int", "spi" } end
    if has("strength") then out[#out + 1] = "str" end
    if has("agility") then out[#out + 1] = "agi" end
    if has("stamina") then out[#out + 1] = "sta" end
    if has("intellect") then out[#out + 1] = "int" end
    if has("spirit") then out[#out + 1] = "spi" end
    if has("attack power") then out[#out + 1] = has("ranged") and not has("melee") and "rap" or "ap" end
    if has("armor") then out[#out + 1] = "armor" end
    if has("health") then out[#out + 1] = "hp" end
    if has("mana") then out[#out + 1] = "mp" end
    if has("healing") then out[#out + 1] = "heal" end
    if has("damage") then
        local school
        for _, k in ipairs(SCHOOLS) do if has(k) then school = true out[#out + 1] = k end end
        if not school then
            if has("weapon") then out[#out + 1] = "wdmg"
            elseif has("spell") or has("magic") then out[#out + 1] = "sp" end
        end
    elseif has("spell power") then
        out[#out + 1] = "sp"
        out[#out + 1] = "heal"
    end
    return out
end

-- (the words "+25 Agility" and "gain 8 Stamina and Spirit" may use)
local PLAIN = { strength = true, agility = true, stamina = true, intellect = true, spirit = true, armor = true,
    ["attack power"] = true, ["ranged attack power"] = true, ["spell power"] = true, ["spell damage"] = true,
    healing = true, ["all stats"] = true }

local function ReadSentence(s, e)
    local function add(keys, n)
        for _, k in ipairs(keys) do e.stats[k] = math.max(e.stats[k] or 0, n) end
        return #keys > 0
    end
    -- "increase your Strength and Agility by 18", "increase spell damage by
    -- up to 15", "increases Agility by 25 and chance to get a critical hit by 2%"
    local at, counts, found = 1, false, false
    while true do
        local from, to, n, pct = s:find(" by [upto %+]*(%d+)(%%?)", at)
        if not from then break end
        local before = s:sub(at, from - 1)
        local after = before:match(".*increas%a*(.*)")
        if after then counts = true end
        -- (against some foes only: not something to count on)
        local narrow = s:find("^[%a ]*against", to + 1) or s:find("^[%a ]*versus", to + 1)
        if counts and not narrow then found = add(Keys(after or before, pct == "%"), tonumber(n)) or found end
        if narrow then e.narrow = true end
        at = to + 1
    end
    if not found then
        for n, what in s:gmatch("(%d+) ([%a ]+)") do
            what = what:gsub(" for .*$", ""):gsub(" until .*$", ""):gsub(" while .*$", ""):gsub(" to .*$", "")
            local a, b = what:match("^(.-) and (.-)%s*$")
            for _, w in ipairs(a and { a, b } or { what }) do
                w = w:gsub("^%s+", ""):gsub("%s+$", "")
                if PLAIN[w] then add(Keys(w), tonumber(n)) end
            end
        end
    end
    -- what comes back: every 5 seconds, or at once / over a while
    local mp5 = s:match("(%d+) mana[%a ]- every 5 sec") or s:match("(%d+) mana per 5")
    if mp5 then e.stats.mp5 = tonumber(mp5) end
    local hp5 = s:match("(%d+) health[%a ]- every 5 sec") or s:match("(%d+) health per 5")
    if hp5 then e.stats.hp5 = tonumber(hp5) end
    if s:find("restor") or s:find(" over ") or s:find("heals") then
        if not mp5 and s:find("%d+%%? [of ]*[your ]*[maximum ]*mana") then e.mana = true end
        if not hp5 and (s:find("%d+%%? [of ]*[your ]*[maximum ]*health") or s:find("heals %d+")) then e.health = true end
    end
    if s:find("%d+ rage") or s:find("rage by") then e.rage = true end
    if s:find("%d+ energy") or s:find("energy by") then e.energy = true end
    if (s:find("inflict") or s:find("deal") or s:find("caus") or s:find("explo")) and s:find("%d+ [%a ]-damage") then
        e.damage = true
    end
    -- (a sharpening stone, a weightstone)
    if s:find("sharp weapon") or s:find("bladed weapon") then e.weapon = "sharp" end
    if s:find("blunt weapon") then e.weapon = "blunt" end
end

-- { stats = { agi = 25, crit = 2 }, mana, health, rage, energy, damage,
--   weapon = "sharp" | "blunt" }; nil while what it does hasn't loaded
function N.Read(lines)
    if not lines or not IMF.Items.HasUse(lines) then return nil end
    local e = { stats = {} }
    for i = 2, #lines do
        local low = lines[i]:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower()
        if not low:find("^requires") and not low:find("^sell price") then
            for s in (low:gsub("%.%s+", "\n") .. "\n"):gmatch("(.-)\n") do ReadSentence(s, e) end
        end
    end
    -- (a critical hit, whose isn't said: by the stats that come with it)
    local s = e.stats
    if s.anycrit then
        local melee = s.str or s.agi or s.ap or s.rap
        local caster = s.int or s.spi or s.sp or s.heal
        if melee or not caster then s.crit = math.max(s.crit or 0, s.anycrit) end
        if caster or not melee then s.spellcrit = math.max(s.spellcrit or 0, s.anycrit) end
        s.anycrit = nil
    end
    return e
end

---------------------------------------------------------------------------
-- The two together
---------------------------------------------------------------------------
-- (weapon subclasses, as in the core's Items.lua: axes, swords, polearms
-- and daggers are sharp; maces and staves blunt)
local EDGE = { [0] = "sharp", [1] = "sharp", [6] = "sharp", [7] = "sharp", [8] = "sharp", [15] = "sharp",
    [4] = "blunt", [5] = "blunt", [10] = "blunt" }
-- (nil when no weapon is known: any stone may do)
local function Wields(p, edge)
    local known
    for _, slot in ipairs({ 16, 17 }) do
        local link = IMF.Items.Gear(p, slot)
        local it = link and IMF.ItemInfo(link)
        if it and it.classID == 2 then
            if EDGE[it.subclassID] == edge then return true end
            known = true
        end
    end
    if known then return false end
    return nil
end

function N.Fit(e, p, needs)
    if not e then return nil end
    p = p or IMF.Items.Me()
    needs = needs or N.For(p)
    if e.weapon and Wields(p, e.weapon) == false then return "none", 0 end
    local class = (p.class or ""):upper()
    local mana = IMF.Items.UsesMana(p)
    local total, any = 0, false
    for k, v in pairs(e.stats) do
        -- (health back every 5 seconds: harmless to anyone, asked for by few)
        if k ~= "hp5" or needs.hp5 then any = true end
        total = total + v * (needs[k] or 0)
    end
    if total > 0 then return "suits", total end
    if e.health or (e.mana and mana) or e.damage then return "basic", 0 end
    if (e.rage and RAGE[class]) or (e.energy and ENERGY[class]) then return "basic", 0 end
    if any or e.mana or e.rage or e.energy then return "none", 0 end
    return "other", 0
end
