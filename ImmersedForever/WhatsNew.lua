-- What's new: a page of the settings window with what the last updates
-- changed, opened by itself the first time you log in after an update (out
-- of a fight; a setting), and any time with /imf new.
-- Each note is a line (what it is, short enough for one row) and its tip
-- (the longer words, under the list when the row is picked). Newest first;
-- keep the last three or so. Don't add a change's notes here: they go in a
-- file of their own in notes/, and scripts/bump.sh puts them in at release.
local IMF = ImmersedForever

local N = {}
IMF.WhatsNew = N

N.entries = {
    { version = "1.27.2", notes = {
        { "Satchel: the View button is yours again",
            "The mailbox no longer pops up when you press View away from a mailbox." },
    } },
    { version = "1.27.1", notes = {
        { "Restart the game once after this update",
            "If Signet's Auctions tab doesn't work right, quit the game and start it again. A /reload isn't enough for the game to find new files." },
        { "Handbook: spells off the step card",
            "A new setting keeps spells to train off the card on the sidebar. Your professions' steps still show, and the Handbook still lists the spells." },
        { "Lens: shorter numbers for your target",
            "Health and mana no longer overlap: `1,240 · 62%` and `MP 540`. Aggro is now beside the portrait and \"Target: ...\" at the right end. For the full health: Target frame, Text." },
        { "Signet: sold means sold",
            "Auctions that sold no longer show as cancelled or came back. When one is gone and it isn't known yet whether it sold, it waits under \"Ended\": open your mailbox and Signet reads which it was. Wrong entries from before no longer count in your sales history." },
    } },
    { version = "1.27.0", notes = {
        { "Restart the game once after this update",
            "If the Handbook or the nameplates don't work right, quit the game and start it again. A /reload isn't enough for the game to find new files." },
        { "Handbook: a button to open it",
            "In the spellbook and the professions window, look for the book, L3 and \"Handbook\" in the title bar. The tab on the side was hidden behind the window; that's fixed too." },
        { "Handbook: weapon skills",
            "R2 on your class's page: the weapons you can still learn, what they cost, and which weapon master teaches them. Hunters and warlocks have a third list, for pets and demons." },
        { "Handbook: everything at a trainer",
            "At a trainer, L3 opens the Handbook beside them, and its first row learns all they teach you now. A asks, A again pays." },
        { "Handbook: where recipes drop",
            "Recipes from quests and enemies say which quest or enemy, and where. X shows the way." },
        { "Lens: the interact button over characters",
            "What your interact button would act on shows the button in your glyph style, with an icon and a word: Talk, Shop, Loot, Mine... Nameplates has the settings." },
        { "Lens: nameplates in colour, with bigger words",
            "Friends are green again, neutral yellow, enemies red. Small arrows mark who your next attack goes to when you have no target." },
        { "Lens: crowd control and shields on nameplates",
            "What holds an enemy (a stun, a fear, a sheep) is beside its plate with the time left. A pale strip over the health is a shield that takes the damage first." },
    } },
    { version = "1.26.0", notes = {
        { "Restart the game once after this update",
            "If the mailbox or the Handbook doesn't work right, quit the game and start it again. A /reload isn't enough for the game to find new files." },
        { "Handbook: your next step on screen",
            "A card by your quests says what to train or make next, and the arrow leads to the trainer in town. The quick menu (L3 + R3) picks what it follows, or turns it off." },
        { "Handbook: quests that teach a spell",
            "On your class's page, X on a spell that comes from a quest marks who to talk to, then follows each quest until the spell is yours. A shows every step." },
        { "Handbook: in the game's windows",
            "The professions window and the spellbook have a Handbook tab: L3 opens it in their place, B goes back. It no longer covers them." },
        { "Handbook: every recipe to learn",
            "Each profession has its own tab now, with its name and skill on top. R2 there lists every recipe you can learn, who teaches it and what it takes." },
        { "Lens: last names on nameplates",
            "Players' nameplates show their last name too. For less, see Nameplates, Player names. Plates also pass behind the target frame now, not over it." },
        { "Lens: nameplates on friendly NPCs",
            "Vendors, guards and quest givers have the same name tag now. To turn it off: Nameplates, Friendly NPCs too." },
        { "Lens: long names fit on the target frame",
            "The quest and loot icons moved to the right end, so your target's name has the whole left side. Who it's targeting is now under the kind of creature, beside Aggro." },
        { "Satchel: the mailbox on the pad",
            "Read, take and send mail in one window. A takes a mail and Y takes everything. L1 or R1 opens the Send page. B goes back to the game's mailbox." },
        { "Satchel: send your characters what they need",
            "Pick one of your characters and Y puts in what's on their Signet shopping list. Log in on each character once so Satchel knows them." },
    } },
    { version = "1.25.0", notes = {
        { "Restart the game once after this update",
            "If the Handbook or an icon is missing, quit the game and start it again. A /reload isn't enough for the game to find new files." },
        { "Satchel: the bank in the game's frame",
            "The bank window has the game's own border, the banker's portrait, the title and a close button that closes the bank." },
        { "Button glyphs in one size",
            "Every button glyph beside text is now the same size, in Signet, Satchel, Lens, Creel, Quill, Sextant and the settings. The gamepad bar's own glyphs still follow their Glyph size setting." },
        { "Settings window: nothing overlaps at the bottom",
            "Every Lens section fits in the list on the left, and the description of the picked setting sits above the button hints instead of over them." },
        { "Settings window: icon tabs down the side",
            "Each component is now an icon on the right (L1 / R1 to switch), with its name and what it's for at the top. The window has a new look made from the game's own art; every button does what it did before." },
        { "Handbook: what to train and make next",
            "A guide window for the pad: class spells ready to train and their cost, what to make to level each profession with what it needs and what else would do, and X to show the way to the trainer. Quick menu (L3 + R3) > Handbook, or L3 in the professions window or at a trainer." },
        { "Lens: the arrow follows your map pin",
            "Put a pin on the map and track it, or press X in the Handbook, and the arrow and compass lead there." },
        { "Lens: nameplates you can read",
            "They stand over the head now, white on a dark panel, and your target's is bigger with a white frame. \"!\" means it's attacking you, a shield that you can't stop its cast. Too high or low? Nameplates, Height over the head." },
        { "Lens: short text for your frame",
            "Player and pet, Text, \"Short\": health and its percent, your mana, and your experience's percent, nothing else. The long text also no longer overlaps when your portrait is at the left or right." },
        { "Lens: check your buff reminders",
            "/imf reminders test shows them all for 10 seconds, so you see where they sit. Poisons and shaman weapon spells are read the right way now." },
        { "Lens: kill it, loot it, or leave it",
            "Your target frame now shows a sword for a quest kill, a skull for an enemy far above your level, a bag for a quest drop or loot waiting on it, and a lock when someone else has it. Counts show how many you have. To turn them off: Target frame, Quest and loot icons." },
        { "Lens: a target frame you can read",
            "Names are white and bigger, on a darker backing. The health line still shows friend or foe, and Aggro is white on red. To colour names again: Target frame, Name colour." },
        { "Sextant: the Tracking list tidied",
            "It shows one banker instead of two, and closes when you click anywhere outside it. The Add-ons list closes the same way." },
        { "Signet: listings load during a scan",
            "Open a search result while a scan runs and its auctions come in as soon as the auction house answers, or by themselves when the scan is done." },
        { "Signet: market tags with icons",
            "Trending, Sells fast, Selling, Falling, Slow and Quiet are rounded, coloured tags now, each with its own icon." },
    } },
    { version = "1.24.0", notes = {
        { "Signet: what's selling comes first",
            "Sell, Crafting and Recipes worth buying put items that sell ahead of ones that only have a good price, with tags: Trending, Sells fast, Falling, Quiet... It learns from one scan to the next, so give it two." },
        { "Signet: consumables for your spec",
            "No more mana elixirs for a rogue. Each talent tree has its own needs, and Top pick and Best deal only go to what suits you. L3 still shows the rest." },
        { "Satchel: bank window at full colour",
            "It looked greyed out, as if switched off. The stone is darker, the focused row gold, the icons bright, and groups fold with the game's plus and minus." },
        { "Signet: no more overlapping text",
            "The budget fits on its line, and the scan button says when it can go again. Long names are cut short instead of running into the talent buttons." },
        { "Signet: buttons in one order",
            "Along the bottom of every page: A, B, X, Y, then the triggers, the sticks, View and the D-pad. L2 / R2 share one button, and so do left / right." },
        { "Signet: recipes have their names",
            "Some recipes worth buying showed a number and no icon. The list fills in now as the game loads them." },
    } },
    { version = "1.23.0", notes = {
        { "Satchel: bank bags, search, folding",
            "The bank's bag slots on top: put a bag in, or buy the next slot (A twice). A on a group folds it. R3 searches, L3 has the order, clean up and usually banked." },
        { "Lens: reminders for your own buffs",
            "A glowing diamond beside your player frame while an aspect, armor, shield, blessing... is missing, with the button it's on. Hunters get one for Hunter's Mark on the target too. Each is a switch: Lens > Buff reminders." },
        { "Signet: four tabs instead of seven",
            "Buy, Sell, Auctions, Crafting. Upgrades, Consumables and Waylaid Crates open from Buy's first page: A opens one, B steps back." },
        { "Signet: a shopping list",
            "Y in a Buy window adds what you're looking at, and a recipe on Crafting adds all it's missing. It counts what you carry, then Buy it all goes through the rest one after another." },
        { "Signet: recipes worth buying",
            "On Crafting: recipes for sale that you don't know, and how many sales it takes for each to pay for itself." },
        { "Lens: your own party tags",
            "A heart, star, moon... over someone in your party that only you see, so nothing huge sits over your own head. Target them, L3 + R3, Your own tag. Size and more: Lens > Party tags." },
        { "Lens: raid marker size",
            "The star, skull... beside a nameplate has a size now, and keeps it farther away: Lens > Nameplates." },
        { "Lens: pick the quests' order",
            "The sidebar's other quests go nearest first, with their yards, and a line over them says so. Or by level, by progress, by zone, or the game's order: Lens > Sidebar." },
        { "Lens: an icon and level on every quest",
            "A note is a quest under way; the ? only shows once it's ready to turn in. Each quest in the sidebar's list has its level, in its difficulty's colour." },
        { "Signet: sell several bags at once",
            "Items that don't stack (bags, gear) used to go up one per post. Now one post puts up as many as you pick, each its own auction at your price. Left / right in the Post window sets how many." },
        { "Flight bar: the right time left",
            "It could sit at about 10 seconds while you still flew. It counts down by the clock now, knows most flights before you've flown them, and counts the Frequent Flier perk. /imf flight lists your last flights." },
        { "Lens: raid markers on the compass",
            "A star, skull... on a party member now shows in place of their dot, and over their portrait on the party frames. The game doesn't tell addons where a marked enemy or NPC is." },
        { "Lens: party names on the compass",
            "Compass > Name format: first name, first and last, or either one as an initial, as on your player frame." },
        { "Lens: hide the cooldown manager bar",
            "Cooldown manager bar on the Lens page: off hides it altogether, ours and the game's. The spell alerts still show." },
        { "Lens: pet commands on the bar",
            "L1 + L2 fills the bar with your pet's commands, R1 + R2 with its abilities: one press on the D-pad or a face button runs one. Up attacks, down follows, left stays, A is passive, B defensive. The game's wheel is a setting under Gamepad bar." },
        { "Lens: pet buttons no longer blank",
            "Your pet's portrait shows on L1 + L2, lit while it attacks, and R1 + R2 is no longer grey. L1 + L2 also comes back when the game leaves it hidden after you call a pet. /imf pet says what the bar sees." },
    } },
    { version = "1.22.0", notes = {
        { "Signet: your sales history",
            "Y on the Auctions tab shows what sold, at what price, how long it took to sell, and what keeps coming back unsold. Kept 90 days." },
        { "Signet: Sell prices from your sales",
            "\"Sells in about 2 h at 9s\": with nobody listing it, the price starts at what you sold it for, before the usual price from scans." },
        { "Satchel: the bank on the pad",
            "At a banker, your bags and the bank side by side, one row per item, quest items first. A moves it all across, X one stack. Y banks what you usually bank, or takes what your quests need. B hands you back to the game's bank." },
        { "Signet: no more error flood",
            "A listing priced over about 214,748g broke the price book, and the full scan read it again every frame: thousands of errors and a scan that never finished. Such prices are kept now, and a listing that breaks is skipped." },
        { "Crafting box: reagent list fixed",
            "Moving over the profit box in the profession window no longer errors." },
    } },
    { version = "1.21.0", notes = {
        { "Creel: fishing made for the Deck",
            "A new component. Cast Fishing (or pick Fishing in the quick menu) and one button casts, then hooks the bobber; Y puts your best lure on; B stops. Your pole goes in your hands and your weapons come back after, or the moment you fight." },
        { "Creel: see the bite without sound",
            "A gold marker over your bobber, the cast's time burning down on a thin strip over the gamepad bar, and a small stringer of your catches beside the minimap. The rest of the HUD steps back while you fish." },
        { "Signet: Auctions clears itself",
            "Expired ones move to Came back, which forgets what you relisted or sold and anything older than 3 days (L3). X drops one." },
        { "Signet: consumables that suit you",
            "Read off each tooltip and weighed by your Pawn scale or spec; what does nothing for you is left out (L3 shows it)." },
        { "Signet: quicker pad moves",
            "The list isn't rebuilt on each press, a still pointer no longer steals the focus, and the pad's pointer is put away." },
        { "Signet: Buy columns by kind",
            "Bags show their slots; armour and weapons their slot, type, item level, DPS and upgrade over what you wear." },
        { "Signet: How many takes the focus",
            "Changing a commodity's quantity on Buy moves to the How many row." },
        { "Signet: a Crates tab",
            "Waylaid Crates: what filling each costs you against the Merchant's Favor it gives, the cheapest first, counting the crates and materials you carry. A opens a crate's bundles; Buy all buys the crate and its cheapest bundle. R3 checks prices." },
        { "Lens: buffs wrap to a second line",
            "Past 8 they were cut off; now they fill Icons per line, then wrap, up to Lines (2 to start), as the game's buff frame does." },
        { "Lens: preview your buffs in Edit layout",
            "Every place shows a numbered stand-in while the layout is unlocked, so you see how they'll stack." },
        { "Lens: target numbers no longer overlap",
            "In the Wide layout the health numbers and the percent sit side by side with a dot between them. Both, and the target's name, are a little smaller." },
    } },
    { version = "1.20.1", notes = {
        { "Signet: room for every tab",
            "The Scan auction house button moved under the tabs, on the right, so the tabs have the whole top line." },
        { "Lens: rested experience in teal",
            "No longer blue like mana (Player and pet > Rested colour has Blue, Gold, Pink). Cut in tenths; the rested bonus is a paler stretch after it." },
        { "R3 pings again",
            "The game's ping cursor was being hidden with its party frames." },
    } },
    { version = "1.20.0", notes = {
        { "X shoots the wand",
            "With a wand in your ranged slot, X on an enemy you target shoots it, and pressing X again keeps shooting. Or X keeps attacking with your weapon. Off to start: the core's Controller page, or /imf wand." },
        { "Lens: at most 3 buff notices at once",
            "The rest wait their turn and come in as one of those showing goes. Buff notices > Most shown at once." },
        { "Lens: buff notices can stack up",
            "New ones above the first instead of under it. Buff notices > Stack." },
        { "Lens: target percent and threat swap places",
            "In the Wide layout the health percent sits beside the portrait and the threat moves to the right end." },
        { "Lens: the quest arrow steps out for a target",
            "While you have a target the arrow hides, so the target frame can take its place. Quest arrow > Show it while you have a target keeps it up." },
        { "Lens: L1's party buttons fixed",
            "Party portraits show on the D-pad and yours on A, Y shows the next raid marker, and buttons with nothing to do are dimmed." },
        { "Lens: no more white box by the party frames",
            "The game's hidden party frames no longer draw their target outline. L1 + D-pad targets party members (Party page)." },
    } },
    { version = "1.19.1", notes = {
        { "Lens: a button press wakes the player frame",
            "Faded while idle, it comes back to full on any gamepad button, as the gamepad bar does. Player and pet > Look > Wake on a button press." },
        { "Lens: a lower, wider target frame",
            "The name, kind, numbers and threat sit beside the portrait now, so the frame takes about half the height. Target frame > Look > Layout (Wide or Stacked)." },
    } },
    { version = "1.19.0", notes = {
        { "Lens: loot and rolls on the pad",
            "The loot window and group rolls as a card beside the sidebar. Loot: A takes, X takes all, Y leaves. Rolls: A Need, X Greed, Y Pass, B leaves them to the game. With Satchel: upgrade arrows and what each is worth. Lens > Loot and rolls." },
        { "Signet: what your professions can make for a profit",
            "A new Crafting tab: your recipes at today's prices, reagents' cost against the sale price, the most profit first. A on a reagent buys what's missing." },
        { "Lens: the target frame gets the backing",
            "The player frame's dark band with its gold rules, behind the target's lines, numbers and name. Target frame > Look." },
        { "Lens: the player frame fades when idle",
            "Nothing on it changes for a while and nobody targets you, and it fades, like the gamepad bar. Player and pet > Look." },
        { "Lens: rested and what's left on their own line",
            "Under the experience numbers: \"+2,320 rested (10%) \194\183 12,769 to level\". The experience no longer runs into the portrait." },
        { "Signet: undercut auctions show their names",
            "The Undercut rows on the Auctions tab were blank bars. They show the item's name and icon again." },
        { "Signet: the auctioneer's portrait fits its ring",
            "The face at the window's top left no longer shows past its gold ring." },
    } },
    { version = "1.18.0", notes = {
        { "Signet sees your reagent bag",
            "Its Sell list, and Satchel's junk and full bags picks, include what's in the reagent bag. /imf signet bags says why anything else isn't listed." },
        { "Signet: search by kind of bag",
            "Buy's Containers opens into Herb Bag, Enchanting Bag and the rest, and results show a Kind column: a bag's slots, armour's type and slot." },
        { "Signet: the auctioneer's portrait shows again",
            "Signet's background no longer covers the portrait at the window's top left." },
        { "Lens: the party menu is back",
            "The game's party tab on the left edge shows again in a group. The quick menu (L3 + R3) also has party rows: ready check, a marker on your target, your role, make it a raid, leave." },
        { "Lens: your target is marked on the party frames",
            "A gold diamond round the portrait and a soft band behind the bars, in place of the game's white rectangle that sat over the chat." },
        { "Lens: a backing for your player frame",
            "Your lines and numbers sit on a dark band with a gold rule over and under it, and the numbers are bigger. Player and pet > Look: Backing (Band, Box or None), its darkness and the number size." },
        { "Sextant: coordinates left, clock right",
            "The row under the map now has your coordinates on the left and the day or night and the clock on the right. For a 12-hour or 24-hour clock: Settings > Sextant > Zone, clock and coordinates > 24-hour clock." },
    } },
    { version = "1.17.0", notes = {
        { "Satchel: make room when loot won't fit",
            "When your bags are full as you loot, a list of what's least worth keeping opens. A, then A again, destroys the one you pick, and the loot goes into its slot. B closes. Also /imf satchel room, or the quick menu." },
        { "Lens: the gamepad bar's old colours are back",
            "The game's border and the dark face return, with 1.16.1's tile sizes kept. The border sits behind the icon now, so the picture stays large." },
    } },
    { version = "1.16.1", notes = {
        { "Fixed: an orange bar at the left edge in a party",
            "The game's raid frame manager showed as soon as someone joined. It's hidden with the game's party frames now, and stays in a raid." },
        { "Signet's Sell prices fixed",
            "The table of what's listed now shows each auction's real price: an auction counts at most a stack, and another item's rows are left out. The loading strip's light no longer spills past the window." },
        { "Sextant: the clock row stays on one line",
            "The clock and coordinates no longer wrap under the map. The row runs under the rail when there's room, and the words shrink a little only if they still don't fit." },
        { "Sextant: a sun or a crescent moon",
            "A clearer day / night sign beside the clock." },
        { "Lens: a thin gold edge on the gamepad bar",
            "The bar's diamonds lose their thick dark outline, as Sextant's tiles did. A press lights the edge." },
    } },
    { version = "1.16.0", notes = {
        { "/imf check: is everything still there after a game update?",
            "Each component's list of what it relies on in the game, looked for, with one line per thing missing. Also pieces that stopped after an error and our Lua errors. Check on the General page, or Check for problems in the quick menu." },
        { "Move every notice in Edit layout",
            "The spell tracker's alerts have their own box (\"Spell alerts\"). The banners, the error line and the timer bars can be moved too; Banners page puts them back in the arrow's place." },
        { "Quill: drag the chat's corner to resize it",
            "As the game's own chat: the grabber shows at the bottom-right corner while the touchpad is on the chat. The top-left corner stays put." },
        { "Quill: thank players for their buffs",
            "Off to start: Quill's \"Thank for buffs\" page. Another player buffs you and Quill thanks them with /thank, or a whisper. Once per player every 5 minutes; your group only if you ask; in a fight it waits until the end." },
    } },
    { version = "1.15.1", notes = {
        { "Sextant: the rail's tiles show their pictures",
            "The icons fill each tile, only their corners trimmed, inside a thin gold edge instead of a thick black one. The lists' icons show more too." },
        { "Sextant: back in the corner if it ran off the screen",
            "A map still where 1.14 put it goes back to the bottom-right corner once, at its new size. One you moved stays put. Text sizes still at 1.14's defaults move up too." },
    } },
    { version = "1.15.0", notes = {
        { "Quill: the chat made for the Deck (new component)",
            "The game's own chat in the bottom-left corner, bigger text, short channel names, class-coloured names. It fades when nothing is said and comes back with the next line. Its settings: the Quill tab; move it in Edit layout." },
        { "Quick replies from the pad",
            "Bind \"Quick replies\" (Keybindings > AddOns > Immersed Forever: Quill) or /imf quill. Up / down pick a line, LT / RT the channel, A sends it, Y opens the chat to type your own. /imf quill phrase add <text> adds a line." },
        { "Alerts for whispers and your name",
            "A sound, a short buzz of the pad and a Lens banner when someone whispers you or says your name. On Quill's Alerts page." },
        { "Get started: set everything up in one pass",
            "A new page (the second one, or /imf setup): which components are on, the button art, Set up for the Deck and a starting layout for the Deck's screen or a docked monitor. It opens by itself on a new install." },
        { "A quick menu on L3 + R3",
            "Hide the interface, Edit layout, show or hide the minimap, camera speed, switch profile, report a problem, every setting. D-pad and A; B closes. Or bind \"Open the quick menu\" (Keybindings > AddOns > Immersed Forever) to a combo like L1 + View. /imf quick too." },
        { "Profiles that switch by themselves",
            "On the Profiles page: a profile for the Deck's screen, one for a docked screen, and one for each spec. A spec rule beats a screen rule; it switches after a fight, never in one." },
        { "Report a problem from the pad",
            "A Report button on the General page and in the quick menu. The report now has your profile, the screen and Sextant's probe, so nothing needs typing." },
        { "Sextant, redesigned: the zone on a band, the clock under the map",
            "The zone over the map with a gold rule and a diamond, like the banners. The clock and coordinates, bigger, in a row under the map, never on it; a sun or moon for day or night." },
        { "Sextant: a rail of diamond tiles",
            "Tracking (a list to turn each on or off), the calendar, mail and the queue (only when there's something), and add-ons. Bind \"Pick on the minimap's rail\" to use it on the pad: up / down, A, X, B." },
        { "Sextant: every add-on's minimap button in one tray",
            "The add-ons tile lists them by name: A opens one, X its options. No more round buttons round the map." },
    } },
    { version = "1.14.1", notes = {
        { "Signet Sell: more under \"Worth selling here\"",
            "Reagents and the like (Small Furry Paw, say) were left under Everything else. And the least gain now counts everything you carry, not one: six paws 41 copper better each beat a vendor by 2 silver." },
    } },
    { version = "1.14.0", notes = {
        { "Sextant: the minimap made for the Deck (new component)",
            "The game's own minimap, square and bigger in the bottom-right corner: the zone over it, the clock and coordinates on it in large text, tracking, calendar, mail and the queue in a column beside it. Its settings: the Sextant tab." },
        { "Zoom the minimap from the pad",
            "Bind \"Zoom the minimap in / out\" (Keybindings > AddOns > Immersed Forever: Sextant). It zooms back out by itself after 10 seconds. + and - on the map for the touchpad; /imf sextant shows or hides it." },
        { "Signet: an Auctions tab, your own auctions",
            "Undercut ones first, with by how much, and a banner when the auction house opens. A cancels one (confirm first). What expired or you cancelled comes back: once it's in your bags, A relists it at a fresh price." },
        { "Profiles: shared settings, or a character's own",
            "Every character uses Shared until you give it its own (the Profiles page, first tab): a copy of the settings in use that only it changes. Pick which one a character uses there too." },
        { "Share your settings: Export and Import",
            "Export makes a line of text with every setting you changed, the pieces' positions included. Import takes one someone shared (paste with Ctrl+V). On the Profiles page, or /imf export and /imf import." },
        { "Undo an import or a reset",
            "Your settings are kept before an import, a reset, a delete or an undo (the last five). Undo on the Profiles page puts the last one back." },
    } },
    { version = "1.13.0", notes = {
        { "Search every setting: Y in the settings window",
            "Type a word with the Steam keyboard (Steam + X) or a keyboard: settings from every tab show as you type, and you change them right there. A or Enter to go through the results, B to clear the search." },
        { "A dot marks every setting you've changed",
            "Any setting not at its default has a dot beside it, and so does its page in the list on the left. The tip under the list says what the default is." },
        { "X puts the picked setting back to its default",
            "One press, one setting. With the mouse, click the dot; on a keyboard, Delete or Backspace." },
        { "Signet: a Buy tab, the game's own Buy tab on the pad",
            "Search by name (X, then Steam + X for the keyboard), your favorites, your last searches or the categories. L3 filters. A on an item lists its auctions: A buys one out, X bids. Commodities: left / right how many." },
        { "Signet: the same button does the same thing on every tab",
            "A opens Buy... or Post... (A again does it, no more holding), X sets an exact value, Y is money, View the tooltip, L3 filters (Upgrades: whom for), R3 search again, L2 / R2 the next group. Sell: quantity and duration are set in the Post window." },
        { "Banners when food or an elixir runs out (Lens)",
            "A small one a minute before Well Fed, an elixir or a flask runs out, a full one when it has, with how many more are in your bags. On Lens's Banners page." },
        { "This page, after each update",
            "What changed, opened once the first time you log in after an update. Turn it off at the top of this page; /imf new opens it any time." },
    } },
    { version = "1.12.1", notes = {
        { "The gamepad bar's idle fade waits out a fight",
            "With \"Fade the bar when idle\" on, the bar stays at full opacity in combat and the wait starts when the fight ends. \"Never in a fight\" (Lens, Gamepad bar) turns this off." },
    } },
    { version = "1.12.0", notes = {
        { "A Steam Deck page (the first tab, or /imf deck)",
            "The game's own settings that matter on the Deck in one place. Set up for the Deck changes only what differs from its picks; Put back restores everything it changed." },
        { "Edit layout: move every piece on screen at once",
            "Drag with the touchpad, or on the pad: L1 / R1 pick, the D-pad nudges, L2 / R2 size, Y grid, X snap, B done. /imf unlock opens it too." },
        { "Our pieces move in the game's Edit Mode too",
            "Our boxes show beside the game's in Edit Mode. Each Edit Mode layout can keep its own positions (Layout page, off by default)." },
        { "Gear and bags banners (Lens)",
            "\"Gear needs repair\" at 20%, \"Gear broken\", \"Bags almost full\" at 2 free slots and \"Bags full\". The levels are on Lens's Banners page." },
        { "The gamepad bar can fade when you're not using it",
            "Off by default: \"Fade the bar when idle\" on Lens's Gamepad bar page, with how long it waits and how faint it gets. The next press brings it back." },
    } },
}

local CORE_TAB, PAGE = "Immersed Forever", "What's new"

-- The notes for a version, if it has any
function N.For(version)
    for _, e in ipairs(N.entries) do
        if e.version == version then return e end
    end
end

-- The page, in both settings windows
function N.Page(root)
    local O = IMF.Options
    local cat, layout = O.Page(root, PAGE)
    O.Checkbox(cat, "menu", "whatsNew", "Show this page after an update",
        "The first time you log in after an update, once out of a fight. /imf new opens it any time.")
    for _, e in ipairs(N.entries) do
        O.Header(layout, e.version == "Unreleased" and "Coming in the next update" or ("New in " .. e.version))
        for _, note in ipairs(e.notes) do O.Note(cat, layout, note[1], note[2]) end
    end
end

function N.Open()
    return IMF.Menu and IMF.Menu.OpenAt and IMF.Menu.OpenAt(CORE_TAB, PAGE) or false
end

---------------------------------------------------------------------------
-- After an update: the page opens once (a new install or a version without
-- notes only remembers the version)
---------------------------------------------------------------------------
N.pending = false

function N.Check()
    local db = IMF.DB()
    if db.whatsNewSeen == IMF.version then return end
    if IMF.newInstall or not N.For(IMF.version) then
        db.whatsNewSeen = IMF.version
        return
    end
    N.pending = true
end
IMF.OnLogin(N.Check)

local events = CreateFrame("Frame")

function N.Announce()
    if not N.pending then return end
    if InCombatLockdown() then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    N.pending = false
    IMF.DB().whatsNewSeen = IMF.version
    if IMF.DB("menu").whatsNew and N.Open() then return end
    IMF.Print(("updated to %s. /imf new: what's new."):format(IMF.version))
end

events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(self, event)
    self:UnregisterEvent(event)
    if N.pending then C_Timer.After(event == "PLAYER_ENTERING_WORLD" and 5 or 2, N.Announce) end
end)

IMF.Command({ "new", "news", "whatsnew" }, function() N.Open() end, "/imf new - what's new in this update")
