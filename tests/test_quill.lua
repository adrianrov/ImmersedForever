-- Quill: channel names, the message filter handing everything back, the
-- corner it starts in, the fade, mentions of your name, alerts, and the
-- quick replies' lines, channels and buttons
local T = ...
local IMF = T.IMF
local Q = IMF.Quill
local A = Q.Alerts
local R = Q.Reply

local function Screen(w, h, fn)
    local gw, gh = rawget(UIParent, "GetWidth"), rawget(UIParent, "GetHeight")
    rawset(UIParent, "GetWidth", function() return w end)
    rawset(UIParent, "GetHeight", function() return h end)
    local ok, err = pcall(fn)
    rawset(UIParent, "GetWidth", gw)
    rawset(UIParent, "GetHeight", gh)
    if not ok then error(err, 0) end
end

-- Globals set for one test, then put back
local function With(globals, fn)
    local old = {}
    for k, v in pairs(globals) do old[k] = rawget(_G, k); rawset(_G, k, v) end
    local ok, err = pcall(fn)
    for k in pairs(globals) do rawset(_G, k, old[k]) end
    if not ok then error(err, 0) end
end

T.test("Quill: channel names, short and number only", function()
    T.eq(Q.ShortChannel("2. Trade - City", "short"), "2. Trade", "the zone dropped")
    T.eq(Q.ShortChannel("1. General - Elwynn Forest", "short"), "1. General", "General")
    T.eq(Q.ShortChannel("1. General - Elwynn Forest", "number"), "1", "number only")
    T.eq(Q.ShortChannel("2. Trade - City", "full"), "2. Trade - City", "the game's")
    T.eq(Q.ShortChannel("5. mychannel", "short"), "5. mychannel", "a channel of your own")
    T.eq(Q.ShortChannel("World", "short"), "World", "no number")
    T.eq(Q.ShortChannel(nil, "short"), nil, "nothing")
end)

T.test("Quill: the message filter hands every value back, the channel shorter", function()
    local s = IMF.DB("quill")
    s.channelNames = "short"
    local r = { Q.ChannelFilter(nil, "CHAT_MSG_CHANNEL", "hello", "Bob-Realm", "", "2. Trade - City", "", "", 0, 2,
        "Trade - City", nil, 7, "guid", nil, false) }
    T.eq(r[1], false, "the line is kept")
    T.eq(r[2], "hello", "the message")
    T.eq(r[3], "Bob-Realm", "the author")
    T.eq(r[5], "2. Trade", "the channel, shorter")
    T.eq(r[9], 2, "the channel's number")
    T.eq(r[12], 7, "a value after a nil")
    T.eq(r[13], "guid", "the sender's guid")
    T.eq(r[15], false, "the last value")
    T.eq(select("#", Q.ChannelFilter(nil, "E", "a", "b", "c", "d", nil, nil)), 7, "trailing nils kept")
    s.channelNames = "full"
    r = { Q.ChannelFilter(nil, "CHAT_MSG_CHANNEL", "hi", "Bob", "", "2. Trade - City") }
    T.eq(r[5], "2. Trade - City", "the game's names: untouched")
    s.channelNames = "short"
end)

T.test("Quill: it starts in the bottom-left corner, tabs and typing line inside", function()
    Screen(1280, 800, function()
        local s = { width = 400, height = 150, scale = 1 }
        local w, h = Q.Size(s)
        T.eq(w, 400, "its width")
        T.eq(h, 150 + 26 + 30, "lines, tabs and the typing line")
        Q.DefaultPlace(s)
        T.ok(s.placed, "placed")
        T.eq(s.x - w / 2, -640 + 8, "its left edge 8 in from the screen's")
        T.eq(s.y - h / 2, -400 + 8, "its foot 8 up from the screen's")
        s.width, s.height = 10, 5000
        w, h = Q.Size(s)
        T.eq(w, 240, "no narrower than 240")
        T.eq(h, 600 + 56, "no taller than 600")
    end)
end)

T.test("Quill: it fades after the wait, and comes back at once", function()
    local s = { enabled = true, fade = true, fadeDelay = 10, fadeAlpha = 0.2 }
    Q.Wake()
    local start = GetTime()
    Q.alpha = 1
    T.eq(Q.FadeAlpha(s, start + 5, 0.1, false), 1, "full before the wait")
    local a = Q.FadeAlpha(s, start + 11, 0.5, false)
    T.ok(a < 1 and a > 0.2, "easing down")
    for _ = 1, 20 do a = Q.FadeAlpha(s, start + 12, 0.5, false) end
    T.eq(a, 0.2, "down to the alpha picked")
    a = Q.FadeAlpha(s, start + 13, 0.5, true)
    T.eq(a, 1, "someone at the chat: full at once")
    s.fade = false
    Q.alpha = 0.5
    T.eq(Q.FadeAlpha(s, start + 100, 1, false), 1, "fade off: full")
end)

T.test("Quill: your name in a line, as a word of its own", function()
    local words = { "tester" }
    T.eq(A.Mentions("hey Tester, need help?", words), "tester", "with a comma")
    T.eq(A.Mentions("TESTER!", words), "tester", "shouted")
    T.eq(A.Mentions("the testers are here", words), nil, "part of another word")
    T.eq(A.Mentions("look |cff9d9d9d|Hitem:1:0|h[Tester's Ring]|h|r", words), nil, "inside a link")
    T.eq(A.Mentions(nil, words), nil, "nothing")
    local s = { alertName = true, alertWords = "tank, heals" }
    local w = A.Watched(s)
    T.eq(w[1], "tester", "your name first")
    T.eq(w[2], "tank", "then your words")
    T.eq(w[3], "heals", "trimmed")
end)

T.test("Quill: alerts for a whisper and your name, not your own lines", function()
    local s = IMF.DB("quill")
    s.enabled, s.alerts, s.alertWhisper, s.alertName = true, true, true, true
    local fired = {}
    local old = A.Fire
    A.Fire = function(info) fired[#fired + 1] = info end
    local ok, err = pcall(function()
        A.OnEvent("CHAT_MSG_WHISPER", "hi there", "Bob-Realm")
        T.eq(#fired, 1, "a whisper")
        T.eq(fired[1].title, "Bob whispers", "who")
        T.ok(fired[1].whisper, "as a whisper")
        A.OnEvent("CHAT_MSG_WHISPER", "again", "Bob-Realm")
        T.eq(#fired, 1, "the same person again at once: said once")
        A.OnEvent("CHAT_MSG_GUILD", "where is tester?", "Ann")
        T.eq(#fired, 2, "your name in guild")
        T.eq(fired[2].title, "Ann said your name", "who said it")
        A.OnEvent("CHAT_MSG_SAY", "tester here", "Tester")
        T.eq(#fired, 2, "your own line: nothing")
        A.OnEvent("CHAT_MSG_SAY", "hello all", "Cid")
        T.eq(#fired, 2, "no name: nothing")
        s.alerts = false
        A.OnEvent("CHAT_MSG_WHISPER", "hi", "Dee")
        T.eq(#fired, 2, "alerts off: nothing")
    end)
    A.Fire = old
    s.alerts = true
    if not ok then error(err, 0) end
end)

T.test("Quill: quick replies, a line each, added and removed", function()
    local s = { phrases = "ty\n  omw  \n\ninv pls" }
    local list = R.Phrases(s)
    T.eq(#list, 3, "blank lines skipped")
    T.eq(list[2], "omw", "trimmed")
    list[#list + 1] = "brb"
    R.SetPhrases(list, s)
    T.eq(s.phrases, "ty\nomw\ninv pls\nbrb", "kept as one setting")
    local db = IMF.DB("quill")
    local before = db.phrases
    db.phrases = "ty"
    R.Command("add gg wp")
    T.eq(R.Phrases()[2], "gg wp", "added")
    R.Command("remove 1")
    T.eq(R.Phrases()[1], "gg wp", "removed")
    db.phrases = before
end)

T.test("Quill: the channels there are, auto picking your group", function()
    With({ IsInGroup = function() return false end, IsInRaid = function() return false end,
        IsInGuild = function() return true end, ChatEdit_GetLastTellTarget = function() return "Bob" end,
        SAY = "Say", PARTY = "Party", RAID = "Raid", GUILD = "Guild", WHISPER = "Whisper",
        INSTANCE_CHAT = "Instance", LE_PARTY_CATEGORY_INSTANCE = 2 }, function()
        local c = R.Channels()
        T.eq(c[1].key, "auto", "auto first")
        T.eq(c[1].type, "SAY", "alone: auto is Say")
        T.eq(c[1].label, "Auto (Say)", "its name")
        local kinds = {}
        for _, ch in ipairs(c) do kinds[ch.key] = ch end
        T.ok(kinds.GUILD, "guild")
        T.ok(not kinds.PARTY, "no party alone")
        T.eq(kinds.WHISPER.target, "Bob", "the last whisper")
        T.eq(kinds.WHISPER.slash, "/w Bob ", "its slash")
    end)
    With({ IsInGroup = function() return true end, IsInRaid = function() return false end,
        IsInGuild = function() return false end, ChatEdit_GetLastTellTarget = function() return nil end,
        PARTY = "Party", LE_PARTY_CATEGORY_INSTANCE = 2 }, function()
        local c = R.Channels()
        T.eq(c[1].type, "INSTANCE_CHAT", "in an instance group: auto is Instance")
    end)
end)

T.test("Quill: the picker's buttons move, change channel and send", function()
    local sent = {}
    With({ SendChatMessage = function(text, kind, _, target) sent[#sent + 1] = { text, kind, target } end,
        C_ChatInfo = { SendChatMessage = function(text, kind, _, target) sent[#sent + 1] = { text, kind, target } end },
        IsInGroup = function() return true end, IsInRaid = function() return false end,
        IsInGuild = function() return true end, ChatEdit_GetLastTellTarget = function() return nil end,
        LE_PARTY_CATEGORY_INSTANCE = 2 }, function()
        local db = IMF.DB("quill")
        local before, chan = db.phrases, db.replyChannel
        db.phrases, db.replyChannel = "ty\nomw\nbrb", "auto"
        R.Open()
        R.Act("down")
        R.Act("down")
        R.Act("down")
        R.Act("next")
        R.Act("A")
        T.eq(#sent, 1, "one line sent")
        T.eq(sent[1][1], "ty", "down past the last goes back to the first")
        T.eq(sent[1][2], "SAY", "the channel after auto: say")
        T.eq(db.replyChannel, "SAY", "remembered for next time")
        db.phrases, db.replyChannel = before, chan
    end)
end)

T.test("Quill: dragging the corner resizes it, the top-left corner staying", function()
    local start = { w = 400, h = 150, x = -432, y = -297 }
    local w, h, x, y = Q.Resized(start, 100, -50, 1)
    T.eq(w, 500, "wider by the drag")
    T.eq(h, 200, "down: taller")
    T.eq(x - w / 2, start.x - start.w / 2, "left edge stays")
    T.eq(y + h / 2, start.y + start.h / 2, "top edge stays")
    w, h = Q.Resized(start, -1000, 1000, 1)
    T.eq(w, 240, "no narrower than 240")
    T.eq(h, 80, "no shorter than 80")
    w, h, x = Q.Resized(start, 100, 0, 2)
    T.eq(w, 450, "at size 2 the drag counts half")
    T.eq(x, start.x + 50, "its centre moves half of the 100 screen pixels grown")
end)
