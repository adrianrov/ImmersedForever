-- The spell tracker's bar switch: off hides ours and the game's Cooldown
-- Manager, the alerts' reading of its lists goes on
local T = ...
local IMF = T.IMF
local TR = IMF.Tracker

-- (the game's Cooldown Manager: one spell in Essential)
local reads = 0
local item = { GetSpellID = function() return 78 end, IsShown = function() return true end }
local old = _G.EssentialCooldownViewer
_G.EssentialCooldownViewer = { GetItemFrames = function() reads = reads + 1 return { item } end }

local faded
local fadeFor = IMF.FadeFor
IMF.FadeFor = function(region, reason, on)
    if region == _G.EssentialCooldownViewer then faded = on end
    return fadeFor(region, reason, on)
end

-- (our diamonds up now: each one made is watched for Show and Hide)
local up = {}
local diamond = IMF.BannerDiamond
IMF.BannerDiamond = function(...)
    local t = diamond(...)
    rawset(t, "Show", function() up[t] = true end)
    rawset(t, "Hide", function() up[t] = nil end)
    return t
end

local s = IMF.DB("tracker")
local was = { enabled = s.enabled, showBar = s.showBar, hideGame = s.hideGame }
local function With(enabled, showBar, hideGame)
    s.enabled, s.showBar, s.hideGame = enabled, showBar, hideGame
    TR.Apply()
    reads = 0
    _G.ImmersedForeverTracker:GetScript("OnUpdate")(_G.ImmersedForeverTracker, 0.2)
end

T.test("the bar shows by default", function()
    T.eq(IMF.DEFAULTS.tracker.showBar, true, "showBar")
end)

T.test("on: our diamonds in the game's place", function()
    With(true, true, true)
    T.ok(next(up), "a diamond up")
    T.eq(faded, true, "the game's hidden")
end)

T.test("off: neither ours nor the game's, the lists still read for the alerts", function()
    With(true, false, false)
    T.eq(next(up), nil, "no diamond up")
    T.eq(faded, true, "the game's hidden")
    T.ok(reads > 0, "lists read")
end)

T.test("on again: the diamonds come back", function()
    With(true, true, true)
    T.ok(next(up), "a diamond up")
end)

T.test("spell tracker off: the game's shows, unless the bar is switched off", function()
    With(false, true, true)
    T.eq(faded, false, "the game's back")
    With(false, false, true)
    T.eq(faded, true, "the game's hidden")
end)

s.enabled, s.showBar, s.hideGame = was.enabled, was.showBar, was.hideGame
IMF.FadeFor, IMF.BannerDiamond = fadeFor, diamond
_G.EssentialCooldownViewer = old
TR.Apply()
