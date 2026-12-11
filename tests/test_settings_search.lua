-- The settings window's search, the "changed" dot and its reset, and the
-- What's new page after an update
local T = ...
local IMF = T.IMF
local O = IMF.Options
local M = IMF.Menu
local N = IMF.WhatsNew

O.Build()

local function Find(tabName, pageName, label)
    for _, tab in ipairs(O.tabs) do
        for _, page in ipairs(tab.pages) do
            if tab.name == tabName and page.name == pageName then
                for _, item in ipairs(page.items) do
                    if item.label == label then return item, page end
                end
            end
        end
    end
end

local function Labels(results)
    local list = {}
    for _, item in ipairs(results.items) do list[item.label or ""] = item.kind end
    return list
end

T.test("search finds settings on every tab, under their page", function()
    local r = O.Search("fade")
    T.ok(r.count > 0, "a match for fade")
    local labels = Labels(r)
    T.eq(labels["Fade the bar when idle"], "check", "Lens's idle fade")
    T.eq(labels["Lens · Gamepad bar"], "header", "its page as a header")
end)

T.test("search: every word must match, any case, choices count", function()
    T.ok(Labels(O.Search("WINDOW size"))["Window size"], "two words, upper case")
    T.eq(O.Search("window zzzz").count, 0, "a word nothing has")
    T.ok(Labels(O.Search("item level"))["Score by"], "a dropdown found by one of its choices")
    T.eq(O.Search("   ").count, 0, "blank")
end)

T.test("search: nothing found says so", function()
    local r = O.Search("qwertyuiop")
    T.eq(#r.items, 1, "one line")
    T.eq(r.items[1].kind, "header", "a header (not a row to land on)")
end)

T.test("a changed setting is marked and one reset puts it back", function()
    local item, page = Find("Immersed Forever", "Settings window", "Window size")
    T.ok(item, "the Window size slider")
    local menu = IMF.DB("menu")
    menu.scale = 1.0
    T.ok(not O.Changed(item), "at its default")
    menu.scale = 1.25
    T.ok(O.Changed(item), "changed")
    T.ok(O.PageChanged(page), "its page shows a change")
    T.ok(O.ResetItem(item), "reset")
    T.eq(menu.scale, 1.0, "back to the default")
    T.ok(not O.ResetItem(item), "nothing to reset the second time")
end)

T.test("switches and lists: changed and reset", function()
    local check = Find("Immersed Forever", "Settings window", "Double-tap Start to open it")
    IMF.DB("menu").doubleStart = false
    T.ok(O.Changed(check), "a switch off that starts on")
    O.ResetItem(check)
    T.eq(IMF.DB("menu").doubleStart, true, "switch back on")
    local list = Find("Immersed Forever", "Settings window", "Accent colour")
    IMF.DB("menu").accent = "teal"
    T.ok(O.Changed(list), "another colour")
    O.ResetItem(list)
    T.eq(IMF.DB("menu").accent, "gold", "gold again")
end)

T.test("headers, buttons and notes are never 'changed'", function()
    T.ok(not O.Changed({ kind = "header", label = "x" }), "header")
    T.ok(not O.Changed({ kind = "button", label = "x" }), "button")
    T.ok(not O.Changed({ kind = "note", label = "x" }), "note")
    T.ok(not O.Changed({ kind = "check", bound = true, get = function() return true end }), "bound, no default")
end)

T.test("the window draws search results and resets with X", function()
    M.Open()
    local f = _G.ImmersedForeverMenu
    T.ok(f, "the window")
    rawset(f, "IsShown", function() return true end)
    IMF.DB("menu").scale = 1.3
    M.SetQuery("window size")
    T.ok(f.search, "the search box")
    -- (the results: a header, then the slider, picked)
    local press = function(key) _G["ImmersedForeverMenuKey" .. key]._scripts.OnClick(nil, nil, true) end
    press("PAD3")
    T.eq(IMF.DB("menu").scale, 1.0, "X reset the picked setting")
    M.ClearSearch()
    M.OpenAt("Immersed Forever", "What's new")
    M.Refresh()
    rawset(f, "IsShown", function() return false end)
end)

T.test("What's new: its page, with notes", function()
    local found
    for _, page in ipairs(O.tabs[1].pages) do
        if page.name == "What's new" then found = page end
    end
    T.ok(found, "the page on the core's tab")
    local notes = 0
    for _, item in ipairs(found.items) do if item.kind == "note" then notes = notes + 1 end end
    T.ok(notes > 0, "notes on it")
    T.ok(N.For(IMF.version), "notes for this version (" .. IMF.version .. ")")
end)

T.test("What's new opens once after an update, not on a new install", function()
    local opened = 0
    local saved = M.OpenAt
    M.OpenAt = function(tab, page)
        T.eq(tab, "Immersed Forever", "core tab")
        T.eq(page, "What's new", "page")
        opened = opened + 1
        return true
    end
    local db = IMF.DB()
    local wasNew = IMF.newInstall
    -- an update
    IMF.newInstall = false
    db.whatsNewSeen = "1.0.0"
    N.Check()
    N.Announce()
    T.eq(opened, 1, "opened after an update")
    T.eq(db.whatsNewSeen, IMF.version, "remembered")
    N.Check()
    N.Announce()
    T.eq(opened, 1, "not again")
    -- a new install
    IMF.newInstall = true
    db.whatsNewSeen = nil
    N.Check()
    N.Announce()
    T.eq(opened, 1, "not on a new install")
    T.eq(db.whatsNewSeen, IMF.version, "but remembered")
    M.OpenAt, IMF.newInstall = saved, wasNew
end)

T.test("What's new: each version's notes are in the changelog", function()
    local file = assert(io.open("CHANGELOG.md"))
    local text = file:read("*a")
    file:close()
    for _, e in ipairs(N.entries) do
        T.ok(text:find("\n## " .. e.version .. "\n", 1, true), "## " .. e.version .. " in CHANGELOG.md")
    end
end)
