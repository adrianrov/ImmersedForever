-- The quests that lead to a spell, in order, and who starts each. Kept by
-- hand: the orders and the places were looked up one by one (Wowhead,
-- metabot.gg's pages for this game, Warcraft Tavern's trainer list), Dec
-- 2026. Quests that only send you to the first person are left out, as are
-- the places nobody could be found for. With QuestieDB installed it's asked
-- instead (Quest.lua).
--   before: the quest that teaches the spell -> every quest on the way, itself last
--           ({ a, b }: one or the other; { A =, H = }: your side's)
--   starts, ends: quest -> a person (or a thing) in who
--   who: { name, map, x, y }
local Q = {}
ImmersedForever.Handbook.QuestData = Q

local ORGRIMMAR, STORMWIND, IRONFORGE, BLUFF, DARNASSUS, UNDERCITY = 1454, 1453, 1455, 1456, 1457, 1458
local BARRENS, DUROTAR, MULGORE, MOROGH, ELWYNN, TIRISFAL = 1413, 1411, 1412, 1426, 1429, 1420
local TELDRASSIL, MOONGLADE, WESTFALL, HILLSBRAD = 1438, 1450, 1436, 1424

Q.before = {
    -- rogue: Poisons
    [2480] = { 2460, 2458, 2478, 2479, 2480 },
    [2359] = { 2360, 2359 },
    -- warrior: Defensive Stance; Berserker Stance
    [1819] = { 1819 }, [1498] = { 1498 }, [1665] = { 1639, 1640, 1665 }, [1678] = { 1678 }, [1683] = { 1683 },
    [1719] = { 1718, 1719 },
    -- paladin: Redemption; Sense Undead
    [1788] = { 1642, 1643, 1644, 1780, 1781, 1786, { 1787, 1790 }, 1788 },
    [1785] = { 1646, 1647, 1648, 1778, 1779, 1783, { 1784, 1789 }, 1785 },
    [1652] = { 1649, 1650, 1651, 1652 },
    -- hunter: Tame Beast; the rest of a pet's care
    [6082] = { 6062, 6083, 6082 }, [6081] = { 6062, 6083, 6082, 6081 },
    [6088] = { 6061, 6087, 6088 }, [6089] = { 6061, 6087, 6088, 6089 },
    [6085] = { 6064, 6084, 6085 }, [6086] = { 6064, 6084, 6085, 6086 },
    [6102] = { 6063, 6101, 6102 }, [6103] = { 6063, 6101, 6102, 6103 },
    -- shaman: the totems of earth, fire and water
    [1518] = { 1516, 1517, 1518 }, [1521] = { 1519, 1520, 1521 },
    [1527] = { 1524, 1525, 1526, 1527 },
    [96] = { 1530, 1535, 1536, 1534, 220, 63, 100, 96 },
    -- warlock: the demons
    [1504] = { 1501, 1504 }, [1471] = { 1473, 1471 }, [1689] = { 1688, 1689 },
    [1513] = { 1507, 1508, 1509, 1510, 1511, 1515, 1512, 1513 }, [1474] = { 1472, 1476, 1474 }, [1739] = { 1716, 1738, 1739 },
    [1795] = { { A = 1758, H = 1801 }, { A = 1802, H = 1803 }, { A = 1804, H = 1805 }, 1795 },
    -- druid: Bear Form, Aquatic Form, Cure Poison
    [6001] = { 5921, 5929, 5931, 6001 }, [6002] = { 5922, 5930, 5932, 6002 },
    [5061] = { 26, 29, 272, 5061 }, [31] = { 27, 28, 30, 31 },
    [6125] = { 6121, 6122, 6123, 6124, 6125 }, [6130] = { 6126, 6127, 6128, 6129, 6130 },
}

Q.who = {
    shenthul = { "Shenthul", ORGRIMMAR, 43, 53.7 },
    fizzule = { "Taskmaster Fizzule", BARRENS, 55.4, 5.6 },
    serge = { "Serge Hinott", HILLSBRAD, 61.6, 19.2 },
    shaw = { "Master Mathias Shaw", STORMWIND, 78.3, 70.7 },
    kearnen = { "Agent Kearnen", WESTFALL, 68.5, 70.1 },
    dillinger = { "Deathguard Dillinger", TIRISFAL, 58.2, 51.4 },
    uzzek = { "Uzzek", BARRENS, 61.4, 21.1 },
    burlguard = { "Harry Burlguard", STORMWIND, 77.1, 53.3 },
    bartleby = { "Bartleby", STORMWIND, 76.8, 52.5 },
    muren = { "Muren Stormpike", IRONFORGE, 70.8, 90.3 },
    elanaria = { "Elanaria", DARNASSUS, 57.3, 34.6 },
    torm = { "Torm Ragetotem", BLUFF, 57.2, 87.4, side = "H" },
    klannoc = { "Klannoc Macleod", BARRENS, 68.6, 49.2 },
    gazin = { "Gazin Tenorm", STORMWIND, 49.5, 45 },
    duthorian = { "Duthorian Rall", STORMWIND, 50.5, 47.5 },
    muiredon = { "Muiredon Battleforge", IRONFORGE, 23.5, 8.3 },
    tiza = { "Tiza Battleforge", IRONFORGE, 27.6, 12.2 },
    daphne = { "Daphne Stilwell", WESTFALL, 41.7, 89.2 },
    thotar = { "Thotar", DUROTAR, 51.8, 43.5 },
    yaw = { "Yaw Sharpmane", MULGORE, 46.9, 59.6 },
    grif = { "Grif Wildheart", MOROGH, 45.8, 53 },
    dazalar = { "Dazalar", TELDRASSIL, 56.7, 59.5 },
    canaga = { "Canaga Earthcaller", DUROTAR, 42.4, 69.2 },
    ravenfeather = { "Seer Ravenfeather", MULGORE, 44.3, 76.8 },
    kranal = { "Kranal Fiss", BARRENS, 55.9, 19.9 },
    telf = { "Telf Joolam", DUROTAR, 38.6, 59 },
    brazier = { "Brazier of the Dormant Flame", DUROTAR, 39, 58.2 },
    islen = { "Islen Waterseer", BARRENS, 65.8, 43.8 },
    ganrul = { "Gan'rul Bloodeye", ORGRIMMAR, 48.2, 45.3 },
    cazul = { "Cazul", ORGRIMMAR, 47.1, 46.4 },
    carendin = { "Carendin Halgar", UNDERCITY, 85.1, 26 },
    godrick = { "Godrick Farsan", UNDERCITY, 84.8, 14.8 },
    gakin = { "Gakin the Darkbinder", STORMWIND, 39.2, 85.2 },
    strahad = { "Strahad Farsan", BARRENS, 62.6, 35.5 },
    ruzan = { "Ruzan", DUROTAR, 42.6, 69 },
    venya = { "Venya Marthand", TIRISFAL, 31, 66.4 },
    drusilla = { "Drusilla La Salle", ELWYNN, 49.9, 42.6 },
    alamar = { "Alamar Grimm", MOROGH, 28.6, 66.1 },
    turak = { "Turak Runetotem", BLUFF, 76.5, 27.2 },
    mathrengyl = { "Mathrengyl Bearwalker", DARNASSUS, 35.4, 8.4 },
    dendrite = { "Dendrite Starblaze", MOONGLADE, 56.2, 30.6 },
}
Q.starts = {
    [2460] = "shenthul", [2458] = "shenthul", [2478] = "fizzule", [2479] = "shenthul", [2480] = "serge",
    [2360] = "shaw", [2359] = "kearnen",
    [1819] = "dillinger", [1498] = "uzzek", [1639] = "burlguard", [1640] = "bartleby", [1665] = "bartleby", [1678] = "muren",
    [1683] = "elanaria", [1718] = "torm", [1719] = "klannoc",
    [1788] = "gazin", [1785] = "muiredon", [1652] = "daphne",
    [6062] = "thotar", [6083] = "thotar", [6082] = "thotar", [6081] = "thotar",
    [6061] = "yaw", [6087] = "yaw", [6088] = "yaw", [6089] = "yaw",
    [6064] = "grif", [6084] = "grif", [6085] = "grif", [6086] = "grif",
    [6063] = "dazalar", [6101] = "dazalar", [6102] = "dazalar", [6103] = "dazalar",
    [1516] = "canaga", [1517] = "canaga", [1519] = "ravenfeather", [1520] = "ravenfeather",
    [1524] = "kranal", [1525] = "telf", [1527] = "brazier", [1530] = "islen",
    [1501] = "ganrul", [1504] = "ganrul", [1507] = "ganrul", [1508] = "cazul", [1513] = "ganrul",
    [1473] = "carendin", [1471] = "carendin", [1472] = "carendin", [1474] = "carendin",
    [1688] = "gakin", [1689] = "gakin", [1716] = "gakin", [1739] = "gakin",
    [1758] = "strahad", [1801] = "strahad", [1795] = "strahad",
    [1485] = "ruzan", [1470] = "venya", [1598] = "drusilla", [1599] = "alamar",
    [5921] = "mathrengyl", [5929] = "dendrite", [6001] = "mathrengyl", [5922] = "turak", [5930] = "dendrite", [6002] = "turak",
    [26] = "mathrengyl", [29] = "dendrite", [272] = "dendrite", [5061] = "dendrite",
    [27] = "turak", [28] = "dendrite", [30] = "dendrite", [31] = "dendrite", [6125] = "dendrite", [6130] = "dendrite",
}
Q.ends = {
    [2460] = "shenthul", [2458] = "fizzule", [2478] = "shenthul", [2479] = "serge", [2480] = "serge",
    [2360] = "kearnen", [2359] = "shaw",
    [1665] = "burlguard", [1718] = "klannoc", [1788] = "duthorian", [1785] = "tiza", [1642] = "duthorian", [1646] = "tiza",
    [1649] = "duthorian", [1652] = "duthorian",
    [6062] = "thotar", [6061] = "yaw", [6064] = "grif", [6063] = "dazalar",
    [1516] = "canaga", [1519] = "ravenfeather", [1524] = "telf", [1527] = "kranal",
    [1501] = "ganrul", [1504] = "ganrul", [1507] = "cazul", [1513] = "ganrul",
    [1473] = "carendin", [1471] = "carendin", [1472] = "godrick", [1474] = "carendin", [1689] = "gakin", [1795] = "strahad",
    [1485] = "ruzan", [1470] = "venya", [1598] = "drusilla", [1599] = "alamar",
    [5922] = "dendrite", [6001] = "mathrengyl", [6002] = "turak", [27] = "dendrite", [31] = "turak", [5061] = "mathrengyl",
    [6125] = "mathrengyl", [6130] = "turak",
}
