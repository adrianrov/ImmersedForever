-- Lens's party frames: the game's party menu (the raid frame manager, the
-- tab on the screen's left edge) stays unless turned off; the game's
-- raid-style frames are drawn at 0 in a party, and so is the white outline
-- they put round your target; ours marks the target instead; the quick
-- menu's party rows
local T = ...
local IMF = T.IMF
local W = T.W
local PF = IMF.PartyFrames

local faded, saved = {}, {}
local function Setup()
    faded = {}
    saved.FadeFor, saved.IsInRaid = IMF.FadeFor, _G.IsInRaid
    saved.manager = rawget(_G, "CompactRaidFrameManager")
    saved.container = rawget(_G, "CompactRaidFrameContainer")
    saved.member = rawget(_G, "CompactPartyFrameMember1")
    _G.CompactRaidFrameManager = CreateFrame("Frame")
    _G.CompactRaidFrameContainer = CreateFrame("Frame")
    IMF.FadeFor = function(f, reason, on)
        if reason ~= "party" then return end
        if f == _G.CompactRaidFrameManager then faded.manager = on end
        if f == _G.CompactRaidFrameContainer then faded.container = on end
    end
    local s = IMF.DB("party")
    saved.s = {}
    for _, k in ipairs({ "enabled", "hideGame", "gameMenu", "partyMenu", "targetGlow" }) do saved.s[k] = s[k] end
    s.enabled, s.hideGame, s.gameMenu, s.partyMenu, s.targetGlow = true, true, true, true, true
end
local function Teardown()
    IMF.FadeFor, _G.IsInRaid = saved.FadeFor, saved.IsInRaid
    _G.CompactRaidFrameManager = saved.manager
    _G.CompactRaidFrameContainer = saved.container
    _G.CompactPartyFrameMember1 = saved.member
    local s = IMF.DB("party")
    for k, v in pairs(saved.s) do s[k] = v end
end

local function Case(name, fn)
    T.test(name, function()
        Setup()
        local ok, err = pcall(fn)
        Teardown()
        if not ok then error(err, 0) end
    end)
end

Case("in a party the game's party menu stays, its raid-style frames don't", function()
    _G.IsInRaid = function() return false end
    W.Fire("GROUP_ROSTER_UPDATE")
    T.eq(faded.manager, false, "manager shown")
    T.eq(faded.container, true, "container hidden")
end)

Case("the game's party menu can be turned off", function()
    _G.IsInRaid = function() return false end
    IMF.DB("party").gameMenu = false
    W.Fire("GROUP_ROSTER_UPDATE")
    T.eq(faded.manager, true, "manager hidden")
end)

Case("in a raid both show", function()
    _G.IsInRaid = function() return true end
    IMF.DB("party").gameMenu = false
    W.Fire("GROUP_ROSTER_UPDATE")
    T.eq(faded.manager, false, "manager shown")
    T.eq(faded.container, false, "container shown")
end)

Case("with the game's party frames kept, so is everything", function()
    _G.IsInRaid = function() return false end
    IMF.DB("party").hideGame = false
    PF.Apply()
    T.eq(faded.manager, false, "manager shown")
    T.eq(faded.container, false, "container shown")
end)

-- a raid-style frame with its outline, to see what the outline is set to
local function Member()
    local alpha
    local h = { SetAlpha = function(_, a) alpha = a end }
    _G.CompactPartyFrameMember1 = { selectionHighlight = h }
    return function() return alpha end
end

Case("the game's white outline round your target is drawn at 0 in a party", function()
    _G.IsInRaid = function() return false end
    local alpha = Member()
    W.Fire("GROUP_ROSTER_UPDATE")
    T.eq(alpha(), 0, "outline hidden")
    W.Fire("PLAYER_TARGET_CHANGED")
    T.eq(alpha(), 0, "still hidden after a new target")
end)

Case("the outline comes back in a raid", function()
    _G.IsInRaid = function() return false end
    local alpha = Member()
    W.Fire("GROUP_ROSTER_UPDATE")
    _G.IsInRaid = function() return true end
    W.Fire("GROUP_ROSTER_UPDATE")
    T.eq(alpha(), 1, "outline shown")
end)

-- our mark on the targeted member
local function Fake()
    local function Tex()
        local t = { a = nil }
        function t.SetVertexColor() end
        function t.SetAlpha(self, a) self.a = a end
        return t
    end
    local p = Tex()
    p.band, p.top, p.bottom, p.ring = Tex(), Tex(), Tex(), Tex()
    return { picked = p }
end

Case("the targeted member is marked", function()
    local saveUIU = _G.UnitIsUnit
    _G.UnitIsUnit = function(a, b) return a == "party2" and b == "target" end
    local ok, err = pcall(function()
        local m1, m2 = Fake(), Fake()
        local s = IMF.DB("party")
        PF.Picked(m1, "party1", s)
        PF.Picked(m2, "party2", s)
        T.eq(m1.picked.a, 0, "not the target")
        T.eq(m2.picked.a, 1, "the target")
        T.eq(m2.picked.ring.a, 1, "its diamond ring")
        s.targetGlow = false
        PF.Picked(m2, "party2", s)
        T.eq(m2.picked.a, 0, "off when turned off")
    end)
    _G.UnitIsUnit = saveUIU
    if not ok then error(err, 0) end
end)

-- the quick menu's party rows
local function Rows()
    local keys = {}
    for _, a in ipairs(IMF.Quick.Items()) do keys[a.key] = true end
    return keys
end

Case("the party rows show only in a group", function()
    local saved2 = { IsInGroup = _G.IsInGroup, UnitIsGroupLeader = _G.UnitIsGroupLeader, UnitExists = _G.UnitExists }
    local ok, err = pcall(function()
        _G.IsInGroup = function() return false end
        T.eq(Rows().partyLeave, nil, "alone: no rows")
        _G.IsInGroup = function() return true end
        _G.IsInRaid = function() return false end
        _G.UnitIsGroupLeader = function() return true end
        _G.UnitExists = function() return true end
        local r = Rows()
        T.ok(r.partyLeave and r.partyRole and r.partyReady and r.partyMark and r.partyRaid, "all the rows")
        IMF.DB("party").partyMenu = false
        T.eq(Rows().partyLeave, nil, "turned off")
    end)
    for k, v in pairs(saved2) do _G[k] = v end
    if not ok then error(err, 0) end
end)

Case("markers go round, left goes back", function()
    local saved2 = { UnitExists = _G.UnitExists, GetRaidTargetIndex = _G.GetRaidTargetIndex, SetRaidTarget = _G.SetRaidTarget }
    local ok, err = pcall(function()
        local set
        _G.UnitExists = function() return true end
        _G.SetRaidTarget = function(_, i) set = i end
        _G.GetRaidTargetIndex = function() return nil end
        T.eq(PF.NextMark(1), 1, "none to star")
        T.eq(set, 1, "set star")
        T.eq(PF.NextMark(-1), 8, "none back to skull")
        _G.GetRaidTargetIndex = function() return 8 end
        T.eq(PF.NextMark(1), 0, "skull on to none")
    end)
    for k, v in pairs(saved2) do _G[k] = v end
    if not ok then error(err, 0) end
end)

Case("leaving takes two presses", function()
    local saved2 = { LeaveParty = _G.LeaveParty, C_PartyInfo = _G.C_PartyInfo }
    local ok, err = pcall(function()
        local left = 0
        _G.C_PartyInfo = { LeaveParty = function() left = left + 1 end }
        T.eq(PF.Leave(100), false, "first press arms")
        T.eq(left, 0, "not yet")
        T.eq(PF.Leave(102), true, "second leaves")
        T.eq(left, 1, "left")
        T.eq(PF.Leave(200), false, "later: arms again")
        T.eq(PF.Leave(210), false, "too slow: arms again")
        T.eq(left, 1, "still once")
    end)
    for k, v in pairs(saved2) do _G[k] = v end
    if not ok then error(err, 0) end
end)
