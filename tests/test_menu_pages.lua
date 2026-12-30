-- The settings window's list of pages stays inside its box, however many
-- pages a component has
local T = ...
local M = T.IMF.Menu
local O = T.IMF.Options

O.Build()
-- (the box's height in the window: 560 less the top and the footer)
local BOX = 394

T.test("every component's pages fit without scrolling", function()
    for _, tab in ipairs(O.tabs) do
        local h, vis = M.FitPages(BOX, #tab.pages, 0, 1)
        T.eq(vis, #tab.pages, tab.name .. "'s pages")
        T.ok(h * vis <= BOX - 8, tab.name .. " inside the box")
    end
end)

T.test("a few pages keep their usual height", function()
    T.eq((M.FitPages(BOX, 5, 0, 1)), 30, "height")
end)

T.test("too many pages scroll, the picked one in view", function()
    for page = 1, 30 do
        local h, vis, scroll = M.FitPages(BOX, 30, 0, page)
        T.ok(h * vis <= BOX - 8, "inside the box")
        T.ok(page > scroll and page <= scroll + vis, "page " .. page .. " in view")
    end
    local _, vis, scroll = M.FitPages(BOX, 30, 99)
    T.eq(scroll, 30 - vis, "the wheel stops at the end")
    T.eq(select(3, M.FitPages(BOX, 30, -1)), 0, "and at the start")
    T.eq(select(3, M.FitPages(BOX, 30, 20, 3)), 2, "back up to a page above")
end)

T.test("every page of every tab draws", function()
    M.Open()
    local frame = _G.ImmersedForeverMenu
    rawset(frame, "IsShown", function() return true end)
    local ok, err = pcall(function()
        for _, tab in ipairs(O.tabs) do
            for _, page in ipairs(tab.pages) do M.OpenAt(tab.name, page.name) end
        end
    end)
    rawset(frame, "IsShown", function() return false end)
    T.ok(ok, tostring(err))
end)

T.test("every tab has its own icon and a line on what it's for", function()
    local seen = {}
    for _, tab in ipairs(O.tabs) do
        T.eq(type(tab.icon), "number", tab.name .. "'s icon")
        T.ok(not seen[tab.icon], tab.name .. "'s icon is only its own")
        seen[tab.icon] = true
        T.ok(type(tab.about) == "string" and #tab.about <= 70, tab.name .. "'s line fits beside the search box")
    end
end)

T.test("the side tabs always fit the window's height", function()
    T.eq(M.FitTabs(8), 1, "eight at full size")
    for count = 1, 14 do
        -- (560 less where they start; 57 a tab, a glyph's 28 over and under)
        T.ok((count * 57 + 56) * M.FitTabs(count) <= 560 - 26 + 1e-6, count .. " tabs")
    end
end)
