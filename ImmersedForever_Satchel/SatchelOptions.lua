-- Satchel's settings: its switches on its main page, a page per helper
local IMF = ImmersedForever
local O = IMF.Options
local Checkbox, Slider, Dropdown = O.Checkbox, O.Slider, O.Dropdown
local Colors, FontList, Header, Position = O.Colors, O.FontList, O.Header, O.Position
local Page = O.Page or function(root, name) return Settings.RegisterVerticalLayoutSubcategory(root, name) end

local MARK_KEYS = { { "PADLTRIGGER+PADLSTICK", "L2 + L3" }, { "PADRTRIGGER+PADLSTICK", "R2 + L3" },
    { "PADLSHOULDER+PADLSTICK", "L1 + L3" }, { "none", "None" } }
local STICKS = { { "PADLSTICK", "Left stick press (L3)" }, { "PADRSTICK", "Right stick press (R3)" }, { "none", "None" } }

function IMF.Satchel.Options(root, rootLayout)
    Header(rootLayout, "Satchel adds to the game's own bags; it never replaces them.")
    Checkbox(root, "satchel", "enabled", "Satchel", "All of Satchel's helpers.")
    Checkbox(root, "satchel", "upgrades", "Upgrade arrows", "An arrow on gear in your bags that beats what you wear.")
    Checkbox(root, "satchel", "smartJunk", "Smart junk", "Gear you can't use or have outgrown counts as junk too, not only greys.")
    Checkbox(root, "satchel", "mail", "The mailbox on the pad",
        "At a mailbox: read, take and send mail in one window. The letter's side knows what your other characters need.")
    Checkbox(root, "satchel", "sellJunk", "Sell junk at merchants", "What Satchel calls junk, sold as soon as a merchant opens.")
    Checkbox(root, "satchel", "repair", "Repair at merchants", "All your gear, as soon as a merchant who repairs opens.")
    Checkbox(root, "satchel", "cleanup", "Clean up with a stick press", "While the bags are open: the game's own sort.")
    Checkbox(root, "satchel", "full", "Full bags helper", "When the bags are nearly full: what to throw away, marked.")
    Checkbox(root, "satchel", "bank", "The bank on the pad",
        "At a banker: your bags and the bank side by side, one row per item. A moves it all across, Y banks what you usually bank or takes what your quests need.")

    -- Upgrade arrows
    local cat, alayout = Page(root, "Upgrade arrows")
    Dropdown(cat, "satchel", "source", "Upgrades from", {
        { "auto", "Automatic (Pawn, else another upgrade addon, else Satchel)" },
        { "pawn", "Pawn" },
        { "builtin", "Satchel's own scoring" },
        { "none", "None (let another addon mark them)" } },
        "Pawn uses your Pawn scales. With Upgrade Scout or Cheap Upgrades, pick None or Automatic: they mark the bags themselves.")
    Header(alayout, "How gear is scored (by stats or level, better by at least, your armour type): Immersed Forever's Gear scoring page.")
    Dropdown(cat, "satchel", "arrowColor", "Arrow colour", Colors("satchel", "arrowColor"))
    Slider(cat, "satchel", "arrowSize", "Arrow size", 10, 30, 1)
    Dropdown(cat, "satchel", "arrowCorner", "Arrow corner", {
        { "TOPLEFT", "Top left" }, { "TOPRIGHT", "Top right" }, { "BOTTOMLEFT", "Bottom left" },
        { "BOTTOMRIGHT", "Bottom right" } })

    -- Junk
    local layout
    cat, layout = Page(root, "Junk")
    Header(layout, "Junk: greys, and with smart junk, white gear (or bound green gear) you can't use, of a lighter armour, outgrown or cheap.")
    Checkbox(cat, "satchel", "junkIcons", "Junk coin in the bags", "The game's own coin on each junk item.")
    Checkbox(cat, "satchel", "junkTips", "Say why in the tooltip", "Satchel: junk - outgrown, and so on.")
    Dropdown(cat, "satchel", "markKey", "Mark junk / not junk", MARK_KEYS,
        "On the item the game's cursor is on, with the bags open. Remembered for this character.")
    Header(layout, "Worth more at the auction house (Auctionator's prices): never junk, never sold for you.")
    Dropdown(cat, "satchel", "prices", "Prices from", {
        { "auto", "Auctionator when it knows the item, else vendor" }, { "vendor", "Vendor only (no auction check)" } })
    Slider(cat, "satchel", "auctionRatio", "Auction price at least (times the vendor's)", 1.5, 10, 0.5,
        "After the auction house's 5% cut.", 1)
    Slider(cat, "satchel", "auctionMin", "And at least this much more (silver)", 0, 500, 5)
    Checkbox(cat, "satchel", "auctionIcons", "Gold coin on those in the bags")

    -- Quest items
    cat = Page(root, "Quest items")
    Checkbox(cat, "satchel", "questTips", "Say which quest needs it", 'An orange line on ordinary items a quest asks for: Needed for "Raptor Horns".')
    Checkbox(cat, "satchel", "questWarn", "Warn when one is sold", "With where to buy it back.")
    Checkbox(cat, "satchel", "questLater", "Also for quests you can still pick up",
        "Needs QuestieDB (it comes with Questie): the quests you haven't taken yet that ask for the item.")
    Checkbox(cat, "satchel", "keepReagents", "Keep reagents and recipes for your professions",
        "Never junk, sold or suggested: what your professions make things from, and recipes you don't know yet.")

    -- Merchants
    cat = Page(root, "Merchants")
    Checkbox(cat, "satchel", "buybackSafe", "At most 12 a visit", "So everything sold can still be bought back.")
    Checkbox(cat, "satchel", "guildRepair", "Repair from the guild bank first", "When your guild pays and the bank has enough.")
    Checkbox(cat, "satchel", "report", "Say what it came to", "A chat line: repaired for, sold for.")

    -- Clean-up
    cat, layout = Page(root, "Clean-up")
    Dropdown(cat, "satchel", "cleanupKey", "Button", STICKS,
        "Only while the bags are open, the stick alone. With Improved Forever's clean-up on, it does this instead.")
    Checkbox(cat, "satchel", "hint", "Show the button over the bags", "And how many slots are free.")

    -- The bank
    cat, layout = Page(root, "Bank")
    Header(layout, "D-pad: move, left / right the other side. L2 / R2: the groups. A: move all of it. X: one stack. Y: bank the usual (bags) or take what quests need (bank). A on a group: fold it. L3: options (order, clean up, usually banked). R3: search. Atop the bank: its bag slots (A puts a bag in, or buys the next, A twice). B: the game's bank (View brings this back).")
    Checkbox(cat, "satchel", "bankHideGame", "Hide the game's bank and bags while it's up",
        "They come back when you leave it with B.")
    Checkbox(cat, "satchel", "bankTip", "Show the item's tooltip", "Beside the window. View turns it on and off.")

    -- The mailbox
    cat, layout = Page(root, "Mail")
    Header(layout, "L1 / R1: inbox or send. A: take, or put in. L3: options. B: the game's mailbox.")
    Checkbox(cat, "satchel", "mailHideGame", "Hide the game's mailbox and bags while it's up",
        "They come back when you leave it with B.")
    Checkbox(cat, "satchel", "mailTip", "Show the item's tooltip", "Beside the window. View turns it on and off.")
    Checkbox(cat, "satchel", "mailTake", "Take auction mail in the game's mailbox too",
        "A button on the game's inbox (and R3) takes everything the auction house sent: purchases, gold, expired items.")

    -- Full bags
    cat, layout = Page(root, "Full bags")
    Slider(cat, "satchel", "fullAt", "Help when free slots are at most", 0, 10, 1)
    Slider(cat, "satchel", "picks", "How many to suggest", 1, 6, 1)
    Checkbox(cat, "satchel", "marks", "Mark them in the bags", "A red rim and cross.")
    Checkbox(cat, "satchel", "room", "Make room when loot won't fit",
        "When the game says your bags are full: a list of what to throw away (least worth keeping first). A twice destroys the one you pick, then the loot goes into its slot.")
    Checkbox(cat, "satchel", "keepConsumables", "Never suggest food, potions and the like")
    Checkbox(cat, "satchel", "keepRare", "Never suggest rare or better")
    Checkbox(cat, "satchel", "card", "A card on screen", "Off, or without Lens: a chat line.")
    Dropdown(cat, "satchel", "font", "Card title font", FontList())
    Slider(cat, "satchel", "titleSize", "Card title size", 10, 24, 1)
    Slider(cat, "satchel", "textSize", "Card text size", 9, 20, 1)
    Position(cat, layout, "satchel")
end
