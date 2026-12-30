-- Lens's interact prompt: what your button would act on, and what it says
local T = ...
local IMF = T.IMF
local PR = IMF.Prompt
local F = PR.frame

local function Case(name, fn)
    T.test(name, function()
        local w = { soft = false, near = true, target = false, icon = "Crosshair_speak_64", pad = true, core = true }
        local game = CreateFrame("Frame")
        rawset(game, "UnitFrame", { SoftTargetFrame = CreateFrame("Frame") })
        w.game = game
        local globals = {
            C_NamePlate = { GetNamePlateForUnit = function() return not w.noPlate and game or nil end },
            UnitExists = function(u) return u == "target" and w.target or u == "softinteract" and w.soft end,
            UnitIsGameObject = function() return w.object or false end,
            UnitIsInInteractRange = function() return w.near end,
            UnitIsInteractable = function() return w.friendly or false end,
            UnitHasLootInteraction = function() return w.loot or false end,
            UnitIsDead = function() return w.loot or false end,
            SetUnitCursorTexture = function() return w.icon ~= nil end,
            GetBindingKey = function() return "F" end,
            InputUtil = { IsGamepadUIEnabled = function() return w.pad end },
            GamepadSharedUtility = { InputBindingManager = { IsOnlyCoreBindingSetActive = function() return w.core end } },
        }
        local saved = {}
        for k, v in pairs(globals) do saved[k] = { rawget(_G, k) } rawset(_G, k, v) end
        local raw = {}
        local function Put(o, k, v) raw[#raw + 1] = { o, k, rawget(o, k) } rawset(o, k, v) end
        Put(F.icon, "GetAtlas", function() return w.icon end)
        Put(F.icon, "GetTexture", function() return nil end)
        Put(F, "Show", function() w.up = true end)
        Put(F, "Hide", function() w.up = false end)
        Put(F, "IsShown", function() return w.up or false end)
        Put(F, "SetPoint", function(_, _, to) w.on = to end)
        for _, part in ipairs({ "button", "key", "word" }) do
            Put(F[part], "SetShown", function(_, v) w[part] = v end)
        end
        Put(F.word, "SetText", function(_, v) w.says = v end)
        Put(IMF.Glyphs, "Atlas", function(key) return "glyph-" .. key end)
        Put(IMF.Nameplates, "On", function() return w.ours end)
        Put(IMF, "Shoot", nil)
        Put(IMF, "Fade", function(r, on) if r == game.UnitFrame.SoftTargetFrame then w.faded = on end end)
        local s = IMF.DB("plates")
        local prompt, word = s.prompt, s.promptWord
        local ok, err = pcall(fn, w, s)
        s.prompt = false
        PR.Refresh()
        s.prompt, s.promptWord = prompt, word
        for i = #raw, 1, -1 do rawset(raw[i][1], raw[i][2], raw[i][3]) end
        for k in pairs(globals) do rawset(_G, k, saved[k][1]) end
        if not ok then error(err, 0) end
    end)
end

Case("an NPC in reach: button, icon and word, on our plate", function(w)
    PR.Refresh()
    T.ok(not w.up, "nobody there")
    w.soft, w.ours = true, CreateFrame("Frame")
    PR.Refresh()
    T.eq(w.up, true, "up")
    T.eq(w.on, w.ours, "on our plate")
    T.eq(w.button, true, "the button")
    T.eq(w.says, "Talk", "the word")
    w.icon = "Crosshair_unablebuy_64"
    PR.Refresh()
    T.eq(w.says, "Shop", "a vendor")
    w.noPlate = true
    PR.Refresh()
    T.eq(w.up, false, "gone with the plate")
end)

Case("too far: the icon alone", function(w)
    w.soft, w.near, w.ours = true, false, CreateFrame("Frame")
    PR.Refresh()
    T.eq(w.up, true, "up")
    T.eq(w.button, false, "no button")
    T.eq(w.word, false, "no word")
end)

Case("ore: on the game's plate, in its icon's place", function(w, s)
    w.object, w.icon = true, "Crosshair_Mine_64"
    PR.Refresh()
    T.eq(w.on, w.game, "on the game's")
    T.eq(w.says, "Mine", "the word")
    T.eq(w.faded, true, "one icon, not two")
    s.prompt = false
    PR.Refresh()
    T.eq(w.faded, false, "the game's is back")
end)

Case("loot is said before all else; an unknown icon still says something", function(w)
    w.soft, w.loot, w.ours = true, true, CreateFrame("Frame")
    PR.Refresh()
    T.eq(w.says, "Loot", "loot")
    w.loot, w.icon = false, "123456"
    PR.Refresh()
    T.eq(w.says, "Talk", "someone")
    w.object = true
    PR.Refresh()
    T.eq(w.says, "Use", "a thing")
end)

Case("away while a window has the pad, and over players there's nothing to do with", function(w)
    w.target, w.friendly, w.ours = true, true, CreateFrame("Frame")
    PR.Refresh()
    T.eq(w.up, true, "your target")
    w.core = false
    PR.Refresh()
    T.eq(w.up, false, "a window is open")
    w.core, w.icon = true, nil
    PR.Refresh()
    T.eq(w.up, false, "a player")
end)

Case("on the keyboard: the key's name", function(w)
    w.pad, w.soft, w.ours = false, true, CreateFrame("Frame")
    PR.Refresh()
    T.eq(w.button, false, "no pad button")
    T.eq(w.key, true, "the key")
end)
