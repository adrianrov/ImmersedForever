-- Your own tags: a heart, star, circle... you give a member of your party,
-- that only you see. The game's raid markers are for the whole party, and
-- the one over your own head is drawn by the game in the world, up against
-- the camera: huge, with no size an addon or a setting can change. Two
-- people who tag each other this way each see the other's tag and nothing
-- over themselves, and the game's markers stay free for fights.
--   * near (about 40 yards): the tag floats over their nameplate, always the
--     size you pick, however far they are
--   * farther: it's their mark on the compass (Compass.lua)
-- The game only gives friendly players a nameplate with a setting it has off
-- to start, so that's turned on while someone you tagged is in your group,
-- and put back after (and in dungeons and raids, where addons can't touch
-- friendly nameplates).
-- Tags are kept by character (their GUID) beside the settings, so switching
-- profiles keeps them.
local IMF = ImmersedForever
local Flag, Secret = IMF.Flag, IMF.Secret

local PT = IMF.Module("PartyTags")

IMF.RegisterDefaults({
    tags = { enabled = true, size = 40, compass = true, friendlyPlates = true, strangers = true },
})

local MARKS = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"
local HEART = "Interface\\AddOns\\ImmersedForever_Lens\\Media\\Heart"
local PLATES_CVAR = "nameplateShowFriendlyPlayers"
local RETRY = 0.25        -- a plate the game wouldn't name yet is asked again
local LIFT = 6            -- the tag's foot over the plate's centre

-- (the game's eight, in its order: their place on its sheet follows from it)
PT.SYMBOLS = { "heart", "star", "circle", "diamond", "triangle", "moon", "square", "cross", "skull" }
local INDEX = {}
for i, k in ipairs(PT.SYMBOLS) do INDEX[k] = i end

local function Word(symbol) return symbol and (symbol:gsub("^%l", string.upper)) or "None" end

function PT.Draw(texture, symbol)
    local i = symbol and INDEX[symbol]
    if not i then return false end
    if symbol == "heart" then
        texture:SetTexture(HEART)
        texture:SetTexCoord(0, 1, 0, 1)
    else
        local col, row = (i - 2) % 4, math.floor((i - 2) / 4)
        texture:SetTexture(MARKS)
        texture:SetTexCoord(col / 4, (col + 1) / 4, row / 4, (row + 1) / 4)
    end
    return true
end

---------------------------------------------------------------------------
-- Who has which
---------------------------------------------------------------------------
local function Store()
    local db = _G.ImmersedForeverDB
    if type(db) ~= "table" then return { of = {} } end
    if type(db.partyTags) ~= "table" then db.partyTags = {} end
    local s = db.partyTags
    if type(s.of) ~= "table" then s.of = {} end
    return s
end
PT.Store = Store

local function Guid(unit)
    local ok, g = pcall(UnitGUID, unit)
    if ok and Secret(g) then return nil, true end
    return ok and type(g) == "string" and g or nil
end

local units = {}   -- the tagged members of your group: unit -> symbol
PT.units = units

local function ReadGroup()
    local raid = IsInRaid and IsInRaid()
    local of, seen = Store().of, {}
    for i = 1, raid and 40 or 4 do
        local unit = (raid and "raid" or "party") .. i
        seen[unit] = true
        if Flag(UnitExists, unit) and not Flag(UnitIsUnit, unit, "player") then
            local g, secret = Guid(unit)
            -- (the game not saying who it is right now: as it was)
            if not secret then units[unit] = g and of[g] or nil end
        else
            units[unit] = nil
        end
    end
    for unit in pairs(units) do if not seen[unit] then units[unit] = nil end end
end

-- The symbol of a group member, or nil (the compass asks)
function PT.For(unit)
    return IMF.DB("tags").enabled and units[unit] or nil
end

local function InGroup(unit)
    if not Flag(UnitExists, unit) or not Flag(UnitIsPlayer, unit) or Flag(UnitIsUnit, unit, "player") then return false end
    if Flag(UnitInParty, unit) then return true end
    local ok, raid = pcall(UnitInRaid, unit)
    return ok and not Secret(raid) and raid ~= nil and raid ~= false
end

-- Give a member a symbol (nil takes it away); false when it can't be told who
function PT.Set(unit, symbol)
    if not InGroup(unit) then return false end
    local g = Guid(unit)
    if not g then return false end
    Store().of[g] = INDEX[symbol] and symbol or nil
    PT.Refresh()
    return true
end

function PT.Get(unit)
    local g = Guid(unit)
    return g and Store().of[g] or nil
end

function PT.Next(unit, dir)
    local i = ((INDEX[PT.Get(unit)] or 0) + (dir or 1)) % (#PT.SYMBOLS + 1)
    return PT.Set(unit, PT.SYMBOLS[i]) and (PT.SYMBOLS[i] or "none") or false
end

---------------------------------------------------------------------------
-- The game's setting for friendly players' nameplates
---------------------------------------------------------------------------
local function ReadCVar()
    local get = C_CVar and C_CVar.GetCVar or GetCVar
    local ok, v = pcall(get, PLATES_CVAR)
    return ok and v ~= nil and tostring(v) or nil
end
local function WriteCVar(v)
    local set = C_CVar and C_CVar.SetCVar or SetCVar
    pcall(set, PLATES_CVAR, v)
end

function PT.FriendlyPlates()
    if InCombatLockdown and InCombatLockdown() then return end   -- (asked again after the fight)
    local s, store, now = IMF.DB("tags"), Store(), ReadCVar()
    if now == nil then return end
    local want = s.enabled and s.friendlyPlates and next(units) ~= nil and not (IsInInstance and Flag(IsInInstance))
    if want and now == "0" then
        store.platesWere = now
        WriteCVar("1")
    elseif not want and store.platesWere then
        WriteCVar(store.platesWere)
        store.platesWere = nil
    end
end

-- A friendly player outside your group whose nameplate is only up because of
-- your tags, with their names off: Nameplates.lua leaves it out
function PT.Stranger(unit)
    if IMF.DB("tags").strangers or not Store().platesWere then return false end
    if not Flag(UnitIsPlayer, unit) or not Flag(UnitIsFriend, "player", unit) then return false end
    if Flag(UnitIsUnit, unit, "target") then return false end
    -- (only when the game says so: in a fight it may not)
    local ok, party = pcall(UnitInParty, unit)
    local ok2, raid = pcall(UnitInRaid, unit)
    if not (ok and ok2) or Secret(party) or Secret(raid) then return false end
    return not party and not raid
end

---------------------------------------------------------------------------
-- Over their heads: a frame of ours on the game's plate, not part of it, so
-- neither its size nor its fading reaches the tag
---------------------------------------------------------------------------
local plates = {}   -- nameplate unit -> { game, tag, known }
local pool = {}

local function Tag()
    local f = table.remove(pool)
    if f then return f end
    f = CreateFrame("Frame", nil, UIParent)
    f:SetFrameStrata("BACKGROUND")   -- (over the nameplates, under the target frame)
    f:SetFrameLevel(50)
    f:EnableMouse(false)
    f.icon = f:CreateTexture(nil, "OVERLAY")
    f.icon:SetAllPoints()
    return f
end

local function Drop(p)
    if not p.tag then return end
    p.tag:Hide()
    pool[#pool + 1] = p.tag
    p.tag, p.symbol = nil, nil
end

-- Which of your tagged members it is: their symbol, and whether the game said
local function Who(unit)
    local known = true
    for member, symbol in pairs(units) do
        local ok, same = pcall(UnitIsUnit, unit, member)
        if not ok or Secret(same) then known = false
        elseif same then return symbol, true end
    end
    return nil, known
end

local function Fit(unit, p)
    local s = IMF.DB("tags")
    local symbol, known
    if s.enabled then symbol, known = Who(unit) else known = true end
    p.known = known
    if not known and p.tag then return end   -- (it was theirs: a plate keeps its unit while it's up)
    if not symbol then return Drop(p) end
    p.tag = p.tag or Tag()
    local size = math.max(16, math.min(96, s.size or 40))
    p.tag:SetSize(size, size)
    p.tag:ClearAllPoints()
    p.tag:SetPoint("BOTTOM", p.game, "CENTER", 0, LIFT)
    if p.symbol ~= symbol then
        p.symbol = symbol
        PT.Draw(p.tag.icon, symbol)
    end
    p.tag:Show()
end

local function Added(unit)
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
    local ok, game = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if plates[unit] then Drop(plates[unit]) end
    plates[unit] = nil
    if not (ok and game) then return end
    plates[unit] = { game = game }
    Fit(unit, plates[unit])
end

local function Removed(unit)
    if plates[unit] then Drop(plates[unit]) end
    plates[unit] = nil
end

function PT.Refresh()
    ReadGroup()
    PT.FriendlyPlates()
    for unit, p in pairs(plates) do Fit(unit, p) end
end

local guard = IMF.Guard("Your party tags")
local events = CreateFrame("Frame")
for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "GROUP_ROSTER_UPDATE",
    "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, unit)
    if event == "NAME_PLATE_UNIT_ADDED" then guard(Added, unit)
    elseif event == "NAME_PLATE_UNIT_REMOVED" then guard(Removed, unit)
    else guard(PT.Refresh) end
end)

local since = 0
events:SetScript("OnUpdate", function(_, elapsed)
    since = since + elapsed
    if since < RETRY then return end
    since = 0
    if next(units) == nil then return end
    for unit, p in pairs(plates) do
        if not p.known then guard(Fit, unit, p) end
    end
end)

function PT.Apply() guard(PT.Refresh) end

---------------------------------------------------------------------------
-- Picking one: the quick menu (on your target), /imf tag
---------------------------------------------------------------------------
if IMF.QuickAction then
    IMF.QuickAction({ key = "partyTag", order = 30.5, label = "Party: your own tag on your target",
        shown = function() return IMF.DB("tags").enabled and InGroup("target") end,
        state = function() return Word(PT.Get("target")) end,
        run = function(dir) PT.Next("target", dir == -1 and -1 or 1) end })
end

function PT.Probe(say)
    local cvar = ReadCVar()
    say(("Friendly player nameplates: %s%s."):format(cvar == nil and "no such setting" or cvar == "1" and "on" or "off",
        Store().platesWere and " (turned on for your tags)" or ""))
    local n = 0
    for unit, symbol in pairs(units) do
        n = n + 1
        local seen = "no nameplate now (too far, or hidden)"
        for plate, p in pairs(plates) do
            if p.tag and Flag(UnitIsUnit, plate, unit) then seen = "tag over their nameplate" end
        end
        say(("%s: %s, %s."):format(unit, Word(symbol), seen))
    end
    if n == 0 then say("Nobody you tagged is in your group.") end
end
if IMF.ReportPart then IMF.ReportPart("Party tags", function(say) PT.Probe(say) end) end

IMF.Command({ "tag", "tags" }, function(rest)
    local word = tostring(rest or ""):lower():match("%a+")
    if not word then return PT.Probe(IMF.Print) end
    local off = word == "off" or word == "none"
    if not off and not INDEX[word] then
        return IMF.Print("Tags: " .. table.concat(PT.SYMBOLS, ", ") .. ", or off.")
    end
    if PT.Set("target", not off and word or nil) then
        IMF.Print(off and "Your tag is off them." or ("Your tag on them: " .. word .. ". Only you see it."))
    else
        IMF.Print("Target someone in your party first.")
    end
end, "/imf tag heart (or star, moon... off) - your own tag on a party member you target, only you see it")
