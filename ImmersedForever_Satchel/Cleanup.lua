-- Satchel: clean up the bags with a stick press while they're open (the
-- game's own sort), with the button shown over the bag window.
--
-- One button alone: the binding is on the plain stick press only. On the
-- pad, L2 and R2 act as the game's modifiers, so a held trigger makes the
-- press another one (L2 + L3 marks junk, Junk.lua; Improved Forever uses it
-- too): never bound here, and a press begun with a shoulder or trigger held
-- is let through. The sort happens on the release.
-- With Improved Forever's own bag clean-up on (also L3), Satchel steps
-- aside and leaves the press to it.
local IMF = ImmersedForever
local S = IMF.Satchel
local C = IMF.Module("SatchelCleanup")
S.Cleanup = C

local SHOULDERS = { "PADLSHOULDER", "PADRSHOULDER", "PADLTRIGGER", "PADRTRIGGER" }
local function Modified()
    if IsModifierKeyDown and IsModifierKeyDown() then return true end
    if not IsKeyDown then return false end
    for _, key in ipairs(SHOULDERS) do
        if IsKeyDown(key) then return true end
    end
    return false
end
C.Modified = Modified

-- Improved Forever cleans up on L3 itself (its General tab)
function C.OtherSorts()
    local other = _G.ImprovedForever
    return type(other) == "table" and type(other.db) == "table" and other.db.bagSort ~= false
        and type(other.UpdateBagBinding) == "function" and true or false
end

local owner = CreateFrame("Frame", "ImmersedForeverSatchelBindings", UIParent)
local button = CreateFrame("Button", "ImmersedForeverSatchelCleanup", UIParent)
button:SetSize(1, 1)
button:RegisterForClicks("AnyDown", "AnyUp")
local modifiedPress = false
button:SetScript("OnClick", function(_, _, down)
    if down then
        modifiedPress = Modified()
        return
    end
    if modifiedPress or Modified() then
        modifiedPress = false
        return
    end
    if S.BagsOpen() then C.Sort() end
end)

function C.Sort()
    if IMF.InCombat() then
        IMF.Print("Can't clean up the bags in combat.")
        return
    end
    if C_Container and C_Container.SortBags then
        pcall(C_Container.SortBags)
        if PlaySound and SOUNDKIT and SOUNDKIT.UI_BAG_SORTING_01 then pcall(PlaySound, SOUNDKIT.UI_BAG_SORTING_01) end
    end
end

---------------------------------------------------------------------------
-- The prompt over the bag window: "(L3) Clean up"
---------------------------------------------------------------------------
local hint = CreateFrame("Frame", "ImmersedForeverSatchelHint", UIParent)
hint:SetSize(160, 24)
hint:SetFrameStrata("HIGH")
hint:Hide()
hint.text = IMF.Text(hint, IMF.FONT, 15, "OUTLINE")
hint.text:SetPoint("RIGHT")
hint.text:SetTextColor(1, 0.82, 0.2)
hint.free = IMF.Text(hint, IMF.FONT_PLAIN, 13, "OUTLINE")
hint.free:SetPoint("RIGHT", hint.text, "LEFT", -14, 0)
C.hint = hint

local function Free()
    local free, total = 0, 0
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        local slots = C_Container.GetContainerNumSlots(bag) or 0
        local ok, n, family = pcall(C_Container.GetContainerNumFreeSlots, bag)
        -- (special bags, as for herbs or reagents, don't count)
        if ok and IMF.Number(n) and (family == 0 or family == nil) then
            free, total = free + n, total + slots
        end
    end
    return free, total
end
C.Free = Free

local function DrawHint()
    local s = IMF.DB("satchel")
    local f = S.OpenFrame()
    if not (s.enabled and f and (s.hint or s.full)) then hint:Hide() return end
    local key = C.OtherSorts() and "PADLSTICK" or s.cleanupKey
    if (s.cleanup or C.OtherSorts()) and s.hint and key ~= "none" then
        hint.text:SetText(IMF.Glyphs.Markup(key, 20) .. " Clean up")
    else
        hint.text:SetText("")
    end
    local free, total = Free()
    local low = s.full and free <= (s.fullAt or 2)
    hint.free:SetText(("%d / %d free"):format(free, total))
    if low then hint.free:SetTextColor(1, 0.3, 0.2) else hint.free:SetTextColor(0.8, 0.8, 0.8) end
    hint:ClearAllPoints()
    hint:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -8, 4)
    hint:Show()
end
C.DrawHint = DrawHint

---------------------------------------------------------------------------
-- The binding: only while a bag window is open, never changed in combat
---------------------------------------------------------------------------
local wantBound, bound = false, false
local function Bind()
    local s = IMF.DB("satchel")
    wantBound = s.enabled and s.cleanup and s.cleanupKey ~= "none" and not C.OtherSorts() and S.BagsOpen()
        -- (Signet's panel up at the auction house: L3 is its filters)
        and not (_G.ImmersedForeverSignet and _G.ImmersedForeverSignet:IsShown()) or false
    if InCombatLockdown() then return end
    ClearOverrideBindings(owner)
    bound = false
    if wantBound then
        SetOverrideBindingClick(owner, true, s.cleanupKey, button:GetName(), "LeftButton")
        bound = true
    end
end

local function Update()
    Bind()
    DrawHint()
end
S.OnBags(Update)
IMF.RebindCleanup = Update

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        if wantBound ~= bound then Bind() end
    elseif hint:IsShown() then
        DrawHint()
    end
end)

IMF.Glyphs.OnChange(function() if hint:IsShown() then DrawHint() end end)

function C.Apply() Update() end
