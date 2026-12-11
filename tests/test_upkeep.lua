-- Lens's food and elixir banners: a warning ahead, a banner when it runs out,
-- nothing when it's taken off early or lost to a death; in a fight, the clock
local T = ...
local IMF = T.IMF
local BN, U = IMF.Banners, IMF.Upkeep
local W = T.W

local shown, auras
local saved = {}
local function Setup()
    shown, auras = {}, {}
    saved.Show, saved.InCombat = BN.Show, IMF.InCombat
    saved.UnitAuras, saved.Item, saved.dead = _G.C_UnitAuras, _G.C_Item, _G.UnitIsDeadOrGhost
    saved.now, saved.bags = W.now, W.bags
    BN.Show = function(b) shown[#shown + 1] = b end
    IMF.InCombat = function() return saved.fight end
    saved.fight = false
    _G.UnitIsDeadOrGhost = function() return saved.deadNow end
    saved.deadNow = false
    _G.C_UnitAuras = { GetAuraDataByIndex = function(_, i) return auras[i] end }
    -- (an elixir in the bags: item 13452 casts spell 17538)
    W.bags = { [0] = { [1] = { itemID = 13452, stackCount = 2 } } }
    _G.C_Item = {
        GetItemInfoInstant = function(id) if id == 13452 then return id, "Consumable", "Elixir", "", 0, 0, 2 end end,
        GetItemSpell = function(id) if id == 13452 then return "Elixir of the Mongoose", 17538 end end,
    }
    local s = IMF.DB("banners")
    saved.enabled, saved.upkeep, saved.warn = s.enabled, s.upkeep, s.upkeepWarn
    s.enabled, s.upkeep, s.upkeepWarn = true, true, 60
    U.Reset()
    W.now = 1000
end
local function Teardown()
    BN.Show, IMF.InCombat = saved.Show, saved.InCombat
    _G.C_UnitAuras, _G.C_Item, _G.UnitIsDeadOrGhost = saved.UnitAuras, saved.Item, saved.dead
    W.now, W.bags = saved.now, saved.bags
    local s = IMF.DB("banners")
    s.enabled, s.upkeep, s.upkeepWarn = saved.enabled, saved.upkeep, saved.warn
    U.Reset()
end

local function Mongoose(ends)
    return { name = "Elixir of the Mongoose", spellId = 17538, icon = 134812, expirationTime = ends, duration = 3600 }
end
local function WellFed(ends)
    return { name = "Well Fed", spellId = 24799, icon = 136000, expirationTime = ends, duration = 900 }
end

T.test("upkeep: on by default, a minute ahead", function()
    local s = IMF.DB("banners")
    T.eq(s.upkeep, true, "upkeep")
    T.eq(s.upkeepWarn, 60, "upkeepWarn")
end)

T.test("upkeep: an elixir is learned from the bags, food by its name", function()
    Setup()
    U.Learn()
    T.eq(U.Kind("Greater Agility", 17538), "elixir", "learned by spell")
    T.eq(U.Kind("Well Fed", 1), "food", "food")
    T.eq(U.Kind("Flask of the Titans", 1), "flask", "by name")
    T.eq(U.Kind("Power Word: Fortitude", 1), nil, "anything else")
    Teardown()
end)

T.test("upkeep: warned once a minute ahead, then said when it runs out", function()
    Setup()
    U.Learn()
    auras[1] = Mongoose(2000)
    auras[2] = { name = "Power Word: Fortitude", spellId = 10938, expirationTime = 1500, duration = 1800 }
    U.Look()
    T.eq(#shown, 0, "nothing yet")
    W.now = 1945
    U.Tick()
    T.eq(#shown, 1, "warned")
    T.eq(shown[1].sub, "Elixir buff: 55 sec left", "warning")
    T.eq(shown[1].extra, "2 more in your bags", "what's left")
    U.Tick()
    T.eq(#shown, 1, "warned once")
    W.now = 2000.5
    auras[1] = nil
    U.Look()
    T.eq(#shown, 2, "ran out")
    T.eq(shown[2].title, "Elixir of the Mongoose", "title")
    T.eq(shown[2].sub, "Elixir buff ran out", "sub")
    Teardown()
end)

T.test("upkeep: taken off early, or lost to a death: nothing said", function()
    Setup()
    auras[1] = WellFed(1900)
    U.Look()
    W.now = 1200
    auras[1] = nil
    U.Look()
    T.eq(#shown, 0, "cancelled")
    auras[1] = WellFed(2100)
    U.Look()
    saved.deadNow = true
    auras[1] = nil
    W.now = 2100
    U.Look()
    U.Tick()
    T.eq(#shown, 0, "died")
    Teardown()
end)

T.test("upkeep: in a fight the clock says it; eaten again, warned afresh", function()
    Setup()
    auras[1] = WellFed(1900)
    U.Look()
    W.now = 1850
    U.Tick()
    T.eq(#shown, 1, "warned")
    auras[1] = WellFed(2800)    -- (eaten again)
    U.Look()
    saved.fight = true
    auras[1] = { name = "secret" }
    W.now = 2750
    U.Tick()
    T.eq(#shown, 2, "warned again for the new one")
    W.now = 2801
    U.Tick()
    T.eq(#shown, 3, "ran out in the fight")
    T.eq(shown[3].sub, "Food buff ran out", "food")
    U.Tick()
    T.eq(#shown, 3, "said once")
    Teardown()
end)
