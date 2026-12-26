-- Your pet on the gamepad bar. The game has two menus for a hunter's or a
-- warlock's pet: L1 + L2 its commands (attack, follow, passive...), R1 + R2
-- its abilities. Each opens a wheel you point at with the right stick, off
-- where the game's own bar sits, and any button closes it (after running
-- whatever your bar has there). Here the open menu is a page of our bar: the
-- commands on the D-pad and the face buttons, one press each. The right stick
-- still picks, as in the game.
--
-- How: the game still opens and closes its menu. A secure handler parented to
-- it borrows the eight buttons while it's shown (in a fight too) and gives
-- them back as it hides; each clicks a secure button of ours that runs one
-- slot of the pet bar. (ConsolePort's pet ring casts by slot the same way.)
--
-- Also here: the game shows its L1 + L2 button only when your pet arrives
-- with its commands already known, and never looks again. When they come a
-- moment late the button stays hidden, and L1 + L2 does nothing. It's shown
-- again here, from secure code. /imf pet says what all this sees.
local IMF = ImmersedForever
local Secret = IMF.Secret

local P = IMF.Module("PetBar")

local SLOTS = 10
-- (the bar's order: D-pad left, up, right, down, then the face buttons')
local KEYS = { "PADDLEFT", "PADDUP", "PADDRIGHT", "PADDDOWN", "PAD3", "PAD4", "PAD2", "PAD1" }

-- Each place's command: the pet bar's names for it, the first your pet has.
-- slash: runs it when it isn't on your pet bar (Stay isn't in the game's
-- wheel at all)
local COMMANDS = {
    { tokens = { "PET_ACTION_WAIT" }, slash = "SLASH_PET_STAY1", icon = "PET_WAIT_TEXTURE" },
    { tokens = { "PET_ACTION_ATTACK" }, slash = "SLASH_PET_ATTACK1", icon = "PET_ATTACK_TEXTURE" },
    { tokens = { "PET_ACTION_MOVE_TO" } },
    { tokens = { "PET_ACTION_FOLLOW" }, slash = "SLASH_PET_FOLLOW1", icon = "PET_FOLLOW_TEXTURE" },
    { tokens = { "PET_MODE_AGGRESSIVE" } },
    { tokens = { "PET_MODE_ASSIST" } },
    { tokens = { "PET_MODE_DEFENSIVEASSIST", "PET_MODE_DEFENSIVE" }, slash = "SLASH_PET_DEFENSIVE1",
        icon = "PET_DEFENSIVE_TEXTURE" },
    { tokens = { "PET_MODE_PASSIVE" }, slash = "SLASH_PET_PASSIVE1", icon = "PET_PASSIVE_TEXTURE" },
}
-- The abilities, in your pet bar's order: the face buttons first
local ABILITY_PLACES = { 5, 6, 7, 8, 1, 2, 3, 4 }

local PAGES = {
    commands = { popup = "GamepadPetActionFlyout", title = "Pet commands" },
    abilities = { popup = "GamepadPetSpellFlyout", title = "Pet abilities" },
}
P.pages = PAGES

---------------------------------------------------------------------------
-- What the pet bar holds
---------------------------------------------------------------------------
-- A slot now: nil when empty, else its icon, whether it's on, casts by
-- itself, is usable, is out of range, and its cooldown. In a fight the game
-- may hide some of it (secret): the icon then is the last one seen.
local icons = {}
function P.Slot(slot)
    local ok, name, texture, isToken, active, _, auto, spell, checks, inRange = pcall(GetPetActionInfo, slot)
    if not ok then return nil end
    if not Secret(name) and name == nil then return nil end
    if not Secret(isToken) and isToken and not Secret(texture) and texture then texture = _G[texture] end
    if Secret(texture) and not Secret(isToken) and isToken then texture = icons[slot] end
    -- (a secret one can be drawn, never tested)
    if not Secret(texture) then
        if texture then icons[slot] = texture else texture = icons[slot] end
    end
    local look = {
        icon = texture,
        active = not Secret(active) and active and true or false,
        auto = not Secret(auto) and auto and true or false,
        far = not Secret(checks) and not Secret(inRange) and checks and inRange == false or false,
        usable = true,
    }
    if not Secret(name) then look.name = name end
    if not Secret(isToken) then look.token = isToken and true or false end
    look.ability = Secret(spell) or spell ~= nil
    local okU, usable = pcall(GetPetActionSlotUsable, slot)
    if okU and not Secret(usable) and not usable then look.usable = false end
    local okC, start, duration = pcall(GetPetActionCooldown, slot)
    if okC then look.start, look.duration = start, duration end
    return look
end

local function HasPet() return IMF.Flag(UnitExists, "pet") end

-- The pet bar's commands by name, and its abilities' slots
local function Read()
    local tokens, abilities = {}, {}
    for slot = 1, SLOTS do
        local look = P.Slot(slot)
        if look and look.token and look.name then
            tokens[look.name] = slot
        elseif look and look.ability then
            abilities[#abilities + 1] = slot
        end
    end
    return tokens, abilities
end

-- Each place of a page: { slot } or { slash, icon } or nothing
function P.PlanCommands(tokens)
    local plan = {}
    for i, c in ipairs(COMMANDS) do
        for _, token in ipairs(c.tokens) do
            if tokens[token] and not plan[i] then plan[i] = { slot = tokens[token] } end
        end
        local slash = c.slash and _G[c.slash]
        if not plan[i] and type(slash) == "string" then plan[i] = { slash = slash, icon = _G[c.icon] } end
    end
    return plan
end
function P.PlanAbilities(slots)
    local plan = {}
    for n, place in ipairs(ABILITY_PLACES) do
        if slots[n] then plan[place] = { slot = slots[n] } end
    end
    return plan
end

-- Whether your pet is attacking (the game blinks its button while it is)
function P.Attacking()
    for slot = 1, SLOTS do
        local look = P.Slot(slot)
        if look and look.token and look.name == "PET_ACTION_ATTACK" then return look.active end
    end
    return false
end

---------------------------------------------------------------------------
-- The secure pieces: a button for each place of each page, and the handler
-- that lends them the pad while the game's menu is up
---------------------------------------------------------------------------
for id, page in pairs(PAGES) do
    page.id, page.plan, page.buttons = id, {}, {}
    for i = 1, #KEYS do
        local name = "ImmersedForeverPet_" .. id .. i
        local b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
        b:SetSize(1, 1)
        b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -20, 20)
        -- (on the press: the game's menu closes a frame later)
        b:RegisterForClicks("AnyDown")
        b:SetAttribute("useOnKeyDown", true)
        page.buttons[i] = b
    end
end

local LEND = [[
    self:ClearBindings()
    if self:GetAttribute("ic-on") then
        for i = 1, 8 do
            self:SetBindingClick(true, self:GetAttribute("ic-key" .. i), self:GetAttribute("ic-button" .. i), "LeftButton")
        end
    end
]]

local function Hook(page)
    local popup = _G[page.popup]
    if page.handler or type(popup) ~= "table" then return end
    local h = CreateFrame("Frame", "ImmersedForeverPetPage_" .. page.id, popup, "SecureHandlerShowHideTemplate")
    for i, key in ipairs(KEYS) do
        h:SetAttribute("ic-key" .. i, key)
        h:SetAttribute("ic-button" .. i, page.buttons[i]:GetName())
    end
    h:SetAttribute("_onshow", LEND)
    h:SetAttribute("_onhide", [[ self:ClearBindings() ]])
    page.handler = h
end

local function Fill(page, plan)
    page.plan = plan
    for i, b in ipairs(page.buttons) do
        local e = plan[i]
        -- (nothing there: the press only closes the menu)
        b:SetAttribute("type", e and (e.slot and "pet" or "macro") or nil)
        b:SetAttribute("action", e and e.slot or nil)
        b:SetAttribute("macrotext", e and e.slash or nil)
    end
end

-- The game's L1 + L2 button, shown when your pet has commands and it isn't
local function MenuButton()
    local main = _G.GamepadMainActionBarFrame
    local pu = main and main.PageUnit
    return pu and pu.LeftClassAction
end
local reviver = CreateFrame("Frame", "ImmersedForeverPetReviver", UIParent, "SecureHandlerStateTemplate")
reviver:SetAttribute("ic-show", [[
    local b = self:GetFrameRef("menu")
    if b and not b:IsShown() then b:Show(true) end
]])
reviver:SetAttribute("_onstate-pet", [[ if newstate == "on" then self:RunAttribute("ic-show") end ]])
P.revived = 0

local function PetClass()
    local _, class = UnitClass("player")
    return class == "HUNTER" or class == "WARLOCK"
end

local reviving = false
local function Revive(tokens)
    if not PetClass() then return end
    local b = MenuButton()
    if not b then return end
    if not reviving and SecureHandlerSetFrameRef then
        reviving = true
        SecureHandlerSetFrameRef(reviver, "menu", b)
        -- (a pet called in a fight, where only this may show it)
        RegisterStateDriver(reviver, "pet", "[@pet,exists] on; off")
    end
    if HasPet() and next(tokens) and not b:IsShown() and SecureHandlerExecute then
        SecureHandlerExecute(reviver, [[ self:RunAttribute("ic-show") ]])
        P.revived = P.revived + 1
    end
end

-- On the bar (ours up, and the setting), or the game's wheel
function P.OnBar()
    local s = IMF.DB("bar")
    return s.enabled and s.petMenu ~= "wheel"
end

-- Set up again from the pet bar and the settings (out of a fight; in one,
-- after it: the pages keep the slots they had)
local pending = false
function P.Refresh()
    if InCombatLockdown() then pending = true return end
    pending = false
    if not PetClass() then return end
    local tokens, abilities = Read()
    for _, page in pairs(PAGES) do
        Hook(page)
        if page.handler then page.handler:SetAttribute("ic-on", P.OnBar() and true or nil) end
    end
    -- (no pet: the last one's kept, for one called in a fight)
    if HasPet() or not P.filled then
        P.filled = true
        Fill(PAGES.commands, P.PlanCommands(tokens))
        Fill(PAGES.abilities, P.PlanAbilities(abilities))
    end
    Revive(tokens)
end
P.Apply = P.Refresh

---------------------------------------------------------------------------
-- For the bar
---------------------------------------------------------------------------
local function Up(page)
    local popup = _G[page.popup]
    return page.handler ~= nil and popup and popup:IsShown() == true and popup or nil
end

-- The page to draw now (nil: none), and the slot the right stick points at
function P.Open()
    if not P.OnBar() then return nil end
    for _, page in pairs(PAGES) do
        local popup = Up(page)
        if popup then
            local picked = popup.selection
            return page, type(picked) == "table" and picked.petActionID or nil
        end
    end
end

-- What a place shows: P.Slot's answer, or a command that isn't on the pet bar
function P.Look(page, i)
    local e = page.plan[i]
    if not e then return nil end
    if e.slot then return P.Slot(e.slot), e.slot end
    return { icon = e.icon, usable = HasPet() }
end

-- Whether this is the game's L1 + L2 button for your pet (its portrait)
function P.IsMenu(native)
    return native ~= nil and PetClass() and native == MenuButton()
end
-- The pet bar slot a game button runs: the R1 + R2 one with a single
-- ability, or a button of the possessed creature's bar
function P.SlotOf(native)
    if native.isGamepadPossessBarButton == true then return native:GetID() end
    if type(native.petActionID) == "number" then return native.petActionID end
end

-- The game's wheels: away while the page is on our bar; when they're used,
-- their middle button (faded with the game's bar) comes back while they're open
function P.FadeWheels(pu, barHidden)
    local onBar = P.OnBar() and barHidden
    for id, page in pairs(PAGES) do
        if page.handler then
            IMF.Fade(_G[page.popup], onBar and true or false)
            if barHidden then
                IMF.Fade(pu[id == "commands" and "LeftClassAction" or "RightClassAction"], onBar or not Up(page))
            end
        end
    end
end

---------------------------------------------------------------------------
-- Kept up with the pet
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("PET_BAR_UPDATE")
ev:RegisterEvent("PET_UI_UPDATE")
ev:RegisterUnitEvent("UNIT_PET", "player")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" and not pending then return end
    P.Refresh()
end)
IMF.OnLogin(function()
    P.Refresh()
    -- (the game's gamepad bar, and a pet already out, come up a moment after login)
    C_Timer.After(2, P.Refresh)
end)

---------------------------------------------------------------------------
-- /imf pet
---------------------------------------------------------------------------
function P.Probe(say)
    if not PetClass() then say("The game has no pet menus for your class.") return end
    local b = MenuButton()
    say(("Pet out: %s. The game's L1 + L2 button: %s (shown by us %d times). Menu on: %s."):format(
        HasPet() and "yes" or "no", not b and "missing" or (b:IsShown() and "shown" or "hidden"), P.revived,
        P.OnBar() and "the bar" or "the game's wheel"))
    for _, id in ipairs({ "commands", "abilities" }) do
        local page = PAGES[id]
        local list = {}
        for i, key in ipairs(KEYS) do
            local e = page.plan[i]
            if e then list[#list + 1] = key .. "=" .. tostring(e.slot or e.slash) end
        end
        say(("%s (%s): %s"):format(page.title, page.handler and "ready" or "the game's menu is missing",
            #list > 0 and table.concat(list, ", ") or "nothing"))
    end
    for slot = 1, SLOTS do
        local look = P.Slot(slot)
        if look then
            say(("  slot %d: %s%s%s%s"):format(slot, tostring(look.name), look.token and " (command)" or "",
                look.active and ", on" or "", look.auto and ", casts by itself" or ""))
        end
    end
end
IMF.Command("pet", function() P.Probe(IMF.Print) end, "/imf pet - what the gamepad bar sees of your pet's commands")
if IMF.ReportPart then IMF.ReportPart("Pet menus", function(say) P.Probe(say) end) end
