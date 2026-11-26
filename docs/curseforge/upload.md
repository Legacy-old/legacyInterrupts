# CurseForge upload: LegacyInterrupts 0.1.9

Everything the CurseForge forms ask for, in the order they ask.

## Project (first time only)

- **Name:** LegacyInterrupts
- **Game:** World of Warcraft, game version WoW Forever
- **Category:** PvP (main); also Combat, and Buffs & Debuffs if a third is wanted
- **Summary:** Shows when the enemy you target or focus has used their interrupt: an icon with a countdown and their name, gone when it is ready again. Counts interrupts that hit nothing too. Beta, English clients.
- **Avatar / icon:** `docs/curseforge/icon.png` (512 x 512, original art: a spell orb cut by a
  slash inside a cooldown ring; same family as LegacySummoner's)
- **Description:** choose Markdown as the format and paste the whole of
  `docs/curseforge/description.md`.
- **License:** MIT License

Shorter summary, if the form cuts the one above:
"Enemy interrupt tracker: an icon with a countdown when your target or focus uses Kick, Counterspell and the like."

## Screenshots

None taken yet. Worth having, each with its caption:

1. The bar in a fight: "Counterspell on cooldown: the countdown and the mage's name on the icon."
2. `/li test`: "Every tracked interrupt on the bar, as shown by /li test."
3. Options panel: "The options: size, columns, names, which interrupts to track."
4. Minimap button with its tooltip: "The minimap button says whether the addon is ready."

## File (each release)

- **File:** `dist/LegacyInterrupts-0.1.9.zip` (one `LegacyInterrupts/` folder; unzips into
  `Interface\AddOns`)
- **Display name:** LegacyInterrupts 0.1.9
- **Game version:** WoW Forever
- **Release type:** Beta. Counterspell (earlier version) and Kick (0.1.6) have been seen working in game;
  0.1.9 itself is untested in game.
- **Changelog:** paste the `## 0.1.9` entry from `CHANGELOG.md`.

## Before the first upload

- The description says "inspired by OmniBar" and uses none of its code. Leave it at that; do not
  call the addon "OmniBar for Forever".
- Test 0.1.9 in game first (`/li check`, then a duel with a Counterspell).
