-- The settings window builds whole: no control fails, every tab has pages
-- and every page has rows (a helper lost in a merge shows up here)
local T = ...
local IMF = T.IMF
local O = IMF.Options

T.test("every tab and page of the settings builds", function()
    O.warned = nil
    local printed = {}
    local saved = IMF.Print
    IMF.Print = function(msg) printed[#printed + 1] = tostring(msg) end
    local ok, err = pcall(O.Build)
    IMF.Print = saved
    T.ok(ok, "O.Build: " .. tostring(err))
    T.eq(#printed, 0, "messages while building (" .. table.concat(printed, " | ") .. ")")
    T.ok(not O.warned, "a control failed to build")
    T.ok(#O.tabs >= 4, "a tab for the core and each component, got " .. #O.tabs)
    for _, tab in ipairs(O.tabs) do
        T.ok(#tab.pages > 0, tab.name .. " has pages")
        for _, page in ipairs(tab.pages) do
            T.ok(#page.items > 0, tab.name .. " > " .. page.name .. " has rows")
        end
    end
end)

T.test("Lens's gamepad bar page has the idle fade", function()
    local labels = {}
    for _, tab in ipairs(O.tabs) do
        for _, page in ipairs(tab.pages) do
            if page.name == "Gamepad bar" then
                for _, item in ipairs(page.items) do labels[item.label or ""] = true end
            end
        end
    end
    T.ok(labels["Fade the bar when idle"], "the switch")
    T.ok(labels["Fade after (seconds)"], "the delay")
    T.ok(labels["Faded opacity"], "the opacity")
end)
