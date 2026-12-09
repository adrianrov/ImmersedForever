# Immersed Forever

A modular, controller-first UI for **WoW Forever**, built for playing on the **Steam Deck**.
Like [Improved Forever](https://github.com/markgravity/ImprovedForever), it's a **core** plus
**components**: install the core, then only the components you want.

| Component | Folder | What it does |
|---|---|---|
| **Immersed Forever** (core) | `ImmersedForever` | Settings page, button glyphs (PlayStation / Xbox / Switch / automatic), movers, `/imf`. Required; shows nothing by itself. |
| **Immersed Forever: Lens** | `ImmersedForever_Lens` | The HUD: quest arrow, compass, cast bar, nameplates, target frame, player and pet frame, gamepad action bar, sidebar. Inspired by (and partly adapted from) Improved Forever: Immersion. |
| **Immersed Forever: Satchel** | `ImmersedForever_Satchel` | Additions to the game's own bags: upgrade arrows (from Pawn or its own scoring), clean-up on a stick press, junk sold and gear repaired at merchants, and a helper that picks what to throw away when the bags fill up. |

Lens also has banners and notices (zone, level up, quest progress, skill ups), timer bars (breath, fatigue) and bubbles on the player frame under water. Parts of Lens are adapted from Improved Forever (MIT, markgravity).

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
  names. Things behind you wait at the edges.
- **Cast bar**: Immersion's look (a line filling out from a diamond with the spell's icon), placed
  higher by default so it clears the gamepad buttons.
- **Nameplates**: calm and pretty while you walk around; **in a fight** they switch to a detailed look
  with health %, mana/rage/energy, a cast bar with icon, your debuffs over the name and the
  enemy's buffs at the side.

- **Target frame**: everything about your target, readable: health numbers and %, power, the cast
  bar with an interrupt shield, debuffs and buffs, who it's targeting, threat, elite / rare, level.
- **Player and pet frame**: you and your pet in the same look, shaped by where you put it (left,
  middle or right), with health, power, XP and your debuffs.
- **Gamepad action bar**: the game's gamepad bar in diamonds, centred and docked over your player
  frame, with glyphs in the style you choose (PlayStation, Xbox, Switch or automatic).
- **Sidebar**: Immersion's quest cards and world tooltip in one stack you can place anywhere. It
  shows your focused quest (yards, objectives, level), your other tracked quests, and the unit or
  object under the cursor. It grows up or down from its anchor, lined up left or right. Default:
  bottom right, growing up. Collapse it by clicking its tab, by **double-tapping View** on the
  controller (or holding it, or View + Menu: see its settings), or with a key binding.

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
- **Quest items protected**: ordinary items a quest in your log asks for (cloth, meat...) are
  never junk, never sold, never suggested; their tooltip says `Needed for "<quest>"`, and selling one
  by hand warns you where to buy it back.
- **Clean-up**: press **L3** (the stick alone) while the bags are open for the game's own sort.
  The button and your free slots show over the bag window. With Improved Forever's own L3 clean-up
  on, Satchel leaves the press to it.
- **Merchants**: junk sold (at most 12 a visit by default, so all of it can be bought back) and
  gear repaired (from the guild bank first, if it pays), with a chat line saying what it came to.
- **Full bags**: when only a few slots are left, the items least worth keeping (grey first, then the
  cheapest, by Auctionator's price when it has one) get a red cross in the bags and a card says
  which. Nothing is thrown away for you: use the game's item menu (Y, then Destroy) or sell them.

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
- `/imf unlock`: blue boxes appear; drag them with the touchpad. `/imf lock` when done.
- `/imf color <setting> <rrggbb>`: any colour you like, e.g. `/imf color compass.questColor 33ccff`.
- `/imf reset <section|all>`: back to the defaults.
- `/imf components`: what's installed, with versions.
- Lens: `/imf sidebar` (collapse / expand), `/imf test` (a test cast), `/imf arrow` (what the arrow
  points at and why), `/imf tooltip` (what showed the last buff tooltip).
- Satchel: `/imf satchel full` (what it would throw away), `/imf satchel sort`, `/imf satchel source`
  (where the arrows come from and why).

## Reporting a problem

Install **BugGrabber + BugSack**, reproduce the problem, open BugSack and paste the whole error. A
screenshot (Steam + R1) helps when something looks wrong.

## Known limits

- In instances the game hides your position and facing, so the arrow and compass hide too.
- Cast times are hidden by the game in a fight, so the cast bar's timer only shows outside combat.
  The fill still works.
- Party members only show on the compass when the game reports their position (same zone, outdoors).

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
  colours.

**Releasing:** one version for the whole suite. Run `scripts/bump.sh <version>` (it sets `VERSION`,
every TOC and the core's `IMF.version`), add a `## <version>` section to `CHANGELOG.md`, and push to
`main`. The Release workflow zips every addon folder, adds a `release.json` for the WoW Forever flavor
and publishes the release `v<version>`, which Lightforge picks up.
