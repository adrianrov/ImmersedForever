-- Lens's own party tags: who has which, the friendly nameplates turned on
-- for them and put back, and the tag over the right plate
local T = ...
local IMF = T.IMF
local PT = IMF.PartyTags

local GUIDS = { party1 = "Player-1-A", party2 = "Player-1-B", target = "Player-1-A",
    nameplate1 = "Player-1-A", nameplate2 = "Player-9-Z", player = "Player-1-ME" }
local SECRET = {}

local function Case(name, fn)
    T.test(name, function()
        local w = { cvars = { nameplateShowFriendlyPlayers = "0" }, group = { party1 = true, party2 = true } }
        local globals = {
            C_CVar = { GetCVar = function(n) return w.cvars[n] end, SetCVar = function(n, v) w.cvars[n] = tostring(v) end },
            C_NamePlate = { GetNamePlateForUnit = function() return CreateFrame("Frame") end },
            IsInRaid = function() return false end,
            IsInInstance = function() return w.instance or false end,
            InCombatLockdown = function() return w.combat or false end,
            UnitExists = function(u) return w.group[u] or u:find("^nameplate") ~= nil or u == "target" end,
            UnitIsPlayer = function() return true end,
            UnitIsFriend = function() return true end,
            UnitInParty = function(u) return GUIDS[u] == GUIDS.party1 or GUIDS[u] == GUIDS.party2 end,
            UnitInRaid = function() return nil end,
            UnitGUID = function(u) return w.secret and SECRET or GUIDS[u] end,
            UnitIsUnit = function(a, b) if w.secret then return SECRET end return GUIDS[a] == GUIDS[b] end,
            issecretvalue = function(v) return v == SECRET end,
        }
        local saved = {}
        for k, v in pairs(globals) do saved[k] = { rawget(_G, k) } rawset(_G, k, v) end
        local db = _G.ImmersedForeverDB
        db.partyTags = nil
        w.said = {}
        function w.Shown()
            local text = ""
            PT.Probe(function(line) text = text .. line .. "\n" end)
            return text
        end
        local ok, err = pcall(fn, w)
        w.secret, w.combat, w.group = nil, nil, {}
        T.W.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
        T.W.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
        PT.Refresh()
        db.partyTags = nil
        for k in pairs(globals) do rawset(_G, k, saved[k][1]) end
        if not ok then error(err, 0) end
    end)
end

Case("a tag goes on a party member, round and back", function()
    T.eq(PT.Next("target", 1), "heart", "none to heart")
    T.eq(PT.For("party1"), "heart", "on the member")
    T.eq(PT.For("party2"), nil, "not on the other")
    T.eq(PT.Next("target", -1), "none", "back to none")
    T.eq(PT.For("party1"), nil, "gone")
    T.eq(PT.Next("target", -1), "skull", "none back to skull")
end)

Case("not on yourself or a stranger", function()
    T.eq(PT.Set("player", "star"), false, "yourself")
    T.eq(PT.Set("nameplate2", "star"), false, "a stranger")
end)

Case("friendly nameplates on for a tag, put back after", function(w)
    local C = "nameplateShowFriendlyPlayers"
    w.combat = true
    PT.Set("party1", "moon")
    T.eq(w.cvars[C], "0", "not in a fight")
    w.combat = false
    T.W.Fire("PLAYER_REGEN_ENABLED")
    T.eq(w.cvars[C], "1", "on after it")
    w.instance = true
    PT.Refresh()
    T.eq(w.cvars[C], "0", "off in a dungeon")
    w.instance = false
    PT.Refresh()
    T.eq(w.cvars[C], "1", "on again outside")
    w.group = {}
    T.W.Fire("GROUP_ROSTER_UPDATE")
    T.eq(w.cvars[C], "0", "back once they leave")
end)

Case("nameplates you have on yourself are left alone", function(w)
    w.cvars.nameplateShowFriendlyPlayers = "1"
    PT.Set("party1", "moon")
    PT.Set("party1", nil)
    T.eq(w.cvars.nameplateShowFriendlyPlayers, "1", "still on")
end)

Case("the tag is over their plate only, and stays when the game goes quiet", function(w)
    PT.Set("party1", "heart")
    T.W.Fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
    T.ok(w.Shown():find("no nameplate now"), "not on a stranger's")
    T.W.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    T.ok(w.Shown():find("tag over their nameplate"), "on theirs")
    T.eq(IMF.stopped["The nameplates"], nil, "the nameplates still run")
    w.secret = true
    PT.Refresh()
    w.secret = false
    T.ok(w.Shown():find("tag over their nameplate"), "kept through secrets")
    T.W.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    T.ok(w.Shown():find("no nameplate now"), "gone with the plate")
end)

Case("strangers' names go only when asked, never your group's", function()
    local s = IMF.DB("tags")
    PT.Set("party1", "heart")
    T.eq(PT.Stranger("nameplate2"), false, "shown to start")
    s.strangers = false
    local out, mine = PT.Stranger("nameplate2"), PT.Stranger("nameplate1")
    s.strangers = true
    T.eq(out, true, "a stranger left out")
    T.eq(mine, false, "your party stays")
end)

T.test("each symbol has its own place on the game's sheet", function()
    local seen = {}
    for _, k in ipairs(PT.SYMBOLS) do
        local at
        local tex = { SetTexture = function(_, f) at = f end, SetTexCoord = function(_, a, _, c) at = at .. a .. "," .. c end }
        T.ok(PT.Draw(tex, k), k)
        T.ok(not seen[at], k .. " is its own")
        seen[at] = true
        if k == "skull" then T.ok(at:find("0.75,0.25$"), "skull: 4th in the second row") end
    end
    T.eq(PT.Draw({}, nil), false, "none draws nothing")
end)
