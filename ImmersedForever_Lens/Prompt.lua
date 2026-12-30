-- The interact prompt: over whoever or whatever your interact button would
-- act on, the button in your glyph style, the game's icon for it (talk, buy,
-- mine...) and a word for what it does. Out of reach it's the icon alone,
-- which the game greys.
-- The game puts its own prompt on its nameplate, so it went with that when
-- Lens drew its own plate (Nameplates.lua). This one stands on ours. Objects
-- (ore, chests, mailboxes) keep the game's plate for their name: there it
-- stands in the place of the game's icon.
-- What the button does is the game's choice (Blizzard_GamepadActionBars,
-- ResolveNonBindableInteract), read again here: the thing in front of you
-- when it's near enough, else your target.
local IMF = ImmersedForever
local Flag, Secret = IMF.Flag, IMF.Secret

local PR = IMF.Module("Prompt")

local KEY = "PAD3"          -- (the game's interact button in gamepad mode)
local STEP = 0.1
local HEIGHT, PAD, GAP, WORDS = 26, 5, 5, 16

local frame = CreateFrame("Frame", nil, UIParent)
frame:SetFrameStrata("BACKGROUND")
frame:SetFrameLevel(60)
frame:EnableMouse(false)
frame:Hide()
PR.frame = frame
frame.back = frame:CreateTexture(nil, "BACKGROUND")
frame.back:SetTexture(IMF.WHITE)
frame.back:SetAllPoints()
frame.button = frame:CreateTexture(nil, "ARTWORK")
frame.button:SetSize(HEIGHT - 4, HEIGHT - 4)
frame.key = IMF.Text(frame, IMF.FONT_PLAIN, WORDS, "OUTLINE")
frame.key:SetTextColor(1, 0.82, 0.45)
frame.icon = frame:CreateTexture(nil, "ARTWORK")
frame.icon:SetSize(HEIGHT - 4, HEIGHT - 4)
frame.word = IMF.Text(frame, IMF.FONT_PLAIN, WORDS, "OUTLINE")

---------------------------------------------------------------------------
-- What the button would do
---------------------------------------------------------------------------
-- By the name of the game's icon ("Crosshair_unablebuy_64": "buy")
PR.WORDS = {
    speak = "Talk", buy = "Shop", trainer = "Train", innkeeper = "Inn", taxi = "Fly", flightmaster = "Fly",
    repair = "Repair", repairnpc = "Repair", stablemaster = "Stable", mail = "Mail", directions = "Ask the way",
    quest = "Quest", questturnin = "Hand in", questinteract = "Quest", important = "Quest", importantturnin = "Hand in",
    recurring = "Quest", recurringturnin = "Hand in", lootall = "Loot", pickup = "Take", mine = "Mine",
    gatherherbs = "Pick", skin = "Skin", skinalliance = "Skin", skinhorde = "Skin", engineerskin = "Salvage",
    fishing = "Fish", picklock = "Open", lock = "Locked", inspect = "Look", workorders = "Craft",
}
function PR.IconName(texture)
    if type(texture) ~= "string" or Secret(texture) then return nil end
    local name = (texture:match("([^\\/]+)$") or ""):lower():gsub("%.%a+$", ""):gsub("^crosshair_", ""):gsub("_%d+$", "")
    return (name:gsub("^unable", ""))
end

local seen = {}   -- (for /imf softicon)
local function Word(unit)
    if Flag(UnitHasLootInteraction, unit) then return "Loot" end
    for _, how in ipairs({ "GetAtlas", "GetTexture" }) do
        local ok, v = pcall(function() return frame.icon[how](frame.icon) end)
        v = ok and not Secret(v) and v or nil
        seen[how] = tostring(v)
        local word = PR.WORDS[PR.IconName(v) or ""]
        if word then return word end
    end
    -- (an icon without a name we know)
    if Flag(UnitIsGameObject, unit) or Flag(UnitIsDead, unit) then return "Use" end
    return "Talk"
end

-- unit, and whether the button works on it from here
local function Resolve()
    if Flag(UnitExists, "softinteract") or Flag(UnitIsGameObject, "softinteract") then
        if Flag(UnitIsInInteractRange, "softinteract") then return "softinteract", true end
    end
    if Flag(UnitExists, "target") and (Flag(UnitHasLootInteraction, "target") or Flag(UnitIsInteractable, "target")) then
        return "target", Flag(UnitIsInInteractRange, "target")
    end
    if Flag(UnitExists, "softinteract") or Flag(UnitIsGameObject, "softinteract") then return "softinteract", false end
end
PR.Resolve = Resolve

-- The button is something else's now: a window of the game's or ours has the
-- pad, or it shoots your wand (Shoot.lua)
local function Taken()
    local S = IMF.Shoot
    if S then
        if S.Busy and S.Busy() then return true end
        local ok, shoots = pcall(S.Icon)
        if ok and shoots then return true end
    end
    local manager = GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
    if not (manager and manager.IsOnlyCoreBindingSetActive) then return false end
    local ok, only = pcall(manager.IsOnlyCoreBindingSetActive, manager)
    return ok and only == false
end

local function OnPad()
    if not (InputUtil and InputUtil.IsGamepadUIEnabled) then return true end
    return Flag(InputUtil.IsGamepadUIEnabled)
end

---------------------------------------------------------------------------
-- Drawing it
---------------------------------------------------------------------------
local hidden   -- the game's own icon, faded while ours is up
local function HideGames(icon)
    if hidden == icon then return end
    if hidden then pcall(IMF.Fade, hidden, false) end
    hidden = icon
    if icon then pcall(IMF.Fade, icon, true) end
end

local function Stop()
    HideGames(nil)
    if frame:IsShown() then frame:Hide() end
end

local function Fishing()
    local C = IMF.Creel
    return C and C.on and C.line and true or false
end

-- Left to right: the button, the icon, the word
local function Draw(unit, near)
    local s = IMF.DB("plates")
    local x = PAD
    local atlas, key
    if near and OnPad() then
        atlas = IMF.Glyphs.Atlas(KEY)
    elseif near and GetBindingKey then
        local ok, k = pcall(GetBindingKey, "INTERACTTARGET")
        key = ok and type(k) == "string" and k or nil
    end
    frame.button:SetShown(atlas ~= nil)
    if atlas then
        frame.button:SetAtlas(atlas)
        frame.button:ClearAllPoints()
        frame.button:SetPoint("LEFT", frame, "LEFT", x, 0)
        x = x + HEIGHT - 4 + GAP
    end
    frame.key:SetShown(key ~= nil)
    if key then
        frame.key:SetText(key)
        frame.key:ClearAllPoints()
        frame.key:SetPoint("LEFT", frame, "LEFT", x, 0)
        x = x + (frame.key:GetStringWidth() or 0) + GAP
    end
    frame.icon:ClearAllPoints()
    frame.icon:SetPoint("LEFT", frame, "LEFT", x, 0)
    x = x + HEIGHT - 4
    local word = near and s.promptWord and Word(unit) or nil
    frame.word:SetShown(word ~= nil)
    if word then
        frame.word:SetText(word)
        frame.word:ClearAllPoints()
        frame.word:SetPoint("LEFT", frame, "LEFT", x + GAP, 0)
        x = x + GAP + (frame.word:GetStringWidth() or 0) + 2
    end
    frame.back:SetVertexColor(0.02, 0.02, 0.03, math.max(0, math.min(1, s.backing)))
    frame:SetSize(x + PAD, HEIGHT)
end

function PR.Refresh()
    local s = IMF.DB("plates")
    if not (s.enabled and s.prompt) or Taken() then return Stop() end
    local unit, near = Resolve()
    if not unit then return Stop() end
    local ok, game = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if not (ok and type(game) == "table") then return Stop() end
    local ours = IMF.Nameplates.On(game)
    -- (the bobber has Creel's own marker)
    if not ours and Fishing() then return Stop() end
    -- (false: nothing to do with it after all, a player for one)
    local drawn, has = pcall(SetUnitCursorTexture, frame.icon, unit, nil, true, false)
    if not (drawn and has and not Secret(has)) then
        if not Flag(UnitHasLootInteraction, unit) then return Stop() end
        frame.icon:SetTexture("Interface\\Cursor\\" .. (near and "" or "Unable") .. "LootAll")
    end
    local fine, icon = pcall(function() return game.UnitFrame.SoftTargetFrame end)
    HideGames(not ours and fine and type(icon) == "table" and icon or nil)
    Draw(unit, near)
    frame:SetScale(math.max(IMF.Nameplates.Floor(), math.max(0.5, math.min(2, s.scale or 1))))
    frame:ClearAllPoints()
    if ours then frame:SetPoint("BOTTOM", ours, "TOP", 0, 5)
    else frame:SetPoint("BOTTOM", game, "TOP", 0, 2) end
    frame:Show()
end

local guard = IMF.Guard("The interact prompt")
local function Safe()
    if guard(PR.Refresh) == false then pcall(Stop) end
end
function PR.Apply() Safe() end

local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_SOFT_INTERACT_CHANGED", "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED",
    "NAME_PLATE_UNIT_REMOVED" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", Safe)
local since = 0
events:SetScript("OnUpdate", function(_, elapsed)
    since = since + elapsed
    if since < STEP then return end
    since = 0
    Safe()
end)

function PR.Probe()
    local unit, near = Resolve()
    IMF.Print(("interact prompt: %s%s, shown %s; icon atlas %s, texture %s."):format(tostring(unit or "nothing"),
        unit and (near and " (in reach)" or " (too far)") or "", frame:IsShown() and "yes" or "no",
        tostring(seen.GetAtlas), tostring(seen.GetTexture)))
end
