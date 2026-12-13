-- /imf check: what's missing is said once per thing, by its part; nice-to-haves
-- as notes; one of several names is enough; our Lua errors are counted and
-- logged. And every notice can be moved in the layout editor.
local T = ...
local IMF = T.IMF
local C = IMF.Check

T.test("check: a path, a method", function()
    local root = { C_Spell = { GetSpellName = function() end }, Box = { Show = function() end } }
    T.ok(C.Has("C_Spell.GetSpellName", root), "path there")
    T.ok(not C.Has("C_Spell.Nope", root), "path missing")
    T.ok(not C.Has("C_Nope.GetSpellName", root), "namespace missing")
    T.ok(C.Has("Box:Show", root), "method there")
    T.ok(not C.Has("Box:Hide", root), "method missing")
    T.ok(not C.Has("Gone:Show", root), "frame missing")
end)

T.test("check: one line per missing thing, only for loaded parts", function()
    local only = function(part) return part == "ImmersedForever_Quill" end
    local r = C.Run({ CastingBarFrame = {} }, only)
    local quill, lens, notes = false, false, false
    for _, p in ipairs(r.problems) do
        if p:find("^Quill: ChatFrame1:AddMessage isn't in this game version") then quill = true end
        if p:find("^Lens:") then lens = true end
    end
    for _, p in ipairs(r.notes) do if p:find("^Quill: DoEmote") then notes = true end end
    T.ok(quill, "Quill's chat frame said missing")
    T.ok(not lens, "Lens not loaded: not looked at")
    T.ok(notes, "an optional thing is a note")
    T.ok(r.looked > 0, "counted")
end)

T.test("check: one of several names is enough", function()
    local all = function() return true end
    local r = C.Run({ CastingBarFrame = {} }, all)
    for _, p in ipairs(r.problems) do
        T.ok(not p:find("PlayerCastingBarFrame / CastingBarFrame", 1, true), "either cast bar will do")
    end
    r = C.Run({}, all)
    local said = false
    for _, p in ipairs(r.problems) do
        if p:find("PlayerCastingBarFrame / CastingBarFrame", 1, true) then said = true end
    end
    T.ok(said, "neither: said with both names")
end)

T.test("check: a stopped piece and our Lua errors are problems", function()
    local before = C.errors
    IMF.stopped["Test piece"] = "boom"
    T.ok(C.OnError("Interface/AddOns/ImmersedForever_Quill/Quill.lua:12: attempt to index nil"), "ours noted")
    T.ok(not C.OnError("Interface/AddOns/OtherAddon/x.lua:1: oops"), "another addon's left alone")
    T.eq(C.errors, before + 1, "counted once")
    local r = C.Run({}, function() return false end)
    local stopped, lua = false, false
    for _, p in ipairs(r.problems) do
        if p:find("Test piece stopped after an error: boom", 1, true) then stopped = true end
        if p:find("Lua error", 1, true) then lua = true end
    end
    T.ok(stopped and lua, "both said")
    local log = IMF.DB().report.log
    T.ok(log[#log].text:find("ImmersedForever_Quill/Quill.lua:12", 1, true), "in the report log")
    IMF.stopped["Test piece"] = nil
    C.errors = before
    table.remove(log)
end)

T.test("check: all there says so", function()
    local lines = C.Lines({ problems = {}, notes = {}, looked = 12 })
    T.ok(lines[1]:find("All 12 things", 1, true), "all there")
end)

T.test("layout: every notice can be moved", function()
    local have = {}
    for _, m in ipairs(IMF.movers) do have[m.section] = true end
    for _, s in ipairs({ "notices", "alerts", "banners", "errline", "timers", "satchel" }) do
        T.ok(have[s], s .. " is in the layout editor")
    end
end)

T.test("layout: a docked piece nudged starts from where it is", function()
    local m
    for _, x in ipairs(IMF.movers) do if x.section == "timers" then m = x end end
    local s = IMF.DB("timers")
    local was = { s.dock, s.x, s.y }
    s.dock, s.x, s.y = true, 500, 500
    IMF.Layout.Move(m, 1, 0)
    T.eq(s.dock, false, "undocked")
    -- (the stubs put every frame and the screen's middle at the same point)
    T.eq(s.x, 1, "from where it was shown")
    T.eq(s.y, 0, "from where it was shown")
    s.dock, s.x, s.y = was[1], was[2], was[3]
end)
