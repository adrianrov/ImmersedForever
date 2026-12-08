# Immersed Forever

An immersive HUD for **WoW Forever**, built for playing on the **Steam Deck** with a controller.
Inspired by (and partly adapted from) [Improved Forever: Immersion](https://github.com/markgravity/ImprovedForever).

## What's in it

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

## Install on the Steam Deck

1. Switch to **Desktop Mode** and open **Konsole**.
2. Go to your AddOns folder (the one that already holds Improved Forever, EllesmereUI and the rest).
   It's inside your Battle.net Proton prefix, ending in
   `World of Warcraft/_forever_/Interface/AddOns`.
3. Clone it there:
   ```
   git clone https://github.com/adrianrov/ImmersedForever.git
   ```
   The folder must be named exactly `ImmersedForever`.
4. Start the game and enable **Immersed Forever** on the character screen's AddOns list.

**Updating:** in that same folder, `cd ImmersedForever && git pull`, then `/reload` in game.

*Private repo?* `git clone` will ask for a GitHub login: use a personal access token as the password.
Or download the ZIP from GitHub, extract it into AddOns and rename `ImmersedForever-main` to
`ImmersedForever`.

## Avoid doubles

Turn off the same pieces in **Improved Forever: Immersion**: its quest arrow (Body > Sidebar >
Quests), its quest cards and tooltips (Body > Sidebar), its cast bar and its nameplates (Header >
Nameplates). If EllesmereUI draws nameplates or a quest tracker too, keep only one of each.

## Settings

- **Options > AddOns > Immersed Forever** (works with the controller): a page per piece.
- `/imf unlock`: blue boxes appear; drag them with the touchpad. `/imf lock` when done.
- `/imf color <setting> <rrggbb>`: any colour you like, e.g. `/imf color compass.questColor 33ccff`.
- `/imf reset <arrow|compass|cast|plates|target|player|bar|sidebar|all>`
- `/imf sidebar`: collapse / expand the sidebar.
- `/imf test`: a test cast on the cast bar and nameplates.
- `/imf arrow`: prints what the arrow points at and why (handy for bug reports).

## Reporting a problem

Install **BugGrabber + BugSack**, reproduce the problem, open BugSack and paste the whole error. A
screenshot (Steam + R1) helps when something looks wrong.

## Known limits

- In instances the game hides your position and facing, so the arrow and compass hide too.
- Cast times are hidden by the game in a fight, so the cast bar's timer only shows outside combat.
  The fill still works.
- Party members only show on the compass when the game reports their position (same zone, outdoors).
