# LegacyInterrupts

An interrupt tracker for WoW Forever: a bar that shows when enemy players and creatures have used
their interrupt and when it is ready again. Inspired by OmniBar.

**Status: 0.1.0 does not detect interrupts yet.** Forever hides the combat log and other units'
spells from addons. This version has the bar with a test mode, and a recorder of what the client
does report, to find out how an interrupt can be seen.

## Commands

| Command | What it does |
|---|---|
| `/li test` | Puts every interrupt on the bar as if it had just been used. `/li clear` empties it |
| `/li unlock`, `/li lock` | Shows the handle to drag the bar, or hides it. `/li reset` puts the bar back |
| `/li size <16-100>` | Icon size |
| `/li columns <1-20>` | Icons per row |
| `/li padding <0-20>` | Space between icons |
| `/li grow up` or `down` | Where further rows go |
| `/li names on` or `off` | Who used the interrupt, on the icon |
| `/li unused on` or `off` | Keep interrupts that are ready on the bar, dimmed |
| `/li world on` or `off`, `/li bg on` or `off` | Show the bar in the world, in battlegrounds |
| `/li settings` | Lists the settings |
| `/li probe` | Starts recording. The same command stops it and prints a summary |
| `/li mark <note>` | Writes a note into the recording at this moment |
| `/li version` | Shows the version |

The recording is kept in the addon's saved variables and written to disk at `/reload` or logout. The
last three recordings are kept. Nothing is sent to other players except one short test message to
your own group (or to yourself) at start, stop and each mark.

## Author

Legacy of G A N G
