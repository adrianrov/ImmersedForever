-- Makes ImmersedForever_Handbook/Data again after a game update:
--   lua5.1 scripts/handbook_data.lua <What's Training? folder> <SkillLineAbility.csv>
--       <SpellCooldowns.csv> ImmersedForever_Handbook/Data
-- The folder is a copy of github.com/fusionpit/WhatsTraining; the tables are
-- wago.tools' (db2/SkillLineAbility/csv?build=..., db2/SpellCooldowns/csv?...):
-- put the build used in the heading below. Its files run with nothing of
-- ours in reach (setfenv).
local WT, SLA, CD, OUT = arg[1], arg[2], arg[3], arg[4]
local function run(path, ns, env)
  env = env or {}
  env.ipairs, env.pairs, env.type, env.tinsert, env.table = ipairs, pairs, type, table.insert, { insert = table.insert }
  local f = assert(loadfile(path)); setfenv(f, env); f("WT", ns); return env
end
local L = setmetatable({}, { __index = function(_, k) return k end })
-- spells
local classes, cur = {}, nil
local ns = { L = L, forClass = function(k) classes[k] = classes[k] or {}; return classes[k] end }
ns.WeaponSkills = {}
for _, f in ipairs{ "Druid","Hunter","HunterPets","Mage","Paladin","Priest","Rogue","Shaman","Warlock","Warrior" } do run(WT.."/Classes/Camelot/"..f..".lua", ns) end
run(WT.."/Classes/Camelot/QuestSpells.lua", ns)
local QS
for k, v in pairs(ns) do if type(v) == "table" and v.WARRIOR then QS = v end end
local function list(t) return "{" .. table.concat(t, ",") .. "}" end
local function sorted(t) local k = {} for x in pairs(t) do k[#k+1] = x end table.sort(k) return k end
local o, nspell = {}, 0
-- a trained spell as a row
local function spellRow(lv, s)
  local x = { lv, s.id, s.cost or 0 }
  if s.requiredIds then x[#x+1] = "req=" .. list(s.requiredIds) end
  if s.requiredTalentId then x[#x+1] = "talent=" .. s.requiredTalentId end
  if s.race or s.races then x[#x+1] = "races=" .. list(s.races or { s.race }) end
  if s.faction then x[#x+1] = ("side=%q"):format(s.faction) end
  if s.skills then local k = {} for _, q in ipairs(s.skills) do k[#k+1] = "{"..q.skill..","..q.level.."}" end x[#x+1] = "skills=" .. list(k) end
  return "{" .. table.concat(x, ",") .. "},"
end
for _, c in ipairs(sorted(classes)) do
  local cl = classes[c]
  local pet = {}
  o[#o+1] = "S." .. c .. " = {"
  for _, lv in ipairs(sorted(cl.spellsByLevel)) do
    for _, s in ipairs(cl.spellsByLevel[lv]) do
      if cl.petAbilityIds and cl.petAbilityIds[s.id] then pet[#pet+1] = spellRow(lv, s)
      else o[#o+1] = spellRow(lv, s); nspell = nspell + 1 end
    end
  end
  o[#o+1] = "}"
  if #pet > 0 then o[#o+1] = "S.pet." .. c .. " = {\n" .. table.concat(pet, "\n") .. "\n}" end
  if cl.overriddenGroups then
    local g = {} for _, x in ipairs(cl.overriddenGroups) do g[#g+1] = list(x) end
    o[#o+1] = "S.over." .. c .. " = " .. list(g)
  end
  if QS[c] then
    o[#o+1] = "S.quest." .. c .. " = {"
    for _, id in ipairs(sorted(QS[c])) do for _, e in ipairs(QS[c][id]) do
      o[#o+1] = ("{%d,%d,%d,races=%s,quests=%s},"):format(e.level or 1, id, e.area or e.areas and e.areas[1] or 0, e.races and list(e.races) or "nil", list(e.quests or {}))
    end end
    o[#o+1] = "}"
  end
end
-- weapon skills and who teaches them; a warlock's grimoires
local wns = { L = L, locale = "enUS", gameVersion = "era", isForever = function() return true end }
run(WT.."/Classes/WeaponSkills.lua", wns)
run(WT.."/Classes/Camelot/WeaponSkills.lua", wns)
run(WT.."/Classes/Camelot/TrainerFactions.lua", wns)
local masters, masterAt = {}, {}
o[#o+1] = "S.weapons = {"
for _, id in ipairs(wns.WeaponSkillDisplayOrder) do
  local w, at, cl = wns.WeaponSkills[id], {}, {}
  for _, side in ipairs{ "Alliance", "Horde" } do
    table.sort(w.trainers[side], function(a, b) return a.npc < b.npc end)
    for _, t in ipairs(w.trainers[side]) do
      if not masterAt[t.npc] then
        masters[#masters+1] = ("{%q,%q,%d,%s,%s,%d},"):format(t.name, side:sub(1, 1), wns.zoneUiMapIds[t.zone], t.x, t.y, wns.TrainerFactions.npcs[t.npc])
        masterAt[t.npc] = #masters
      end
      at[#at+1] = masterAt[t.npc]
    end
  end
  for c, on in pairs(w.classes) do if on then cl[#cl+1] = c .. "=true" end end
  table.sort(cl)
  o[#o+1] = ("{%d,%d,%d,%s,%s},"):format(w.level or 1, id, w.cost or 1000, list(cl), list(at))
end
o[#o+1] = "}\nS.masters = {\n" .. table.concat(masters, "\n") .. "\n}"
o[#o+1] = "S.tomes = {"
run(WT.."/Classes/Camelot/WarlockTomes.lua", ns)
local tomes = classes.WARLOCK
for _, lv in ipairs(sorted(tomes.tomesByLevel)) do
  local seen = {}
  for _, t in ipairs(tomes.tomesByLevel[lv]) do
    if not seen[t.itemId] then
      -- (a succubus and an incubus share theirs)
      o[#o+1] = ("{%d,%d,%d,%d,%q},"):format(lv, tomes.tomeTaughtSpells[t.itemId], t.cost, t.itemId, t.family)
      seen[t.itemId] = true
    end
  end
end
o[#o+1] = "}"
o[#o+1] = "-- (the cities whose trainers teach a class: 10% off from Honored)"
for _, c in ipairs(sorted(classes)) do
  local by = wns.TrainerFactions.roles[c]
  local function cities(t) local k = {} for _, id in ipairs(t or {}) do if wns.TrainerFactions.factions[id].city then k[#k+1] = id end end return list(k) end
  o[#o+1] = ("S.cities.%s = {A=%s,H=%s}"):format(c, cities(by.Alliance), cities(by.Horde))
end
local HEAD = [[
-- %s
-- Made from What's Training?'s data for this game (fusionpit and
-- contributors, MIT; see LICENSE)%s. Not edited by hand.
]]
local f = io.open(OUT.."/ClassSpells.lua","w")
f:write(HEAD:format("What each class trains: { level, spell, cost in copper, req = spells needed first,\n-- talent = the talent it needs, skills = { { skill line, rank } }, races, side }; quest: { level, spell, area, races, quests =\n-- the ones that teach it, any of them }, learned from a quest; over: spells whose earlier ones go when a later one is learned;\n-- pet: what a hunter's pet trainer teaches; weapons: { level, spell, cost, classes, masters }; masters: { name, side, map, x, y,\n-- faction }; tomes: a warlock's grimoires, { level, spell, cost, item, demon }; cities: factions", ""))
f:write("local S = { over = {}, quest = {}, pet = {}, cities = {} }\nImmersedForever.Handbook.Spells = S\n", table.concat(o,"\n"), "\n"); f:close()
-- colours
local col = {}
for line in io.lines(SLA) do
  local v = {} for x in (line..","):gmatch("([^,]*),") do v[#v+1] = x end
  local n = #v
  -- from the right, as names may hold commas: 20 columns
  local sl, sp, hi, lo, ups = tonumber(v[n-16]), tonumber(v[n-15]), tonumber(v[n-10]), tonumber(v[n-9]), tonumber(v[n-7])
  if sp then col[sl..":"..sp] = { lo, hi, ups } end
end
local cd = {}
local first = true
for line in io.lines(CD) do
  local v = {} for x in (line..","):gmatch("([^,]*),") do v[#v+1] = x end
  local sp = tonumber(v[7]); if sp then cd[sp] = math.max(tonumber(v[3]), tonumber(v[4])) end
end
-- recipes and sources
local rn, senv = { L = L }, {}
for _, p in ipairs{ "Alchemy","Blacksmithing","Cooking","Enchanting","Engineering","FirstAid","Fishing","Herbalism","Leatherworking","Mining","Skinning","Tailoring" } do
  run(WT.."/Crafting/Recipes/Camelot/"..p..".lua", rn)
end
run(WT.."/WhatsTraining_RecipeSources/Camelot/Data.lua", {}, senv)
for _, p in ipairs{ "Alchemy","Blacksmithing","Cooking","Enchanting","Engineering","FirstAid","Fishing","Herbalism","Leatherworking","Mining","Skinning","Tailoring" } do
  run(WT.."/WhatsTraining_RecipeSources/Camelot/"..p..".lua", {}, senv)
end
local D = senv.WhatsTraining_RecipeSourcesData
local npcs, npcAt, areas = {}, {}, {}
for _, s in pairs(D.sources) do for _, pl in ipairs(s.places or {}) do if pl.area and pl.map then areas[pl.area] = pl.map end end end
local nopos = 0
local function npc(i)
  if npcAt[i] then return npcAt[i] end
  local s = D.sources[i]
  local pl = {}
  for _, p in ipairs(s.places or {}) do if p.pins and p.map then pl[#pl+1] = ("%d,%s,%s"):format(p.map, p.pins[1], p.pins[2]) end end
  if #pl == 0 then nopos = nopos + 1 end
  npcs[#npcs+1] = ("{%q,%s,%s},"):format(s.name, s.side == "Alliance" and '"A"' or s.side == "Horde" and '"H"' or "0", table.concat(pl, ",") ~= "" and table.concat(pl, ",") or "nil")
  npcAt[i] = #npcs; return #npcs
end
local sets, setAt = {}, {}
local function set(t)
  if not t or #t == 0 then return 0 end
  local ids = {} for _, i in ipairs(t) do if type(i) == "table" then i = i.source or i.id or i[1] end; if type(i)=="number" then ids[#ids+1] = npc(i) end end
  table.sort(ids); local k = list(ids)
  if not setAt[k] then sets[#sets+1] = k .. ","; setAt[k] = #sets end
  return setAt[k]
end
local CODE = { trainer="t", vendor="v", quest="q", drop="d", fishing="f" }
-- (a standing one of these factions asks: { faction, standing, ... })
local function rep(t)
  if not t then return "" end
  local k = {} for i = 1, #t, 3 do k[#k+1] = t[i]; k[#k+1] = t[i+1] end
  return ",rep=" .. list(k)
end
local r, stats = {}, { n=0, nocol=0, notr=0, cd=0, codes={} }
local CAP = { Journeyman=150, Expert=225, Artisan=300 }
for _, line in ipairs(sorted(rn.Recipes)) do
  local rows, ranks = {}, {}
  for _, x in ipairs(rn.Recipes[line]) do
    local src = D.recipes[x.spell] or {}
    local tr, ve = set(src.trainers), set(src.vendors)
    if x.rank then
      ranks[#ranks+1] = ("{%d,%q,%d,%d,%d,%d,%d,%d,%d},"):format(CAP[x.rank], x.rank, x.spell, x.skill, x.cost or 0, x.level or 0, tr, ve, x.teach or 0)
      if tr == 0 and ve == 0 then io.stderr:write("rank without place ", line, " ", x.rank, "\n") end
    else
      local c = col[line..":"..x.spell]
      local code, taught = "", false
      for _, s in ipairs(x.source or {}) do stats.codes[s]=(stats.codes[s] or 0)+1; code = code .. (CODE[s] or "o"); if s=="trainer" then taught = true end end
      if code == "" then code = "a" end
      if taught and tr == 0 then stats.notr = stats.notr+1 end
      if not c then stats.nocol=stats.nocol+1; stats.ex=(stats.ex or "")..x.spell.."("..line..") " end
      local slow = cd[x.spell] and cd[x.spell] >= 600000
      if slow then stats.cd = stats.cd+1; stats.cdx=(stats.cdx or "")..x.spell.." " end
      stats.n = stats.n+1
      local sf = x.sourceFaction or x.vendorFaction or x.questFaction
      rows[#rows+1] = ("[%d]={%d,%d,%d,%d,%q,%d,%d%s%s},"):format(x.spell, x.skill or 1, c and c[1] or 0, c and c[2] or 0, x.cost or 0, code, tr, ve,
        (slow and ",slow=true" or "") .. (x.spec and ",spec="..x.spec or ""), ((x.level or 0) > 0 and ",level="..x.level or "") .. rep(x.reputation))
    end
  end
  r[#r+1] = ("R[%d] = {\n%s\n}"):format(line, table.concat(rows,"\n"))
  r[#r+1] = ("K[%d] = {\n%s\n}"):format(line, table.concat(ranks,"\n"))
end
-- where a recipe that's neither taught nor sold comes from
local from, fromAt, src, nfrom = {}, {}, {}, 0
local function place(s)
  for _, p in ipairs(s.places or {}) do
    local x, y
    if p.pins then x, y = p.pins[1], p.pins[2]
    elseif p.areaWaypoints then x, y = p.areaWaypoints[1] * 100, p.areaWaypoints[2] * 100 end
    if p.map and x then return ("%d,%.1f,%.1f"):format(p.map, x, y) end
  end
end
local function source(i, instance)
  local key = i .. ":" .. (instance or 0)
  if not fromAt[key] then
    local s = D.sources[i]
    local at = place(s)
    from[#from+1] = ("{%q,%s,%d%s},"):format(s.name, s.side == "Alliance" and '"A"' or s.side == "Horde" and '"H"' or "0", instance or 0, at and "," .. at or "")
    fromAt[key] = #from
  end
  return fromAt[key]
end
for _, sp in ipairs(sorted(D.recipes)) do
  local x, e = D.recipes[sp], {}
  local by = {}
  for _, d in ipairs(x.drops or {}) do
    if d.sources then
      local kind = d.method == "pickpocket" and "pick" or d.category == "object" and "chest" or d.category == "container" and "inside" or "drop"
      by[kind] = by[kind] or {}
      for _, i in ipairs(d.sources) do if #by[kind] < 8 then by[kind][#by[kind]+1] = source(i, d.instance) end end
    elseif d.method == "fishing" then by.fish = by.fish or {}; by.fish[#by.fish+1] = d.area
    elseif d.category == "zone" then by.zone = by.zone or {}; by.zone[#by.zone+1] = d.area
    elseif d.category == "world" and d.levels then by.world = by.world or d.levels end
  end
  local wo = x.acquisition and x.acquisition.world_object
  if wo then by.chest = by.chest or {}; for _, w in ipairs(wo) do by.chest[#by.chest+1] = source(w.source, w.instance) end end
  for _, k in ipairs(sorted(by)) do e[#e+1] = k .. "=" .. list(by[k]) end
  local q = {}
  for _, one in ipairs(x.quests or {}) do
    for _, alt in ipairs(one.alternatives or {}) do
      local sides = alt.sides or {}
      local start = alt.starts and alt.starts[1]
      q[#q+1] = ("{%d,%q,%d,%s,%d}"):format(alt.id, one.name or "", one.level or 0,
        #sides == 1 and ("%q"):format(sides[1]:sub(1, 1)) or "0", start and source(start) or 0)
    end
  end
  if #q > 0 then e[#e+1] = "quests=" .. list(q) end
  if #e > 0 then src[#src+1] = ("[%d]={%s},"):format(sp, table.concat(e, ",")); nfrom = nfrom + 1 end
end
f = io.open(OUT.."/Sources.lua","w")
f:write(HEAD:format("Where the recipes nobody teaches or sells come from: [spell] = { quests = { { quest, name, level,\n-- side, who starts it } }, drop / pick (pickpocketed) / chest / inside (something you open) =\n-- people and things in A.From, zone / fish = areas where anything drops it or it's fished, world =\n-- { from, to }, the levels of enemies anywhere }. From: { name, side, dungeon (0: none), map, x, y }", ""))
f:write("local A = ImmersedForever.Handbook\nA.Sources = {\n", table.concat(src,"\n"), "\n}\nA.From = {\n", table.concat(from,"\n"), "\n}\n"); f:close()
print("sources for", nfrom, "recipes, places", #from)
local ar = {} for _, a in ipairs(sorted(areas)) do ar[#ar+1] = ("[%d]=%d"):format(a, areas[a]) end
f = io.open(OUT.."/Recipes.lua","w")
f:write(HEAD:format("Recipes by skill line: [spell] = { skill to learn it, turns yellow, turns grey, cost in\n-- copper, how it's learned (t trainer, v vendor, q quest, d drop, f fishing, a with the\n-- profession, o other), trainers, vendors (each a set in P.sets), slow = has a long cooldown,\n-- level = the level it asks, spec = the specialization it asks (its spell), rep = a standing one of\n-- these asks, as faction, standing };\n-- ranks: { cap, name, spell, skill, cost, level, trainers, vendors, book };\n-- npcs: { name, side, then map, x, y for each place }; areas: area -> map",
  ", with the skill where\n-- each recipe turns yellow and grey, and cooldowns, from the game's SkillLineAbility and\n-- SpellCooldowns tables (wago.tools, build 1.60.1.71619)"))
f:write("local R, K, P = {}, {}, {}\nlocal A = ImmersedForever.Handbook\nA.Recipes, A.Ranks, A.Places = R, K, P\n", table.concat(r,"\n"), "\nP.npcs = {\n", table.concat(npcs,"\n"), "\n}\nP.sets = {\n", table.concat(sets,"\n"), "\n}\nP.areas = { ", table.concat(ar,", "), " }\n"); f:close()
print("spells", nspell, "recipes", stats.n, "nocolour", stats.nocol, stats.ex, "taught, no trainer place", stats.notr, "npcs", #npcs, "no position", nopos, "sets", #sets, "slow", stats.cd, stats.cdx)
for k,v in pairs(stats.codes) do io.write(k,"=",v," ") end print()
