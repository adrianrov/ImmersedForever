-- Every addon loads and logs in without an error our components catch
local T = ...
local IMF = T.IMF

T.test("the core is there", function()
    T.ok(IMF, "ImmersedForever table")
    T.eq(type(IMF.version), "string", "IMF.version")
end)

T.test("every component registers", function()
    local seen = {}
    for _, c in ipairs(IMF.components) do seen[c.key or c.addon or c.title] = c end
    T.ok(#IMF.components >= 3, "three components or more, got " .. #IMF.components)
end)

T.test("the core's version matches VERSION", function()
    local f = assert(io.open("VERSION"))
    local v = f:read("*l"):gsub("%s", "")
    f:close()
    T.eq(IMF.version, v, "IMF.version")
end)

T.test("no errors logged while loading and logging in", function()
    local log = _G.ImmersedForeverDB.report and _G.ImmersedForeverDB.report.log or {}
    local lines = {}
    for _, e in ipairs(log) do lines[#lines + 1] = e.text end
    T.eq(#log, 0, "logged errors (" .. table.concat(lines, " | ") .. ")")
end)
