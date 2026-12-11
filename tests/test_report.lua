-- /imf report: where an error happened
local T = ...
local IMF = T.IMF

T.test("an error in a dungeon says which kind of instance", function()
    _G.ImmersedForeverDB.report = nil
    local saved = _G.IsInInstance
    _G.IsInInstance = function() return true, "party" end
    IMF.LogError("test", "boom")
    _G.IsInInstance = saved
    local log = _G.ImmersedForeverDB.report.log
    T.eq(log[1].where, "Elwynn Forest (party)", "where")
    _G.ImmersedForeverDB.report = nil
end)
