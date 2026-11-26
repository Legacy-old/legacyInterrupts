# LegacyInterrupts

An interrupt tracker for WoW Forever: a bar that shows when enemy players and creatures have used
their interrupt and when it is ready again. Inspired by OmniBar.

**Status: 0.1.0 is a diagnostic build.** It has no bar yet. Forever hides the combat log and other
units' spells from addons, so this version only records what the client does report, to find out how
an interrupt can be seen.

## Commands

| Command | What it does |
|---|---|
| `/li probe` | Starts recording. The same command stops it and prints a summary |
| `/li mark <note>` | Writes a note into the recording at this moment |
| `/li version` | Shows the version |

The recording is kept in the addon's saved variables and written to disk at `/reload` or logout. The
last three recordings are kept. Nothing is sent to other players except one short test message to
your own group (or to yourself) at start, stop and each mark.

## Author

Legacy of G A N G
