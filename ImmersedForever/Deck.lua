-- The Steam Deck page: the game's own settings that matter on the Deck's
-- 1280 x 800 screen and its pad, in one place, with what we'd pick for it.
--   * "Set up for the Deck" changes only the ones that differ from our pick
--     (the UI size, the controller on, soft targeting, auto loot), and says
--     which it changed
--   * every change made here (the button or a row) keeps the game's value
--     from before, once; "Put back" restores them all
--   * a short guide to Steam Input, which lives in Steam, not in the game
-- A setting this client doesn't have is left off the page. Out of a fight
-- only (the game refuses some of these in one).
-- /imf deck opens the page; /imf deck apply | undo do the same as the buttons.
local IMF = ImmersedForever
local O = IMF.Options

local D = {}
IMF.Deck = D

IMF.RegisterDefaults({ deck = { prompted = false } })

---------------------------------------------------------------------------
-- The game's settings (console variables), read and written safely
---------------------------------------------------------------------------
local function Read(name)
    local get = (C_CVar and C_CVar.GetCVar) or GetCVar
    if not get then return nil end
    local ok, v = pcall(get, name)
    if ok and type(v) == "string" then return v end
    return nil
end
D.Read = Read

local function Backup()
    local db = _G.ImmersedForeverDB
    if not db then return {} end
    if type(db.deckBackup) ~= "table" then db.deckBackup = {} end
    return db.deckBackup
end

-- (the first change of a setting here keeps its value from before)
local function Write(name, value)
    if IMF.InCombat() then error("the Steam Deck settings change out of a fight.", 0) end
    local old = Read(name)
    if old == nil then return false end
    local backup = Backup()
    if backup[name] == nil then backup[name] = old end
    local set = (C_CVar and C_CVar.SetCVar) or SetCVar
    local ok = pcall(set, name, tostring(value))
    return ok
end
D.Write = Write

---------------------------------------------------------------------------
-- What the page lists. want: our pick for the Deck (nil: yours to tune)
---------------------------------------------------------------------------
local SCALES = {
    { "off", "The game's own (not set)" },
    { "0.96", "Sharp (96%: one pixel each)" },
    { "1", "Readable (100%)" },
    { "1.07", "Larger (107%)" },
    { "1.15", "Largest (115%)" },
}
local function ScaleNow()
    if Read("useUiScale") ~= "1" then return "off" end
    local v = tonumber(Read("uiScale") or "")
    if not v then return "off" end
    for _, c in ipairs(SCALES) do
        local n = tonumber(c[1])
        if n and math.abs(n - v) < 0.005 then return c[1] end
    end
    return "custom"
end
local function ScaleChoices()
    local list = {}
    for _, c in ipairs(SCALES) do list[#list + 1] = c end
    if ScaleNow() == "custom" then
        local v = tonumber(Read("uiScale") or "") or 1
        list[#list + 1] = { "custom", ("Your own (%d%%)"):format(math.floor(v * 100 + 0.5)) }
    end
    return list
end

local SOFT = {
    { "0", "Off" }, { "1", "With the controller" }, { "2", "With the mouse" }, { "3", "Always" },
}

local function Check(name) return function() return Read(name) == "1" end end
local function SetCheck(name) return function(v) Write(name, v and "1" or "0") end end
local function Value(name) return function() return Read(name) end end
local function SetValue(name) return function(v) Write(name, v) end end
local function Number(name) return function() return tonumber(Read(name) or "") end end

D.SETTINGS = {
    { key = "uiScale", group = "screen", kind = "dropdown", label = "UI size", want = "1",
        choices = ScaleChoices, get = ScaleNow,
        set = function(v)
            if v == "custom" then return end
            if v == "off" then Write("useUiScale", "0") return end
            Write("useUiScale", "1")
            Write("uiScale", v)
        end,
        tip = "The size of everything on screen. On the Deck's 800-line screen, Readable keeps text easy to read at arm's length; Sharp draws each line on one pixel. /reload if it doesn't change at once." },
    { key = "GamePadEnable", group = "pad", kind = "check", label = "Use the controller", want = true,
        get = Check("GamePadEnable"), set = SetCheck("GamePadEnable"),
        tip = "The game's own controller support: the gamepad action bar and every press our components lend." },
    { key = "SoftTargetInteract", group = "pad", kind = "dropdown", label = "Talk to and loot what's in front", want = "3",
        choices = SOFT, get = Value("SoftTargetInteract"), set = SetValue("SoftTargetInteract"),
        tip = "Soft targeting for people, mailboxes, corpses and herbs: the one in front gets a button over it. Always keeps it working while the trackpad moves the mouse." },
    { key = "SoftTargetEnemy", group = "pad", kind = "dropdown", label = "Target enemies in front", want = "3",
        choices = SOFT, get = Value("SoftTargetEnemy"), set = SetValue("SoftTargetEnemy"),
        tip = "Soft targeting for enemies: the one you face is targeted when you attack. Always keeps it working while the trackpad moves the mouse." },
    { key = "autoLootDefault", group = "pad", kind = "check", label = "Loot everything at once", want = true,
        get = Check("autoLootDefault"), set = SetCheck("autoLootDefault"),
        tip = "Auto loot: opening a corpse takes all of it, with no loot window to move through." },
    { key = "GamePadCameraYawSpeed", group = "camera", kind = "slider", label = "Camera speed: turning",
        min = 0.5, max = 5, step = 0.1, decimals = 1,
        get = Number("GamePadCameraYawSpeed"), set = SetValue("GamePadCameraYawSpeed"),
        tip = "How fast the right stick turns the camera left and right." },
    { key = "GamePadCameraPitchSpeed", group = "camera", kind = "slider", label = "Camera speed: up and down",
        min = 0.5, max = 5, step = 0.1, decimals = 1,
        get = Number("GamePadCameraPitchSpeed"), set = SetValue("GamePadCameraPitchSpeed"),
        tip = "How fast the right stick tilts the camera up and down." },
}

local function Exists(s) return Read(s.key) ~= nil end
D.Exists = Exists

local function Same(a, b)
    if type(a) == "boolean" or type(b) == "boolean" then return (a and true or false) == (b and true or false) end
    local na, nb = tonumber(a), tonumber(b)
    if na and nb then return math.abs(na - nb) < 0.005 end
    return a == b
end

-- The settings that differ from our pick
function D.Pending()
    local list = {}
    for _, s in ipairs(D.SETTINGS) do
        if s.want ~= nil and Exists(s) then
            local ok, now = pcall(s.get)
            if not (ok and Same(now, s.want)) then list[#list + 1] = s end
        end
    end
    return list
end

function D.Apply()
    if IMF.InCombat() then IMF.Print("the Steam Deck settings change out of a fight.") return false end
    local done = {}
    for _, s in ipairs(D.Pending()) do
        local ok = pcall(s.set, s.want)
        if ok then done[#done + 1] = s.label end
    end
    if #done == 0 then
        IMF.Print("already set up for the Steam Deck.")
    else
        IMF.Print("set up for the Steam Deck: " .. table.concat(done, ", ") .. ". /imf deck undo puts them back.")
    end
    IMF.ApplyAll()
    return #done
end

function D.Saved()
    local n = 0
    for _ in pairs(Backup()) do n = n + 1 end
    return n
end

function D.Undo()
    if IMF.InCombat() then IMF.Print("the Steam Deck settings change out of a fight.") return false end
    local backup = Backup()
    local set = (C_CVar and C_CVar.SetCVar) or SetCVar
    local n = 0
    for name, old in pairs(backup) do
        if pcall(set, name, old) then n = n + 1 end
    end
    for k in pairs(backup) do backup[k] = nil end
    IMF.Print(n == 0 and "nothing to put back." or ("%d of the game's settings put back as they were."):format(n))
    IMF.ApplyAll()
    return n
end

---------------------------------------------------------------------------
-- Is this a Steam Deck? (its screen: 1280 x 800)
---------------------------------------------------------------------------
function D.OnDeckScreen()
    if not GetPhysicalScreenSize then return false end
    local ok, w, h = pcall(GetPhysicalScreenSize)
    return ok and w == 1280 and h == 800
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------
local GROUPS = {
    { "screen", "Screen" },
    { "pad", "Controller" },
    { "camera", "Camera" },
}

function D.Page(root)
    local cat, layout = O.Page(root, "Steam Deck")
    O.Header(layout, "The game's own settings for the Deck. A change made here can be put back.")
    O.Button(cat, layout, "Set up for the Deck", "Set up",
        function() D.Apply() end,
        "Changes what differs from the picks below (UI size Readable, controller on, soft targeting Always, auto loot), and says which. Camera speeds stay yours.",
        nil, function()
            local n = #D.Pending()
            return n == 0 and "All set" or (n == 1 and "1 to change" or (n .. " to change"))
        end)
    O.Button(cat, layout, "Put back the game's settings", "Put back",
        function() D.Undo() end,
        "Every setting changed on this page goes back to what it was before the first change here.",
        nil, function()
            local n = D.Saved()
            return n == 0 and "Nothing changed" or (n == 1 and "1 saved" or (n .. " saved"))
        end)
    for _, g in ipairs(GROUPS) do
        local any = false
        for _, s in ipairs(D.SETTINGS) do
            if s.group == g[1] and Exists(s) then
                if not any then O.Header(layout, g[2]) any = true end
                O.Bound(cat, s)
            end
        end
    end
    O.Header(layout, "Steam Input (in Steam, not in the game)")
    O.Header(layout, "Layout: Gamepad with Mouse Trackpad. The game sees a pad; the right")
    O.Header(layout, "trackpad is the mouse, for /imf unlock and clicking Signet's rows.")
    O.Header(layout, "Back buttons (L4 L5 R4 R5): keys the pad lacks, like M (map) or Tab.")
    O.Header(layout, "Wrong button art? Pick PlayStation or Xbox on the General page.")
    return cat, layout
end

---------------------------------------------------------------------------
-- /imf deck, and a word at the first login on a Deck
---------------------------------------------------------------------------
local function OpenPage()
    if O.OpenAt and O.OpenAt("Immersed Forever", "Steam Deck") then return end
    IMF.Print("Options > AddOns > Immersed Forever > Steam Deck (out of a fight).")
end

IMF.Command("deck", function(rest)
    rest = (rest or ""):lower()
    if rest == "apply" or rest == "setup" then D.Apply()
    elseif rest == "undo" or rest == "back" then D.Undo()
    else OpenPage() end
end, "/imf deck [apply | undo] - the game's settings for the Steam Deck")

IMF.OnLogin(function()
    local s = IMF.DB("deck")
    if s.prompted or not D.OnDeckScreen() then return end
    s.prompted = true
    if #D.Pending() > 0 then
        IMF.Print("on a Steam Deck? /imf deck sets the game up for it (UI size, soft targeting, auto loot), and can put it all back.")
    end
end)
