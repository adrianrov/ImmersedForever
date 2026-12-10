-- Satchel: upgrade arrows on the game's bag buttons. Where the answer comes
-- from is yours to pick:
--   auto     Pawn if installed; else nothing if another upgrade addon marks
--            the bags itself (Upgrade Scout, Cheap Upgrades...); else built-in
--   pawn     Pawn's own answer (its public API), drawn in our arrow
--   builtin  Satchel's own scoring: stats weighted for your spec, or item level
--   none     no arrows from Satchel: leave it to another addon
local IMF = ImmersedForever
local S = IMF.Satchel
local U = IMF.Module("SatchelUpgrades")
S.Upgrades = U

local PAWN_NAME = "Immersed Forever Satchel"
-- (addons that mark upgrades in the bags themselves: with these, "auto" draws nothing)
local MARKERS = { "UpgradeScout", "CheapUpgrades", "Cheap_Upgrades", "TnnysUpgradeFinder" }

local cache = {}   -- link -> true / false
U.cache = cache

local function Clear()
    wipe(cache)
    S.Dirty()
end
U.Clear = Clear

local function HasPawn() return type(PawnShouldItemLinkHaveUpgradeArrow) == "function" end

-- The source in use, and why
function U.Source()
    local s = IMF.DB("satchel").source
    if s == "pawn" then
        if HasPawn() then return "pawn" end
        return "builtin", "Pawn isn't installed"
    end
    if s == "auto" then
        if HasPawn() then return "pawn", "Pawn is installed" end
        for _, name in ipairs(MARKERS) do
            if S.Loaded(name) then return "none", name .. " marks the bags itself" end
        end
        return "builtin", "no upgrade addon found"
    end
    return s
end

function U.Report()
    local src, why = U.Source()
    local names = { pawn = "Pawn", builtin = "Satchel's own scoring", none = "none (another addon marks them)" }
    IMF.Print("Upgrade arrows: " .. (names[src] or src) .. (why and (" (" .. why .. ")") or ""))
end

---------------------------------------------------------------------------
-- Pawn: its public API. While Satchel draws Pawn's answer, Pawn is told a
-- bag addon is doing it (its documented way), so there's one arrow, not two.
---------------------------------------------------------------------------
local registered = false
local function PawnTakeover(on)
    if on and not registered and type(PawnRegisterThirdPartyBag) == "function" then
        if pcall(PawnRegisterThirdPartyBag, PAWN_NAME, { RefreshAll = Clear }) then registered = true end
    elseif not on and registered and type(PawnUnregisterThirdPartyBag) == "function" then
        pcall(PawnUnregisterThirdPartyBag, PAWN_NAME)
        registered = false
    end
end

local function PawnSays(link)
    if not PawnIsInitialized then return nil end
    local ok, v = pcall(PawnShouldItemLinkHaveUpgradeArrow, link, true)
    if not ok then return false end
    return v  -- true, false, or nil (ask again soon)
end

---------------------------------------------------------------------------
-- Built-in scoring: what the item is worth to your class and talents.
-- The weights, the talent-tree variants and the armour rules (a hunter in
-- leather until 40, then mail; a ranged weapon in its own slot) are adapted
-- from Improved Forever's Upgrades.lua (markgravity, MIT), itself adapted
-- from Easy Controller - Forever (moust4ki, MIT). See LICENSE.
---------------------------------------------------------------------------
-- Scoring is the core's (IMF.Items, Items.lua): the class rules, weights
-- and profiles live there now, shared with Signet. U.* still answers for
-- what other code of ours asked Satchel for.
local I = IMF.Items
setmetatable(U, { __index = I })

function U.BuiltIn(bag, slot, link) return I.IsBetter(bag, slot, link) end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local retry = false
local function Retry()
    if retry then return end
    retry = true
    C_Timer.After(0.5, function() retry = false; S.Dirty() end)
end

local function Judge(bag, slot, link, source)
    local v = cache[link]
    if v ~= nil then return v end
    -- (tooltips and stats wait for the fight to end)
    if IMF.InCombat() then return nil end
    if source == "pawn" then v = PawnSays(link) else v = U.BuiltIn(bag, slot, link) end
    if v == nil then Retry() else cache[link] = v end
    return v
end
U.Judge = Judge

-- An upgrade by the source in use (with "none": Satchel's own scoring, so
-- an upgrade is still never junk)
function U.IsUpgrade(bag, slot, link)
    local source = U.Source()
    if source == "none" then source = "builtin" end
    return Judge(bag, slot, link, source) == true
end

local CORNERS = {
    TOPLEFT = { "TOPLEFT", -2, 2 }, TOPRIGHT = { "TOPRIGHT", 2, 2 },
    BOTTOMLEFT = { "BOTTOMLEFT", -2, -2 }, BOTTOMRIGHT = { "BOTTOMRIGHT", 2, -2 },
}

S.Painter("upgrades", function(b, bag, slot, info, o, on)
    local s = IMF.DB("satchel")
    local source = U.Source()
    local show = false
    if on and s.upgrades and source ~= "none" and info and info.hyperlink then
        show = Judge(bag, slot, info.hyperlink, source) == true
    end
    -- (Pawn's own arrow, left from before Satchel took over drawing it)
    if registered and b.UpgradeIcon and b.UpgradeIcon:IsShown() then b.UpgradeIcon:Hide() end
    local a = o.arrow
    if show then
        local c = CORNERS[s.arrowCorner] or CORNERS.TOPLEFT
        a:ClearAllPoints()
        a:SetPoint(c[1], c[2], c[3])
        a:SetSize(s.arrowSize or 18, s.arrowSize or 18)
        a:SetVertexColor(IMF.Color(s.arrowColor, "green"))
    end
    a:SetShown(show)
end)

---------------------------------------------------------------------------
-- Keeping answers fresh: the core's scores changed, or a fight ended
---------------------------------------------------------------------------
I.OnChange(Clear)
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function() S.Dirty() end)

function U.Apply()
    local s = IMF.DB("satchel")
    PawnTakeover(s.enabled and s.upgrades and U.Source() == "pawn")
    Clear()
end
