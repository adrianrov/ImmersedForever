# Immersed Forever

A modular, controller-first UI for **WoW Forever**, built for playing on the **Steam Deck**.
Like [Improved Forever](https://github.com/markgravity/ImprovedForever), it's a **core** plus
**components**: install the core, then only the components you want.

| Component | Folder | What it does |
|---|---|---|
| **Immersed Forever** (core) | `ImmersedForever` | Settings window, button glyphs (PlayStation / Xbox / Switch / automatic), movers, gear scoring, game data (the game's recipes; quests from QuestieDB when installed), sources (which installed addon answers what), `/imf report`. Required; shows nothing by itself. |
| **Immersed Forever: Lens** | `ImmersedForever_Lens` | The HUD: quest arrow, compass, cast bar, nameplates, target frame, player and pet frame, gamepad action bar, sidebar, loot and roll card. Inspired by (and partly adapted from) Improved Forever: Immersion. |
| **Immersed Forever: Handbook** | `ImmersedForever_Handbook` | A guide on the pad: the class spells and recipes you can learn and what they cost, what to make next to level each profession (about how many, what it needs, what else would do), and the way to the nearest trainer. A tab in the game's professions window and spellbook. |
| **Immersed Forever: Creel** | `ImmersedForever_Creel` | Fishing made for the Deck: one button casts and hooks the bobber, your best lure on Y, your pole swapped in and your weapons back when you fight, a marker over the bobber, a thin strip with the cast's time, your skill and lure, a small stringer of your catches beside the minimap, and a calmer HUD while you fish. Steps aside for Improved Forever's Fishing, Better Fishing and Fishing Mode. |
| **Immersed Forever: Quill** | `ImmersedForever_Quill` | The game's chat made for the Deck: placed and sized in the bottom-left corner, bigger text, fading when nothing is said, short channel names, alerts for whispers and your name, quick replies and scrolling from the pad. Steps aside for Prat, Chatter, Glass and ElvUI's chat. |
| **Immersed Forever: Satchel** | `ImmersedForever_Satchel` | Additions to the game's own bags: upgrade arrows (from Pawn or its own scoring), clean-up on a stick press, junk sold and gear repaired at merchants, and a helper that picks what to throw away when the bags fill up. |
| **Immersed Forever: Sextant** | `ImmersedForever_Sextant` | The game's minimap made for the Deck: square and bigger in the bottom-right corner, the zone on a band over it, the clock and your coordinates in a row under it, a rail of diamond tiles beside it (tracking, calendar, mail, the queue and every add-on's minimap button in one tray), zoom and the rail from the pad, and an auto zoom-out. Steps aside for SexyMap, ElvUI and other minimap addons. |
| **Immersed Forever: Signet** | `ImmersedForever_Signet` | The auction house with the controller, a tab of the game's own window: search and buy anything (buyout or bid), gear upgrades within your budget (Top pick and Best deal in each slot) for you, an alt or a friend's character, selling what's worth more there, priced from Auctionator's scans, and your own auctions (undercuts, cancel, relist what came back). Works alone; Satchel makes its selling smarter. |

Lens also has banners and notices (zone, level up, quest progress, skill ups, gear needing repair, bags almost full, food and elixirs running out), timer bars (breath, fatigue) and bubbles on the player frame under water. Parts of Lens are adapted from Improved Forever (MIT, markgravity).

More components will follow: forks and reworks of addons that are worth having on a controller,
each in its own `ImmersedForever_<Name>` folder.

## Install with Lightforge (recommended)

Everything (the core and every component) comes in one release. In Lightforge, open WoW: Forever's
**Addons**, go to **Browse** and type:

```
adrianrov/ImmersedForever
```

Install it, and Lightforge shows each new version as one update.

> Had `adrianrov/ImmersedForever@Core` and `@Lens` from before 1.0.0? Remove those two entries and add
> the one above: it takes over the same folders, and your settings are kept.

## Install by hand

Download `ImmersedForever-x.y.z.zip` from the latest [release](https://github.com/adrianrov/ImmersedForever/releases/latest)
and extract it into `World of Warcraft/_forever_/Interface/AddOns`: it holds every folder
(`ImmersedForever`, `ImmersedForever_Lens`, ...), each with the right name.

## Lens: what's in it

- **Quest arrow**: a gem that turns to point the way to your focused quest (or your first tracked
  quest when none is focused). It shows the quest's name and the yards left, goes green when you're
  heading the right way, and turns small and plain in a fight.
- **Compass**: a strip that turns with you. It shows N/E/S/W, a diamond for your focused quest (with
  the distance), smaller diamonds for other tracked quests, and your party in class colours with their
  names (first, last or initials, as you pick). A raid marker on a party member shows in place of their
  dot. Things behind you wait at the edges.
- **Party tags**: a heart, star, moon... over someone in your party that only you see, any size, and on
  the compass when they're far. Unlike the game's markers, nothing sits over your own head.
- **Cast bar**: Immersion's look (a line filling out from a diamond with the spell's icon), placed
  higher by default so it clears the gamepad buttons.
- **Nameplates**: over the head, in white words on a dark panel that read on any ground and never
  shrink under 15 pixels. A small name tag while you walk around; **in a fight** a health bar with
  its percent and level, and the cast bar (grey with a shield: you can't stop it). Your target's is
  bigger, in a white frame with your debuffs over it; "!" marks what attacks you, a dragon the elites.
  Friendly NPCs have the tag too (Lens turns the game's setting for it on, outside dungeons).
  Names keep the game's colours (friends green, neutral yellow, enemies red). What your interact
  button would act on has the button in your glyph style, its icon and a word: Talk, Shop, Loot, Mine.
  Size, height, backing and a colour-blind safe set of colours are in the settings.
- **Target frame**: everything about your target, readable: health numbers and %, power, the cast
  bar with an interrupt shield, debuffs and buffs, who it's targeting, threat, elite / rare, level,
  and icons for a quest kill, a quest drop, loot waiting on it, or a creature someone else has.
- **Player and pet frame**: you and your pet in the same look, shaped by where you put it (left,
  middle or right), with health, power, XP and your debuffs.
- **Buff reminders**: a glowing diamond beside the player frame while one of your class's own buffs
  is missing (an aspect, an armor, a shield, a blessing, a poison...), or Hunter's Mark on a hunter's
  target, with the button it's on. Each is a switch (`/imf reminders` says what they see).
- **Gamepad action bar**: the game's gamepad bar in diamonds, centred and docked over your player
  frame, with glyphs in the style you choose (PlayStation, Xbox, Switch or automatic). It can fade
  when you haven't pressed a button for a while, so you see more of the world.
  For hunters and warlocks, **L1 + L2** fills it with your pet's commands and **R1 + R2** with its
  abilities, one press each on the D-pad and face buttons (`/imf pet` says what it sees).
- **Sidebar**: Immersion's quest cards and world tooltip in one stack you can place anywhere. It
  shows your focused quest (yards, objectives, level), your other tracked quests, and the unit or
  object under the cursor. The other quests are a list in the order you pick (nearest first, lowest
  level, closest to done, by zone or the game's), said over it, each with its level and an icon: a
  note while it's under way, the **?** once it's ready to turn in. It grows up or down from its anchor, lined up left or right. Default:
  bottom right, growing up. Collapse it by clicking its tab, by **double-tapping View** on the
  controller (or holding it, or View + Menu: see its settings), or with a key binding.
- **Loot and roll card**: the loot window and group loot rolls as one pad card beside the
  sidebar. Loot: the D-pad picks, **A** takes, **X** takes everything, **Y** leaves the rest.
  Rolls: **A** Need, **X** Greed, **Y** Pass, **B** leaves them to the game's frames (the quick
  menu's "Roll on loot" brings them back). With Satchel, each item shows its upgrade arrow and
  what it's worth. In a fight the pad stays the game's; the same three are key bindings.

Every piece can be turned off, recoloured, resized and moved anywhere.

## Satchel: what's in it

Satchel adds to the game's bags and never replaces them; it only draws over the item buttons.

- **Upgrade arrows** on gear that beats what you wear. Pick where the answer comes from:
  **Automatic** (Pawn if installed; nothing if Upgrade Scout or Cheap Upgrades already mark the
  bags; else Satchel), **Pawn** (your Pawn scales, through Pawn's public API), **Satchel's own
  scoring** (stats weighted for your spec, or item level), or **None**.
- **Junk**: greys, and with smart junk, white gear (or bound green gear) you can't use, of a
  lighter armour than you wear, outgrown or cheap. Junk gets the game's coin in the bags and its
  reason in the tooltip. Anything worth clearly more at the auction house (Auctionator's price after
  the 5% cut, at least 2x the vendor's and 20 silver more: both settable) is never junk and gets a
  gold coin instead.
- **Mark junk from the pad**: with the bags open, **L2 + L3** on an item flips it between junk and
  not junk, remembered for the character (`/imf satchel why` says why an item is what it is).
- **Quest items protected**: ordinary items a quest in your log asks for (cloth, meat...), and with
  QuestieDB installed the quests you can still pick up, are never junk, never sold, never
  suggested; their tooltip says `Needed for "<quest>"` (or "Needed later for"), and selling one by
  hand warns you where to buy it back.
- **Professions**: their reagents, and recipes for them you don't know yet, are kept too.
- **Clean-up**: press **L3** (the stick alone) while the bags are open for the game's own sort.
  The button and your free slots show over the bag window. With Improved Forever's own L3 clean-up
  on, Satchel leaves the press to it.
- **Auction mail**: a button on the mailbox (and **R3** while it's open) takes the money and items
  from every auction house mail in one go, leaving players' mail and cash on delivery alone.
- **Merchants**: junk sold (at most 12 a visit by default, so all of it can be bought back) and
  gear repaired (from the guild bank first, if it pays), with a chat line saying what it came to.
- **Full bags**: when only a few slots are left, the items least worth keeping (grey first, then the
  cheapest, by Auctionator's price when it has one) get a red cross in the bags and a card says
  which. Nothing is thrown away for you: use the game's item menu (Y, then Destroy) or sell them.
- **Make room**: when loot won't fit, a pad list of those items (least worth keeping first) opens;
  A, then A again, destroys the one you pick and the loot goes into its slot. B closes.
  `/imf satchel room` opens it any time.
- **The bank on the pad**: at a banker, your bags (left) and the bank (right) side by side, one row
  per item with all its stacks counted together, grouped: for your quests, usually banked, reagents
  and trade goods, gear, food and potions, recipes, the rest. The bank's bag slots sit on top of its
  side (A puts an empty bag you carry in a free slot, A twice buys the next slot). D-pad moves
  (left / right or L1 / R1: the other side), L2 / R2 jump a group, **A** moves all of it across
  (on a group's name: folds it), **X** one stack. What you bank with A is remembered: **Y** on your
  bags banks the usual, **Y** on the bank takes what your quests need. **R3** searches by name,
  **L3** has the options (order, the game's clean up, usually banked, fold all), **View** the
  tooltip, **B** hands you back to the game's bank (View there brings it back, B closes the bank).
  `/imf satchel bank probe` says how it reads the bank.
- **The mailbox on the pad**: your mail in one window, in two pages (**L1** / **R1**). *Inbox*: grouped
  (cash on delivery, people, the auction house, the rest), the letter or the auction's bill beside it.
  **A** takes a mail (cash on delivery asks first), **X** reads and then replies, **Y** takes everything
  but cash on delivery, **R3** only the auction house's. *Send*: your bags on the left, the letter on the
  right. **A** puts all of an item in, **X** some of it; money or cash on delivery too. More than 12 stacks
  go as several mails. With Signet, what your other characters have on their shopping lists comes first,
  and **Y** puts it in (log in on each once so Satchel knows them). **B** hands you back to the game's
  mailbox, View brings it back.

## Signet: what's in it

Signet is a tab of the game's auction window (or, a setting, a window beside it) and works with
the pad, each button meaning the same thing on every tab:

| Button | Does |
| --- | --- |
| L1 / R1 | The tabs: **Buy, Sell, Auctions, Crafting** (each comes back to the page you left open) |
| D-pad up / down | Move |
| L2 / R2 | The previous / next group (slot, kind, category), else a page |
| D-pad left / right | The row's number: how many (Consumables, Buy, Crafting, Crates), the price (Sell); on Upgrades' overview, the slot's option |
| A | Open or fold a row, or **Buy... / Post... / Cancel...**: the confirm window, where A does it |
| B | Back one step (an editor, the filters, an item's listings, a page), then out of Signet |
| X | Type or set an exact value: a name or a bid (Buy), the price (Sell); Sort on Upgrades, order on Crafting and Crates |
| Y | Money: the budget (Upgrades, Consumables, Buy), the price preset (Sell); on Auctions, your sales history; in a Buy... window, onto your shopping list |
| View | The item's tooltip, on and off |
| L3 | Filters and options (on Upgrades, whom it shops for too) |
| R3 | Search again (on Sell, a full price scan; on Auctions, look at your auctions again; on Crafting and Crates, check prices) |

- **Four tabs, with pages**: Buy's first page opens the **Shopping list**, **Upgrades**, **Consumables** and
  **Waylaid Crates**, above the search; Crafting's opens **Recipes worth buying**. A opens a page, B steps
  back to its line.
- **Shopping list**: what you need, less what you carry, at today's prices, with the total against your
  budget. **Y in a Buy... window** adds what you're looking at (not gear with random stats); under a recipe
  on Crafting, one line adds everything it's missing. **Buy it all** goes through it one Buy... window after
  another; cancelling one stops there. Left / right how many, X takes one off, R3 checks prices. What a
  merchant you've visited sells for less is set apart, and what you buy goes off the list. Kept for each
  character.
- **Prices of its own**: every search adds the lowest buyouts it sees to Immersed Forever's own price
  book, and R3 on Sell reads every listing's price (one full scan every 15 minutes). Auctionator's
  prices are used when it's installed; without it, nothing is missing.
- **Consumables**: food, potions, elixirs, flasks, bandages and scrolls for your level,
  what your class and talent tree need first (with Pawn's values when it's installed), and what does
  nothing for them left out (L3 shows it anyway); left / right sets how many, A buys.
- **Buy**: the game's own Buy tab, on the pad. Search by name (X puts the cursor in the box; on
  the Steam Deck, Steam + X brings up its keyboard), your favourites, your last 8 searches (A runs
  one again), or the game's categories (right / left open and close one, A shows everything in
  it). **Filters** (L3): rarity, level range (or just your level), only what you can use, exact
  name, which category names are searched in, and the order (lowest price, name, level, most for
  sale). A on a result shows every auction of it: **A buys one out, X bids** (the bid set with the
  pad, starting at the least you can bid). A commodity (cloth, herbs...): left / right how many,
  with what that many costs at the cheapest prices, and A buys them. Every purchase and bid asks
  first, and B goes back a step.
- **Upgrades**: one search of what the character can wear (its armour type, cloaks, jewellery,
  its shields, relic and the weapons its class learns), scored by the core. A table: the item,
  its pick, its gain, its buyout, and what it **costs you** (the buyout less what a vendor pays
  for the piece it replaces). In each slot:
  - **Top pick**: the biggest gain within your budget, with a gold diamond.
  - **Best deal**: the most gain for each gold, with a gold coin (among items giving at least a
    third of the Top pick's gain). One item can be both.
  - Only what you can afford, by default; a filter shows the strongest **beyond your budget**,
    dimmed (what to save for).
  - **Filters** (L3): what you can afford, empty slots, items a slot, the least gain, Best deal by
    buyout or by what it costs you, how many levels below to search, and with Pawn installed,
    which Pawn scale scores each character.
  - A slot shows its first few; A on its header shows them all, then folds it away.
  - Under the list, what the focused item changes, stat by stat, against what's worn. View
    shows the game's tooltip beside the window.
  - The **overview**: one row a slot with its best within your budget, the total for all of them,
    and the focused slot's other options in a pane (left / right picks, A buys).
  - By slot (the default), the **best mix within your budget** (the most gain it buys, one item a
    slot), or all together, sorted by gain, gain a gold or price.
- **Budget**: what you carry (less a reserve for repairs, if you set one), a limit you set, or no
  limit.
- **Whom for** (the first line of the filters, L3): you by default (your class and the talent tree with the most points). Your other
  characters are kept as they log in (class, level, talents, gear), and one more you describe in
  the settings (class, talent tree, level) for someone else's character.
- **Sell**: your sellable items on the left; on the right the sale of the one you're on: what's
  listed now (looked up as you land on it), the quantity, the price each in gold, silver and
  copper boxes (X to set, left / right to nudge), where it starts (Y: undercut the lowest, match
  it, what you sold it for, the usual price, your last price), what your own sales say ("sells in
  about 2 h at 9s"), the duration, the deposit and what you get. A opens
  Post...: left / right the quantity (one, a stack, all; one at a time for what does not stack, which goes up as that many auctions in one post), L2 / R2 the duration, A posts, never
  before the live prices are in. Defaults in the settings. The list puts **what's selling** first,
  then what earns most; what nobody has listed for days has a group of its own.
- **What sells, and the tags**: the game doesn't tell addons what sold, so Signet compares each full
  scan with the one before (12 hours apart at most): what's gone from the cheap end was most likely
  bought, less what could have expired and what was put up again cheaper. With your own sales and the
  price from day to day, Sell and Crafting tag an item **Trending** (selling, its price up 15% or
  more on the days before), **Sells fast** (half of what's for sale goes in a day), **Selling**,
  **Falling**, **Slow** (yours keep coming back) or **Quiet** (not listed for days).
- **Auctions**: your own auctions, after Sell. Each listed item is looked up as the auction house
  opens, and the ones someone else now sells for less come first, under **Undercut**, with by how
  much; a banner says how many there are. A on a listed one opens **Cancel...** (A cancels; the
  deposit isn't returned). What sold shows under **Sold**; what's gone with no word
  yet of how waits under **Ended** until you open a mailbox (Signet reads the auction house's mail);
  what expired or you cancelled shows under **Came back**, and once it's out of the mailbox and in your bags, A opens Sell's Post window
  for it at a fresh price. R3 looks again; L3 has the order, the check as it opens, and Clear
  "Came back". Y switches to your **sales history**: one line an item, how many sold, at what
  (the middle of your last sales), how long they took to sell and how often it came back, under
  **Sells** and **Keeps coming back**. A on one you carry opens Sell's Post window, X forgets it,
  Y or B goes back. Sell prices from it when nobody lists the item now. Kept 90 days, per realm.
- **Crafting**: what your professions can make, at today's prices, after Auctions. Each recipe
  you know, with what its reagents cost (the cheaper of the auction house and a merchant), what
  it sells for, and the **profit** after the 5% cut. What's selling comes first, then what's only
  for sale, what isn't trading, and what makes no profit (L2 / R2 between them); recipes with a
  reagent or the item not priced yet go last. Open each profession's window once so Signet
  learns your recipes (L3 can show every recipe of your professions instead). A opens a recipe's
  reagents under it, left / right how many to make, and A on a reagent opens **Buy...** for what
  you're missing. X changes the order (what's selling, profit, profit for each gold, name); R3 checks prices on
  the auction house, what has none first; L3 also groups by profession and hides what doesn't
  profit.
- **Recipes worth buying**: a page of Crafting. The recipes of your professions you don't know that are for
  sale now (or that a merchant you've visited sells), with what each earns every time you make and sell the
  item, and **how many sales pay for the recipe**: the ones whose item is selling first, the soonest of those on top. The ones above your skill come after,
  and the ones that wouldn't earn anything are left out. It goes by usual prices: with View's tooltip off, the line under the list says how many days its price rests on.
- **Crates**: Waylaid Crates and Merchant's Favor, a page of Buy. Each crate with what filling
  it costs you (the crate unless you carry one, and its cheapest bundle less what you carry), the
  Favor it gives and the **gold a Favor**, the cheapest first; crates in your bags come first, and
  sealed ones get a reminder of where to hand them in. A opens a crate's bundles (A on one buys
  what's missing of it); **Buy all** buys the crate and its cheapest bundle one after another, and
  **Fill every crate you carry** does it for all of yours. Left / right how many crates to fill;
  X the order; R3 checks prices; L3 filters (your level, gathered or crafted, what you carry free
  or at its price).
- **Buying ends in a banner**: bought, not bought and why, or no answer (check your mail).
- **The mouse works too**: the hints along the bottom are buttons, tabs and rows are clickable, the
  wheel scrolls.
- **Worth selling here**: what usually sells for more than a vendor pays (after the cut and the
  deposit, by 1 silver or more: a setting); the pane says why each item is where it is.
- **Sell lists everything you can sell**, with the least worth asking for each (a vendor's price
  plus the deposit, after the cut) and a warning under it.
- **Price history**: each day's lowest and market price for 30 days; the **usual price** is the
  middle one of the last 14 days. Sell shows it with a bar a day.
- **In item tooltips** (the core): vendor and auction prices and the usual price.
- **In the profession window** (the core): on the picked recipe, what it **costs to make**, what
  it sells for and the **profit** after the 5% cut (in item tooltips too, if you want).
- **Budget**: gold, silver and copper boxes, filled with what you carry; Y edits it with the pad.
- **B** leaves Signet for the game's own tab (the window stays open); **View** brings it back.
- Signet's own searches are small ones; its full price scan (R3 on Sell) is the game's, once every
  15 minutes. Another addon's query in the middle of Signet's is waited out.

## Sextant: what's in it

The game's own minimap, moved and restyled in Immersed Forever's look (never redrawn), so the dots,
quest areas and tracking all keep working.

- **Bottom-right corner**, square or round, bigger than the game's (Map size, 140 to 320), with a
  thin gold edge. A box in Edit layout like every other piece.
- **The zone** over it on a band, in Morpheus and the game's PvP colours, with a gold rule and a
  diamond like the banners; click it for the world map.
- **The clock** (yours or the realm's, 12 or 24 hours) with a sun or crescent moon for day or night, and
  **your coordinates**, on one line under the map (and under the rail when its tiles end above it; the
  words shrink a little only if they still don't fit); click the clock for the game's
  clock and stopwatch. **+ and -** on the map for the touchpad.
- **The rail**: diamond tiles beside the map (left or right). Tracking (a list to turn each one on or
  off), the calendar (a pip for invitations), mail and the queue (only when there's something), and
  **add-ons**: every add-on's minimap button in one tray, A to open one, X for its options. The
  game's own minimap buttons and the add-ons' round buttons are put away.
- **On the pad**: bind "Pick on the minimap's rail" and "Zoom the minimap in / out" (Keybindings >
  AddOns > Immersed Forever: Sextant). On the rail, up / down pick a tile, A opens it, X right-clicks,
  left / right zoom, B steps back. It zooms back out after 10 seconds (a setting; 0 stays in).
  "Show / hide the minimap" (also `/imf sextant`) gives you the corner back for a while.
- **Off** (or with SexyMap, ElvUI's minimap, Leatrix Plus's minimap, Basic Minimap or Minimap
  Forever Style running) the game's minimap and every piece round it go back exactly where they were.
- With Lens, the sidebar starts above the map.
- `/imf sextant probe` lists what the game's minimap has and which add-ons are in the tray (for a bug
  report), `/imf sextant reset` puts it back in the corner.

## Handbook: what's in it
- **A button in the game's own windows**: the professions window and the spellbook get a Handbook button in
  their title bar, with L3 on it, and a tab at the foot of their right side. L3 or a click opens it (in the
  professions window, R1 past the last tab too). It takes that window's place, on the same profession or your
  class, and B gives the window back. At a trainer or a weapon master, L3 opens it beside their window.
- **Or from anywhere**: the quick menu (L3 + R3, **Handbook**), "Open the Handbook" (Keybindings > AddOns), or
  `/imf handbook`. Out of a fight only.
- **Tabs down the right side** (L1 / R1): what to do now, your class, and one for each profession by its
  icon. The top always shows whose page it is, with your skill as a bar.
- **What to do now**: for your class and each profession, the spells, ranks and recipes ready to learn, what
  they cost, and the next thing to make.
- **Your class**: every spell your trainer teaches, by level, with its cost; Y hides the ones you don't want.
- **Weapon skills** (R2 on your class's page): the ones your class can still learn, what each costs, the level
  it asks, the nearest weapon master who teaches it, and what each master has for you, so one trip does.
- **Pet training and grimoires** (R2 again): what a hunter's pet learns, or the grimoires for a warlock's
  demons. The game only says what the pet that's out knows, so the rest is remembered as it's seen.
- **Everything at once**: at a trainer, the first row learns all they teach you now; A asks, A again pays.
  What you've hidden is left out. It says too when a city you're Honored with charges 10% less.
- **Spells from quests** (a rogue's poisons, a warlock's demons, a druid's forms...): the next quest, who starts
  it and where. A unfolds every step; X puts it on your map, and moves on to the next one as you take and hand
  them in. A quest in your log is followed in the game, so its own markers and Lens's arrow lead you. Most
  class quests are built in; with QuestieDB installed it's asked for all of them.
- **A profession** has two lists (L2 / R2). **Level it up** is the way to level it, worked out from the game's
  recipes and today's prices: about how many to make, what you have of what it needs and what else would do
  (A on one of those makes it your pick). **Recipes to learn** is every recipe you don't know: at a trainer
  now, soon, from merchants, waiting on something else (a level, a specialization, a standing), later, and
  those from quests and enemies that your skill reaches, with which quest, who starts it, or what drops it and
  where. Gathering professions show their ranks, for now.
- **X shows the way** to the nearest trainer or merchant: a map pin, which Lens's arrow and compass follow.
  It comes off when you arrive. **Y** puts what's missing on Signet's shopping list.
- **The next step on screen**: with Lens, a card on the sidebar says the next thing to do ("Train 3 spells",
  "Make 12 more Linen Bandage" with what you have of what it needs, "Train at level 24"). In town, or close to
  the trainer, Lens's arrow leads there, then goes back to your quest. The quick menu picks what it follows
  (whatever's first, your class, a profession, or off) and shows the way from anywhere. "Spells to train on
  the step card" in the settings (or L3's options in the Handbook) leaves your class's spells off it.
- Your class trainer's place is remembered when you visit one; with QuestieDB installed it's known before.
- Counts are "about": the game doesn't say how often a craft raises your skill. A price nobody has seen
  is "price unknown", never a guess.

## Creel: what's in it
- **Fishing mode**: starts when you cast Fishing (any bar), pick **Fishing** in the quick menu, press
  **Start or stop fishing** (Keybindings > AddOns > Immersed Forever: Creel) or type `/imf fish`. Ends on B,
  mounting, dying, putting the pole away, targeting an enemy, or 2 minutes without a cast.
- **One button**: R2 (or A / X) casts; with the line out it hooks the bobber (the game's Interact on its
  soft target). Y puts your best lure on, B stops. Only while the game has the pad.
- **Pole swap**: the best pole in your bags goes in your hands; what you held comes back when you stop. In a
  fight the cast button puts your weapons back.
- **What it shows**: a gold marker over the bobber, a thin strip over the gamepad bar (the cast's time, skill,
  lure, the buttons, the catch), a stringer of this session's catches beside Sextant's map, banners for a
  rare catch, a lure running out and the session.
- **Calmer screen** while fishing (Lens frames and Quill's chat step back), **louder splash** (an option),
  auto loot while fishing. Your settings come back after.

## Quill: what's in it

The game's own chat window, moved and restyled (never redrawn), so every channel, link, tab and
other addon keeps working. Typing stays with the Steam keyboard (Steam + X) or a keyboard addon
such as FlickChat or Improved Forever's chat.

- **Bottom-left corner**, width and height in its settings, a box in Edit layout. Bigger text for
  every tab, the background you pick, the side buttons put away.
- **Fades when quiet**: after 15 seconds with no new line, down to the alpha you pick; a new line,
  a whisper, the typing line or the mouse brings it back. "Never in a fight" keeps it up.
- **Short channel names** (`[2. Trade]` or `[2]`), names in class colours, timestamps.
- **Alerts**: a whisper or your name (or words you list) gets a sound, a buzz of the pad and a
  Lens banner.
- **Quick replies**: bind "Quick replies" (Keybindings > AddOns > Immersed Forever: Quill) or
  `/imf quill`. Up / down a line, LT / RT the channel, A sends, Y types your own, B closes. Your
  lines: `/imf quill phrase add <text>`, `phrase remove <n>`, `phrase list` (up to 10).
- **Scroll from the pad**: "Scroll the chat up / down" and "Chat: back to the newest line"; a chat
  left scrolled up goes back down after 30 seconds (a setting).
- **IM chat style**: on the controller, Forever shows the typing line only with it; Quill says so
  and has a button for it.
- **Off** (or with Prat, Chatter, Glass, Chattynator, BasicChatMods or ElvUI's chat running) the
  chat window goes back exactly where it was.
- `/imf quill probe` lists what the game's chat has (for a bug report), `/imf quill reset` puts it
  back in the corner.

## The core: shared by every component

- **Gear scoring** (its own settings page): how much better an item is than what a character
  wears, for its class, talent tree and level. Satchel's arrows and Signet's upgrades both use it.
- **Game data**: the game's recipe tables (built in): what your professions use, the recipes
  that teach them, the tools. **QuestieDB** (it comes with Questie), when installed, is read live
  for the quests you can still pick up and where items come from; nothing of it is copied into
  this addon.
- **Sources** (its own settings page): what one component asks of another (auction prices, what's
  junk and what's worth selling) is answered by whichever addon is installed, Automatic picking
  the best: Auctionator or vendor prices; Satchel's verdict or the core's simple one. Every
  component stands on its own, and alternatives are a setting.
- **Get started** (its own settings page, or `/imf setup`; opens by itself on a new install): which
  components are on, the button art, Set up for the Deck and a starting layout (the Deck's screen or a
  docked monitor), in one pass.
- **Steam Deck page** (its own settings page, or `/imf deck`): the game's settings that matter on
  the Deck in one place (UI size, the controller, soft targeting, auto loot, camera speeds). **Set up
  for the Deck** changes what differs from its picks and says which; **Put back** restores the game's
  values from before any change made there. With a short Steam Input guide.
- **Controller page** (its own settings page): **X shoots the wand**: with a wand in your ranged
  slot, X on a living enemy you target shoots it instead of swinging your melee weapon, and pressing
  it again keeps shooting (`/imf wand` toggles it; `/imf wand log` says what X does now). **Only in
  a fight** keeps X the game's press out of one, so looting beside a mob you still target never pulls
  it. **X keeps attacking**: X starts the melee attack and a second press never stops it. Loot, NPCs
  and objects stay the game's X, L2 / R2 + X stay the crossbar's, and a window of ours that uses X
  gets it while it's up. Lens draws Shoot's icon on X's tile while X would shoot. Adapted from
  Improved Forever's Square shoots the wand (MIT); it steps aside while that one is on.
- **Profiles** (its own settings page, or `/imf profile`): every character uses the Shared settings
  until you give it its own (a copy of what you use now). **Export** makes a line of text with every
  setting you changed, positions included, to share; **Import** takes one (paste with Ctrl+V). Your
  settings are kept before an import or a reset, and **Undo** puts them back. **Switch by themselves**:
  a profile for the Deck's screen, one for a docked screen, and one per spec (a spec beats a screen).
- **Quick menu** (L3 + R3, its key binding "Open the quick menu", or `/imf quick`): hide the interface, Edit layout, show or
  hide the minimap, camera speed, switch profile, the report, every setting.
- **/imf report** (or Report on the General page, or the quick menu): a text to share when something
  goes wrong: actions the game blocked, errors our components caught, versions, the profile and
  screen, Sextant's probe, the other addons loaded. Shown to copy, and saved in
  `ImmersedForever.lua` in your SavedVariables folder. Lua errors from our files are noted in it
  even while the game hides them.
- **/imf check** (or Check on the General page, or the quick menu): looks for everything of the
  game's each component relies on and says one line per thing missing, plus pieces that stopped
  after an error. It runs by itself once after a game update, quiet unless something's missing.

## Avoid doubles

Turn off the same pieces in **Improved Forever: Immersion**: its quest arrow (Body > Sidebar >
Quests), its quest cards and tooltips (Body > Sidebar), its cast bar and its nameplates (Header >
Nameplates). If EllesmereUI draws nameplates or a quest tracker too, keep only one of each.

Satchel: if another addon sells junk or repairs (Auctionator doesn't; some bag addons do), turn
that off in one of them. With Pawn, Satchel draws Pawn's answer itself, so you get one arrow. With
Improved Forever: Junk, keep one of the two selling junk; its L2 + L3 mark wins over Satchel's when
both use that press.

## Settings

- **Options > AddOns > Immersed Forever** (works with the controller): glyph style at the top, each
  component's switches below it, and a page per piece.
- **The settings window** (double-tap Start, or `/imf`): the same settings, made for the pad. Each
  component is an icon down the right side; L1 / R1 switch between them, L2 / R2 pages, the D-pad moves and changes. **Y searches** every tab (type with the Steam
  keyboard, Steam + X): matches show as you type and change right there; B clears the search. A **dot**
  marks every setting you've changed (and its page), and **X puts the picked one back** to its default.
- **What's new**: after an update, the first time you log in, the settings window opens on a page
  with what changed. `/imf new` opens it any time; a setting on that page turns it off.
- **Edit layout** (a button at the top of the settings, and "Move it on screen" on each piece's page, or
  `/imf unlock`): the screen dims under a grid and every piece shows as a named box. Drag one with the
  touchpad, or pick with L1 / R1 and nudge with the D-pad (hold to go faster), L2 / R2 for its size,
  Y grid, X snap, View to reset the piece, B when done. Pieces snap to the grid, the screen's middle and
  each other; Undo all puts everything back as it was when you opened it.
- **The game's Edit Mode** shows our boxes too, on its grid and with its snap, and closes them when you
  leave. On the Layout page, "Each Edit Mode layout keeps its own positions" lets a Deck layout and a
  monitor layout each keep their own places for our pieces.
- `/imf color <setting> <rrggbb>`: any colour you like, e.g. `/imf color compass.questColor 33ccff`.
- `/imf reset <section|all>`: back to the defaults (Undo on the Profiles page puts them back).
- `/imf profile [own | shared | <name>]`: the settings this character uses; `/imf export`, `/imf import`.
- `/imf components`: what's installed, with versions.
- `/imf new`: what's new in this update.
- `/imf setup`: Get started, the first-run setup. `/imf quick`: the quick menu.
- `/imf deck`: the Steam Deck page (`/imf deck apply` sets it up, `/imf deck undo` puts it back).
- Lens: `/imf sidebar` (collapse / expand), `/imf test` (a test cast), `/imf arrow` (what the arrow
  points at and why), `/imf tooltip` (what showed the last buff tooltip).
- Signet: `/imf signet` (show or hide its panel at the auction house).
- Sextant: `/imf sextant` (show or hide the minimap), `/imf sextant probe`, `/imf sextant reset`.
- Handbook: `/imf handbook` (`now`, `class`, `weapons`, `professions`, `recipes`; `stop` takes its map pin off), `/imf handbook probe`.
- Creel: `/imf fish` (start or stop fishing), `/imf fish probe`.
- Quill: `/imf quill` (quick replies), `/imf quill phrase add <text>`, `/imf quill im`, `/imf quill probe`, `/imf quill reset`.
- Satchel: `/imf satchel full` (what it would throw away), `/imf satchel sort`, `/imf satchel source`
  (where the arrows come from and why).

## Reporting a problem

After a game update, `/imf check` says what of the game Immersed Forever can't find any more. Type `/imf report` (or press Report on the settings' General page, or in the quick menu) and share what it shows (or the `report` part of `ImmersedForever.lua` in your
SavedVariables folder). For a Lua error, **BugGrabber + BugSack** give the whole error too. A
screenshot (Steam + R1) helps when something looks wrong.

## Known limits

- In instances the game hides your position and facing, so the arrow and compass hide too.
- Cast times are hidden by the game in a fight, so the cast bar's timer only shows outside combat.
  The fill still works.
- Party members only show on the compass when the game reports their position (same zone, outdoors).
- The game's marker over your own head can't be resized or hidden by an addon. Party tags are the way round it;
  they need nameplates, so they don't show over anyone in dungeons and raids.
- A raid marker on an enemy or NPC can't show on the compass: the game doesn't tell addons where they are.

## For developers: adding a component

A component is an addon folder `ImmersedForever_<Name>` with `## Dependencies: ImmersedForever` in
its TOC. Through the shared `ImmersedForever` table it uses:

- `IMF.Component{ key, title, addon, notes }`: registers it (its version is read from its TOC).
  Set `.Options = function(root, rootLayout) ... end` to add switches and pages, using
  `IMF.Options.Checkbox / Slider / Dropdown / Colors / Header / Position`.
- `IMF.RegisterDefaults{ section = { ... } }`: its settings, saved in the shared `ImmersedForeverDB`.
- `IMF.Module(name)` with `.Apply()`: re-run whenever a setting changes.
- `IMF.Command(words, fn, help)`, `IMF.ColorSettings{ ... }`, `IMF.OnLogin(fn)`.
- Helpers: `IMF.DB`, `IMF.Fade`, `IMF.FadeFor`, `IMF.Place`, `IMF.Movable`, `IMF.Glyphs`, fonts and
  colours, `IMF.Money`, `IMF.ItemInfo`.
- Shared services: `IMF.Items` (gear scoring for any profile), `IMF.Game` (professions, recipes,
  QuestieDB), `IMF.Provide(service, key, provider)` / `IMF.Use(service)` (prices, verdict),
  `IMF.LogError(label, err)` for the report.

**Checks:** `luacheck .` (the game's API names are listed in `.luacheckrc`, so a misspelt one or a
leaked global is caught) and `lua5.1 tests/run.lua` (every addon loads outside the game on a stand-in
for its API, `tests/wow.lua`, then `tests/test_*.lua` test the logic that doesn't need the game).
Both run on every push and pull request, and a release is only made when they pass. Install them with
`sudo apt install lua5.1 liblua5.1-0-dev luarocks && sudo luarocks install luacheck` (or Homebrew's
`lua@5.1`/`luarocks`).

**Release notes:** a change's notes go in a file of its own in `notes/` ([the format](notes/README.md)),
not in `CHANGELOG.md` or `WhatsNew.lua`, so open pull requests don't conflict there.

**Releasing:** one version for the whole suite. Run `scripts/bump.sh <version>` (it sets `VERSION`,
every TOC and the core's `IMF.version`, and gathers `notes/` into `CHANGELOG.md` and the What's new
page), read both over, and push to `main`. The Release workflow zips every addon folder, adds a `release.json` for the WoW Forever flavor
and publishes the release `v<version>`, which Lightforge picks up.
