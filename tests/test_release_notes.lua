-- The release notes (scripts/notes.lua): every file in notes/ reads right,
-- and they land under the version in the changelog and on the What's new page
local T = ...
local M = assert(loadfile("scripts/notes.lua"))()

local LINES = { "- **One.** 100% \"quoted\".", "- **Two.**" }
local NEWS = { { "Signet: \"one\"", "Now 100% \\ better." } }

T.test("every file in notes/ reads right", function()
    local lines, why = M.Gather()
    T.ok(lines, tostring(why))
end)

T.test("a file: the changelog's lines, then the page's notes", function()
    local n = assert(M.Parse("- **A.** Long.\n- **B.** More.\n\n## What's new\n### Title\nOne line\nand another.\n### Next\nTip.\n"))
    T.eq(n.log, "- **A.** Long.\n- **B.** More.")
    T.eq(#n.news, 2)
    T.eq(n.news[1][1] .. "|" .. n.news[1][2], "Title|One line and another.")
    T.eq(#assert(M.Parse("- Only the changelog.\n")).news, 0, "the page left out")
end)

T.test("a file that's wrong says so", function()
    for _, text in ipairs({ "", "No dash.", "# Heading\n- x", "- x\n## What's new\n", "- x\n## What's new\n### Title\n",
        "- x\n## What's new\nNo title.\n" }) do
        local ok, why = M.Parse(text)
        T.ok(not ok and why, "refused: " .. text)
    end
end)

T.test("the changelog: a new section, or after what's Unreleased", function()
    T.eq(M.Changelog("# Changelog\n\n## 1.0\n- old\n", LINES, "1.1"),
        "# Changelog\n\n## 1.1\n" .. LINES[1] .. "\n" .. LINES[2] .. "\n\n## 1.0\n- old\n", "none yet")
    T.eq(M.Changelog("# Changelog\n\n## Unreleased\n- here\n\n## 1.0\n- old\n", LINES, "1.1"),
        "# Changelog\n\n## 1.1\n- here\n" .. LINES[1] .. "\n" .. LINES[2] .. "\n\n## 1.0\n- old\n", "some there")
    T.eq(M.Changelog("# Changelog\n\n## Unreleased\n- here\n\n## 1.0\n- old\n", {}, "1.1"),
        "# Changelog\n\n## 1.1\n- here\n\n## 1.0\n- old\n", "only those there")
end)

T.test("the What's new page: a new entry, or after what's Unreleased", function()
    local OLD = "    { version = \"1.0\", notes = {\n        { \"Old\",\n            \"Tip\" },\n    } },\n}\nreturn N.entries\n"
    local function Entries(text) return assert(loadstring("local N = {}\n" .. text))() end
    local e = Entries(M.WhatsNew("N.entries = {\n" .. OLD, NEWS, "1.1"))
    T.eq(#e, 2, "a new entry")
    T.eq(e[1].version .. e[1].notes[1][1] .. e[1].notes[1][2], "1.1" .. NEWS[1][1] .. NEWS[1][2], "its words kept")
    local HERE = "    { version = \"Unreleased\", notes = {\n        { \"Here\",\n            \"Tip\" },\n    } },\n"
    e = Entries(M.WhatsNew("N.entries = {\n" .. HERE .. OLD, NEWS, "1.1"))
    T.eq(#e, 2, "no second entry")
    T.eq(e[1].version .. e[1].notes[1][1] .. e[1].notes[2][1], "1.1Here" .. NEWS[1][1], "after those there")
    T.eq(e[2].notes[1][1], "Old", "the older one untouched")
end)
