-- The Steam Deck page: what it would change, changing it, putting it back
local T = ...
local IMF = T.IMF
local D = IMF.Deck

-- (a client's settings: names lower-cased, as the game ignores their case)
local cvars
local function Install(values)
    cvars = {}
    for k, v in pairs(values) do cvars[k:lower()] = v end
    _G.C_CVar = {
        GetCVar = function(name) return cvars[name:lower()] end,
        SetCVar = function(name, v) cvars[name:lower()] = tostring(v) return true end,
    }
end
local STOCK = { useUiScale = "0", uiScale = "0.71", GamePadEnable = "1", SoftTargetInteract = "1",
    SoftTargetEnemy = "1", autoLootDefault = "0", GamePadCameraYawSpeed = "1.3", GamePadCameraPitchSpeed = "1" }

local function Names(list)
    local out = {}
    for _, s in ipairs(list) do out[#out + 1] = s.key end
    return table.concat(out, ",")
end

T.test("lists what differs from the Deck's picks", function()
    Install(STOCK)
    _G.ImmersedForeverDB.deckBackup = nil
    T.eq(Names(D.Pending()), "uiScale,SoftTargetInteract,SoftTargetEnemy,autoLootDefault", "pending")
end)

T.test("set up changes those, and put back restores the game's values", function()
    Install(STOCK)
    _G.ImmersedForeverDB.deckBackup = nil
    T.eq(D.Apply(), 4, "changed")
    T.eq(cvars.useuiscale, "1", "useUiScale")
    T.eq(cvars.uiscale, "1", "uiScale")
    T.eq(cvars.softtargetinteract, "3", "interact")
    T.eq(cvars.autolootdefault, "1", "auto loot")
    T.eq(cvars.gamepadcamerayawspeed, "1.3", "camera speed left alone")
    T.eq(#D.Pending(), 0, "nothing left")
    T.eq(D.Saved(), 5, "values kept")
    D.Undo()
    T.eq(cvars.useuiscale, "0", "useUiScale back")
    T.eq(cvars.uiscale, "0.71", "uiScale back")
    T.eq(cvars.softtargetenemy, "1", "enemy back")
    T.eq(D.Saved(), 0, "backup cleared")
end)

T.test("only the first change keeps the value from before", function()
    Install(STOCK)
    _G.ImmersedForeverDB.deckBackup = nil
    D.Write("SoftTargetEnemy", "2")
    D.Write("SoftTargetEnemy", "3")
    D.Undo()
    T.eq(cvars.softtargetenemy, "1", "back to the original")
end)

T.test("a UI size of your own shows as yours and isn't overwritten by picking it", function()
    Install(STOCK)
    cvars.useuiscale, cvars.uiscale = "1", "0.83"
    local ui = D.SETTINGS[1]
    T.eq(ui.get(), "custom", "custom")
    local last = ui.choices()
    T.eq(last[#last][2], "Your own (83%)", "its label")
    ui.set("custom")
    T.eq(cvars.uiscale, "0.83", "kept")
    cvars.uiscale = "0.96"
    T.eq(ui.get(), "0.96", "a listed size")
end)

T.test("nothing changes in a fight", function()
    Install(STOCK)
    _G.ImmersedForeverDB.deckBackup = nil
    local saved = _G.InCombatLockdown
    _G.InCombatLockdown = function() return true end
    D.Apply()
    _G.InCombatLockdown = saved
    T.eq(cvars.autolootdefault, "0", "auto loot unchanged")
end)

T.test("the page lists the settings this client has, with its buttons", function()
    Install(STOCK)
    cvars.softtargetenemy = nil   -- (a client without it)
    IMF.Options.Build()
    local page
    for _, p in ipairs(IMF.Options.tabs[1].pages) do if p.name == "Steam Deck" then page = p end end
    T.ok(page, "a Steam Deck page")
    local kinds, labels = {}, {}
    for _, item in ipairs(page.items) do
        kinds[item.kind] = (kinds[item.kind] or 0) + 1
        labels[item.label] = true
    end
    T.eq(kinds.button, 2, "buttons")
    T.ok(labels["UI size"], "UI size row")
    T.ok(not labels["Target enemies in front"], "a setting the client lacks is left off")
    _G.C_CVar = nil
end)
