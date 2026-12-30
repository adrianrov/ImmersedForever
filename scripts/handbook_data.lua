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
for _, c in ipairs(sorted(classes)) do
  local cl = classes[c]
  o[#o+1] = "S." .. c .. " = {"
  for _, lv in ipairs(sorted(cl.spellsByLevel)) do
    for _, s in ipairs(cl.spellsByLevel[lv]) do
      if not (cl.petAbilityIds and cl.petAbilityIds[s.id]) then
        local x = { lv, s.id, s.cost or 0 }
        if s.requiredIds then x[#x+1] = "req=" .. list(s.requiredIds) end
        if s.requiredTalentId then x[#x+1] = "talent=" .. s.requiredTalentId end
        if s.race or s.races then x[#x+1] = "races=" .. list(s.races or { s.race }) end
        if s.faction then x[#x+1] = ("side=%q"):format(s.faction) end
        if s.skills then local k = {} for _, q in ipairs(s.skills) do k[#k+1] = "{"..q.skill..","..q.level.."}" end x[#x+1] = "skills=" .. list(k) end
        o[#o+1] = "{" .. table.concat(x, ",") .. "},"; nspell = nspell + 1
      end
    end
  end
  o[#o+1] = "}"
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
local HEAD = [[
-- %s
-- Made from What's Training?'s data for this game (fusionpit and
-- contributors, MIT; see LICENSE)%s. Not edited by hand.
]]
local f = io.open(OUT.."/ClassSpells.lua","w")
f:write(HEAD:format("What each class trains: { level, spell, cost in copper, req = spells needed first,\n-- talent = the talent it needs, skills = { { skill line, rank } }, races, side }; quest: { level, spell, area, races, quests =\n-- the ones that teach it, any of them }, learned from a quest; over: spells whose earlier ones go when a later one is learned", ""))
f:write("local S = { over = {}, quest = {} }\nImmersedForever.Handbook.Spells = S\n", table.concat(o,"\n"), "\n"); f:close()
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
local ar = {} for _, a in ipairs(sorted(areas)) do ar[#ar+1] = ("[%d]=%d"):format(a, areas[a]) end
f = io.open(OUT.."/Recipes.lua","w")
f:write(HEAD:format("Recipes by skill line: [spell] = { skill to learn it, turns yellow, turns grey, cost in\n-- copper, how it's learned (t trainer, v vendor, q quest, d drop, f fishing, a with the\n-- profession, o other), trainers, vendors (each a set in P.sets), slow = has a long cooldown,\n-- level = the level it asks, spec = the specialization it asks (its spell), rep = a standing one of\n-- these asks, as faction, standing };\n-- ranks: { cap, name, spell, skill, cost, level, trainers, vendors, book };\n-- npcs: { name, side, then map, x, y for each place }; areas: area -> map",
  ", with the skill where\n-- each recipe turns yellow and grey, and cooldowns, from the game's SkillLineAbility and\n-- SpellCooldowns tables (wago.tools, build 1.60.1.71619)"))
f:write("local R, K, P = {}, {}, {}\nlocal A = ImmersedForever.Handbook\nA.Recipes, A.Ranks, A.Places = R, K, P\n", table.concat(r,"\n"), "\nP.npcs = {\n", table.concat(npcs,"\n"), "\n}\nP.sets = {\n", table.concat(sets,"\n"), "\n}\nP.areas = { ", table.concat(ar,", "), " }\n"); f:close()
print("spells", nspell, "recipes", stats.n, "nocolour", stats.nocol, stats.ex, "taught, no trainer place", stats.notr, "npcs", #npcs, "no position", nopos, "sets", #sets, "slow", stats.cd, stats.cdx)
for k,v in pairs(stats.codes) do io.write(k,"=",v," ") end print()
