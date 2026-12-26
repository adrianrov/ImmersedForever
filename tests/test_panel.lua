-- Signet's panel draws every tab without an error (outside the game: the
-- layout code runs, nothing is looked at)
local T = ...
local P = T.IMF.Signet.Panel

T.test("every tab draws", function()
    rawset(P.frame, "IsShown", function() return true end)
    rawset(P.frame, "IsVisible", function() return true end)
    _G.ImmersedForeverDB.report = nil
    for _, tab in ipairs(P.Pages()) do P.Go(tab) end
    local log = _G.ImmersedForeverDB.report and _G.ImmersedForeverDB.report.log or {}
    T.eq(#log, 0, "errors logged (" .. tostring(log[1] and log[1].text) .. ")")
    rawset(P.frame, "IsShown", function() return false end)
    rawset(P.frame, "IsVisible", function() return false end)
end)

