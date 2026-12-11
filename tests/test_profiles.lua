-- Profiles: shared or per character, export / import text, backups
local T = ...
local IMF = T.IMF
local P = IMF.Profiles
local db = _G.ImmersedForeverDB

local function Quiet(fn)
    local saved = IMF.Print
    IMF.Print = function() end
    local ok, err = pcall(fn)
    IMF.Print = saved
    if not ok then error(err, 2) end
end

-- (a clean start: Shared in use, no other profile, no backup)
local function Fresh()
    db.profiles, db.profileOf, db.profileBackups, db.profile = {}, {}, {}, P.SHARED
    db.import, db.export = nil, nil
    Quiet(function() P.ResetAll() end)
    db.profileBackups = {}
end

T.test("the text reader reads back what was written", function()
    local v = { a = 1, b = -2.5, c = "x\"y\\z\n|cff00ff00", d = true, e = false, f = { 1, 2, { g = "h" } }, [3] = 0.35 }
    local back = P.Deserialize(P.Serialize(v))
    T.eq(back.a, 1, "int")
    T.eq(back.b, -2.5, "float")
    T.eq(back.c, v.c, "string with quotes, escapes, newlines")
    T.eq(back.d, true, "true")
    T.eq(back.e, false, "false")
    T.eq(back.f[3].g, "h", "nested")
    T.eq(back[3], 0.35, "number key")
    T.eq(P.Serialize(v), P.Serialize(back), "the same text again")
end)

T.test("the text reader refuses anything else", function()
    T.eq(P.Deserialize("os.exit()"), nil, "code")
    T.eq(P.Deserialize("{a=1,"), nil, "cut short")
    T.eq(P.Deserialize("{\"a\"=1,}x"), nil, "trailing")
end)

T.test("base64 both ways, every length", function()
    for _, s in ipairs({ "", "a", "ab", "abc", "abcd", "{\"lens\"={x=-420,},}", string.char(0, 255, 128) }) do
        T.eq(P.Decode64(P.Encode64(s)), s, "round trip of " .. #s .. " bytes")
    end
    T.eq(P.Encode64("Man"), "TWFu", "known value")
    T.eq(P.Encode64("Ma"), "TWE=", "padding")
end)

T.test("an export has only what changed, and imports back", function()
    Fresh()
    db.menu.scale = 1.25
    db.layout.grid = not IMF.DEFAULTS.layout.grid
    if db.signet then db.signet.lastPrices = { [123] = 456 } end
    local text = P.Export()
    T.ok(text:sub(1, 5) == "IMF1:", "prefix")
    T.eq(db.export, text, "kept for the file on disk")
    local data = P.Read(text)
    T.eq(data.s.menu.scale, 1.25, "changed setting in the text")
    T.eq(data.s.menu.accent, nil, "a default left out")
    if db.signet then T.eq(data.s.signet and data.s.signet.lastPrices, nil, "prices seen aren't exported") end
    -- (back to the defaults, then the text)
    Quiet(function() P.ResetAll() end)
    T.eq(db.menu.scale, IMF.DEFAULTS.menu.scale, "reset")
    if db.signet then T.eq(db.signet.lastPrices[123], 456, "a reset keeps prices seen") end
    local msg
    Quiet(function() msg = P.Import(text) end)
    T.ok(msg, "imported")
    T.eq(db.menu.scale, 1.25, "the shared setting")
    T.eq(db.layout.grid, not IMF.DEFAULTS.layout.grid, "a layout setting")
    if db.signet then T.eq(db.signet.lastPrices[123], 456, "an import keeps prices seen") end
end)

T.test("import takes the positions and other pieces' settings", function()
    Fresh()
    local section
    for _, s in ipairs(P.Sections()) do
        if type(IMF.DEFAULTS[s].x) == "number" then section = s break end
    end
    T.ok(section, "a section with a position")
    db[section].x, db[section].y = 123, -45
    local text = P.Export()
    Quiet(function() P.ResetAll() end)
    Quiet(function() P.Import(text) end)
    T.eq(db[section].x, 123, section .. ".x")
    T.eq(db[section].y, -45, section .. ".y")
end)

T.test("a bad or cut text is refused and changes nothing", function()
    Fresh()
    db.menu.scale = 1.1
    local text = P.Export()
    local _, why = P.Import(text:sub(1, #text - 10))
    T.ok(why, "cut short refused")
    _, why = P.Import("hello")
    T.ok(why and why:find("IMF1:", 1, true), "not ours: " .. tostring(why))
    _, why = P.Import("")
    T.ok(why, "empty refused")
    T.eq(#db.profileBackups, 0, "no backup for a refused text")
    -- (spaces and line breaks from pasting don't matter)
    local spaced = text:sub(1, 20) .. "\n  " .. text:sub(21)
    db.menu.scale = 1
    Quiet(function() T.ok(P.Import(spaced), "with spaces") end)
    T.eq(db.menu.scale, 1.1, "imported")
end)

T.test("a value of the wrong kind is skipped, a missing component named", function()
    Fresh()
    local body = P.Encode64(P.Serialize({ v = 1, s = { menu = { scale = "big", accent = "teal" }, nothere = { a = 1 } } }))
    local msg
    Quiet(function() msg = P.Import(P.PREFIX .. body .. "." .. P.Checksum(body)) end)
    T.ok(msg, "imported")
    T.eq(db.menu.scale, IMF.DEFAULTS.menu.scale, "wrong kind skipped")
    T.eq(db.menu.accent, "teal", "right kind taken")
    T.ok(msg:find("nothere", 1, true), "missing component named: " .. msg)
    T.eq(db.nothere, nil, "nothing written outside the settings")
end)

T.test("undo puts back what an import replaced, and undo again redoes it", function()
    Fresh()
    db.menu.scale = 1.4
    local mine = db.menu.scale
    local body = P.Encode64(P.Serialize({ v = 1, s = { menu = { scale = 0.8 } } }))
    Quiet(function() P.Import(P.PREFIX .. body .. "." .. P.Checksum(body)) end)
    T.eq(db.menu.scale, 0.8, "imported")
    T.eq(P.LastBackup().why, "Import", "backup made")
    Quiet(function() P.Undo() end)
    T.eq(db.menu.scale, mine, "undone")
    Quiet(function() P.Undo() end)
    T.eq(db.menu.scale, 0.8, "redone")
end)

T.test("only five backups are kept", function()
    Fresh()
    for _ = 1, 8 do P.Backup("x") end
    T.eq(#db.profileBackups, 5, "five")
end)

T.test("a character's own profile, then back to Shared", function()
    Fresh()
    db.menu.scale = 0.9
    Quiet(function() P.Own() end)
    local own = P.CharKey()
    T.eq(own, "Tester - Testrealm", "named after the character")
    T.eq(P.Current(), own, "in use")
    T.eq(db.profileOf[own], own, "remembered for this character")
    T.eq(db.menu.scale, 0.9, "a copy of the settings in use")
    db.menu.scale = 1.3
    Quiet(function() P.Use(P.SHARED) end)
    T.eq(db.menu.scale, 0.9, "Shared's settings")
    T.eq(db.profileOf[own], nil, "Shared is the default, nothing kept")
    T.eq(db.profiles[P.SHARED], nil, "the profile in use isn't stored twice")
    T.ok(db.profiles[own], "the other waits")
    Quiet(function() P.Use(own) end)
    T.eq(db.menu.scale, 1.3, "its own settings back")
    local list = P.List()
    T.eq(list[1], P.SHARED, "Shared first")
    T.eq(#list, 2, "two profiles")
end)

T.test("logging in loads the character's profile", function()
    Fresh()
    db.menu.scale = 0.95
    Quiet(function() P.Own() end)
    db.menu.scale = 1.2
    -- (another character used Shared last)
    Quiet(function() P.Use(P.SHARED) end)
    db.profileOf[P.CharKey()] = P.CharKey()
    T.eq(db.menu.scale, 0.95, "Shared in use")
    P.OnLogin()
    T.eq(P.Current(), P.CharKey(), "this character's")
    T.eq(db.menu.scale, 1.2, "its settings")
    -- (a deleted profile falls back to Shared)
    db.profileOf[P.CharKey()] = "Gone"
    P.OnLogin()
    T.eq(P.Current(), P.SHARED, "Shared")
end)

T.test("deleting the profile in use goes back to Shared", function()
    Fresh()
    Quiet(function() P.Own() end)
    local own = P.CharKey()
    local ok
    Quiet(function() ok = P.Delete() end)
    T.ok(ok, "deleted")
    T.eq(P.Current(), P.SHARED, "Shared in use")
    T.eq(db.profiles[own], nil, "gone")
    T.eq(db.profileOf[own], nil, "the character forgets it")
    Quiet(function() T.ok(not P.Delete(), "Shared stays") end)
end)

T.test("data stays when profiles change", function()
    Fresh()
    if not db.signet then return end
    db.signet.buyRecent = { { text = "harness" } }
    Quiet(function() P.Own() end)
    db.signet.buyRecent = { { text = "linen" } }
    Quiet(function() P.Use(P.SHARED) end)
    T.eq(db.signet.buyRecent[1].text, "linen", "recent searches aren't a setting")
    Fresh()
end)

T.test("the Profiles page is in the settings", function()
    local found
    for _, tab in ipairs(IMF.Options.tabs) do
        for _, page in ipairs(tab.pages) do
            if page.name == "Profiles" then found = page end
        end
    end
    T.ok(found, "page")
    local labels = {}
    for _, item in ipairs(found.items) do labels[item.label or ""] = item end
    T.ok(labels["This character uses"], "the profile list")
    T.ok(labels["Export the settings in use"], "export")
    T.ok(labels["Import settings from a text"], "import")
    T.ok(labels["Undo the last import or reset"], "undo")
end)

T.test("the share window opens and closes without the game", function()
    Fresh()
    Quiet(function()
        P.OpenExport()
        P.SharePress("A")
        P.SharePress("B")
        P.CloseShare()
        P.OpenImport()
        P.SharePress("A")   -- (nothing pasted: says so, stays open)
        P.SharePress("RESET")
        P.CloseShare()
    end)
end)
