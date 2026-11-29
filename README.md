# LegacyInterrupts

An interrupt tracker for WoW Forever, inspired by OmniBar. When the enemy player you have targeted
or focused uses their interrupt, its icon appears on a small bar with a countdown and the player's
name, and disappears when the interrupt is ready again. It also sees interrupts that hit nothing.

**Beta 0.1.11.** It has been seen working in duels against a mage (Counterspell, an earlier version) and a rogue (Kick, 0.1.6). Everything else
below is expected to work and needs testers. Updating: close the game, replace the folder, then
start the game again (a `/reload` is not enough: the game only sees the addon's new font files after
a restart); coming from 0.1.0 the addon asks for one reload to put its combat log filter right.

## Install

1. With the game closed, unzip into `World of Warcraft\_forever_\Interface\AddOns`, so that the folder
   `Interface\AddOns\LegacyInterrupts` exists (with its `Fonts` folder).
2. Start the game and log in. A dialog says the addon adds a combat log filter named "Interrupts" and needs one reload.
   Press **Reload**. That is the whole setup.
3. Target (or focus) an enemy player. When they use their interrupt, the icon shows.

The minimap button opens the options (right-click locks or unlocks the bar, shift + click shows
sample icons; its tooltip says whether the combat log filter is ready). `/li` opens the options too.
`/li unlock` shows a handle to drag the bar; `/li lock` hides it.

## What it needs to work

- **Tested on an English game client only.** The addon builds the lines it looks for from the
  game's own words, so other languages may work; nobody has tried one yet.
- **The "Interrupts" combat log filter picked.** The addon picks it for you. If you click another
  filter name at the top of the Combat Log chat tab, a yellow warning under the bar tells you; click
  **Interrupts** there to switch back, or press the **Fix** button under the warning (`/li fix`),
  which reloads the interface and picks it again. At login the addon offers that reload by itself.
- **Its own fonts loaded.** The addon measures combat log lines in four fonts of its own, which
  nobody sees. If the game does not load them, a line under the bar and the minimap tooltip say so
  and the addon uses the game's fonts, where a wrong icon is likelier: restart the game. `/li log`
  says which fonts are in use.
- **The enemy as your target or focus** at the moment they use the interrupt. A countdown that has
  started stays on the bar when you change target.

## Known limits

- Only an interrupt aimed at you, or one the combat log writes without a target, is seen. One
  aimed at someone else is not recognised yet.
- A player you cannot attack gets no icons. A duel opponent gets them when the duel starts.
- Warlock Spell Lock is cast by the felhunter: it is recognised only while the pet is in sight when
  you target or focus the warlock. Another pet gets its own icon.
- Do not change the settings of the "Interrupts" combat log filter. If you do, the addon asks for a
  reload and puts them back.
- Another instant whose combat log line is exactly as wide as the interrupt's line would light the
  icon by mistake. If you see a wrong icon, note which spell the enemy used.
- `/li check` with a player targeted lights that player's interrupt as a test. If nothing shows on
  the bar then, tell the author.
- After six further enemy spell casts a running icon is forgotten, even if its countdown has not
  ended. In a battleground with many enemies that will happen fast.
- While the "Interrupts" filter is picked, your Combat Log chat tab shows enemy casts in bright
  colours, and the GangWinrate addon cannot read its own combat log colours.
- Cooldowns are the untalented ones: Kick 10, Pummel 10, Shield Bash 12, Counterspell 30, Earth
  Shock 5, Feral Charge 15, Spell Lock 30, Silence 45 seconds.

## For testers: what to report

Please try each of these against an enemy you have targeted, and say what happened:

1. Their interrupt used on you while you cast, while you do not cast, and with you out of range.
   Does the icon appear, with the right countdown and their name?
2. A few other instant spells of theirs. Does the icon stay away?
3. Does the icon disappear when the countdown ends?
4. Classes other than mage: rogue (Kick), warrior (Pummel, Shield Bash), shaman (Earth Shock),
   druid (Feral Charge), priest (Silence), warlock with a felhunter (Spell Lock).
   Interrupts that miss or are resisted should show as well.
5. A battleground: does it still work, how often is it wrong?

Helpful to include: the class and name of the enemy, a screenshot, and the output of
`/li proto widths` typed while you have them targeted. If nothing shows at all, type `/li log` and
include its answer. Lua errors: `/console scriptErrors 1` shows them.

## Commands

| Command | What it does |
|---|---|
| `/li` | Opens the options (also under Options > AddOns > LegacyInterrupts) |
| `/li unlock`, `/li lock` | Shows the handle to drag the bar, or hides it. `/li reset` puts the bar back |
| `/li size <16-100>` | Icon size |
| `/li columns <1-20>` | Icons per row |
| `/li padding <0-20>` | Space between icons |
| `/li grow up` or `down` | Where further rows go |
| `/li names on`, `auto` or `off` | The player's name under the countdown, cut to the icon's width. `auto`: only when the same interrupt shows twice |
| `/li unused on` or `off` | Show the ready interrupts of your target and focus, dimmed |
| `/li world on` or `off`, `/li bg on` or `off` | Show the bar in the world, in battlegrounds |
| `/li track both`, `players` or `npcs` | Whose interrupts get on the bar (creatures are not recognised yet) |
| `/li feed on` or `off` | Also list every enemy instant as text under the bar (off by default) |
| `/li feedrows <1-10>`, `/li feedtime <5-120>` | How many text rows, and how many seconds a row stays |
| `/li test [casters]`, `/li clear` | Sample icons to place and size the bar; remove them |
| `/li log`, `/li log off`, `/li log on` | State of the combat log filter; remove it; add it again (each needs a `/reload`) |
| `/li fix` | Pick the "Interrupts" combat log filter again when enemy casts are not seen (reloads the interface) |
| `/li minimap on` or `off` | The minimap button |
| `/li settings`, `/li help`, `/li version` | Lists settings, commands, the version |

For testing the addon itself (`/li help dev` lists them): `/li proto` (a diagnostic window;
`/li proto widths` lists what the addon expects), `/li duel` and `/li probe` (record what the client
reports), `/li notes on` (save each enemy cast line's width for the author; off by default). These
write to the saved variables, the names of the players you target among it.

## How it works, briefly

WoW Forever hides other players' spell casts from addons. The game's own combat log still writes a
line for each cast, and an addon may show such a line but not read it. LegacyInterrupts works out
how wide the line "[Name] cast Counterspell" would be for your target, and lets the game itself show
the icon when a line of exactly that width arrives. The addon never learns which spell was cast.

## Author

Legacy of G A N G
