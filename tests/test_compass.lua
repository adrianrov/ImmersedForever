-- Lens's compass: party members' names in the format picked, and their raid
-- markers, which the game hands over as secrets (drawn, never compared)
local T = ...
local IMF = T.IMF

local function With(globals, fn)
    local saved = {}
    for k, v in pairs(globals) do saved[k] = { rawget(_G, k) } rawset(_G, k, v) end
    local ok, err = pcall(fn)
    for k in pairs(globals) do rawset(_G, k, saved[k][1]) end
    if not ok then error(err, 0) end
end

local function Marked(index, secret)
    local drawn, shown
    With({
        GetRaidTargetIndex = function() return index end,
        issecretvalue = function(v) return secret and v == index end,
        SetRaidTargetIconTexture = function(_, i) drawn = i end,
    }, function() shown = IMF.RaidMark({}, "party1") end)
    return shown, drawn
end

T.test("a raid marker is drawn, secret or not", function()
    local shown, drawn = Marked(8, true)
    T.eq(shown, true, "secret shown")
    T.eq(drawn, 8, "secret drawn")
    T.eq(Marked(1, false), true, "plain shown")
end)

T.test("no raid marker, nothing drawn", function()
    local shown, drawn = Marked(nil, false)
    T.eq(shown, false, "none")
    T.eq(drawn, nil, "none drawn")
    T.eq(Marked(0, false), false, "zero is none")
end)

-- One member 100 yards north; what the compass writes and draws for them
local function Draw(format, index)
    local s = IMF.DB("compass")
    local savedFormat, savedParty, savedUpdate, savedQuests = s.nameFormat, IMF.Geo.Party, IMF.Geo.Update, IMF.Geo.Quests
    local texts, drawn = {}, nil
    local savedText = IMF.Text
    IMF.Text = function(...)
        local fs = savedText(...)
        rawset(fs, "SetText", function(_, v) if v ~= "" then texts[v] = true end end)
        return fs
    end
    s.nameFormat = format
    IMF.Geo.Update = function() IMF.Geo.me.ok, IMF.Geo.me.facing = true, 0 return true end
    IMF.Geo.Quests = function() return nil, {} end
    IMF.Geo.Party = function()
        return { { unit = "party1", name = "Chata", east = 0, north = 100, yards = 100 } }
    end
    local frame = _G.ImmersedForeverCompass
    local create = _G.CreateFrame
    local ok, err = pcall(With, {
        -- (a stub frame answers any field: the marker's last place needs a number)
        CreateFrame = function(...)
            local f = create(...)
            rawset(f, "px", 1e6)
            return f
        end,
        UnitName = function() return "Chata" end,
        UnitFullName = function() return "Chata", "Rogfire" end,
        UnitIsPlayer = function() return true end,
        UnitOnTaxi = function() return false end,
        GetPlayerFacing = function() return 0 end,
        GetRaidTargetIndex = function() return index end,
        issecretvalue = function(v) return index ~= nil and v == index end,
        SetRaidTargetIconTexture = function(_, i) drawn = i end,
    }, function() frame:GetScript("OnUpdate")(frame, 0.2) end)
    IMF.Text = savedText
    s.nameFormat, IMF.Geo.Party, IMF.Geo.Update, IMF.Geo.Quests = savedFormat, savedParty, savedUpdate, savedQuests
    IMF.Geo.me.ok = false
    if not ok then error(err, 0) end
    return texts, drawn
end

T.test("the compass writes the name in its format and draws the marker", function()
    -- (the marker's text is made once, on the first draw: both checked there)
    local texts, drawn = Draw("firstInitial", 8)
    T.ok(texts["Chata R."], "first name, last initial")
    T.eq(drawn, 8, "skull")
    local _, none = Draw("first", nil)
    T.eq(none, nil, "no marker")
end)

T.test("your own tag on a member takes the dot's and the marker's place", function()
    local PT, tagged = IMF.PartyTags, nil
    local savedFor, savedDraw = PT.For, PT.Draw
    PT.For = function(unit) return unit == "party1" and "heart" or nil end
    PT.Draw = function(_, symbol) tagged = symbol return true end
    local ok, err = pcall(function()
        local _, drawn = Draw("first", 8)
        T.eq(tagged, "heart", "the tag")
        T.eq(drawn, nil, "not the marker")
    end)
    PT.For, PT.Draw = savedFor, savedDraw
    if not ok then error(err, 0) end
end)
