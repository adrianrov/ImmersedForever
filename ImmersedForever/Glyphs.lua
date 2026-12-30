-- Controller glyphs, in the style you choose: PlayStation (shapes), Xbox
-- (letters), Nintendo Switch, or Automatic (what the game detects). On the
-- Deck with a DualSense the game can read the pad as Steam's Xbox-style one
-- and switch later; a style picked here holds for everything this addon
-- draws, whatever the game believes.
-- The atlas names (the game's own prompts', then its older sets) come from
-- Improved Forever's Pad.lua (MIT, markgravity).
local IMF = ImmersedForever

local G = IMF.Module("Glyphs")

G.STYLES = { { "auto", "Automatic (what the game detects)" }, { "playstation", "PlayStation" },
    { "xbox", "Xbox" }, { "switch", "Nintendo Switch" } }

-- The game's key names to ours
G.KEY = {
    PAD1 = "A", PAD2 = "B", PAD3 = "X", PAD4 = "Y",
    PADLSHOULDER = "LB", PADRSHOULDER = "RB", PADLTRIGGER = "LT", PADRTRIGGER = "RT",
    PADLSTICK = "LS", PADRSTICK = "RS",
    PADDUP = "DPAD_UP", PADDDOWN = "DPAD_DOWN", PADDLEFT = "DPAD_LEFT", PADDRIGHT = "DPAD_RIGHT",
    PADBACK = "BACK", PADFORWARD = "START", PADSOCIAL = "SHARE", PADSYSTEM = "HOME",
}

local ATLAS = {
    playstation = {
        A = { "gamepad-ps-buttoncrox-normal", "Gamepad_Shp_Cross_64" },
        B = { "gamepad-ps-buttoncircle-normal", "Gamepad_Shp_Circle_64" },
        X = { "gamepad-ps-buttonsquare-normal", "Gamepad_Shp_Square_64" },
        Y = { "gamepad-ps-buttontriangle-normal", "Gamepad_Shp_Triangle_64" },
        LB = { "gamepad-ps-triggerl1-normal", "Gamepad_Shp_LShoulder_64" },
        RB = { "gamepad-ps-triggerr1-normal", "Gamepad_Shp_RShoulder_64" },
        LT = { "gamepad-ps-triggerl2-normal", "Gamepad_Shp_LTrigger_64" },
        RT = { "gamepad-ps-triggerr2-normal", "Gamepad_Shp_RTrigger_64" },
        LS = { "gamepad-ps-stickl3-normal", "Gamepad_Shp_LStickIn_64" },
        RS = { "gamepad-ps-stickr3-normal", "Gamepad_Shp_RStickIn_64" },
        DPAD_UP = { "gamepad-ps-dpadup-normal", "Gamepad_Shp_Up_64" },
        DPAD_DOWN = { "gamepad-ps-dpaddown-normal", "Gamepad_Shp_Down_64" },
        DPAD_LEFT = { "gamepad-ps-dpadleft-normal", "Gamepad_Shp_Left_64" },
        DPAD_RIGHT = { "gamepad-ps-dpadright-normal", "Gamepad_Shp_Right_64" },
        BACK = { "gamepad-ps-touchpad-normal", "Gamepad_Shp_TouchpadL_64" },
        START = { "gamepad-ps-options-normal", "Gamepad_Shp_Menu_64" },
        SHARE = { "gamepad-ps-create-normal", "gamepad-ps-share-normal", "Gamepad_Shp_Share_64" },
        HOME = { "gamepad-ps-pslogo-normal", "Gamepad_Shp_System_64" },
    },
    xbox = {
        A = { "gamepad-xbox1-buttona-normal", "Gamepad_Ltr_A_64" },
        B = { "gamepad-xbox1-buttonb-normal", "Gamepad_Ltr_B_64" },
        X = { "gamepad-xbox1-buttonx-normal", "Gamepad_Ltr_X_64" },
        Y = { "gamepad-xbox1-buttony-normal", "Gamepad_Ltr_Y_64" },
        LB = { "gamepad-xbox1-trigger-lb-normal", "Gamepad_Ltr_LShoulder_64" },
        RB = { "gamepad-xbox1-trigger-rb-normal", "Gamepad_Ltr_RShoulder_64" },
        LT = { "gamepad-xbox1-trigger-lt-normal", "Gamepad_Ltr_LTrigger_64" },
        RT = { "gamepad-xbox1-trigger-rt-normal", "Gamepad_Ltr_RTrigger_64" },
        LS = { "gamepad-xbox1-stick-l3-normal" },
        RS = { "gamepad-xbox1-stick-r3-normal" },
        DPAD_UP = { "gamepad-xbox1-dpadup-normal", "Gamepad_Ltr_Up_64" },
        DPAD_DOWN = { "gamepad-xbox1-dpaddown-normal", "Gamepad_Ltr_Down_64" },
        DPAD_LEFT = { "gamepad-xbox1-dpadleft-normal", "Gamepad_Ltr_Left_64" },
        DPAD_RIGHT = { "gamepad-xbox1-dpadright-normal", "Gamepad_Ltr_Right_64" },
        BACK = { "gamepad-xbox1-view-normal", "Gamepad_Ltr_View_64" },
        START = { "gamepad-xbox1-menu-normal", "Gamepad_Ltr_Menu_64" },
        SHARE = { "gamepad-xbox1-share-normal", "Gamepad_Ltr_Share_64" },
        HOME = { "gamepad-xbox1-xblogo-normal", "Gamepad_Ltr_System_64" },
    },
    switch = {
        -- (Nintendo's letters sit the other way round: the bottom button is B)
        A = { "gamepad-switch-128x-face-b-normal", "Gamepad_Rev_B_64" },
        B = { "gamepad-switch-128x-face-a-normal", "Gamepad_Rev_A_64" },
        X = { "gamepad-switch-128x-face-y-normal", "Gamepad_Rev_Y_64" },
        Y = { "gamepad-switch-128x-face-x-normal", "Gamepad_Rev_X_64" },
        LB = { "gamepad-switch-128x-shoulder-l-normal", "Gamepad_Rev_LShoulder_64" },
        RB = { "gamepad-switch-128x-shoulder-r-normal", "Gamepad_Rev_RShoulder_64" },
        LT = { "gamepad-switch-128x-zl-normal", "Gamepad_Rev_LTrigger_64" },
        RT = { "gamepad-switch-128x-zr-normal", "Gamepad_Rev_RTrigger_64" },
        LS = { "gamepad-switch-128x-stick-l3-normal" },
        RS = { "gamepad-switch-128x-stick-r3-normal" },
        DPAD_UP = { "gamepad-switch-128x-dpad-up-normal" },
        DPAD_DOWN = { "gamepad-switch-128x-dpad-down-normal" },
        DPAD_LEFT = { "gamepad-switch-128x-dpad-left-normal", "gamepad-switch-128x-dpad-left-default" },
        DPAD_RIGHT = { "gamepad-switch-128x-dpad-right-normal" },
        BACK = { "gamepad-switch-128x-minus-normal", "Gamepad_Rev_Minus_64" },
        START = { "gamepad-switch-128x-plus-normal", "Gamepad_Rev_Plus_64" },
        SHARE = { "gamepad-switch-128x-capture-normal", "Gamepad_Rev_Capture_64" },
        HOME = { "gamepad-switch-128x-home-normal", "Gamepad_Rev_Home_64" },
    },
}
local GENERIC = {
    LB = "Gamepad_Gen_LShoulder_64", RB = "Gamepad_Gen_RShoulder_64",
    LT = "Gamepad_Gen_LTrigger_64", RT = "Gamepad_Gen_RTrigger_64",
    LS = "Gamepad_Gen_LStickIn_64", RS = "Gamepad_Gen_RStickIn_64",
    DPAD_UP = "Gamepad_Gen_Up_64", DPAD_DOWN = "Gamepad_Gen_Down_64",
    DPAD_LEFT = "Gamepad_Gen_Left_64", DPAD_RIGHT = "Gamepad_Gen_Right_64",
    BACK = "Gamepad_Gen_Back_64", START = "Gamepad_Gen_Forward_64",
}
-- (the game's own style names to ours)
local FROM_GAME = { Shapes = "playstation", Letters = "xbox", Reverse = "switch", Generic = "xbox" }

local function HasAtlas(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

-- What the game believes the pad is
function G.Detected()
    local style
    local manager = _G.InputDeviceIconSetManager
    if manager and manager.GetActiveInputDeviceIconSet then
        local ok, s = pcall(manager.GetActiveInputDeviceIconSet, manager)
        if ok then style = s end
    end
    if not FROM_GAME[style] and C_GamePad and C_GamePad.GetDeviceMappedState then
        local ok, state = pcall(C_GamePad.GetDeviceMappedState,
            C_GamePad.GetActiveDeviceID and C_GamePad.GetActiveDeviceID() or nil)
        if ok and type(state) == "table" then style = state.labelStyle end
    end
    return FROM_GAME[style] or "xbox"
end

-- The style in use: yours, else the detected one
function G.Style()
    local set = IMF.DB("glyphs").style
    if ATLAS[set] then return set end
    return G.Detected()
end

-- A key's atlas ("PAD1" or "A"), or nil
function G.Atlas(key)
    key = G.KEY[key] or key
    for _, name in ipairs(ATLAS[G.Style()][key] or {}) do
        if HasAtlas(name) then return name end
    end
    if GENERIC[key] and HasAtlas(GENERIC[key]) then return GENERIC[key] end
end

-- The game's own prompts (the one it floats over what you can interact
-- with, its menus' footers) follow the label style of the pad's config, not
-- anything an addon draws. /imf gamestyle sets that config's label style to
-- yours: only for a pad the game already has a config for (copied whole,
-- one field changed, so its buttons stay as they are), never in a fight, and
-- only when you type it (the game allows these calls on your own action).
-- /imf gamestyle reset puts the game's own back.
local TO_GAME = { playstation = "Shapes", xbox = "Letters", switch = "Reverse" }
-- Every pad the game knows (the active one first): its name, its ids, its
-- saved settings if any. (The active id can be the "combined" pad, which has
-- no raw state of its own: hence the list.)
local function Pads()
    local list, seen = {}, {}
    if not (C_GamePad and C_GamePad.GetDeviceRawState) then return list end
    local ids = {}
    local active = C_GamePad.GetActiveDeviceID and C_GamePad.GetActiveDeviceID()
    if active then ids[#ids + 1] = active end
    if C_GamePad.GetAllDeviceIDs then
        local ok, all = pcall(C_GamePad.GetAllDeviceIDs)
        if ok and type(all) == "table" then for _, id in ipairs(all) do ids[#ids + 1] = id end end
    end
    for _, id in ipairs(ids) do
        if not seen[id] then
            seen[id] = true
            local ok, raw = pcall(C_GamePad.GetDeviceRawState, id)
            if ok and type(raw) == "table" and raw.vendorID then
                local okM, mapped = pcall(C_GamePad.GetDeviceMappedState, id)
                local okC, config = pcall(C_GamePad.GetConfig, { vendorID = raw.vendorID, productID = raw.productID })
                list[#list + 1] = {
                    id = id, active = id == active,
                    name = (type(raw.name) == "string" and raw.name or "?")
                        .. (" (%04x:%04x)"):format(raw.vendorID, raw.productID or 0),
                    labels = okM and type(mapped) == "table" and mapped.labelStyle or nil,
                    config = okC and type(config) == "table" and config or nil,
                }
            end
        end
    end
    return list
end
local function ActiveConfig()
    if not (C_GamePad and C_GamePad.GetDeviceRawState and C_GamePad.GetConfig) then
        return nil, "this client can't read the pad's settings"
    end
    local pads = Pads()
    if #pads == 0 then return nil, "the game lists no pad with readable settings" end
    for _, p in ipairs(pads) do if p.config then return p.config, p.name end end
    local names = {}
    for _, p in ipairs(pads) do names[#names + 1] = p.name end
    return nil, "the game has no saved settings for " .. table.concat(names, ", ")
        .. ", so nothing can be changed safely. With Steam Input off for WoW, the game sees a PlayStation pad"
        .. " as itself and draws shapes on its own (/imf gamestyle check lists the pads it sees)"
end
function G.ApplyToGame(reset)
    if InCombatLockdown and InCombatLockdown() then IMF.Print("not in a fight; try again after.") return end
    local config, name = ActiveConfig()
    if not config then IMF.Print("game prompts: " .. name .. ".") return end
    local db = IMF.DB("glyphs")
    db.gameOriginal = db.gameOriginal or {}
    local key = name
    local want
    if reset then
        want = db.gameOriginal[key]
        if want == nil then IMF.Print("game prompts: nothing to put back for " .. name .. ".") return end
        if want == false then want = nil end
    else
        want = TO_GAME[IMF.DB("glyphs").style]
        if not want then IMF.Print("game prompts: pick a glyph style first (not Automatic).") return end
        if db.gameOriginal[key] == nil then db.gameOriginal[key] = config.labelStyle or false end
    end
    config.labelStyle = want
    local ok, err = pcall(C_GamePad.SetConfig, config)
    if ok then ok, err = pcall(C_GamePad.ApplyConfigs) end
    if ok then
        IMF.Print(("game prompts: %s now uses %s labels%s."):format(name, tostring(want or "its own"),
            reset and "" or " (/imf gamestyle reset puts them back)"))
    else
        IMF.Print("game prompts: the game refused (" .. tostring(err) .. ").")
    end
end
function G.ProbeGame()
    local mapped = C_GamePad and C_GamePad.GetDeviceMappedState and C_GamePad.GetDeviceMappedState()
    IMF.Print(("game prompts: the game draws %s labels; active pad id %s; single-pad setting %s."):format(
        tostring(type(mapped) == "table" and mapped.labelStyle or "?"),
        tostring(C_GamePad and C_GamePad.GetActiveDeviceID and C_GamePad.GetActiveDeviceID()),
        tostring(GetCVar and GetCVar("GamePadSingleActiveID"))))
    local pads = Pads()
    if #pads == 0 then IMF.Print("game prompts: no pad with readable settings listed.") end
    for _, p in ipairs(pads) do
        IMF.Print(("  pad %s%s: %s labels, saved settings %s"):format(p.name, p.active and " (active)" or "",
            tostring(p.labels or "?"), p.config and ("found (" .. tostring(p.config.labelStyle or "default") .. ")") or "none"))
    end
    if C_GamePad and C_GamePad.GetAllConfigIDs then
        local ok, all = pcall(C_GamePad.GetAllConfigIDs)
        IMF.Print("  saved pad settings in the game: " .. (ok and type(all) == "table" and #all or "?"))
    end
end

-- Which key an atlas of any style draws ("Gamepad_Ltr_X_64" -> "X"), or nil:
-- to swap the game's own prompt for the same key in your style
local reverse
function G.KeyOfAtlas(name)
    if type(name) ~= "string" then return nil end
    if not reverse then
        reverse = {}
        for _, set in pairs(ATLAS) do
            for key, names in pairs(set) do
                for _, n in ipairs(names) do reverse[n:lower()] = key end
            end
        end
        for key, n in pairs(GENERIC) do reverse[n:lower()] = key end
    end
    return reverse[name:lower()]
end

-- A key's glyph inside text ("|A:...|a"), or its name when there's no art
local NAMES = {
    playstation = { A = "Cross", B = "Circle", X = "Square", Y = "Triangle", LB = "L1", RB = "R1", LT = "L2", RT = "R2",
        LS = "L3", RS = "R3", BACK = "Touchpad", START = "Options" },
    xbox = { A = "A", B = "B", X = "X", Y = "Y", LB = "LB", RB = "RB", LT = "LT", RT = "RT", LS = "LS", RS = "RS",
        BACK = "View", START = "Menu" },
    switch = { A = "B", B = "A", X = "Y", Y = "X", LB = "L", RB = "R", LT = "ZL", RT = "ZR", LS = "L3", RS = "R3",
        BACK = "Minus", START = "Plus" },
}
-- (in a size of your own: only for a glyph matched to the gamepad bar's)
function G.Sized(key, size)
    local atlas = G.Atlas(key)
    if atlas then return ("|A:%s:%d:%d|a"):format(atlas, size, size) end
    key = G.KEY[key] or key
    return "[" .. ((NAMES[G.Style()] or NAMES.xbox)[key] or key) .. "]"
end
-- One size for every other glyph in text. The game draws art inside text in
-- proportion to the text's own size (the same 22 came out smaller in size 12
-- text than in size 14, by Deck photos), so each asks for what comes out as
-- G.SIZE does in size 14 text, whatever the text around it.
G.SIZE = 22
local SIZE_IN = 14
-- text: the size of the text it goes in, or its font string (nil: 12, the
-- game's usual)
function G.Markup(key, text)
    if type(text) == "table" then
        local _, h = text:GetFont()
        text = h
    end
    if not IMF.Number(text) or text <= 0 then text = 12 end
    return G.Sized(key, math.floor(G.SIZE * SIZE_IN / text + 0.5))
end

-- Style changes (yours or the game's): whoever draws glyphs listens
local listeners = {}
function G.OnChange(fn) listeners[#listeners + 1] = fn end
local shown
local function Changed()
    local now = G.Style()
    if now == shown then return end
    shown = now
    for _, fn in ipairs(listeners) do pcall(fn, now) end
end
G.Apply = Changed

local events = CreateFrame("Frame")
for _, e in ipairs({ "GAME_PAD_ACTIVE_CHANGED", "GAME_PAD_CONNECTED", "GAME_PAD_DISCONNECTED" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function() Changed() end)
