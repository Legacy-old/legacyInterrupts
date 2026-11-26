# LegacyInterrupts

An interrupt tracker for WoW Forever: a bar that shows when enemy players and creatures have used
their interrupt and when it is ready again. Inspired by OmniBar.

**Status: 0.1.0 lists enemy instants as text; it does not pick out interrupts.** Forever hides other
units' spells from addons. With `/li log on` the game's combat log reports each instant an enemy
uses, and the addon lists those lines under the bar with how long ago they came. The game draws the
text; the addon cannot read who cast what, so there are no icons yet and other instants are listed
too.

## Commands

| Command | What it does |
|---|---|
| `/li` | Opens the options (also under Options > AddOns > LegacyInterrupts). Everything below is there too |
| `/li test [casters]` | Puts every interrupt on the bar as if it had just been used, by one or more players. `/li clear` empties it |
| `/li unlock`, `/li lock` | Shows the handle to drag the bar, or hides it. `/li reset` puts the bar back |
| `/li size <16-100>` | Icon size |
| `/li columns <1-20>` | Icons per row |
| `/li padding <0-20>` | Space between icons |
| `/li grow up` or `down` | Where further rows go |
| `/li names auto`, `on` or `off` | Who used the interrupt, on the icon. `auto` names them only when the same interrupt shows twice, such as two mages' Counterspells |
| `/li unused on` or `off` | Keep interrupts that are ready on the bar, dimmed |
| `/li world on` or `off`, `/li bg on` or `off` | Show the bar in the world, in battlegrounds |
| `/li track both`, `players` or `npcs` | Whose interrupts get on the bar: players, creatures, or both |
| `/li feed on` or `off` | The list of enemy instants under the bar |
| `/li feedrows <1-10>`, `/li feedtime <5-120>` | How many rows, and how many seconds a row stays |
| `/li settings` | Lists the settings |
| `/li help` | Lists the commands |
| `/li probe` | Starts recording. The same command stops it and prints a summary |
| `/li mark <note>` | Writes a note into the recording at this moment |
| `/li duel` | Opens the test window and starts recording, for a test fight; the same command stops the recording |
| `/li log on`, `/li log off` | Adds a combat log filter named "Interrupts" that shows enemy spell casts, and picks it; or removes it and picks your previous filter again. Takes effect at the next `/reload`. Your own filters are not changed |
| `/li proto` | Opens a test window that shows the casts of your target, focus and enemy nameplates, and lights an interrupt icon with its timer when the cast was one. `/li proto test` feeds it an interrupt |
| `/li version` | Shows the version |

In the options you can also leave single interrupts off the bar.

The recording is kept in the addon's saved variables and written to disk at `/reload` or logout. The
last three recordings are kept. Nothing is sent to other players except one short test message to
your own group (or to yourself) at start, stop and each mark.

## Author

Legacy of G A N G
