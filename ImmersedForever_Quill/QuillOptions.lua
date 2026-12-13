-- Quill's settings: the window on its main page, then the lines in it,
-- alerts, quick replies, and where it sits
local IMF = ImmersedForever
local O = IMF.Options
local Checkbox, Slider, Dropdown = O.Checkbox, O.Slider, O.Dropdown
local Header, Position = O.Header, O.Position
local Page = O.Page or function(root, name) return Settings.RegisterVerticalLayoutSubcategory(root, name) end

local TIMESTAMPS = {
    { "none", "None" }, { "%H:%M ", "15:27" }, { "%I:%M ", "03:27" }, { "%I:%M %p ", "03:27 PM" },
    { "%H:%M:%S ", "15:27:32" },
}

local function CVar(name)
    local get = C_CVar and C_CVar.GetCVar or _G.GetCVar
    local ok, v = pcall(get, name)
    return ok and type(v) == "string" and v or nil
end

function IMF.Quill.Options(root, rootLayout)
    Header(rootLayout, "Quill is the game's own chat, made bigger and easier to read on the Deck, in the bottom-left corner. Typing stays with the Steam keyboard (Steam + X) or your keyboard addon.")
    Checkbox(root, "quill", "enabled", "Quill",
        "Off: the chat goes back exactly where it was, at the game's text size. Also off while another chat addon (Prat, Chatter, Glass, ElvUI's chat...) runs the chat window.")
    Checkbox(root, "quill", "place", "Place the chat window",
        "Quill moves and sizes the chat (Edit layout moves it). Off: the game keeps it where you or it put it.")
    Slider(root, "quill", "width", "Width", 240, 900, 10, "Or drag the chat's bottom-right corner with the touchpad, as the game's own chat.")
    Slider(root, "quill", "height", "Height", 80, 600, 10, "The lines' part, without the tabs or the typing line.")
    Slider(root, "quill", "fontSize", "Text size", 10, 24, 1, "For every chat tab. The game's own size comes back when Quill is off.")
    Slider(root, "quill", "bgAlpha", "Background", 0, 1, 0.05, "0: no background, 1: solid.", 2)
    Checkbox(root, "quill", "hideButtons", "Put away the chat's side buttons",
        "The menu, channels, voice and friends buttons beside the chat, drawn invisible. Off: the game's own.")
    local styleLayout = rootLayout
    O.Button(root, styleLayout, "Typing line on the pad", "Use IM style", function() IMF.Quill.UseIM() end,
        "On the controller, Forever shows the chat's typing line (and keyboard addons) only with the IM chat style (Options > Social > Chat Style).",
        nil, function() return "Chat style now: " .. tostring(IMF.Quill.ChatStyle() or "?") end)

    -- Fade
    local cat = Page(root, "Fade when quiet")
    Checkbox(cat, "quill", "fade", "Fade when nothing is said",
        "A new line, a whisper, the typing line or the mouse on the chat brings it back at once.")
    Slider(cat, "quill", "fadeDelay", "Fade after (seconds)", 3, 120, 1)
    Slider(cat, "quill", "fadeAlpha", "Faded to", 0, 0.9, 0.05, "0: gone until something is said.", 2)
    Checkbox(cat, "quill", "fadeCombat", "Never in a fight", "Stays full while you fight.")
    Slider(cat, "quill", "backToBottom", "Back to the newest line after (seconds)", 0, 120, 5,
        "Scrolled up and left there, the chat goes back down by itself. 0: stays where you left it.")

    -- Lines
    local layout
    cat, layout = Page(root, "Lines")
    Dropdown(cat, "quill", "channelNames", "Channel names", { { "short", "Short: [2. Trade]" },
        { "number", "Number only: [2]" }, { "full", "The game's: [2. Trade - City]" } })
    Checkbox(cat, "quill", "classColors", "Names in class colours",
        "The game's own setting, turned on for every kind of line. Off: Quill leaves the game's choice alone.")
    O.Bound(cat, { kind = "dropdown", key = "quill_timestamps", label = "Timestamps (the game's setting)",
        tip = "Shown before each line. The game may need a /reload to start or stop them.",
        choices = TIMESTAMPS,
        get = function() return CVar("showTimestamps") or "none" end,
        set = function(v)
            local set = C_CVar and C_CVar.SetCVar or _G.SetCVar
            pcall(set, "showTimestamps", v)
        end })

    -- Alerts
    cat, layout = Page(root, "Alerts")
    Header(layout, "When someone whispers you or says your name: a sound, a buzz of the pad and a banner (with Lens), and the chat wakes up.")
    Checkbox(cat, "quill", "alerts", "Alerts")
    Checkbox(cat, "quill", "alertWhisper", "Whispers", "Battle.net whispers too.")
    Checkbox(cat, "quill", "alertName", "Your name in a line", "Say, yell, party, raid, guild, instance and the numbered channels.")
    Checkbox(cat, "quill", "alertSound", "Sound")
    Checkbox(cat, "quill", "alertVibrate", "Buzz the pad", "A short buzz, where the game can.")
    Checkbox(cat, "quill", "alertBanner", "Banner", "Lens's banner over the screen. Needs Lens, with its banners on.")

    -- Thanks
    cat, layout = Page(root, "Thank for buffs")
    Header(layout, "When another player casts a buff on you, Quill thanks them for you. One thanks per player every few minutes; in a fight it waits until the fight ends.")
    Checkbox(cat, "quill", "thank", "Thank players for buffs",
        "Off to start. Works with Quill's chat window on or off.")
    Dropdown(cat, "quill", "thankHow", "How", { { "emote", "The /thank emote" }, { "whisper", "A whisper" } },
        "The emote shows to the players near you; a whisper only to them. /say isn't offered: the game lets an addon say things only on a button press.")
    Slider(cat, "quill", "thankCooldown", "Same player again after (seconds)", 30, 1800, 30,
        "However many buffs they cast, a player is thanked once in this time.")
    Slider(cat, "quill", "thankMinDuration", "Shortest buff thanked (seconds)", 0, 600, 10,
        "Shorter ones (procs, quick heals over time) get no thanks. Buffs with no end always count.")
    Checkbox(cat, "quill", "thankGroup", "Thank my group too",
        "Off: buffs from your party or raid get no thanks (they're routine there).")
    Checkbox(cat, "quill", "thankPrint", "Say in my chat whom I thanked", "A line only you see.")
    Header(layout, "The whisper's words: /imf quill thanks <text>, where %s is the buff's name. To start: \"Thanks for the %s!\"")

    -- Quick replies
    cat, layout = Page(root, "Quick replies")
    Header(layout, "Bind \"Quick replies\" (Keybindings > AddOns > Immersed Forever: Quill), or /imf quill. Up / down pick a line, LT / RT the channel, A sends, Y opens the chat to type your own, B closes.")
    Header(layout, "Your lines: /imf quill phrase add <text>, /imf quill phrase remove <n>, /imf quill phrase list. Up to 10.")
    Header(layout, "Scroll the chat from the pad: bind \"Scroll the chat up / down\" and \"Chat: back to the newest line\".")

    -- Where it sits
    cat, layout = Page(root, "Position")
    Position(cat, layout, "quill")
    Header(layout, "/imf quill probe lists what the game's chat has, for a bug report. /imf quill reset puts it back in the corner.")
end
