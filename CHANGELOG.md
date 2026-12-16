# Changelog

From 1.0.0 the whole suite (the core and every component) has one version and one release.
Before that, `## Core x.y.z` and `## Lens x.y.z` were released apart; entries before 0.9.0 are from when everything was one addon.

## Unreleased
- **X shoots the wand, and X keeps attacking** (from Improved Forever). On the pad, X on a living enemy you target swings your melee weapon, and a second press stops the swing. A new **Controller** page in the core's settings: **X shoots the wand** (with a wand in your ranged slot, X shoots it instead, and pressing it again keeps it shooting; `/imf wand`), **Only in a fight** (out of one X stays the game's, so looting beside a mob you still target never pulls it), and **X keeps attacking** (a second press never switches the melee attack off; the wand wins when both are on). All three are off to start. Loot, NPCs, objects and corpses stay the game's X; only the target you picked counts, never the one under the soft-target hover; L2 / R2 + X still run the crossbar's button of that layer. A druid in a form, a warrior in a stance and a rogue in stealth keep the game's X (their own bar page). While the settings, the quick menu, the loot card or the game's own pad windows use X, X is theirs. Lens shows Shoot's icon on X's tile while X would shoot, lit while the wand fires. `/imf wand log` says what X does now and why. It steps aside while Improved Forever's own "Square shoots the wand" or "Square always attacks" is on.
- **Lens: buff and debuff notices show 3 at once, the rest wait their turn.** A new one when three already show waits, its time not running yet, and comes in as soon as one of them goes. **Most shown at once** (1 to 8, 3 to start) under Lens > Buff notices.
- **Lens: buff and debuff notices can stack up.** **Stack** under Lens > Buff notices: **Down** (as before, new ones under the first) or **Up** (new ones above it).
- **Lens: the target frame's percent and threat swap places (Wide layout).** The health percent now sits beside the portrait, after the health numbers, and the threat ("Aggro 100%") moves to the right end of the row.
- **Lens: the quest arrow steps out while you have a target**, so the target frame can sit in its place. It comes back when you clear your target. **Show it while you have a target** under Quest arrow keeps it up.

## 1.19.1
- **Lens: a gamepad press wakes the player frame.** When the player frame has faded while idle, any gamepad button (D-pad, face buttons, bumpers, triggers, stick clicks, Start / Select, paddles) brings it straight back to full, as it does the gamepad bar, and the wait starts again. **Wake on a button press** under Player and pet > Look turns it off.
- **Lens: the target frame is shorter and uses its width.** A new **Wide** layout (the default) puts everything beside the portrait instead of under it: the name left of the diamond and its kind and who it's targeting right of it, over the health line; the health numbers, threat, power and percent in one row under it. The backing is about the diamond's height now, and the frame starts wider (420, was 340). The first look is still there as **Stacked** under Target frame > Look > **Layout**.

## 1.19.0
- **Lens: a loot and roll card.** The game's loot window and its group loot rolls as one pad card beside the sidebar, in its look. Loot: the D-pad picks, **A** takes the pick, **X** takes everything, **Y** leaves the rest (B closes too). Rolls: each item up for a roll with its time left; **A** Need, **X** Greed, **Y** Pass, and **B** leaves them to the game's own roll frames until the next roll (or "Roll on loot" in the quick menu). Something that binds when picked up asks for the same button again first, and the game's confirmation is answered for you. With Satchel on, each item shows Satchel's upgrade arrow and what it's worth (gold: its auction price; white: what a vendor pays). The pad is lent to the card only out of a fight: in one the game's frames come back, and Options > Key Bindings > AddOns has Need / take, Greed / take all, Pass / leave. Settings: Lens > Loot and rolls (the window, rolls, hiding the game's frames, Satchel's part, rows, beside the sidebar or moved in Edit layout, scale).
- **Signet: a Crafting tab, what your professions can make for a profit.** After Auctions: each recipe you know, with what its reagents cost (the cheaper of the auction house and a merchant, as the profession window's crafting box works it out), what it sells for, and the profit after the 5% cut, the most profit first. Recipes with a reagent or the item not priced yet go last. Signet learns your recipes as you open each profession's window (once is enough, kept per character); L3 can list every recipe of your professions instead, group them by profession, or keep only those that profit. A opens a recipe's reagents under it with what you carry, left / right sets how many to make, and A on a reagent opens Buy... for what's missing. X changes the order (profit, profit for each gold spent, name); R3 checks prices on the auction house, what has none first. Settings: Signet > Crafting.
- **Lens: the target frame gets the player frame's backing.** Its health and power lines, the numbers at their ends, the threat and who it's targeting, and the name and its kind line now sit on the same dark band as your player frame, fading out past both ends with a thin gold rule over and under it, so they read over any ground. Under Target frame > Look: **Backing** (Band, Box or None), **Backing darkness**, and **Number size** (13 to start, was 11; power and threat a point smaller).
- **Lens: the player frame fades when idle.** Like the gamepad bar's idle fade: when nothing on it changes for 8 seconds (health, power, experience, level, your buffs and debuffs, a cast) and nobody has you targeted (your target, a nameplate's unit, or a foe with you on its threat list), it eases down to 40%, and the next change brings it straight back. Full in a fight. Under Player and pet > Look: **Fade the frame when idle**, **Fade after**, **Never in a fight**, **Faded opacity**.
- **Lens: a second line for your experience.** The rested amount moved off the experience numbers onto its own line under them, with how much of the level it is, and what's left to the level: "+2,320 rested (10%) · 12,769 to level". **Experience left to level** on the Player and pet page turns that part off. With the name under the numbers in the middle shape, the name moves under this line.
- Fixed (Lens): the experience text on the player frame ran into the portrait. It keeps to its side of the frame now, and when it's too long for it a shorter form is shown (numbers without the percent, then the percent alone).
- Fixed (Signet): undercut auctions on the Auctions tab showed as blank bars, with no name or icon. The name now comes from the auction's own link first (with its suffix, "of the Gorilla"), then the item's info, and one still missing fills in as soon as the game has it.
- Fixed (Signet): the auctioneer's portrait at the window's top left showed a few pixels past its gold ring. It's drawn 5 pixels smaller on every side.

## 1.18.0
- Fixed (Signet, Satchel): items in the reagent bag were left out. Signet's Sell list (in every section) and Satchel's junk, tools and full bags picks only looked at the backpack and its four bags; the reagent bag is now read too, where the client has one. The Sell list also fills in items the game hadn't loaded yet as soon as it has them. `/imf signet bags` lists anything in your bags that isn't on the Sell list, and why (soulbound, the auction house won't take it, still loading...).
- **Signet: Buy's categories open into their kinds.** A category that's a whole item class with no subcategories of the game's, as Containers was, now opens (right on the d-pad) into one per kind: Bag, Herb Bag, Enchanting Bag, Mining Bag and the rest, each searched on its own.
- **Signet: Buy's results say what kind of item each is**, in a new Kind column: a bag's slots and type ("8-slot Bag", "12-slot Herb Bag"), armour's type and slot ("Leather Chest"), else its type ("Cloth", "One-Handed Swords").
- Fixed (Signet): the auctioneer's portrait at the window's top left was half covered by Signet's background. It's drawn over it now, with its gold ring.
- **Lens: the game's party menu is back.** 1.16.1 hid the tab on the screen's left edge (the game's raid frame manager: raid markers, ready check, roles, make it a raid) along with the game's party frames, which took the party menu away. It shows again in a group. "The game's party menu" on the Party page turns it off if you'd rather not have it.
- **Lens: a party menu in the quick menu.** In a group, L3 + R3 has party rows: a ready check (when you lead or assist), a marker on your target (left / right picks star, circle... skull or none), your role, make it a raid (when you lead), and leave (press A twice). "Party rows in the quick menu" on the Party page turns them off.
- **Lens: your target is marked on the party frames.** The member you target gets a gold diamond round their portrait and a soft band with thin gold lines behind their name and bars. "Mark your target" and "Target mark colour" on the Party page; `/imf party` shows it on the second place.
- Fixed (Lens): a white rectangle sat over the chat in a party and moved as you targeted different members. It was the game's own target outline from its raid-style party frames, which kept drawing while the rest of those frames were hidden. It's hidden with them now (and shows again in a raid). `/imf party probe`, also in `/imf report`, lists the game's party pieces and what shows, in case anything still does.
- **A backing for the player frame (Lens).** Your health, power and experience lines and their numbers now sit on a dark band that fades out at its free ends, with a thin gold rule over and under it (the look of the banners and Sextant's zone band), so they read over any ground. Under Player and pet > Look: **Backing** (Band, Box: a dark box in a thin gold edge, or None), **Backing darkness**, and **Number size** (13 to start, was 11; power and experience a point smaller). The target frame gets the same once this one looks right.
- **Sextant: coordinates on the left, the clock on the right.** The row under the map is turned round: your coordinates start it, and the sun or moon and the clock end it at the right edge. The **24-hour clock** setting (Zone, clock and coordinates page) now says what each choice shows: on 15:45, off 3:45 PM.

## 1.17.0
- **Satchel: make room when loot won't fit.** When the game says your bags are full as you loot, a list opens of what you carry that's least worth keeping: junk first, then the cheapest a vendor buys, with why and what each is worth, under the item that's waiting ("To pick up: Linen Cloth"). It's Satchel's own full bags picks, longer: never what you marked to keep, a quest's item, a reagent or recipe for your professions, an upgrade, something worth more at the auction house or in an equipment set, and (as the Full bags page says) no food and potions or rare and better unless you turn those off. D-pad up / down picks, **A** asks, **A again destroys it**, and the loot that didn't fit is taken into the slot it freed; if more still won't fit, the list comes back for the next. **B** closes (and it stays closed for that loot for a while). Out of a fight only: one that opens in a fight waits for it to end while the loot window is still open. Also `/imf satchel room`, or **Make room in the bags** in the quick menu when the bags are nearly full. "Make room when loot won't fit" on the Full bags page turns it off.
- **Lens: the gamepad bar's ring and face are back to their old colours.** 1.16.1's thin gold edge is gone: each diamond has the game's own border art and the dark face it had before, with the tile sizes and spacing from 1.16.1 kept. The border now sits behind the icon instead of over its edge, so the picture shows as large as in 1.16.1. A pressed button lights that border in your pressed colour again. The page picker's small diamonds match.

## 1.16.1
- Fixed (Lens): an orange bar showed at the screen's left edge, with a small button in its middle, as soon as someone joined your party. It was the game's raid frame manager, which the game shows in any group; it's now hidden with the rest of the game's party frames ("Hide the game's party frames" on the Party page). In a raid it stays, since it holds the raid's markers and ready check and Lens's party frames step aside there.
- Fixed (Signet): the Sell tab's "what's listed now" table could show prices far below the real ones (a Red Linen Bag's auctions at 4c, 8c and 16c, "71 available", when they ask about 3 silver each). The game sometimes says an auction holds more than a stack can (71 of a bag), and the price was split across that count; a row left from another item's search could also be read as this one's. An auction now counts at most a stack of its item, and rows of another item are left out, in Sell, Buy and the price book (so the tooltip's "lowest seen" stays right too). `/imf signet debug` notes when either happens.
- Fixed (Signet): the light that runs along the "Asking for every listing..." strip while prices are read was drawn past the strip's ends, over the window's edge. It now slides in and out within the strip.
- Fixed (Signet): on a narrow window the tabs line ran under the "Scan auction house" button (the RB glyph over its text). The tabs move left to make room.
- **Sextant: the clock and coordinates stay on one line.** On the Deck they wrapped to a second line that ran off the bottom of the screen. The row under the map is now always one line: it also runs under the rail when the rail's tiles end above it, and if the clock and coordinates still don't fit at your sizes, both shrink just enough (worked out once from the widest time and coordinates, so they don't change size as you walk).
- **Sextant: a clearer day / night sign.** A gold sun by day and a pale crescent moon by night, drawn for Immersed Forever, in place of two spell icons cut to circles.
- **Lens: the gamepad bar's tiles get a thin gold edge**, as Sextant's rail tiles did in 1.15.1. The game's border art left a thick dark ring between the icon and the outline; now each diamond is a dark face inside a thin gold edge, and a pressed button lights that edge (a little thicker) in your pressed colour. The tiles sit a little closer together to match; "Space between buttons" still sets the gap. The page picker's small diamonds match.

## 1.16.0
- **Quill: resize the chat by dragging its corner**, as the game's own chat does. A grabber shows at the chat's bottom-right corner while the mouse (or the touchpad) is on the chat, and in Edit layout; drag it and the chat grows or shrinks with its top-left corner staying put. The Width and Height settings follow. The game's own grabber is drawn under it while Quill places the chat.
- **Quill: thank players for their buffs, by itself.** Turn on "Thank players for buffs" (Quill's new "Thank for buffs" page; off to start) and when another player casts a buff on you, Quill thanks them with the `/thank` emote, or a whisper if you pick it ("Thanks for the %s!", %s the buff's name; `/imf quill thanks <text>` changes the words). It stays quiet where thanks would be spam: one thanks per player every 5 minutes however many buffs they cast, no thanks for your own buffs, pets', a refresh, what you already had at login or after a loading screen, buffs shorter than a minute, or (unless you ask) your party's and raid's. In a fight it waits and thanks them when the fight ends (up to 3, if the buff is under a minute old). A line in your chat says whom you thanked (a setting). /say isn't offered: the game lets an addon talk in /say only on a button press. Works with Quill's chat window on or off.
- **`/imf check`, a self-check.** It looks for everything of the game's that Immersed Forever relies on (each component's list: the frames it styles or hides, the APIs it reads, the events it listens to, the settings it changes) and says one line per thing missing, named by component and what it's for ("Quill: ChatFrame1:AddMessage isn't in this game version (the chat window itself)"), so a game patch that drops or renames one shows plainly instead of a piece quietly doing nothing. It also lists any piece that stopped after an error this session, how many Lua errors came from our files, and a component whose version isn't the core's (a half-done update). Open it with `/imf check`, **Check** on the General page, or **Check for problems** in the quick menu; the results show in a window to copy, and `/imf report` includes them. After the game updates it runs once by itself at login and says so in the chat only if something's missing.
- **Our Lua errors are kept for the report.** The game hides Lua errors unless "scriptErrors" is on, so a piece that broke (Quill, say) left no trace. Errors from Immersed Forever's files are now noted in `/imf report` as they happen, with the file and line, whatever the game shows. BugSack and other error catchers keep getting every error.
- **Every notice can be moved in Edit layout.** The spell tracker's alerts ("Charge: Ready", "Worn off") have their own box now ("Spell alerts"), with left / right, up / down and size on the Spell tracker page; a place you set with the old sliders is kept. The **banners** (zone, level up, quest progress, repair, bags, food and elixirs, Quill's whisper alerts), **the error and info line** and **the timer bars** (breath, flight) can be moved too. They still sit in the quest arrow's place and under it to start; moving one in Edit layout frees it, and "In the quest arrow's place" / "Under the banners" on the Banners page put it back. The buff notices and Satchel's notices could already be moved.
- A piece that follows another (the spell tracker over the gamepad bar, the banners in the arrow's place) now starts a D-pad nudge from where it's shown, not from its last free place.

## 1.15.1
- **Sextant's tiles show their pictures.** The icons on the rail (tracking, calendar, mail, the queue, add-ons) were cut to a small diamond inside a thick black outline. They now fill the tile, only their corners trimmed by the diamond (as the gamepad bar's are), inside a thin gold edge. The icons in the Tracking and Add-ons lists show more of their picture too.
- Fixed (Sextant): a map still where 1.14 first put it ran off the bottom of the screen once the redesign made it taller. It goes back to the bottom-right corner once, at its new size; one you moved stays where you put it.
- Fixed (Sextant): text sizes still at 1.14's defaults didn't move up to the redesign's bigger ones. They do now, once; sizes you picked stay.

## 1.15.0
- **Quill, a new component: the chat made for the Steam Deck.** It takes the game's own chat window, so every channel, link, tab and other addon keeps working. It sits in the bottom-left corner as a box in Edit layout (width and height in its settings), with bigger text for every tab (15 to start, the game's size back when Quill is off), the background you pick, and the chat's side buttons put away. When nothing is said for 15 seconds it fades (to 20%, or gone); a new line, a whisper, the typing line or the mouse brings it back at once, and "Never in a fight" keeps it up while you fight. Channel names are short (`[2. Trade]` instead of `[2. Trade - City]`, or just `[2]`), names are in class colours, and timestamps are on its page. A whisper, or a line with your name (or words you list), gets a sound, a short buzz of the pad and a Lens banner. **Quick replies**: bind "Quick replies" (Keybindings > AddOns > Immersed Forever: Quill) or type `/imf quill`, then up / down pick a line, LT / RT the channel (Auto, Say, Party, Raid, Instance, Guild, the last whisper), A sends, Y opens the chat on that channel to type your own, B closes; add your own lines with `/imf quill phrase add <text>`. Three more bindings scroll the chat and jump back to the newest line, and a chat left scrolled up goes back down after 30 seconds. On the controller, Forever shows the typing line only with the IM chat style: Quill says so and has a button for it. Quill steps aside for Prat, Chatter, Glass, Chattynator, BasicChatMods and ElvUI's chat (its alerts and quick replies still work). `/imf quill probe` lists what the game's chat has, for a bug report.
- **Get started, the first-run setup.** A new page in the settings window, right after General (`/imf setup`), that walks through what matters in order: **1.** which components are on (every Immersed Forever component installed, on or off for this character; **Reload** applies it and says how many changes wait), **2.** the button art (PlayStation, Xbox, Switch or Automatic), **3.** **Set up for the Deck** (the Steam Deck page's button, with how many settings it would change), **4.** a starting layout: **Deck screen** puts every piece where it starts, **Monitor** does the same spread out to a wider screen (a docked monitor or TV at 16:9), so each piece keeps its distance from the sides. Your settings are kept first, so Undo on the Profiles page puts them back. **Finish** closes the window. It opens by itself once, a few seconds after a new install's first login (out of a fight); an update never opens it.
- **A quick menu on the pad.** Press **L3 + R3** (both sticks at once, out of a fight) for a small menu: hide or show the interface (as Alt+Z does; it comes back by itself when a fight starts), Edit layout, show or hide the minimap (Sextant), the camera speed (Slow, Medium or Fast for the right stick), switch profile, Report a problem and Every setting. D-pad up / down picks, A or left / right does it, B closes. For a press that does nothing else, bind **Open the quick menu** (Keybindings > AddOns > Immersed Forever) to a modifier combo such as L1 + View, or to a back button in Steam Input: a binding goes to the quick menu alone. "Quick menu on" (Settings window page) turns L3 + R3 off; `/imf quick` opens it too. Components can add their own rows.
- **Profiles that switch by themselves.** On the Profiles page, under "Switch by themselves": a profile for the Deck's own screen, one for any other screen (docked), and one for each spec. A spec rule beats a screen rule. They're checked at login, after a loading screen, when you change spec or the screen changes, and never in a fight (the switch waits for the fight to end). Each character has its own rules.
- **Report a problem from the pad.** A **Report** button on the General page and in the quick menu opens `/imf report`. The report also lists the profile in use, the screen (and whether it's the Deck's) and Sextant's probe, so a bug report from the Deck needs no typing.
- **Sextant, redesigned in Immersed Forever's look.** The zone sits on a band over the map in Morpheus, with a gold rule along the map's top edge and a diamond on it, as the banners have; the map has a thin gold edge with diamonds at its foot. The clock (bigger, 24 by default) and your coordinates (17) moved to a row **under** the map, so they never cover it or each other; on a narrow map the coordinates go under the clock. A sun or a moon beside the clock says whether it's day or night in the game, in place of the game's own day / night button.
- **Sextant: a rail of diamond tiles** beside the map, drawn like the gamepad bar's tiles so they stay sharp: **tracking** (shows what you track; opens a Tracking list to turn each one on or off), the **calendar** (a red pip for invitations), **mail** (only when you have new mail, who from in its tooltip), the **queue** (only while you're queued; A its status, X its menu) and **add-ons**. The game's own minimap buttons, which looked blurry made bigger, are put away.
- **Sextant: every add-on's minimap button in one tray.** The add-ons tile shows how many there are and opens a list of them by name: A opens one (its left click), X its options (its right click), B closes. Their round buttons no longer sit round the map, and the game's add-on counter is gone too.
- **Sextant on the pad:** bind "Pick on the minimap's rail" (Keybindings > AddOns > Immersed Forever: Sextant). Up / down pick a tile, A opens it, X right-clicks, left / right zoom, B steps back and then lets go. A list opened with the touchpad works with the pad too. Not in a fight: one starting closes it.
- Fixed (Sextant): the game's day / night button and other pieces of its minimap stayed behind in the top-right corner. Everything the game had round its minimap is now put away, and comes back when Sextant is off.
- Sextant's settings: Tile size, Rail side, the Add-ons tile, List text size, Day or night beside the clock, and fonts for the zone and clock and for the coordinates. Text sizes still at the old defaults move up to the new ones; sizes you picked stay.
- Behind the scenes: tests for the crafting sums (cost, a merchant's cheaper price, several made, a reagent without a price, the auction house's cut) and the controller glyphs (the style picked, button names without art, reading the game's atlas names back).

## 1.14.1
- Fixed: Signet's Sell tab put items worth posting under "Everything else you can sell" when they were kept from a vendor only by their kind (reagents and the like, such as Small Furry Paw), and when each one beat a vendor by less than "Worth selling here when it beats a vendor by" though all you carry beat it by more. That setting now counts everything you carry (six paws 41 copper better each are 2 silver better), and only what's kept for a quest, a profession, an upgrade or by you stays out of "Worth selling here".

## 1.14.0
- **Sextant, a new component: the minimap made for the Steam Deck.** Install it with the rest (it comes in the same release); it takes the game's own minimap, so every dot, quest area, tracking choice and other addons' minimap buttons keep working. It sits in the bottom-right corner, square (or round) and bigger (Map size, 140 to 320), with a border in the colour you pick. Over it, a title bar with the zone in the game's PvP colours (click it for the world map); on it, in large text, the clock (yours or the realm's, 12 or 24 hours; click it for the game's clock and stopwatch) and your coordinates, with + and - for the touchpad. The game's tracking, calendar, mail and queue buttons stand in a column beside it (left or right), each shown only when the game shows it. Zoom from the pad with two new bindings (Keybindings > AddOns > Immersed Forever: Sextant), the game's own Minimap Zoom bindings or the mouse wheel; it zooms back out after 10 seconds (0 to stay in). A third binding, or `/imf sextant`, shows and hides it. It's a box in Edit layout like every other piece, and its settings are part of profiles and export. Turn it off (or run SexyMap, ElvUI's minimap, Leatrix Plus's minimap, Basic Minimap or Minimap Forever Style) and the game's minimap goes back exactly where it was. `/imf sextant probe` lists what the game's minimap has, for a bug report.
- Lens: the sidebar starts over Sextant's minimap when both are in the bottom-right corner. A sidebar still where it started moves up once; one you moved stays put.
- **Signet: an Auctions tab, your own auctions on the pad** (after Sell). As the auction house opens, Signet looks up what you have listed and checks each item against what everyone else asks: the ones someone sells for less come first, under **Undercut**, with by how much, and a banner says "2 of your 5 auctions are undercut". The rest are under **Listed** (with the lowest other price beside yours), what sold under **Sold** (its gold is on the way by mail). A on a listed auction opens **Cancel...**: the confirm window shows its price, the lowest other and the time left, and A cancels it (the deposit isn't returned; it comes back by mail). What expired or you cancelled shows under **Came back** for a week: once you've taken it from the mailbox, A opens Sell's Post window for it, priced fresh from what's listed now. R3 looks again; L3 holds the order (time left, name, price), whether to check as the house opens, whether to show what sold, and Clear "Came back".
- **Profiles: one set of settings for every character, or one of its own.** A new Profiles page in the settings window (double-tap Start, the first tab, or `/imf profile`). Every character uses the **Shared** profile until you press **Give this character its own settings**, which makes a profile named after the character as a copy of what you use now; from then on, changes on that character stay with it. "This character uses" switches between profiles at once (D-pad left / right or A), and **Delete** removes the one in use, sending its characters back to Shared. A profile holds every setting of the core and of every component, including where each piece sits and its size, and the Edit Mode layouts' positions. What the addons learn as you play (prices seen, your last searches, the report log) isn't part of a profile and stays as it is.
- **Share your settings with a line of text.** **Export** (on the Profiles page, or `/imf export`) shows a text starting with `IMF1:` that holds every setting you changed from its default, selected and ready to copy with Ctrl+C. **Import** (`/imf import`) takes one someone shared: paste it with Ctrl+V and press A; it replaces the settings in use, positions included. On the Steam Deck, give Ctrl+C and Ctrl+V a back button in Steam Input. The last export is also saved in `ImmersedForever.lua` in your SavedVariables folder, and a text put in there as `import` fills the Import box, for moving settings with files in Desktop Mode. A cut-off or changed text is refused without touching anything; settings of a component you don't have installed are left out, and the import says which.
- **Undo an import or a reset.** Before an import, a reset (Reset all on the Profiles page, or `/imf reset`), a delete or an undo, the settings in use are kept, the last five of them. **Undo** on the Profiles page puts the last one back, and says what it was and when; Undo again redoes it.
- Fixed: the dot marking a changed setting, and X to put it back, didn't work on most of Signet's settings (the Buy tab's defaults replaced the rest of Signet's).

## 1.13.0
- **Search every setting.** In the settings window (double-tap Start, or `/imf`), press Y and type a word with the Steam keyboard (Steam + X) or a keyboard: settings from every tab show as you type, each under the page it's on, and you change them right there. A or Enter to go through the results, B to clear the search and go back where you were. Ctrl-F does it on a keyboard.
- **See what you've changed, and put it back in one press.** Every setting that isn't at its default has a small dot beside it, and its page has one in the list on the left, so you can find what you changed. The tip under the list says what the default is, and X puts the picked setting back (with the mouse, click the dot; on a keyboard, Delete or Backspace).
- **What's new, after each update.** The first time you log in after an update, once you're out of a fight, the settings window opens on a new What's new page: a line for each change, with more about the one you pick under the list. `/imf new` opens it any time; "Show what's new after an update" (on the page itself, and on the Settings window page) turns it off.
- **Food and elixir banners** (Lens), in the header with the others: a small one a minute before your Well Fed, an elixir or a flask runs out ("Elixir buff: 55 sec left"), and a full one when it has ("Food buff ran out"). For elixirs and flasks it says how many more you have in your bags, or that none are left. Taken off early or lost when you die, nothing is said. In a fight the game hides buffs from addons, so the timing comes from what was on you before the fight. On by default; "Food and elixirs running out" and how far ahead to warn (0 for never) are on Lens's Banners page, and `/imf banner` shows both.
- **Signet: a Buy tab**, the game's own Buy tab made for the pad (between Consumables and Sell). Search by name (X puts the cursor in the box; on the Steam Deck, Steam + X brings up its keyboard), run one of your last 8 searches or your favorites with A, or browse the game's categories (D-pad right and left open and close one; A shows everything in it). L3 holds the filters: rarity, level range (or your own level in one press), only what you can use, exact name, which category a name is searched in, and the order of the results. A on a result lists every auction of it with its quantity, time left, bid and buyout: A buys one out, X bids (set the bid with the pad; it starts at the least you can bid). For commodities like cloth and herbs, D-pad left and right set how many, the line shows what that many costs at the cheapest prices, and A buys them. Every buyout and bid opens the confirm window first, and B steps back from the listings to the results to the search. Favorite or unfavorite an item from its listings.
- Signet: L2 / R2 move a page at a time in lists with no groups to jump between.
- **Signet: one controller layout, the same on every tab.** A opens or folds a row, or opens Buy... / Post...: the confirm window, where A does it (no more holding A). B goes back one step, then leaves Signet. X types or sets an exact value (a name or a bid on Buy, the price on Sell; Sort on Upgrades). Y is money (the budget; Sell's price preset). View turns the item tooltip on and off. L3 opens the filters, R3 searches again (a full price scan on Sell), L2 / R2 jump to the previous or next group, and D-pad left / right change the row's number (how many, the price). What moved:
  - **Upgrades**: whom it shops for is now the first line of the filters (L3), or click the "For:" line; View is the tooltip; D-pad left / right no longer toggle the tooltip.
  - **Sell**: A opens Post... (it was held A), X sets the price (it was A). Quantity (it was X) and duration (it was L2 / R2) are set in the Post window: left / right the quantity (one, a stack, all), L2 / R2 the duration.
  - **Consumables**: View shows the tooltip.

## 1.12.1
- **The gamepad bar's idle fade waits out a fight.** With "Fade the bar when idle" on, the bar now stays at full opacity while you're in combat, and the wait starts when the fight ends. "Never in a fight" on Lens's Gamepad bar page (on by default) turns this off if you'd like it to fade in combat too.
- Behind the scenes: a duplicate block in the settings code, left by merging two updates, is gone (it made the release checks fail), and a new test builds every settings page.

## 1.12.0
- **The gamepad bar can fade when you're not using it.** After a few seconds with no press of the D-pad, the face buttons (A, B, X, Y), the bumpers (L1, R1) or the triggers (L2, R2), the bar eases down so you see more of the world around you; the next press brings it straight back. Off by default: turn on "Fade the bar when idle" on Lens's Gamepad bar page, where you also set how long it waits (8 seconds by default) and how faint it gets (35% by default, 0 hides it until you press). It never fades while the layout is unlocked.
- **A Steam Deck page in the settings** (the core; double-tap Start, then the first tab, or `/imf deck`). The game's own settings that matter on the Deck, in one place: the UI size (Sharp, Readable, Larger, Largest), the controller on, soft targeting for talking, looting and enemies, auto loot and the camera speeds. **Set up for the Deck** (A) changes only what differs from its picks (Readable, controller on, soft targeting Always so it keeps working while the trackpad moves the mouse, auto loot) and says which; the camera speeds stay yours. Every change made on the page keeps the game's value from before, and **Put back** restores them all (`/imf deck undo`). A short Steam Input guide sits under it. On a Deck's screen, the first login says the page is there.
- **Gear and bags banners** (Lens), in the header with the others: "Gear needs repair" when your most worn piece gets down to 20% (with the piece and how many are low), "Gear broken" when one breaks; "Bags almost full" at 2 free slots and "Bags full" at none, naming what Satchel would throw away when it's installed. Each is said once as it gets worse, and again only after a repair or once there's room. Both levels are settings on Lens's Banners page; `/imf banner` shows them.
- **Edit layout: move every piece on screen at once**, like other UI suites' unlock mode. A button at the top of the settings (and "Move it on screen" on each piece's page, with that piece picked) dims the screen under a grid and shows every piece as a named box. Drag with the touchpad, or on the pad: L1 / R1 pick, the D-pad nudges a pixel at a time (faster when held), L2 / R2 size, Y grid, X snap, View resets the piece, B done. A bar at the top shows the picked piece's place and size, with Grid, Snap, Reset piece, Undo all and Done. Pieces snap to the grid, the screen's middle and each other. `/imf unlock` and the new `/imf layout` open it; a fight closes it, keeping what you moved.
- **With the game's Edit Mode.** Entering Edit Mode shows our boxes beside the game's, on its grid and with its snap; leaving closes them (a setting on the new Layout page). Also there, off by default: each Edit Mode layout keeps its own positions for our pieces, so switching layouts (Deck screen, monitor) moves them too.
- Moving your pet's frame takes it out of its corner to where you put it.

## 1.11.2
- **Sell: "Worth selling here" by Sell's own measure.** An item went there only when the bags' verdict called it "auction", which asks for twice a vendor's price and 20 silver more (so gear isn't sold as junk). Gear that usually sells for 12s with a vendor paying 2s landed under "Everything else". Now anything whose usual price (else the price source's), after the 5% cut and the deposit, beats what a vendor pays by 1 silver or more is worth selling here. The least is a setting on Sell's page (anything, 1, 5, 10 or 50 silver); what you kept or marked as junk stays out.
- **Sell says why** an item is in its section, under its name: "Worth selling here: it usually goes for more than a vendor pays", "Under everything else: an upgrade", and so on. The line above it is split in two ("You have 1 · a vendor pays 2s 29c each", then "Least worth asking: 2s 53c each") so it no longer runs off the pane.
- **The action bar no longer covers the listings.** On Sell, the buttons sit under your items only, on as many lines as they take, and the sale pane runs down to the window's foot; what's listed now shows only as many rows as fit. The price line keeps only the preset's name and Y (the other presses are on the bar).
- "Searching for consumables..." no longer follows you to Sell: a tab's message is cleared when you switch tabs.
- `/imf report` says which kind of instance an error happened in again, and gear scoring no longer writes a global.

## 1.11.1
- **Crafting cost and profit moved to the profession window**, where Auctionator shows them: on the recipe you pick, a box under its reagents with the profit after the auction house's 5% cut (green or red), what it costs to make and what it sells for; the mouse over it lists each reagent with its price and where it's from. A setting on the core's Sources page.
- Reagents a merchant sells (thread, vials, flux...) are priced at what the merchant asks, remembered at every merchant you visit, when that's cheaper than the auction house.
- In item tooltips the crafting lines are now off by default (switched off once for everyone); the Sources page can still show them for your professions or every one.

## 1.11.0
- **Crafting cost and profit in item tooltips**, as Auctionator shows them: what an item costs to make (its reagents at their usual or lowest auction price, shared over how many the recipe makes), what it sells for, and the profit after the auction house's 5% cut, green or red. On recipes too, for what they teach. When some reagents have no price yet, the cost is marked "+ ?" and the tooltip says how many. By default for your own professions; the core's Sources page can show every profession, or none.
- **Price history and a usual price.** Each full scan keeps the day's lowest price and market price (the average of the cheapest quarter of what's listed) for every item, for 30 days; any search updates the day's lowest. The **usual price** is the middle one of the last 14 days, so one silly listing can't move it. Tooltips show "Usually" once there are two days of it; Sell's "usual price" preset and its warnings use it, and the sale pane shows it with a bar for each of the last 14 days' lowest price.
- **Upgrades overview** (Signet, the second arrangement under Sort): one row a slot with its best upgrade within your budget, and at the bottom "The best in every slot: N items for X". A pane at the right lists the focused slot's other options (and the first one beyond your budget); left and right pick one (or a click), A buys the one picked through the confirm window.
- **Take all auction mail in one press** (Satchel): a button on the mailbox, and R3 while it's open, takes the money and items from every auction house mail (sold, won, expired, cancelled, outbid), leaves players' mail and cash-on-delivery alone, stops when your bags are full, and says what it took. A setting on Satchel's page.

## 1.10.1
- **Vendor and auction prices in item tooltips**, without Auctionator: what a vendor pays, and the lowest auction price Signet's scans have seen with how long ago; for a stack in your bags, the stack's total and the price each. By default only while Auctionator (which shows its own) isn't loaded; the core's Sources page can make it always or never.

## 1.10.0
- **A confirm window before every purchase and post.** A on an upgrade (or a consumable) opens it: the item, its gain, the buyout checked live right then (Buy waits for it), what it costs you, and the old and new price when it moved since the search. A or Buy confirms, B or Cancel backs out. Consumables show how many and the total the auction house quotes; Sell's held A shows the quantity, the price each, the lowest listed, the duration, the deposit, what you get and any warning, and waits for the live listings when they aren't in yet. No more "hold again".
- **An "updating" strip** along the list while results are still coming in (the search, or the random-stats items' own listings), with how far along it is, so a list that changes never does so unannounced; and the focus stays on the item you were on when rows move, so the wrong one isn't bought.
- **Each spec's gain in item tooltips**: "Immersed Forever" with a line per spec (your Pawn scales for your class when Pawn is installed, else each talent tree with the built-in weights), "+48%" green, lower red, "new slot" for an empty one. Without Auctionator or Pawn's own lines, you still see them. A setting on the core's Gear scoring page.
- Scores were cached per character but not per talent tree: switching trees could show a stale number. Fixed.

## 1.9.1
- Signet **scans the auction house as it opens** when the last full scan was 15 minutes ago or more (the game's limit), as Auctionator's option does: every listing's price into its book. A setting, on by default.
- A **Scan auction house** button at the top right of every tab, with the last scan's age and when the next is allowed under it.
- **Spec buttons** on the "For" line: a button for each talent tree of the character's class, the one scoring lit; a click picks it (Pawn's scale follows). The filters (L3) still have it for the pad.

## 1.9.0
- **Signet works with the mouse too.** The hints along the bottom are buttons now: each does what its pad button does (a click on "Hold: Buy" or "Hold: Post" buys or posts; on Consumables the first click asks the price, the next buys). The tab names, LB and RB are clickable; a click on a row does what A does (right-click on a filter goes back one); the mouse wheel moves through the list; the budget's words open its editor, "For" switches the character, the summary line opens the filters; on Sell the duration chips, the quantity and the preset are clickable. The pad stays the main way; the mouse is there when it's quicker.
- **Sell lists everything you can sell**: what's worth selling here, what has no price yet, and everything else the auction house takes, in its own section (switched on once).
- **The least worth it**: every item's sale shows what a vendor pays plus the deposit's share, after the 5% cut. A price under it is shown in red, with a warning that a vendor pays more; with "never under what a vendor pays" on (the default), presets start no lower than it.

## 1.8.3
- Signet: **A and held A answer again.** Since 1.8.1, the lookups of items with random stats (hundreds after a search) sat in the same queue as the price check a press asks for, so a press waited behind all of them and seemed to do nothing. What you ask for with a press (a price check, a buy, Sell's lookup, a consumable) now goes ahead of everything waiting.
- Fewer of those background lookups: only random-stats items that could beat what's worn (an item level near it or better, or a slot you wear nothing in), the most promising first, 120 at most.
- A price check shows in the banner over the list ("Checking ... 's price", then the cheapest and "Hold A to buy it"), not only in the small status line.
- Clearer names: A is **Check price** (was Look), X is **Sort** (was View: how the list is arranged), and on Sell A is **Set price**.

## 1.8.2
- Signet: **the talent tree can be chosen** (L3, the filters: "Talent tree"), and Pawn's scale follows it. The tree couldn't be read in this client, so Pawn's pick fell back to its first scale for the class (a Combat rogue scored as Assassination). The tree is now read more ways (the game's spec, then the talent tab with the most points in the active group), and what's used shows on the "For" line: "For: You (Combat) · Pawn: Combat Forever", with the buttons that change them.
- Signet's panel no longer has the game's Sell screen (the item slot, Create Auction, Buyout Mode) drawn over it after visiting that tab: it sits a layer above the whole auction window now.
- The stat line names each stat once (resistances came under two names, one of them raw).
- "Searching for consumables..." no longer shows on the Upgrades tab.

## 1.8.1
- Signet's upgrade search no longer stops at the 500 cheapest items. The auction house sends results in pages; Signet asked for the next page at once, and when the auction house wasn't ready yet (usual, right after a page) it gave up and kept the first. It now waits for it, so a better dagger at 15s isn't missed because 500 cheaper things came first.
- Items with random stats ("of the Boar", "of Healing") are scored and bought **variant by variant**. A link made from the auction house's item key loses the suffix in this client, so every variant looked like the plain item with the same score: they were merged into one row, the cheapest, and buying it bought that cheapest variant, whatever it was (a Curved Dagger of Healing for a rogue). Now each such item's listings are looked up after the search (the status line counts them), each variant is scored from its real link and listed under its own name, and holding A buys that very variant's listing.
- **Pawn scores by default** when it's installed: its scale for the character's class and talent tree (or its first for the class), with no need to pick it in the filters. Choose "Built-in weights" there to go back.
- Every slot is shown again by default, those you wear nothing in too (switched once): what was wrong before was what lay beyond your budget, and that stays hidden unless you ask.
- Sell: the item tooltip is off by default (it covered the price and duration), View turns it on and off, and it shows the item alone, without the comparison tooltips.

## 1.8.0
- **Buying always says how it went.** Holding A to buy ends in a banner over the list, every time: bought (green), not bought and why (red: someone bought it first, not enough money, the auction house's reason), or no answer after 8 seconds (red: it most likely didn't go through; check your mail first). One cause of the doubt is gone too: when the price hadn't been checked in the last minute, holding A quietly looked it up instead of buying. Now it says so: "Price checked: 16s. Not bought yet: hold A again", or "Price changed: 15s, now 16s 50c".
- **Consumables**, a new tab: food and drink, potions, elixirs, flasks, bandages and scrolls, by the game's own auction categories, for your level: the strongest you can use first (Top pick), the cheapest of the strong ones (Best deal). Left / right sets how many (1, 5, 10, 20, 40); held A asks the auction house the total as the hold starts and buys at it on the release, warning when it went up.
- **Sell, rebuilt like a seller's desk** (Auctionator's layout, Improved Forever's ideas, MIT): your items on the left; on the right the sale: what's listed now (looked up as you land on an item: the lowest asks, how many, item level, yours), the quantity (X: one, a stack, all), the price each in gold, silver and copper boxes (A to type it, left / right to nudge it, held: faster), its preset (Y: undercut the lowest, match it, the usual price, your last price, 3x the vendor's), the duration (LT / RT, the game's own three), the deposit, what you get after the cut, and a warning when the price looks off. Nothing posts before the live prices are in.
- Sell fixed: an item was posted at 56s when the lowest listed was 4s 89c. The price was set from Auctionator's before the live lookup came back, and kept. It now moves to the live lowest when it arrives (unless you set it yourself).
- Sell's defaults in the settings: how long auctions last (now the longest by default, switched once), where the price starts, how far to undercut (1 copper, 1 silver, 1%, 5%, or match), how many to post, never under what a vendor pays, and listing everything you could sell.
- **The budget is a box you can edit**: gold, silver and copper, filled with what you carry. Y edits it with the pad (up / down the coin, left / right gold, silver or copper, LB / RB ten at a time; A keeps it, X what you carry, Y any price, B puts it back), or type into it.
- **Out of Signet with the pad**: B now leaves Signet for the game's own tab under it (the window stays open; B there closes it as usual), and the View button brings Signet back. Its tab says so.
- **Top pick fixed**: an item with no stats that count for your class (a plain armour piece) was scored by item level while the rest went by stats, so a +19% item could be Top pick over a +275% one, the two numbers measuring different things. Now everything in a slot is scored the same way, and armour counts a little for every class.
- The game's tooltip (with its comparison) is on by default (D-pad right turns it off); the "vs" line under the list only shows when it's off.
- Signet's tags have rounded ends, the panel has the stone background of the game's framed windows, and the button hints are worded to fit one line.
- Lens: your pet's frame drew over yours when beside you (its holder was never given a width). Fixed; and its new default place is the **bottom-left corner**, larger, with settings for its size, its width and its distance from the corner's edges (or beside you, under you, or anywhere you drag it). Switched once for those on "beside you".

## 1.7.0
- Lens: your pet no longer moves you. The player frame is placed by its centre, and the pet was added to its height, so summoning one pushed you up and the pet off the bottom of the screen. Now the pet sits **beside you** by default: past the end of your frame, its diamond on the same line as yours, narrower (Your pet's width, 140 to 260). Or under you as before, or anywhere you drag it (Unlock).
- Lens: the low-health warning **pulses** instead of flickering: a soft red glow (three layered diamonds) breathing in and out, eased, instead of a hard square snapping bright.
- Signet: **Top pick** and **Best deal** are separate tags, each in its own colour (gold, green) with a border and a background; where it's narrow, just their icons, still apart.
- Signet: rows are striped like a spreadsheet, slot headers have a warm colour of their own, and a **+ / −** on each header shows whether it has more to show or folds.
- Signet: larger controller glyphs throughout the panel.
- Signet: its tab now looks for tabs a few levels down (Auctionator keeps its own in a holder of their own) and goes after the right-most one.
- **Prices without Auctionator.** Immersed Forever keeps its own price book: the lowest buyout of every item Signet sees, per realm and faction. Every Upgrades search and every lookup adds to it, and **R3 on Sell** reads every listing's price at once (the game allows one full scan every 15 minutes; read a chunk a frame, so no stutter). Sell, Satchel's verdicts and Signet use it when Auctionator isn't installed or doesn't know an item (the core's Sources page can pick it too). Prices over two weeks old aren't used; over a month, they're let go.

## 1.6.0
- Signet's tab no longer hides under Auctionator's tabs: it goes after the right-most tab under the auction window, whoever added it, and looks again a moment after the window opens (other addons add theirs late).
- **Only what you can afford**, by default: items beyond your budget are no longer listed unless you ask for them, and slots with nothing better are hidden (both switched on once for settings saved before).
- **Filters** (L3 in the panel, a list for the pad: A or right changes, left goes back one, B closes): only what I can afford, hide empty slots, items a slot, upgrade at least (+0 to +50%), Best deal counted by the buyout or by what it costs you, levels below the character's, and, with **Pawn** installed, which of its scales scores each character. While Signet's panel is up, Satchel lets go of L3 (its clean-up) and takes it back after.
- Grey items, and items with nothing on them (no stats, armour or damage, like a plain necklace), are never suggested.
- "Costs you" always shows a price: the buyout when there's nothing to sell back (dimmed then).
- The summary line under the budget says what's being shown.

## 1.5.0
- Signet no longer causes "blocked from an action only available to the Blizzard UI" (SetPreferredGamepadInteractTarget). Its tab used the auction window's own display modes, and an addon touching those taints the game's tab switching, which reaches the gamepad bar. Now it never writes to the game's window: its tab is its own button after the game's last one, and its panel lies over the window's content; picking any of the game's tabs (or Auctionator's) hides it.
- Signet's Upgrades are a table now: one line an item, with columns for the pick, the gain, the buyout, and what it costs you (the buyout less what a vendor pays for the piece it replaces). Column headings at the top; a narrower window (the beside setting) keeps the item, pick, gain and buyout.
- Each slot's header is one line, with what's worn on its right and how many items it has. A on a header shows all of them, again folds the slot away. While scrolling, the header of the slot you're in stays at the top of the list.
- Under the list: what the focused item changes, stat by stat, against what you wear (the stats that count for the character first). The game's tooltip no longer pops up over the panel: D-pad right shows it, beside the window on its roomier side (and the mouse still does).
- A new view (X): the best mix within your budget, the most gain your money buys with one item a slot.
- A summary line of what the search keeps: the levels, the armour, the view.
- The Best deal works out prices under a gold properly (a 50 silver upgrade had counted as a whole gold), and goes to items giving at least a third of the Top pick's gain, so a tiny gain never wins it.
- The same item listed more than once (the same stats, under different listings) shows once, at its cheapest.
- Lens: the gamepad bar's page dots really fade now. The fade was being undone on the same frame by the dots' colour, which on a texture carries its own transparency.

## 1.4.1
- Signet found nothing: its search left out the item qualities, which the game's own window always sends; without them the server matches nothing. It sends them now, says so when a search really comes back empty, and `/imf signet debug` shows what it asked and heard.
- Signet is a **tab of the game's auction window** now, after Buy, Sell, Auctions (and Auctionator's), instead of a window beside it: picking it swaps the game's content for Signet's, picking one of the game's swaps it back, the game's own way (its display modes). The pad goes to Signet only while its tab shows. "Open on Signet" opens the auction house on it; the window beside it is still a setting.
- Lens: the gamepad bar's page dots show when the page changes and fade out after 3 seconds (settable, or always on), so the character shows.
- Lens: the cooldown sweep covers the whole dark diamond, to the border's inner edge, with a sharper diamond (no more rounded, small shape). `/imf test cooldown` puts every bar button on an 8-second cooldown to see it. (After updating, restart the game once rather than /reload: the game only finds a new image file at start.)

## 1.4.0
- Core, game data: the game's recipe tables are built in (what each profession makes things from, the recipes that teach them, the tools), and the character's professions are known. **QuestieDB** (it comes with Questie), when installed, is read live through its own API for the quests you can still pick up and where items come from; nothing of it is copied into this addon.
- Core, gear scoring: moved out of Satchel so every component shares it (Satchel's arrows, Signet's upgrades), with its own **Gear scoring** settings page (your old Satchel settings carried over).
- Core, **Sources**: what one component asks of another is answered by whichever addon is installed, set on the new Sources page (Automatic by default): auction prices (Auctionator, or vendor only) and what's junk or worth selling (Satchel's verdict, or the core's simple one: greys are junk, quest items and upgrades kept).
- Core, **/imf report**: a text to share when something goes wrong: actions the game blocked (from any addon, with where and when), errors our components caught, versions, the other addons loaded. Shown to copy, and saved in the SavedVariables file. `/imf report clear` empties its log.
- Signet no longer needs Satchel: alone it uses the core's scoring and simple verdict; with Satchel its Sell tab is smarter.
- Satchel: items for quests you can still pick up are protected too (with QuestieDB: "Needed later for ..."), and so are reagents for your professions and recipes for them you don't know yet. Both are switches on its Quest items page.

## 1.3.0
- New component: **Signet**, the auction house with the controller. It opens beside the game's auction window (never over it), with its own tab in the settings window. Needs Satchel.
  - Upgrades: one search for what the character can wear, scored by Satchel. In each slot the **Top pick** (the biggest gain within your budget, a gold diamond) and the **Best deal** (the most gain for each gold, a gold coin); one item can be both, in a badge area sized for both. Dimmed, the strongest beyond your budget. By slot, or all together sorted by gain, gain a gold or price (X).
  - Budget (Y): what you carry (less a reserve for repairs), a limit you set, or no limit.
  - Whom for (Back): you (your class and main talent tree), your other characters as of their last login, or one you describe in the settings (class, talent tree, level).
  - A looks up an item's cheapest listing; A held buys it, the price checked again first and never above your money or your limit. Bought gear is noted in its slot.
  - Sell: what Satchel says is worth more at the auction house, priced from Auctionator less your undercut (left / right to change it), with what you'd get after the cut and the deposit; no price yet: looked up on the spot. A held posts; X sets how long auctions last.
  - Prices come from Auctionator's scans; Signet never runs a full scan of its own, and waits out another addon's query in the middle of its own.
- Satchel: the upgrade scoring now works for any character (class, talent tree, level, gear), which Signet uses. It also knows each class's weapons, shields and relics, and that hunters and shamans can't wear mail before 40 (nor warriors and paladins plate).

## 1.2.3
- Satchel: profession tools are no longer sold or suggested for discarding while you need them. A skinning knife, mining pick, fishing pole, blacksmith hammer, spanner, enchanting rod or alchemist's stone for a profession you have (and your class's own: Thieves' Tools, a shaman's totems) is kept. It only counts as junk when:
  - you don't have that profession (or it's another class's tool), or
  - something you carry replaces it: another copy of the same tool; for skinning, mining and fishing, a tool for the same profession that's at least as good (a Strong Fishing Pole over a plain one, counting the one in your hands); or a multi-tool that covers it. Crafting tools that aren't interchangeable (an Arclight Spanner and a Gyromatic Micro-Adjustor) are both kept.
  - The tooltip and `/imf satchel why` say which. The tool list is Improved Forever's (MIT), made from the game's data.

## 1.2.2
- Lens: cooldowns on the gamepad bar and the spell tracker now darken the whole diamond and refill it clockwise as the action comes back, instead of a small circle. (A diamond swipe texture now ships with the core, for any component.)

## 1.2.1
- Fix: "settings: ... Blizzard_Settings.lua:370: attempt to call a nil value" in the chat at login. Three pages (spell tracker, buff notices, party frames) added their size slider twice, and the game refuses a setting registered twice. Each is there once now, and a control added twice can no longer break the settings window: it shares the first. If a settings error ever shows again, it names the setting.

## 1.2.0
- Satchel, L3 clean-up fixed: it bound L3 with Shift, Ctrl and Alt too. On the pad L2 and R2 act as those modifiers, so it swallowed L2 + L3 (Improved Forever's junk mark, and now Satchel's). It's now the stick press alone, sorting on the release, ignored while a shoulder or trigger is held, and left to Improved Forever when its own L3 clean-up is on.
- Satchel, smart junk: one verdict for selling, the bag marks and the discard picks. Junk is greys, plus (smart junk, on by default) white gear or bound green gear you can't use, of a lighter armour than you wear, outgrown or cheap. The game's junk coin marks it in the bags and the tooltip says why.
- Satchel, auction check: anything worth clearly more at the auction house is never junk, never sold for you and never a discard pick. That's Auctionator's price after the 5% cut, at least **2x** the vendor's and **20 silver** more; both thresholds are in the settings. Those items get a gold coin in the bags.
- Satchel, mark from the pad: with the bags open, L2 + L3 (or R2 + L3, L1 + L3, none) on the item the game's cursor is on flips it between junk and not junk, remembered for the character. `/imf satchel why` and `/imf satchel forget`.
- Satchel, quest items protected: ordinary items a quest in your log asks for (cloth, meat, ore...) are never junk, never sold, never suggested. Their tooltip says `Needed for "<quest>"` in orange, and selling one by hand gives a warning with where to buy it back.
- Satchel, safer selling: one item at a time at your connection's pace, each checked before it goes, retried when the server is busy, stopped when the merchant won't buy; bags you keep out of Sell All Junk are respected; at most 12 a visit by default, so everything can be bought back.
- Satchel, upgrade arrows now follow Forever's rules: hunters and shamans in leather until 40 (then mail), warriors and paladins in mail until 40 (then plate), the type you already wear in a slot allowed, ranged weapons in their own slot, and classic stats (spirit, attack and spell power) weighed by class and by your talent tree with the most points. These weights are adapted from Improved Forever (and Easy Controller - Forever), both MIT.

## 1.1.0
- New component: **Satchel**, additions to the game's own bags (it never replaces them; it only draws over the item buttons). Its own tab in the settings window and pages in the game's.
  - Upgrade arrows on gear that beats what you wear, from the source you pick: Automatic (Pawn if installed; nothing if Upgrade Scout or Cheap Upgrades already mark the bags; else Satchel's own), Pawn (your scales, through Pawn's public API: Pawn is told a bag addon draws its arrows, so there's one, not two), Satchel's own scoring (stats weighted for your spec, or item level; your armour type, your level, and what the game shows in red skipped), or None. Arrow colour, size and corner.
  - Clean-up: L3 (or R3, or none) while the bags are open runs the game's own sort. The button and your free slots show over the bag window.
  - At merchants: junk sold and gear repaired (from the guild bank first when it pays), with a chat line saying what it came to.
  - Full bags: with few slots left, the items least worth keeping (grey first, then the cheapest; Auctionator's price when it has one, else the vendor's; never quest items, upgrades, items in an equipment set, and by default never food or potions or rare and better) get a red cross in the bags and a card says which. Nothing is thrown away for you: the game's item menu (Y, Destroy) does that.
  - `/imf satchel full | sort | source`.
- Upgrade Scout's code isn't used: its licence doesn't allow it. Satchel's scoring is its own.

## 1.0.1
- Spell tracker fix: it froze. Comparing a value the game keeps secret in combat stopped its updates, so the sweeps never ran and the size and other settings never took. It now never stops on an error (it says it once and carries on), and the ready alerts come from the game itself: a hidden sweep fed the game's duration object ends, and if you cast the spell long enough ago, it's ready.
- Spell tracker: moving it with the position sliders now works. Changing them takes it off the gamepad bar's dock and puts it where they say. The default diamond size is bigger (40, from 30).
- Gamepad bar: each button shows its cooldown as a sweep with its seconds, in combat too (the game's duration objects), and whether it can be used: grey when not usable, blue when short of mana or energy, red when out of range.
- Party frames: bigger by default (190 wide at 1.25 scale, was 120 at 1.0). Yours move up if they were the old defaults.
- Settings window: bigger text throughout (settings 16, headers and tips 14), bigger arrows and ticks, and the legend's glyphs sized from the gamepad bar's.

## 1.0.0
- One release for everything: the core and every component (Lens today, more later) come in one zip, `ImmersedForever-1.0.0.zip`, released as `v1.0.0`, with one version for all. In Lightforge, add `adrianrov/ImmersedForever` (no `@Core` / `@Lens`) and remove the two old entries; it installs and updates both folders as one. The old per-component releases stay up for now, but no new ones will come.
- Includes everything up to Core 0.10.0 (the controller settings window: double-tap Start or `/imf`, accent colour) and Lens 0.13.1 (spell tracker, buff notices, gamepad bar set previews, party frames, banners, timer and flight bars...).

## Core 0.10.0
- New: **the settings window**, made for the controller, in the game's own look: its flat panel, inset lists and bottom tabs. Double-tap Start to open it (out of combat), or type `/imf`.
  - A tab per component along the bottom (L1 / R1), its pages down the left (L2 / R2), the page's settings on the right (D-pad up / down).
  - Each setting changes in place: left / right moves a slider by its step or picks a list's next choice, A flips a switch. B or Escape closes. A legend shows the buttons in your glyph style, and the focused setting's explanation sits under the list.
  - Mouse works too: click a tab, a page or a setting (right-click steps back), the arrows, the wheel to scroll, drag the window by its title.
  - Every setting is there: each control a component adds goes to both this window and the game's settings window from the same call (269 of them today), so the two can't drift apart.
  - Accent colour: what's picked (the row, the page, the tab, sliders and ticks) shows in a colour you choose, any preset or your own with `/imf color menu.accent rrggbb`. Also on its page: window size, and the Start double-tap on or off.

## Lens 0.13.1
- Its settings pages go to the core's new settings window as well as the game's.

## Lens 0.13.0
- New: **spell tracker**, the game's Cooldown Manager in our look. It shows what you pick in the Cooldown Manager's own settings (which spells, their order), read from its frames, which keep running unseen:
  - Essential cooldowns as a row of diamonds, the time sweeping round each, with its seconds, charges, and the game's grey or tint when a spell isn't usable or is out of range. Utility cooldowns in a smaller row, tracked buffs as diamonds while they're on you, tracked bars in the timer bars' look.
  - Docked over the gamepad bar, between its bumper plates, by default, or placed anywhere.
  - Alerts as cards right of your character: a cooldown ready again (Essential, optionally Utility, only ones of at least 8 seconds by default), a tracked buff worn off. Or instead, a card from the cast with the time running down until it's ready.
  - In a fight the sweeps and alerts run on the game's duration objects, made for addons, so they keep working while the numbers are secret.
  - The game's Cooldown Manager is hidden by default and keeps working unseen; its sound alerts still play. "Hide the game's Cooldown Manager" brings it back.
- New: **buff and debuff notices**, a card left of your character for each one you gain, with its time and what it does (its tooltip's words). Out of combat only: the game keeps auras secret in a fight.
- New, optional: **preview of the other sets** over the gamepad bar: L2, L2 + R2 and R2, small, with the set that's up lit.
- `/imf tracker` shows a buff notice and the alerts.
- The alerts and notices are adapted from Improved Forever: Immersion's SpellTracker and AuraNotice (MIT).

## Lens 0.12.0
- New: **party frames**, in the player frame's look. Each member has a portrait diamond on a health line, a power line, their name, and their level on its badge. They sit top left by default, one under another and growing down, 120 wide like the game's, with the portrait on the left. Settings cover orientation (one under another or in a row), growth direction, portrait side, width, spacing, scale and position (drag with /imf unlock, or the sliders).
  - Low health: under 30% the diamond beats red and the portrait reddens. Dead and ghost are said in words, and an offline member fades with "Offline". Out-of-range members fade.
  - Icons: the leader's crown (or an assistant's), role, raid marker, ready-check answer, and phased, summon or resurrection status. The rim turns red when a monster's attention is on them.
  - Debuffs you can dispel sit beside the frame (or all of them, or none).
  - Optional: their pets, smaller, under each member.
  - Each member is a secure button: a click targets them and a right click opens their menu, in a fight too. Layout changes made in a fight wait for it to end. The game's party frames are hidden; in a raid the game's raid frames take over unless you keep these.
  - `/imf party` previews the frames with you in every place, so you can arrange them without a group.
- Your pet's diamond beats red at low health too, like yours.
- Compass: a raid marker (star, skull...) set on a party member shows on the compass in place of their dot.

## Core 0.9.4
- `/imf gamestyle`: when no pad has saved settings, it names every pad the game sees and points to turning off Steam Input, which lets the game see a PlayStation pad as itself.

## Lens 0.11.2
- Fix: the flight path bar froze half-faded and stayed after landing. Asking the game for its timer's time by our flight's name made it error, which stopped the timer bars. Only the game's own timers are asked now, and an error no longer freezes the bars.
- The flight bar shows minutes and seconds: "1m 05s left of 2m 10s" on a route you've flown, "~1m 05s left of ~2m 10s" on a new one, and the time flown so far until there's enough to guess.
- The destination is read from the flight map's own points, in the same coordinates as your position, so the guess on a new route is closer.

## Core 0.9.3
- Fix: `/imf gamestyle` said "no pad is active" when the game's active pad was its combined pad, which has no settings of its own. It now goes through every pad the game lists.
- `/imf gamestyle check` lists each pad with its name and IDs, the labels the game draws for it, and whether the game has saved settings for it, plus the single-pad setting.

## Core 0.9.2
- New, experimental: `/imf gamestyle` sets the game's own button prompts to your glyph style. That includes the button floating over whoever you can interact with, which the game draws itself, beyond any addon's reach. It changes the label style in the game's saved settings for your pad and only that field, so the button mapping is untouched. It only works out of combat and only for a pad the game has saved settings for. `/imf gamestyle check` shows what the game reads; `/imf gamestyle reset` puts the game's own back.

## Lens 0.11.1
- `/imf softicon` explains the difference: the nameplate icon is the game's cursor icon ("mail", "talk"), while the floating button prompt comes from the pad's label style (`/imf gamestyle`).

## Lens 0.11.0
- Banners: bigger words by default (title 28, text 16, error line 18), with a diamond that grows with the title. Your sizes move up if they were the old defaults.
- New: flight path bar, in the timer bars' look. It shows where you're flying and the time left: exact on a route you've flown before (its time is learned when you land), guessed from your pace on a new one ("~1m 20s").
- Timer bars show their unit: "42s", "1m 05s".
- New: distances in yards or metres (Options > Immersed Forever: "Distances in"), for the quest arrow, the compass and the sidebar.
- New: "Hide the game's experience and reputation bars", on by default. The player frame already shows your experience.
- New: the interact prompt the game floats over people and objects is drawn in your glyph style (a Square for PlayStation instead of the game's X). On by default. `/imf softicon` tells what the game drew last, if it doesn't take.

## Core 0.9.1
- Glyphs: a game prompt's atlas can be read back to its button, so components can redraw it in your style.

## Lens 0.10.0
- New: **Banners and notices**, in the quest arrow's place. One shows at a time and the arrow steps out while it does: a gold rule, a diamond with a picture, a big title and small lines under it.
  - Zone names as you enter (with the subzone and the PvP status in its colour), and subzones, smaller. The game's zone text is hidden while these are on.
  - Level up: "Level 12" with the health, mana and stats it gave, and talent points.
  - Quest progress: "Intact Raptor Horn 3 / 5" with its quest's name, the rule filling to the count; green with a check when done.
  - Quest accepted, and quest turned in with its experience and money.
  - Skill ups: "Cooking: skill increased to 75".
  - The game's red and yellow error line ("Not enough energy") redrawn by us under the banners, without the quest progress lines the banners already show.
- New: **Timer bars**. Breath, fatigue and feign death in the banners' look under them: the bar drains in from both ends toward a diamond, with the seconds left. It beats red when nearly out. The game's bars are hidden while these are on.
- New: bubbles rise from the player frame while your breath runs down, in the style of the z's of rest.
- `/imf banner` shows one of each banner and a breath bar. Settings: Options > AddOns > Immersed Forever > Banners and notices.
- The banner style and the zone, level and quest progress banners are adapted from Improved Forever: Immersion (MIT).
- Gamepad bar: the bumper plates and the page picker's spacing are set halfway between 0.9.2 and 0.9.3.

## Lens 0.9.3
- Fix: 0.9.2 left only the empty-slot art on every button but the interact one. A line that read each button's picture had gone missing. The mock tests now catch this kind of slip.
- Gamepad bar: new "When a button is pressed" setting: it shrinks a little (as before), grows a little, or doesn't move. New: the border lights up while a button is held, in the colour you pick ("Light the border when pressed", "Pressed border colour", or any colour with /imf color bar.pressColor).
- The bumper plates are smaller again; their L1/R1 glyphs are unchanged.
- The page picker sits on the bar itself (where the dots are), with bigger pages spaced so their borders don't touch.
- Quest sidebar tab: the View button's glyph is as big as the bar's glyphs, and the diamond is replaced by how to press it: "x2" (double-tap), "hold", or "+" and the Menu glyph. The diamond stays only when no button is set.

## Lens 0.9.2
- Gamepad bar: the dots now show the action bar pages (the current one gold, an empty page dim) instead of the trigger sets, which the trigger icons already show.
- New: page picker. While LB + RB is held (the game's shortcuts, where the D-pad turns the pages), numbered diamonds for pages 1, 2, 3 appear over the bar, the current page lit, with the D-pad's left and right glyphs either side.
- Fix: the interact button (X) went black when its picture changed. It now makes the same choice as the game's bar: your weapon (auto attack, or auto shot for a hunter), the gear or speech bubble when you can interact, the loot bag when there's loot, greyed out when out of range. It also lights up while you auto-attack, like the game's.
- The bumper plates are bigger, and their L1/R1 glyph is the same size as the trigger glyphs.
- Player frame: buffs and debuffs each have their own orientation and growth direction. Growth can also be "toward the portrait" or "toward the frame", e.g. both rows growing in toward the player frame. Your current setting carries over to both.
- Quest sidebar: the collapse tab and its text are bigger (new "Tab text size" setting, default 15, was 11).

## Lens 0.9.1
- Gamepad bar: the bumpers (L1, R1) are now shown, using the game bar's own target plates (friendly left, hostile right). The icon follows the game, swapping if you swap the target modifiers, and lights up while held. They sit in the diamonds' outer upper corners, with their glyph on the outside ("Bumper plates").
- The triggers (L2, R2) moved to the diamonds' outer lower corners. The class actions moved to the inner upper corners.
- Empty buttons now use the game bar's own empty-slot art (the D-pad arrows; the face buttons' letters, or shapes on PlayStation, in Nintendo's order on Switch) instead of our glyphs.
- The tiles have a real dark background again (it was drawing nothing).
- Player frame: the cast timer sits under the rising spell icon and is drawn on it, so the icon no longer covers it. It's a little bigger, too.

## Core 0.9.0
- Immersed Forever is now a core plus components, like Improved Forever. The core holds the settings page, button glyphs, movers and `/imf`, and shows nothing on its own. Components are separate addons (`ImmersedForever_<Name>`) that need it.
- Every component gets its own GitHub release (tag `<Component>/<version>`, made automatically when its version changes) with a zip and a `release.json` for WoW Forever, so Lightforge can install and update each one: `adrianrov/ImmersedForever@Core`, `adrianrov/ImmersedForever@Lens`.
- New `/imf components` lists what's installed. `/imf reset` lists every section the installed components have.
- Your settings stay where they were (`ImmersedForeverDB`), so nothing needs setting again.

## Lens 0.9.0
- The HUD (arrow, compass, cast bar, nameplates, target, player and pet frames, gamepad bar, sidebar) is now **Immersed Forever: Lens**, its own addon on top of the core. Its switches are on the main Immersed Forever settings page as before, and its pages are below.
- Fix: a gamepad bar saved by 0.8.0 kept its old uneven sizes (face 34, D-pad 28), because 0.8.1's update step never ran. It now moves to 32 and 32 once.

## 0.8.3
- Gamepad bar: the glyph in empty buttons is bigger and clearer (a soft grey at 70%), closer to the game's own bar.

## 0.8.2
- Gamepad bar: glyphs default to 36, about the size of the game's footer glyphs. Tiles are now spaced by the outer edge of their borders, so borders no longer overlap. Icons sit smaller in the diamond, so less is cropped (new "Icon size in the diamond" setting).
- New: empty buttons show their glyph faintly as the background, like the game's bar ("Glyph inside empty buttons").
- New: L2 and R2 trigger icons in the diamonds' inner upper corners. They light up while held or while their set is up ("Trigger icons").
- Tooltip fix, second try: a buff's tooltip is now recognized from what the game puts in it, not from which icon owns it, so a frame we can't see popping it gets caught too. While you play on the controller it's hidden. The game's own buff frame, when shown, keeps its tooltips. New `/imf tooltip` command reports what popped the last buff tooltip.

## 0.8.1
- Fix: clicking buff icons works again (0.8.0 turned the mouse off on them, which also blocked an option). Now only the tooltip is hidden, and only while you play on the controller. The mouse still shows it. The setting is "Buff tooltips while on the controller".
- Gamepad bar: the D-pad and face buttons are the same size (32), with space between the tiles (new "Space between buttons" setting). Each glyph now sits just outside its button instead of over it, and is much bigger (new "Glyph size" setting, default 28). The class actions moved clear of the diamonds, and their prompts grew with the glyphs. If you kept 0.8.0's default sizes, they move to the new ones.

## 0.8.0
- New: Gamepad action bar, centred as the game keeps it, in Improved Forever's diamond look. The D-pad's four tiles form a diamond on the left, the face buttons' four a bigger one on the right, with a gap between them. It docks right over your player frame and follows it, and your cast's icon rises into the gap with the spell name above it.
- It only displays. The game's own bar still handles every press and keeps every slot, so your bindings and the game's editor are unchanged. Ours mirrors whichever set is up (no trigger, L2, R2, both, vehicles, stances): icons, unusable and out-of-range tints, counts, cooldown times, lit while active, a dip while the button is held, the class actions (L1 + L2, R1 + R2), and four pips showing which set is up. The game's crosses are hidden while ours shows.
- Settings: dock over the player frame (dragging it undocks it), sizes for the face buttons and D-pad, the middle gap, glyphs, cooldown text, class actions.
- New: Controller glyphs (main page): Automatic, PlayStation, Xbox or Nintendo Switch. A style you pick holds for everything Immersed Forever draws, whatever the game detects. The sidebar's tab now shows the View button's glyph too.

## 0.7.0
- Fix: the resting z's no longer flicker. They're now moved by hand each frame instead of by animation steps that snapped back between phases, and they use the frame's plain font with an outline.
- Player frame: the health percent sits beside the health numbers by default ("HP 814 / 814   100%", in your health colour), so it can't be mistaken for power. The old place at the line's far end is still an option.
- Fix: stray buff tooltips. Our buff and debuff icons ignore the mouse by default, so a parked gamepad cursor can't pop their tooltip (General: "Tooltips when hovering buff icons" turns them back on). With "Hide the game's buffs and debuffs" on, a tooltip from one of the game's hidden icons is hidden too.
- Player frame buffs and debuffs: orientation (rows or columns), which way they grow sideways and up or down (Auto: away from the portrait and away from the frame), space between icons, icons per line, and most icons. In the middle, the two sides now grow outward from the portrait.
- Target frame: debuffs grow left from the portrait and buffs grow right, mirrored.

## 0.6.0
- Player frame: your casts can live on it ("Show your casts on this frame", on by default). A cast line lights over your health line, the spell's icon rises out of your portrait with its name beside it and the time left, and sinks back when the cast ends. The bar turns grey when the cast can't be interrupted and red when it's interrupted. The separate cast bar steps aside while this is on.
- Player frame: labels on the numbers: none, short (HP / MP / RP / EP) or long (Health / Mana / Rage / Energy).
- Player frame: XP text as a percent, as numbers, or both, plus your rested XP.
- Player frame: name over the line or under the numbers, as first name, first and last name, "Chata R." or "C. Rogfire".
- Player frame: buffs and debuffs swapped. In the middle, buffs go on the left and debuffs on the right (or swapped). At a side of the screen, the rows go over or under the frame, with debuffs or buffs nearer.
- Player frame: an option to hide the game's own buffs and debuffs.
- Quest arrow: font, quest name size and yards size options, plus an optional dark band behind the text.
- Flair: heartbeat (the portrait's rim beats red under 30% health, and it works in a fight), quest complete flourish (the card shines and the arrow's gem flares), rune marks on the compass with a glow when you face your quest, drifting z's while resting, and a shimmer on the target's elite / rare / boss dragon. Each can be turned off.
- Target frame: player names in the same four formats.
- Fix: NPCs no longer show an empty "0 / 0" rage or energy line on the target frame and nameplates. Only an NPC's mana is shown.

## 0.5.0
- Fix: buffs and debuffs no longer pile up when you switch between targets. Switching keeps the same "target" token, so the rows are now emptied and filled again on every switch.
- Fix: the debuff border no longer has the icon spilling out of it. The border is sized like Improved Forever's (40/30 of the icon) and the icon sits inside a dark frame. Buffs and debuffs also show the time left as a sweep.
- Target frame: buffs and debuffs share one size setting.
- Cast bar: "Same width as the target frame" (on by default). At the same size, the cast line and the target's health line are equally long.
- New: Player and pet frame, in the target frame's look. Its shape follows where it sits: portrait at the left end on the left of the screen, mirrored on the right, lines out both ways in the middle (Auto, or pick one). It shows health numbers and %, power, XP (purple, blue while rested), a rim for your state (red in a fight, blue resting), your debuffs, and your pet underneath. It starts at the bottom left and hides the game's player and pet frames.
- Sidebar: every card, the tooltip included, is as wide as the widest one, within the minimum and maximum width ("Every card the same width", on by default).
- Sidebar: the tab now sits right against the cards.

## 0.4.0
- Target frame rebuilt on Improved Forever's target header look: the portrait in a diamond on a health line that grows out from the middle, level under the diamond, the rank's dragon beside it, the name underneath, and no box. The extra details are fitted around it: health numbers and % at the line's ends, a thin power line with numbers, threat words, "Targeting: ..." at the right, debuffs left and buffs right above the line, and a thin cast line under the name. Its kind line hides in a fight (optional), and the health line's thickness can be set.
- Sidebar: collapse with the View button: double-tap it (default), hold it, or press it with Menu. The 0.3 chords are gone (they clashed with the game's gamepad layout); if you used one, you're moved to the double-tap.
- Sidebar: a maximum width. Longer lines wrap onto the next line (default) or end in "...".
- Sidebar: the tab now reads "- Hide quests" when open and "+ Show quests (n)" when collapsed.
- Settings renamed: "Lined up on the" is now "Alignment" (right- or left-aligned), and "Picture and line" is now "Icon and accent line".

## 0.3.0
- New: Target frame. Portrait with level and raid mark, name in class or reaction colour, Elite / Rare / Boss, creature type or class and race, who it's targeting ("Targeting: YOU" in red), threat (coloured edge, "Aggro" / "High threat" with %), health bar with numbers and %, mana / rage / energy bar with numbers, cast bar with icon, spell, time and an interrupt shield, debuffs (all or mine) and buffs in rows. It hides the game's target frame while it shows, and every part has a setting.
- Sidebar: the picture and line can go on the left, on the right, or be removed.
- Sidebar: the tooltip card can sit at the top or the bottom of the stack.
- Sidebar: a least width, so every card in the stack lines up.
- Sidebar: collapse / expand by clicking its tab, with a controller chord (L1 + R1 + D-pad Left by default; also L1 + R1 + D-pad Right, L3 + R3, or none), with a key binding (Key Bindings > AddOns), or with /imf sidebar. Options: keep the tooltip while collapsed, collapse in a fight, show the tab only while collapsed.

## 0.2.0
- Compass: reads your facing every frame and eases its turn and markers, so it glides instead of stepping.
- Nameplates: choose the name font (Friz Quadrata, Arial Narrow, Morpheus, Skurri) and outline. The default is now Friz Quadrata with a thin outline.
- New: Sidebar. Immersion's quest cards (focused quest with yards and objectives, plus your other tracked quests) and the world tooltip as one movable stack. You choose the corner and whether it grows up or down. Default: bottom right, growing up. Fonts and sizes can be changed, and it can hide the game's quest tracker.
- Fix: pieces set to a size other than 1 no longer drift after being dragged.

## 0.1.0
- First version: quest arrow, compass (quests and party), cast bar, nameplates with a combat look.
- Settings in Options > AddOns, `/imf unlock` to move pieces with the touchpad, `/imf color` for custom colours.
