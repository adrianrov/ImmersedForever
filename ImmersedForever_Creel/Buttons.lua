-- Creel's buttons, only while fishing and only while the game has the pad
-- (no bags, map or window of ours open):
--   the cast button (R2 to start; A or X in the settings): casts Fishing;
--     with the line out, interacts with the soft target, the bobber, to hook
--     it. In a fight it puts your weapons back (an /equipslot macro).
--   Y: your best lure on the pole.
--   B: ends fishing.
-- A secure state driver sets the bindings (as the core's Shoot.lua does), so
-- a fight starting can still change them: then only the cast button stays
-- ours, as "weapons back", and B and Y are the game's again. Out of a fight
-- everything goes back to the game the moment fishing ends.
local IMF = ImmersedForever
local C = IMF.Creel

local B = {}
C.Buttons = B

local function S() return IMF.DB("creel") end

-- A hidden secure button running a macro, on the edge the game's own
-- buttons act on (ActionButtonUseKeyDown)
local function MacroButton(name)
    local b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate,SecureHandlerBaseTemplate")
    b:SetSize(1, 1)
    b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -20, 20)
    b:SetAttribute("type", "macro")
    b:RegisterForClicks("AnyDown", "AnyUp")
    if SecureHandlerWrapScript then
        SecureHandlerWrapScript(b, "OnClick", b, [[
            if not down ~= not self:GetAttribute("ic-down") then return false end
        ]])
    end
    return b
end

B.cast = MacroButton("ImmersedForeverCreelCast")
B.lure = MacroButton("ImmersedForeverCreelLure")
B.stop = MacroButton("ImmersedForeverCreelStop")
B.weapons = MacroButton("ImmersedForeverCreelWeapons")

-- B ends fishing once its press is done (the stop button only stops a cast)
B.stop:HookScript("OnClick", function(self, _, down)
    if (not down) ~= (not self:GetAttribute("ic-down")) then return end
    C_Timer.After(0, function() C.Stop("stop") end)
end)

-- The driver: the bindings from its attributes, again whenever one changes
-- or a fight starts or ends
local driver = CreateFrame("Frame", "ImmersedForeverCreelDriver", UIParent, "SecureHandlerStateTemplate")
driver:SetAttribute("ic-eval", [[
    self:ClearBindings()
    if not self:GetAttribute("ic-on") then return end
    local castKey = self:GetAttribute("ic-castkey")
    if self:GetAttribute("state-fight") == "on" then
        if self:GetAttribute("ic-weapons") then
            self:SetBindingClick(true, castKey, "ImmersedForeverCreelWeapons", "LeftButton")
        end
        return
    end
    if self:GetAttribute("ic-busy") then return end
    if self:GetAttribute("ic-line") then
        self:SetBinding(true, castKey, "INTERACTTARGET")
    else
        self:SetBindingClick(true, castKey, "ImmersedForeverCreelCast", "LeftButton")
    end
    if self:GetAttribute("ic-lure") then
        self:SetBindingClick(true, self:GetAttribute("ic-lurekey"), "ImmersedForeverCreelLure", "LeftButton")
    end
    self:SetBindingClick(true, self:GetAttribute("ic-stopkey"), "ImmersedForeverCreelStop", "LeftButton")
]])
driver:SetAttribute("_onstate-fight", [[ self:RunAttribute("ic-eval") ]])
B.driver = driver
if RegisterStateDriver then RegisterStateDriver(driver, "fight", "[combat] on; off") end

local function Eval()
    if SecureHandlerExecute then SecureHandlerExecute(driver, [[ self:RunAttribute("ic-eval") ]]) end
end

-- The keys in use now
function B.Keys()
    local s = S()
    local cast = s.castKey
    local ok = false
    for _, k in ipairs(C.KEYS) do if k[1] == cast then ok = true end end
    if not ok then cast = C.KEYS[1][1] end
    return cast, C.LURE_KEY, C.STOP_KEY
end

-- Everything from the state now (out of a fight: attributes can't change in one)
local pending = false
function B.Update()
    if IMF.InCombat() then pending = true return end
    pending = false
    local get = (C_CVar and C_CVar.GetCVar) or GetCVar
    local onDown = not (get and get("ActionButtonUseKeyDown") == "0")
    for _, b in ipairs({ B.cast, B.lure, B.stop, B.weapons }) do
        b:SetAttribute("ic-down", onDown)
        b:SetAttribute("useOnKeyDown", onDown)
    end
    B.cast:SetAttribute("macrotext", "/cast " .. C.FishingName())
    local lure = C.Gear and C.Gear.LureMacro()
    B.lure:SetAttribute("macrotext", lure)
    B.stop:SetAttribute("macrotext", "/stopcasting")
    local weapons = S().weaponsBack and C.Gear and C.Gear.WeaponsMacro() or nil
    B.weapons:SetAttribute("macrotext", weapons)
    local cast, lureKey, stop = B.Keys()
    driver:SetAttribute("ic-castkey", cast)
    driver:SetAttribute("ic-lurekey", lureKey)
    driver:SetAttribute("ic-stopkey", stop)
    driver:SetAttribute("ic-lure", lure and true or nil)
    driver:SetAttribute("ic-weapons", weapons and true or nil)
    driver:SetAttribute("ic-line", C.line and true or nil)
    driver:SetAttribute("ic-on", (C.on and C.Usable()) and true or nil)
    B.state = { on = C.on, line = C.line, cast = cast, lure = lure ~= nil, weapons = weapons ~= nil }
    Eval()
end

---------------------------------------------------------------------------
-- Who else has the pad: the game's gamepad windows (bags, map...) and our
-- own windows lending our keys (the quick menu, the settings, Signet...).
-- Watched out of a fight; in one they close.
---------------------------------------------------------------------------
local lenders = {}
local function GameHasPad()
    local manager = GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
    if not (manager and manager.IsOnlyCoreBindingSetActive) then return false end
    local ok, only = pcall(manager.IsOnlyCoreBindingSetActive, manager)
    return ok and only == false
end

local busyNow
function B.UpdateBusy()
    if IMF.InCombat() then return end
    local busy = (next(lenders) ~= nil or GameHasPad()) and true or nil
    if busy == busyNow then return end
    busyNow = busy
    driver:SetAttribute("ic-busy", busy)
    Eval()
end
function B.Busy() return busyNow == true end

local function Ours(key)
    local cast, lure, stop = B.Keys()
    return key == cast or key == lure or key == stop
end
function B.Lent(owner, _, key)
    if owner == driver or not Ours(key) then return end
    lenders[owner] = true
    B.UpdateBusy()
end
function B.Cleared(owner)
    if owner == driver or not lenders[owner] then return end
    lenders[owner] = nil
    B.UpdateBusy()
end
if hooksecurefunc then
    hooksecurefunc("SetOverrideBindingClick", B.Lent)
    hooksecurefunc("SetOverrideBinding", B.Lent)
    hooksecurefunc("ClearOverrideBindings", B.Cleared)
end

local watch = CreateFrame("Frame")
local wait = 0
watch:SetScript("OnUpdate", function(_, elapsed)
    if not C.on then return end
    wait = wait - elapsed
    if wait > 0 then return end
    wait = 0.1
    B.UpdateBusy()
end)
watch:RegisterEvent("PLAYER_REGEN_ENABLED")
watch:RegisterEvent("BAG_UPDATE_DELAYED")
watch:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
watch:RegisterEvent("CVAR_UPDATE")
watch:SetScript("OnEvent", function(_, event, arg)
    if event == "CVAR_UPDATE" and arg ~= "ActionButtonUseKeyDown" then return end
    if event == "PLAYER_REGEN_ENABLED" and not pending then return end
    B.Update()
end)

IMF.OnLogin(function() B.Update() end)
