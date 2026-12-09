# Immersed Forever

A modular, controller-first UI for **WoW Forever**, built for playing on the **Steam Deck**.
Like [Improved Forever](https://github.com/markgravity/ImprovedForever), it's a **core** plus
**components**: install the core, then only the components you want.

| Component | Folder | What it does |
|---|---|---|
| **Immersed Forever** (core) | `ImmersedForever` | Settings page, button glyphs (PlayStation / Xbox / Switch / automatic), movers, `/imf`. Required; shows nothing by itself. |
| **Immersed Forever: Lens** | `ImmersedForever_Lens` | The HUD: quest arrow, compass, cast bar, nameplates, target frame, player and pet frame, gamepad action bar, sidebar. Inspired by (and partly adapted from) Improved Forever: Immersion. |

Lens also has banners and notices (zone, level up, quest progress, skill ups), timer bars (breath, fatigue) and bubbles on the player frame under water. Parts of Lens are adapted from Improved Forever (MIT, markgravity).

More components will follow: forks and reworks of addons that are worth having on a controller,
each in its own `ImmersedForever_<Name>` folder.

## Install with Lightforge (recommended)

Every component has its own GitHub release, so Lightforge installs and updates each one separately.
In Lightforge, open WoW: Forever's **Addons**, go to **Browse** and type each of these exactly:

```
adrianrov/ImmersedForever@Core
adrianrov/ImmersedForever@Lens
```

Install both (the core is required). Lightforge then shows updates for each one when a new release
comes out.

> Coming from an earlier version (one `ImmersedForever` folder with everything in it)? Install the
> two above: `@Core` replaces the old folder, and your settings are kept.

## Install by hand

Download the zips from the [Releases](https://github.com/adrianrov/ImmersedForever/releases) page
(`ImmersedForever-x.y.z.zip`, `ImmersedForever_Lens-x.y.z.zip`) and extract each into
`World of Warcraft/_forever_/Interface/AddOns`. Each zip holds a single folder with the right name.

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

## Avoid doubles

Turn off the same pieces in **Improved Forever: Immersion**: its quest arrow (Body > Sidebar >
Quests), its quest cards and tooltips (Body > Sidebar), its cast bar and its nameplates (Header >
Nameplates). If EllesmereUI draws nameplates or a quest tracker too, keep only one of each.

## Settings

- **Options > AddOns > Immersed Forever** (works with the controller): glyph style at the top, each
  component's switches below it, and a page per piece.
- `/imf unlock`: blue boxes appear; drag them with the touchpad. `/imf lock` when done.
- `/imf color <setting> <rrggbb>`: any colour you like, e.g. `/imf color compass.questColor 33ccff`.
- `/imf reset <section|all>`: back to the defaults.
- `/imf components`: what's installed, with versions.
- Lens: `/imf sidebar` (collapse / expand), `/imf test` (a test cast), `/imf arrow` (what the arrow
  points at and why), `/imf tooltip` (what showed the last buff tooltip).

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

**Releasing:** bump `## Version` in the component's TOC, add a `## <Component> <version>` section to
`CHANGELOG.md` (the core is `Core`), and push to `main`. The Release workflow sees the new version,
zips the folder, adds a `release.json` for the WoW Forever flavor and publishes a GitHub release
tagged `<Component>/<version>` (for example `Lens/0.9.1`), which Lightforge picks up.
