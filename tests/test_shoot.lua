-- Core Shoot.lua: X shoots the wand / keeps attacking on a living enemy target
local T = ...
local IMF = T.IMF
local S = IMF.Shoot

local saved = {}
local NAMES = { "GetInventoryItemID", "C_Item", "C_Spell", "GamepadMainActionBarFrame", "RegisterStateDriver",
    "UnitClass", "ImprovedForeverDB", "GamepadSharedUtility", "Enum", "GetSpellInfo" }
local attrs, button, conditions

local function Bar(name)
    return { Right = { ActionButton1 = { GetName = function() return name end } } }
end

local function Setup(opts)
    opts = opts or {}
    for _, k in ipairs(NAMES) do saved[k] = rawget(_G, k) end
    saved.InCombat = IMF.InCombat
    IMF.InCombat = function() return opts.combat or false end
    _G.GetInventoryItemID = function(_, slot) return slot == 18 and opts.ranged or nil end
    _G.C_Item = { GetItemInfoInstant = function(id)
        if id == 5240 then return id, "Weapon", "Wand", "", 1, 2, 19 end
        return id, "Weapon", "Bow", "", 1, 2, 2
    end }
    _G.C_Spell = { GetSpellInfo = function(id) if id == 5019 and opts.learned ~= false then return { name = "Shoot" } end end,
        GetSpellTexture = function() return 135463 end }
    _G.GamepadMainActionBarFrame = { PageUnit = { actionBars = {
        topBar = Bar("GPTop1"), leftBar = Bar("GPLeft1"), rightBar = Bar("GPRight1"), bottomBar = Bar("GPBottom1") } } }
    if opts.noBar then rawset(_G, "GamepadMainActionBarFrame", nil) end
    _G.GetSpellInfo = function() return nil end
    conditions = {}
    _G.RegisterStateDriver = function(_, _, c) conditions[#conditions + 1] = c end
    _G.UnitClass = function() return "Priest", opts.class or "PRIEST" end
    _G.ImprovedForeverDB = opts.ifdb
    _G.GamepadSharedUtility = nil
    _G.Enum = { ItemClass = { Weapon = 2 }, ItemWeaponSubclass = { Wand = 19 } }
    attrs, button = {}, {}
    rawset(S.driver, "SetAttribute", function(_, k, v) attrs[k] = v end)
    rawset(S.button, "SetAttribute", function(_, k, v) button[k] = v end)
    local s = IMF.DB("interact")
    s.wand, s.wandCombat, s.attack = opts.wand or false, opts.wandCombat or false, opts.attack or false
end

local function Teardown()
    for _, k in ipairs(NAMES) do rawset(_G, k, saved[k]) end
    IMF.InCombat = saved.InCombat
    local s = IMF.DB("interact")
    s.wand, s.wandCombat, s.attack = false, false, false
end

local function Run(name, opts, fn)
    T.test(name, function()
        Setup(opts)
        local ok, err = pcall(fn)
        Teardown()
        if not ok then error(err, 0) end
    end)
end

Run("off by default: X stays the game's", {}, function()
    T.eq(IMF.DEFAULTS.interact.wand, false, "wand default")
    T.eq(IMF.DEFAULTS.interact.attack, false, "attack default")
    local line, why = S.Macro()
    T.eq(line, nil, "no macro")
    T.eq(why, "off", "why")
    S.Apply()
    T.eq(attrs["ic-on"], nil, "driver off")
end)

Run("with a wand, X casts !Shoot at the target, triggers click the game's layer buttons",
    { wand = true, ranged = 5240 }, function()
    local line, what, layers = S.Macro()
    T.eq(line, "/cast [@target,harm,nodead] !Shoot", "macro")
    T.eq(what, "shoot", "what")
    T.eq(layers.LT, "/click GPLeft1 LeftButton true", "L2")
    T.eq(layers.RT, "/click GPRight1 LeftButton true", "R2")
    T.eq(layers.LTRT, "/click GPBottom1 LeftButton true", "both")
    S.Apply()
    T.eq(attrs["ic-on"], true, "driver on")
    T.eq(attrs["ic-key"], "PAD3", "on X")
    T.eq(attrs["ic-button"], "ImmersedForeverShootButton", "our button")
    T.eq(button["ic-macro"], line, "button macro")
    T.eq(conditions[#conditions], "[@target,harm,nodead] on; off", "only a living enemy target")
end)

Run("only in a fight adds [combat]", { wand = true, wandCombat = true, ranged = 5240 }, function()
    T.eq(S.Condition("shoot"), "[combat,@target,harm,nodead] on; off", "condition")
    T.eq(S.Condition("attack"), "[@target,harm,nodead] on; off", "the swing isn't held to a fight")
end)

Run("no wand: X stays the game's unless X keeps attacking", { wand = true, ranged = 2504 }, function()
    local line, why = S.Macro()
    T.eq(line, nil, "no macro")
    T.eq(why, "no wand in the ranged slot", "why")
    IMF.DB("interact").attack = true
    local line2, what = S.Macro()
    T.eq(line2, "/startattack [@target,harm,nodead]", "attack macro")
    T.eq(what, "attack", "what")
end)

Run("a wand but Shoot not learned", { wand = true, ranged = 5240, learned = false }, function()
    local line, why = S.Macro()
    T.eq(line, nil, "no macro")
    T.eq(why, "Shoot isn't learned", "why")
end)

Run("the wand wins over the swing", { wand = true, attack = true, ranged = 5240 }, function()
    local _, what = S.Macro()
    T.eq(what, "shoot", "what")
end)

Run("a druid's form, a rogue's stealth keep X the game's", { attack = true, class = "DRUID" }, function()
    T.eq(S.Condition("attack"), "[@target,harm,nodead,noform] on; off", "druid")
    _G.UnitClass = function() return "Rogue", "ROGUE" end
    T.eq(S.Condition("attack"), "[@target,harm,nodead,nostealth] on; off", "rogue")
end)

Run("steps aside while Improved Forever's own is on", { wand = true, ranged = 5240,
    ifdb = { wandShoot = true } }, function()
    local line, why = S.Macro()
    T.eq(line, nil, "no macro")
    T.eq(why, "Improved Forever's own is on", "why")
    _G.ImprovedForeverDB = { wandShoot = true, padOverrides = false }
    T.ok(S.Macro() ~= nil, "theirs switched off: ours")
end)

Run("the game's bar not up: nothing", { wand = true, ranged = 5240, noBar = true }, function()
    T.eq(S.Macro(), nil, "no macro")
end)

Run("a window of ours lending X takes it back until it lets go", { wand = true, ranged = 5240 }, function()
    S.Apply()
    local owner = {}
    S.Lent(owner, true, "PAD1")
    T.eq(S.Busy(), false, "another key: not busy")
    S.Lent(owner, true, "PAD3")
    T.eq(S.Busy(), true, "X lent")
    T.eq(attrs["ic-busy"], true, "driver told")
    S.Cleared(owner)
    T.eq(S.Busy(), false, "given back")
    T.eq(attrs["ic-busy"], nil, "driver told again")
end)

Run("one of the game's pad windows has the pad", { wand = true, ranged = 5240 }, function()
    local only = false
    _G.GamepadSharedUtility = { InputBindingManager = { IsOnlyCoreBindingSetActive = function() return only end } }
    S.UpdateBusy()
    T.eq(S.Busy(), true, "bags open")
    only = true
    S.UpdateBusy()
    T.eq(S.Busy(), false, "back in the world")
end)

Run("in a fight the settings wait for its end", { wand = true, ranged = 5240, combat = true }, function()
    S.Apply()
    T.eq(attrs["ic-on"], nil, "not applied in a fight")
end)

Run("the settings page lists the three switches", {}, function()
    local found = {}
    for _, tab in ipairs(IMF.Options.tabs or {}) do
        for _, page in ipairs(tab.pages) do
            if page.name == "Controller" then
                for _, item in ipairs(page.items) do found[item.field or "?"] = true end
            end
        end
    end
    T.ok(found.wand and found.wandCombat and found.attack, "wand, wandCombat, attack on the Controller page")
end)

Run("a fight starting gives X back to the wand whoever had it", { wand = true, ranged = 5240 }, function()
    S.Apply()
    local owner = {}
    S.Lent(owner, true, "PAD3")
    T.eq(attrs["ic-busy"], true, "lent")
    T.W.Fire("PLAYER_REGEN_DISABLED")
    T.eq(attrs["ic-busy"], nil, "ours in the fight")
    S.Cleared(owner)
end)
