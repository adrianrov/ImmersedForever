-- X shoots the wand: X (PAD3, the game's Interact on the pad) on a living enemy
-- you've targeted swings the melee weapon, and pressing it again stops the swing.
-- With "X shoots the wand" on and a wand in the ranged slot, X casts Shoot
-- instead, and a second press keeps shooting ("!Shoot" never switches it off).
-- "X keeps attacking" does the same for the melee swing (/startattack).
-- Anything else under X (loot, an NPC, an object, a corpse, nothing targeted)
-- stays the game's own press, untouched, and so does L1 / R1 + X.
-- L2 / R2 + X still run the crossbar's button of that layer: the key comes the
-- same with a trigger held, so the press clicks the game's own button there.
--
-- How: a secure state driver binds X to a hidden macro button only while
-- [@target,harm,nodead] holds (only your real target: a soft-targeted mob
-- beside a corpse you loot is never shot). It follows the target in combat too.
-- Out of a fight, X goes back to the game (or to our window) while one of the
-- game's gamepad windows has the pad, or while a window of ours (the settings,
-- the quick menu, the loot card...) has lent X. A druid in a form, a warrior in
-- a stance and a rogue in stealth have their own bar page, so there X stays the
-- game's (the L2 / R2 clicks would run the base page's slot).
-- Adapted from Improved Forever's "Square shoots the wand" and "Square always
-- attacks" (MIT, markgravity). Steps aside while Improved Forever's own are on.
-- /imf wand toggles the wand, /imf wand log tells what X would do now.
local IMF = ImmersedForever

local S = IMF.Module("Shoot")

IMF.RegisterDefaults({ interact = { wand = false, wandCombat = false, attack = false } })

local KEY = "PAD3"
local RANGED_SLOT = 18
local SHOOT_ID = 5019       -- Shoot (a wand): by ID, the name is the client's language's

---------------------------------------------------------------------------
-- What X would run
---------------------------------------------------------------------------
function S.Wielding()
    local id = GetInventoryItemID and GetInventoryItemID("player", RANGED_SLOT)
    if not id or not (C_Item and C_Item.GetItemInfoInstant) then return false end
    local ok, _, _, _, _, _, class, subclass = pcall(C_Item.GetItemInfoInstant, id)
    if not ok then return false end
    local weapon = Enum and Enum.ItemClass and Enum.ItemClass.Weapon or 2
    local wand = Enum and Enum.ItemWeaponSubclass and Enum.ItemWeaponSubclass.Wand or 19
    return class == weapon and subclass == wand
end

function S.ShootName()
    local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(SHOOT_ID)
    local name = type(info) == "table" and info.name or (GetSpellInfo and GetSpellInfo(SHOOT_ID))
    return type(name) == "string" and name ~= "" and name or nil
end

-- The game's crossbar button under X (the first of the face group) for a
-- trigger layer: L2 the left bar, R2 the right, both the bottom. Its name, as a
-- /click needs; nil while the bars aren't up.
local BARS = { [""] = "topBar", LT = "leftBar", RT = "rightBar", LTRT = "bottomBar" }
function S.GameButton(layer)
    local main = _G.GamepadMainActionBarFrame
    local bars = main and main.PageUnit and main.PageUnit.actionBars
    local bar = bars and bars[BARS[layer]]
    local button = bar and bar.Right and bar.Right.ActionButton1
    local name = button and button.GetName and button:GetName()
    return type(name) == "string" and name or nil
end

-- Improved Forever's own wand / attack on Square (the same press): theirs is on
function S.OtherOwner()
    local db = _G.ImprovedForeverDB
    if type(db) ~= "table" or db.padOverrides == false then return nil end
    if db.wandShoot == true or db.squareAttack == true then return "Improved Forever" end
    return nil
end

-- The macro X runs, what it does ("shoot" / "attack"), and the L2 / R2 clicks;
-- nil (and why) when X stays the game's
function S.Macro()
    local s = IMF.DB("interact")
    if not (s.wand or s.attack) then return nil, "off" end
    local other = S.OtherOwner()
    if other then return nil, other .. "'s own is on" end
    if not S.GameButton("") then return nil, "the game's gamepad bar isn't up" end
    local line, what
    local name = s.wand and S.Wielding() and S.ShootName()
    if name then
        line, what = "/cast [@target,harm,nodead] !" .. name, "shoot"
    elseif s.attack then
        line, what = "/startattack [@target,harm,nodead]", "attack"
    else
        return nil, S.Wielding() and "Shoot isn't learned" or "no wand in the ranged slot"
    end
    local layers = {}
    for _, layer in ipairs({ "LT", "RT", "LTRT" }) do
        local b = S.GameButton(layer)
        layers[layer] = b and ("/click " .. b .. " LeftButton true") or nil
    end
    return line, what, layers
end

-- Shoot's icon while X would shoot the target (Lens draws it on X's tile), and
-- whether the wand is firing now
function S.Icon()
    if not S.state.on or S.state.what ~= "shoot" or S.Busy() then return nil end
    if IMF.DB("interact").wandCombat and not (UnitAffectingCombat and UnitAffectingCombat("player")) then return nil end
    if not (UnitExists and UnitExists("target") and UnitCanAttack and UnitCanAttack("player", "target"))
        or (UnitIsDead and UnitIsDead("target")) then
        return nil
    end
    local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(SHOOT_ID)
    if not tex and GetSpellTexture then tex = GetSpellTexture(SHOOT_ID) end
    local name = S.ShootName()
    local firing = name and IsAutoRepeatSpell and IsAutoRepeatSpell(name) and true or false
    return tex, firing
end

-- The state driver's condition: [combat,] (only in a fight) [@target,harm,nodead]
-- and the class's own page left out
local PAGED = { DRUID = ",noform", WARRIOR = ",noform", ROGUE = ",nostealth" }
function S.Condition(what)
    local s = IMF.DB("interact")
    local combat = (what == "shoot" and s.wandCombat) and "combat," or ""
    local _, class = UnitClass("player")
    return "[" .. combat .. "@target,harm,nodead" .. (PAGED[class] or "") .. "] on; off"
end

---------------------------------------------------------------------------
-- The secure pieces
---------------------------------------------------------------------------
local function PadIndex(button)
    local f = C_GamePad and C_GamePad.ButtonBindingToIndex
    local ok, index = false, nil
    if f then ok, index = pcall(f, button) end
    return (ok and type(index) == "number") and index + 1 or nil
end

-- The hidden button X clicks: on the edge the game's own buttons act on, a
-- trigger held runs that layer's game button, else the macro
local button = CreateFrame("Button", "ImmersedForeverShootButton", UIParent,
    "SecureActionButtonTemplate,SecureHandlerBaseTemplate")
button:SetSize(1, 1)
button:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -20, 20)
button:SetAttribute("type", "macro")
button:RegisterForClicks("AnyDown", "AnyUp")
if SecureHandlerWrapScript then
    SecureHandlerWrapScript(button, "OnClick", button, [[
        if not down ~= not self:GetAttribute("ic-down") then return false end
        local state = GetGamePadState()
        local pad = state and state.buttons
        local lt, rt = self:GetAttribute("ic-lt"), self:GetAttribute("ic-rt")
        if pad and (lt or rt) then
            local layer = ((lt and pad[lt]) and "LT" or "") .. ((rt and pad[rt]) and "RT" or "")
            local held = layer ~= "" and self:GetAttribute("ic-layer-" .. layer)
            if held then
                self:SetAttribute("macrotext", held)
                return
            end
        end
        self:SetAttribute("macrotext", self:GetAttribute("ic-macro"))
    ]])
end
S.button = button

-- The driver: X bound to the button only while the condition holds and nothing
-- else has the pad
local driver = CreateFrame("Frame", "ImmersedForeverShootDriver", UIParent, "SecureHandlerStateTemplate")
driver:SetAttribute("ic-eval", [[
    self:ClearBindings()
    if self:GetAttribute("ic-on") and not self:GetAttribute("ic-busy") and self:GetAttribute("state-shoot") == "on" then
        self:SetBindingClick(true, self:GetAttribute("ic-key"), self:GetAttribute("ic-button"), "LeftButton")
    end
]])
driver:SetAttribute("_onstate-shoot", [[ self:RunAttribute("ic-eval") ]])
S.driver = driver

local function Eval()
    if SecureHandlerExecute then SecureHandlerExecute(driver, [[ self:RunAttribute("ic-eval") ]]) end
end

local registered
S.state = { on = false }

-- Sets it all up again from the settings (out of a fight; in one, after it)
local pending = false
function S.Apply()
    if IMF.InCombat() then pending = true return end
    pending = false
    local line, what, layers = S.Macro()
    S.state.what, S.state.why = what, (not line) and what or nil
    if not line then
        S.state.on = false
        driver:SetAttribute("ic-on", nil)
        Eval()
        return
    end
    local get = (C_CVar and C_CVar.GetCVar) or GetCVar
    local onDown = not (get and get("ActionButtonUseKeyDown") == "0")
    button:SetAttribute("ic-down", onDown)
    button:SetAttribute("useOnKeyDown", onDown)
    button:SetAttribute("ic-macro", line)
    button:SetAttribute("ic-lt", PadIndex("PADLTRIGGER"))
    button:SetAttribute("ic-rt", PadIndex("PADRTRIGGER"))
    for _, layer in ipairs({ "LT", "RT", "LTRT" }) do button:SetAttribute("ic-layer-" .. layer, layers[layer]) end
    local condition = S.Condition(what)
    if registered ~= condition then
        registered = condition
        RegisterStateDriver(driver, "shoot", condition)
    end
    driver:SetAttribute("ic-key", KEY)
    driver:SetAttribute("ic-button", button:GetName())
    driver:SetAttribute("ic-on", true)
    S.state.on = true
    Eval()
end

---------------------------------------------------------------------------
-- Who else has X: our windows lend it with their own override bindings, the
-- game's gamepad windows (bags, map) take the pad. Watched out of a fight
-- (they open only then); in a fight X is ours whenever the target is.
---------------------------------------------------------------------------
local lenders = {}
local function GameHasPad()
    local manager = GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
    if not (manager and manager.IsOnlyCoreBindingSetActive) then return false end
    local ok, only = pcall(manager.IsOnlyCoreBindingSetActive, manager)
    return ok and only == false
end

local busyNow
local function UpdateBusy()
    if IMF.InCombat() then return end
    local busy = (next(lenders) ~= nil or GameHasPad()) and true or nil
    if busy == busyNow then return end
    busyNow = busy
    driver:SetAttribute("ic-busy", busy)
    Eval()
end
S.UpdateBusy = UpdateBusy
function S.Busy() return busyNow == true end

local function Lent(owner, _, key)
    if owner == driver or key ~= KEY then return end
    lenders[owner] = true
    UpdateBusy()
end
local function Cleared(owner)
    if owner == driver or not lenders[owner] then return end
    lenders[owner] = nil
    UpdateBusy()
end
S.Lent, S.Cleared = Lent, Cleared
if hooksecurefunc then
    hooksecurefunc("SetOverrideBindingClick", Lent)
    hooksecurefunc("SetOverrideBinding", Lent)
    hooksecurefunc("ClearOverrideBindings", Cleared)
end

local watch = CreateFrame("Frame")
local wait = 0
watch:SetScript("OnUpdate", function(_, elapsed)
    wait = wait - elapsed
    if wait > 0 then return end
    wait = 0.1
    UpdateBusy()
end)
watch:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
watch:RegisterEvent("SPELLS_CHANGED")
watch:RegisterEvent("PLAYER_REGEN_DISABLED")
watch:RegisterEvent("PLAYER_REGEN_ENABLED")
watch:RegisterEvent("CVAR_UPDATE")
watch:SetScript("OnEvent", function(_, event, arg)
    if event == "PLAYER_REGEN_DISABLED" then
        -- A fight starts (the last moment attributes can change): our windows
        -- close in one, so X is ours for the fight whoever had it
        if not (InCombatLockdown and InCombatLockdown()) and busyNow then
            busyNow = nil
            driver:SetAttribute("ic-busy", nil)
            Eval()
        end
        return
    end
    if event == "PLAYER_REGEN_ENABLED" then
        if pending then S.Apply() end
        return
    end
    if event == "CVAR_UPDATE" and arg ~= "ActionButtonUseKeyDown" then return end
    S.Apply()
end)

IMF.OnLogin(function()
    -- (the game's gamepad bar comes up a moment after login)
    S.Apply()
    C_Timer.After(2, S.Apply)
end)

---------------------------------------------------------------------------
-- The settings page, and /imf wand
---------------------------------------------------------------------------
function S.Page(root)
    local O = IMF.Options
    local cat, layout = O.Page(root, "Controller")
    O.Header(layout, "X on a living enemy you target. Loot, NPCs, objects: X stays the game's.")
    O.Checkbox(cat, "interact", "wand", "X shoots the wand",
        "With a wand in your ranged slot, X shoots it instead of swinging your melee weapon, and pressing it again keeps shooting. L2 / R2 + X stay the crossbar's. Also /imf wand.")
    O.Checkbox(cat, "interact", "wandCombat", "Only in a fight",
        "With \"X shoots the wand\" on, X shoots only while you're in a fight. Out of one it stays the game's press, so looting next to a mob you still target never pulls it.")
    O.Checkbox(cat, "interact", "attack", "X keeps attacking",
        "X starts your melee attack and never switches it off: pressing it again keeps attacking. With a wand and \"X shoots the wand\" on, the wand wins. Not in a druid form, a warrior stance or stealth (their own bar).")
    O.Header(layout, "/imf wand log: what X does right now, and why.")
    return cat, layout
end

function S.Describe()
    local s = IMF.DB("interact")
    local line, what = S.Macro()
    if not line then return "X is the game's own: " .. tostring(what) .. "." end
    local does = what == "shoot" and "shoots the wand" or "starts the melee attack and keeps it going"
    local when = (what == "shoot" and s.wandCombat) and " in a fight" or ""
    local busy = S.Busy() and " (a window has the pad right now)" or ""
    return "X on a living enemy you target" .. when .. " " .. does .. busy .. "."
end

IMF.Command("wand", function(rest)
    rest = (rest or ""):lower()
    if rest == "log" or rest == "why" then
        IMF.Print(S.Describe())
        return
    end
    local s = IMF.DB("interact")
    s.wand = not s.wand
    S.Apply()
    IMF.Print("X shoots the wand: " .. (s.wand and "on" or "off") .. ". " .. S.Describe())
end, "/imf wand [log] - X on an enemy shoots your wand (log: what X does now)")
