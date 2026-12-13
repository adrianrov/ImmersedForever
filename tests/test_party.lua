-- Lens's party frames: the game's raid frame manager (the orange tab on the
-- screen's left edge) is hidden in a party, but kept in a raid
local T = ...
local IMF = T.IMF
local W = T.W

local faded, saved = {}, {}
local function Setup()
    faded = {}
    saved.FadeFor, saved.IsInRaid = IMF.FadeFor, _G.IsInRaid
    saved.manager = rawget(_G, "CompactRaidFrameManager")
    _G.CompactRaidFrameManager = CreateFrame("Frame")
    IMF.FadeFor = function(f, reason, on)
        if f == _G.CompactRaidFrameManager and reason == "party" then faded.manager = on end
    end
    local s = IMF.DB("party")
    saved.enabled, saved.hideGame = s.enabled, s.hideGame
    s.enabled, s.hideGame = true, true
end
local function Teardown()
    IMF.FadeFor, _G.IsInRaid = saved.FadeFor, saved.IsInRaid
    _G.CompactRaidFrameManager = saved.manager
    local s = IMF.DB("party")
    s.enabled, s.hideGame = saved.enabled, saved.hideGame
end

local function Case(name, fn)
    T.test(name, function()
        Setup()
        local ok, err = pcall(fn)
        Teardown()
        if not ok then error(err, 0) end
    end)
end

Case("in a party the raid manager is hidden", function()
    _G.IsInRaid = function() return false end
    W.Fire("GROUP_ROSTER_UPDATE")
    T.eq(faded.manager, true, "manager hidden")
end)

Case("in a raid the raid manager shows", function()
    _G.IsInRaid = function() return true end
    W.Fire("GROUP_ROSTER_UPDATE")
    T.eq(faded.manager, false, "manager shown")
end)

Case("with the game's party frames kept, so is the manager", function()
    _G.IsInRaid = function() return false end
    IMF.DB("party").hideGame = false
    IMF.PartyFrames.Apply()
    T.eq(faded.manager, false, "manager shown")
end)
