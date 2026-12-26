-- Your pet's menus on the gamepad bar: which button runs what, the tiles,
-- and the game's L1 + L2 button shown again when it was left hidden
local T = ...
local IMF = T.IMF
local P, B = IMF.PetBar, IMF.GamepadBar

local BAR = {
    { "PET_ACTION_ATTACK", "ATTACK_TEX", true, true },
    { "PET_ACTION_FOLLOW", "FOLLOW_TEX", true, false },
    { "PET_ACTION_MOVE_TO", "MOVE_TEX", true, false },
    { "Bite", "bite", false, false, true, true, 17253 },
    { "Growl", "growl", false, false, true, false, 2649 },
    nil, nil,
    { "PET_MODE_ASSIST", "ASSIST_TEX", true, false },
    { "PET_MODE_DEFENSIVEASSIST", "DEF_TEX", true, true },
    { "PET_MODE_PASSIVE", "PAS_TEX", true, false },
}
BAR[6], BAR[7] = nil, nil
local menu = { shown = false, action = 0, icon = {} }
function menu.IsShown() return menu.shown end

local function With(set, fn)
    local saved = {}
    for k, v in pairs(set) do saved[k] = { rawget(_G, k) } rawset(_G, k, v) end
    local ok, err = pcall(fn)
    for k, v in pairs(saved) do rawset(_G, k, v[1]) end
    if not ok then error(err, 0) end
end
local function World(o)
    local w = {
        UnitClass = function() return "Hunter", "HUNTER" end,
        UnitExists = function(u) return u == "pet" end,
        InCombatLockdown = function() return false end,
        GetPetActionInfo = function(i) if BAR[i] then return unpack(BAR[i], 1, 9) end end,
        GetPetActionSlotUsable = function() return true end,
        GetPetActionCooldown = function(i) if i == 4 then return 100, 8, 1 end return 0, 0, 1 end,
        issecretvalue = function() return false end,
        SLASH_PET_STAY1 = "/petstay", SLASH_PET_FOLLOW1 = "/petfollow",
        ATTACK_TEX = "attack.tga",
        GamepadMainActionBarFrame = { PageUnit = { LeftClassAction = menu } },
    }
    for k, v in pairs(o or {}) do w[k] = v end
    return w
end
local function Rec()
    local r = { calls = {} }
    return setmetatable(r, { __index = function(_, k) return function(_, ...) r.calls[k] = { ... } end end })
end
local function Tile()
    local t = Rec()
    t.icon, t.empty, t.count, t.timer, t.lit, t.cd = Rec(), Rec(), Rec(), Rec(), Rec(), Rec()
    return t
end

T.test("each command sits on its button", function()
    With(World(), function()
        P.Refresh()
        local plan = P.pages.commands.plan
        T.eq(plan[2].slot, 1, "up attacks")
        T.eq(plan[4].slot, 2, "down follows")
        T.eq(plan[3].slot, 3, "right moves to")
        T.eq(plan[1].slash, "/petstay", "left stays, though it isn't on the pet bar")
        T.eq(plan[5], nil, "X: this pet has no aggressive")
        T.eq(plan[6].slot, 8, "Y assists")
        T.eq(plan[7].slot, 9, "B defends")
        T.eq(plan[8].slot, 10, "A is passive")
    end)
end)

T.test("abilities fill the face buttons first", function()
    With(World(), function()
        P.Refresh()
        local plan = P.pages.abilities.plan
        T.eq(plan[5].slot, 4, "X") T.eq(plan[6].slot, 5, "Y") T.eq(plan[7], nil, "B") T.eq(plan[1], nil, "D-pad")
    end)
end)

T.test("in a fight nothing is set, and it catches up after", function()
    local held = P.pages.commands.plan
    With(World({ InCombatLockdown = function() return true end }), function()
        P.Refresh()
        T.eq(P.pages.commands.plan, held, "kept")
    end)
end)

T.test("a dismissed pet keeps its page for the next one", function()
    With(World(), function() P.Refresh() end)
    With(World({ UnitExists = function() return false end, GetPetActionInfo = function() end }), function()
        P.Refresh()
        T.eq(P.pages.commands.plan[2].slot, 1, "attack kept")
    end)
end)

T.test("the game's button left hidden is shown again, once needed", function()
    local ran = 0
    local w = World({ SecureHandlerExecute = function() ran = ran + 1 end, SecureHandlerSetFrameRef = function() end })
    With(w, function()
        menu.shown = false
        P.Refresh()
        T.eq(ran, 1, "shown")
        menu.shown = true
        P.Refresh()
        T.eq(ran, 1, "left alone")
        menu.shown = false
    end)
    w.GetPetActionInfo = function() end
    With(w, function() P.Refresh() end)
    T.eq(ran, 1, "a pet with no commands: not shown")
end)

T.test("a tile: icon, lit while on, auto, cooldown", function()
    With(World({ GetTime = function() return 101 end }), function()
        local t = Tile()
        B.MirrorPet(t, P.Slot(1))
        T.eq(t.icon.calls.SetTexture[1], "attack.tga", "the command's icon")
        T.eq(t.lit.calls.SetAlpha[1], 0.35, "attacking: lit")
        t = Tile()
        B.MirrorPet(t, P.Slot(4))
        T.eq(t.count.calls.SetText[1], "auto", "casts by itself")
        T.eq(t.cd.calls.SetCooldown[2], 8, "cooldown")
        t = Tile()
        B.MirrorPet(t, nil)
        T.eq(t.calls.SetAlpha[1], 0.35, "an empty place is dim")
    end)
end)

T.test("a hidden (secret) pet bar never errors", function()
    With(World({ issecretvalue = function(v) return v ~= nil end }), function()
        B.MirrorPet(Tile(), P.Slot(4))
        T.eq(P.Attacking(), false, "not told")
    end)
end)

T.test("L1 + L2 draws the pet, and a class action isn't greyed", function()
    local drawn
    With(World({
        SetPortraitTexture = function(_, u) drawn = u end,
        C_ActionBar = { IsUsableAction = function() return false, false end, IsActionInRange = function() end },
    }), function()
        local special = { IsShown = function() return true end, GetAtlas = function() end, GetTexture = function() end }
        menu.shown, menu.SpecialActionIcon = true, special
        menu.GetAlpha = function() return 1 end
        local t = Tile()
        B.Mirror(t, menu)
        T.eq(drawn, "pet", "its portrait")
        T.eq(t.lit.calls.SetAlpha[1], 0.35, "lit: it's attacking")
        local other = { action = 0, IsShown = function() return true end, GetAlpha = function() return 1 end,
            icon = { IsShown = function() return true end, GetTexture = function() return "aura" end,
                GetVertexColor = function() return 1, 1, 1 end, IsDesaturated = function() return false end } }
        t = Tile()
        B.Mirror(t, other)
        T.eq(t.icon.calls.SetDesaturated[1], false, "kept its colour")
    end)
end)

T.test("the open menu is a page of the bar, unless the wheel is chosen", function()
    local popup = { selection = { petActionID = 2 }, IsShown = function() return true end }
    local s = IMF.DB("bar")
    local was = s.petMenu
    With(World({ GamepadPetActionFlyout = popup, GamepadPetSpellFlyout = { IsShown = function() return false end } }), function()
        P.Refresh()
        s.petMenu = "bar"
        local page, picked = P.Open()
        T.eq(page, P.pages.commands, "commands")
        T.eq(picked, 2, "the stick's pick")
        local look, slot = P.Look(page, 4)
        T.eq(slot, 2, "follow") T.eq(look.active, false, "not on")
        s.petMenu = "wheel"
        T.eq(P.Open(), nil, "the game's wheel")
    end)
    s.petMenu = was
end)
