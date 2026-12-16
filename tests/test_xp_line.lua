-- The experience line: purple, the rested colour while rested (teal by
-- default: blue read as mana), the rested stretch drawn past what you have,
-- never past the level
local T = ...
local IMF = T.IMF
local P = IMF.PlayerFrame

T.test("the rested stretch ends past your experience, at most at the level", function()
    T.eq(P.RestedTo(100, 1000, 0), 0, "no rest: none drawn")
    T.eq(P.RestedTo(100, 1000, nil), 0, "unknown rest: none drawn")
    T.eq(P.RestedTo(100, 1000, 300), 400, "past what you have")
    T.eq(P.RestedTo(900, 1000, 300), 1000, "capped at the level")
end)

T.test("rested has its own colour, teal unless picked", function()
    local teal = P.RestedColor("teal")
    T.eq(P.RestedColor(nil), teal, "default teal")
    T.eq(P.RestedColor("nope"), teal, "unknown: teal")
    T.ok(P.RestedColor("blue") ~= teal, "blue still there")
    T.eq(IMF.DEFAULTS.player.restedColor, "teal", "the setting starts teal")
end)

T.test("the experience line is cut in tenths", function()
    T.eq(P.XP_BUBBLES, 10, "ten bubbles")
end)

T.test("the game's free-selection cursor is never faded (R3's ping)", function()
    local f = CreateFrame("Frame", "RaidTargetingFreeSelection")
    f.raidTargetingFooter = { inputLegend = CreateFrame("Frame") }
    local faded, was = {}, IMF.FadeFor
    IMF.FadeFor = function(region, reason, on)
        if on then faded[region] = true end
        return was(region, reason, on)
    end
    local inRaid = _G.IsInRaid
    _G.IsInRaid = function() return false end
    IMF.DB("party").enabled, IMF.DB("party").hideGame = true, true
    local ok, err = pcall(IMF.PartyFrames.Apply)
    IMF.FadeFor, _G.IsInRaid = was, inRaid
    _G.RaidTargetingFreeSelection = nil
    T.ok(ok, tostring(err))
    T.ok(next(faded) ~= nil, "the game's party frames still fade")
    T.ok(not faded[f], "the cursor is not faded")
    T.ok(not faded[f.raidTargetingFooter.inputLegend], "nor its legend")
end)
