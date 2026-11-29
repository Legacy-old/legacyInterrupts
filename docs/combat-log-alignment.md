# Reading the combat log: what three addons share

LegacyInterrupts, LegacyECDC and LegacyIncomingCC recognise enemy casts on WoW Forever (interface
16001) from the game's own combat log lines, by how wide each line draws. **This file is the same
in all three repositories** (`docs/combat-log-alignment.md`); change it in all three at once. The
technique itself is explained in `legacyInterrupts/docs/combat-log-technique.md`. This file is the
contract: what has to be identical, what may differ, what has been seen in game, and how to find
out why an icon did not light.

Status words: **GAME** seen on the client, **SOURCE** read in Blizzard's UI source, **TEST** proven
by an offline test only, **ASSUMED** reasoned, **UNKNOWN** not yet looked at.

Written 2026-11-26; brought up to date the same day after the drill of the three addons (each
addon's `docs/drill-2026-11-26.md`). Client build of the game observations: 1.60.1.71139 where
recorded. On 2026-11-28 the fonts changed to the addons' own (section 4a).

## 1. The addons and their files

| | LegacyInterrupts | LegacyECDC | LegacyIncomingCC |
|---|---|---|---|
| Folder | `legacyInterrupts` | `legacyECDC` | `legacyIncommingCc` |
| Shows | interrupts of target and focus | cooldowns of the target | instants, items and defensives of up to 8 enemies |
| Filter | `Domain/Sealed/LogFilter.lua` | `Domain/Sealed/LogFilter.lua` | `Domain/Log/LogFilter.lua` |
| Filter setup | `Application/Sealed/LogSetup.lua` | `Application/Sealed/LogSetup.lua` | `Application/Log/LogSetup.lua` |
| Expected lines | `Domain/Sealed/Candidates.lua` | `Domain/Sealed/Candidates.lua` | `Domain/Log/Candidates.lua` |
| Client strings | `Adapters/Sealed/Client.lua` | `Adapters/Sealed/Client.lua` | `Adapters/Log/Client.lua` |
| Fonts, measuring | `Presentation/Sealed/WidthMatch.lua` | `Presentation/Sealed/WidthMatch.lua` | `Presentation/Warn/Probe.lua` |
| Lines in | `Application/Sealed/LogFeed.lua` | `Application/Sealed/LogFeed.lua` | `Application/Log/LogFeed.lua` |
| Who is expected | `Application/Bars/LaneWatch.lua` | `Application/Tracking/TargetWatch.lua` | `Application/Log/InstantWatch.lua` |
| Comparison | `Presentation/Sealed/Cell.lua` | `Domain/Sealed/Match.lua` (in Lua, its D-15) | `Presentation/Warn/Cell.lua` |
| Saved widths | `LaneWatch:Note` | `Application/Tracking/WidthLog.lua` | `Application/Log/WidthLog.lua` |

## 2. What must be identical

A change to any row is a change in all three addons, released together.

| What | Value | Why |
|---|---|---|
| Filter name | `Interrupts` | The game uses one picked filter; all three use this one |
| Filter version | `4`, written into the filter as `legacyInterruptsVersion` | LegacyInterrupts and LegacyECDC rebuild a filter whose mark is not exactly theirs |
| Filter text settings | the 34 in `LogFilter.SETTINGS` | They decide how the game words and cuts a line; the copies are built for these |
| Events and colours | `SPELL_CAST_SUCCESS` 255 128 0 ("cast"), `SPELL_INTERRUPT` 255 0 255, `SPELL_MISSED` and its ten `SPELL_MISSED_<TYPE>` 255 255 0 | The colour is how Lua knows a line is a finished cast |
| Filter entries | 1: the events, sources hostile players and hostile units. 2: the same events, destination mine | Only entry 1's event list counts; entry 2 must exist |
| Kind of a line | colour within 1/255 per channel (`LogFilter.KindOf`) | Colours arrive rounded |
| Fonts | The addons' own: `Fonts\LegacyWidth1.ttf` to `LegacyWidth4.ttf` in each addon's folder, the same four files byte for byte, at size 20, no flags; word wrap off. The game's (`GameFontHighlightSmall`; `Fonts\ARIALN.TTF`, `MORPHEUS.TTF`, `SKURRI.TTF` at size 20) only while the own ones have not loaded (section 4a) | A width only means something in the font it was measured in. LegacyECDC also sends widths to group members |
| The font files | Built by `Tools/make_fonts.py` (the same script in all three; `SEED` 16001, widths 250 to 2250 thousandths of the size). Never edited by hand; a change is a new set for all three and a new `Protocol.VERSION` in LegacyECDC | Two copies that differ measure differently |
| The load check | The `OWN` table (per font: ten of a `wide` letter measure `ratio` times ten of a `narrow` one), `RATIO_REACH = 0.3`, `Probe:Try`, and trying again once a second, thirty times | A font string whose file was not taken keeps another font and would measure something else |
| Tolerance | `Candidates.TOLERANCE = 0.25` | Covers rounding only; wider lets other spells in |
| Bar span | `SPAN = 0.02` | How sharp a comparison cell's edge is |
| Client strings | the eight in `LOG_STRINGS` (section 3) | The copy is built from them |
| The construction | `run`, `fill`, `faithful` in `Candidates.lua`, and the fallback cut | The copy must be cut into the runs the game draws |
| Lua never compares a line's width | a rule of LegacyInterrupts and LegacyIncomingCC. LegacyECDC compares in Lua since 2026-11-26 (owner's decision, its D-15) and stays private | See the technique document, section 6 |

On 2026-11-26 all of these were compared as text across the three repositories and are the same.
To check again, compare these pieces of the files in section 1: in `Candidates.lua` from
`local function run` to the end of `faithful`; in the client `LOG_STRINGS` and `LogStrings`; in
`LogFilter.lua` everything from `NAME` down (the code is the same in all three, comments apart); in
the measuring file `FONTS`, `SPAN` and `Probe`.

## 3. How an expected line is built, and why

**The rule: build the copy the way the game builds the line, from the client's own format
strings.** Do not cut it into coloured parts by hand.

The game draws a line as runs (a run ends where a colour code or link starts) and rounds each run
to whole screen pixels. Two texts with the same words but different cuts differ by a pixel or two,
by an amount that depends on the letters and the font.

Blizzard's public Classic source (`Blizzard_CombatLog.lua`, `CombatLog_OnEvent`) builds a line as
`format(TEXT_MODE_A_STRING_2, source, spell, action, dest, ...)`, then collapses runs of spaces,
removes a space before a full stop or comma, and strips those from the start. SOURCE. The copy does
the same (`faithful`):

| Part | Client string | What goes in under our filter's settings |
|---|---|---|
| line | `TEXT_MODE_A_STRING_2` | source, spell, action, destination; the other places empty |
| source | `TEXT_MODE_A_STRING_SOURCE_UNIT` | no icon, a link, the name in braces |
| destination | `TEXT_MODE_A_STRING_DEST_UNIT` | the same; empty when the line has none |
| a name in braces | `TEXT_MODE_A_STRING_BRACE_UNIT` | coloured brace, coloured name, coloured brace |
| spell | `TEXT_MODE_A_STRING_SPELL` | a link, the name coloured, no braces |
| action | `TEXT_MODE_A_STRING_ACTION` | a link, the word **not** coloured |
| the word | `ACTION_SPELL_CAST_SUCCESS` | "cast" on an English client |
| the player | `UNIT_YOU_DEST` | "You" on an English client |

Links draw nothing and the colour does not change a width; only where the runs end does. The
addon reads the strings through its client port (`Client:LogStrings`), which gives nothing unless
all eight are plain, non-empty text. Then the old cut is used instead (every part its own run and
one extra space before the full stop), with English words.

What was measured, all on 2026-11-26:

| Observation | Status |
|---|---|
| A plain copy of "[Apolo Wiz] cast Counterspell [You]." is 2.7 to 3 units narrower than the real line | GAME, LegacyInterrupts, default font |
| The old cut with the extra space: 183.22 against the real 183.2188, default font | GAME, LegacyInterrupts |
| The old cut against real lines in all four fonts (Blink, Frost Nova, Cone of Cold with no destination, Counterspell [You]): real minus ours 0.000 / +1.333 / +0.666 / -0.666; Arcane Power 0.000 / +0.666 / +0.666 / -0.666 | GAME, LegacyECDC 0.1.4 `widthLog` and LegacyInterrupts' `widthLog` |
| 0.666 is one screen pixel at that UI scale; the amount depends on the spell | inferred from the numbers |
| With copies built from the client strings and all four fonts matched, icons light with countdowns in a duel (four lit) | GAME, LegacyECDC 0.1.5, screenshot |
| So Forever has the eight strings and builds cast lines from them | follows from the line above |
| The eight strings as saved by LegacyECDC and LegacyIncomingCC: `TEXT_MODE_A_STRING_2` is `"%1$s %3$s %2$s %4$s %5$s. %6$s"`, so a copy ends in a full stop and one space | GAME, read from both saved `widthLog.strings` |
| 30 real cast lines measured by LegacyECDC and by LegacyIncomingCC in the same session: the same plain widths in all four fonts, line for line | GAME, both saved `widthLog.lines`. No enemy player was expected then, so no copy was compared |
| Which form each lit line had ("[You]" or no destination) | UNKNOWN, not recorded |

So the "one extra space" was not a space the game writes. It was rounding that came out right in
one font. With a tolerance of 0.25 and four fonts the old cut can light nothing.

## 4. How a real line is measured and fed

The same in all three: `COMBAT_LOG_MESSAGE(text, r, g, b, order)`; `order == 1` (history replayed)
is skipped; the colour gives the kind; for each font a hidden font string takes the text and
`GetStringWidth()` is handed on unread, to status bars (`SetValue`); LegacyECDC alone compares the
plain numbers in Lua instead (`Match.lua`, section 6). Each addon keeps two font
strings per font, one for the client's lines and one for its own copies, under one invisible
holder on `UIParent`.

## 4a. The addons' own fonts (since 2026-11-28)

The font strings that measure are never seen, so only how wide each character is matters. The four
files give every character a width drawn at random, separately in each font. Two different lines
are then far less often equally wide in all four, and a player who replaced the game's font files
changes nothing. The widths are random on purpose: not chosen so that a width spells out the
letters. An addon still only asks whether a line is as wide as one it expects.

| Observation (all 2026-11-28, LegacyECDC, build not recorded) | Status |
|---|---|
| A TrueType file in the addon's folder loads with `SetFont("Interface\AddOns\<addon>\Fonts\Name.ttf", 20, "")`; `GetFont()` then names that path | GAME |
| Not always at the first asking: at the load the font string sometimes keeps its old font. Set again once a second it was taken at the first to third try | GAME, four sessions |
| A file added while the game runs is not found after a `/reload`: the game must be restarted | GAME |
| A letter's width is its width in pixels rounded up, times the pixel (0.6662 units at the scale measured); a width measured at the load is in other units than one measured seconds later | GAME, inferred from saved widths, fits to 0.003 |
| A creature's real cast line ("[Moontouched Owlbeast] cast Moonfire [You].") and its copy: 962.065 / 1023.360 / 883.448 / 1132.625 both | GAME |
| Spell names as wide as one of LegacyECDC's 207 tracked names, in 1, 2, 3, 4 fonts: 10,269 / 34 / 1 / 1, against 45,405 / 3,192 / 105 / 3 in the game's fonts the same day | GAME, `/ecdc audit` |
| The one left (Exorcism = Exorcist) cannot be equal by the font files | UNKNOWN why |
| An enemy player's line, the form without a destination, a battleground | UNKNOWN in these fonts |
| The nested comparison cells of LegacyInterrupts and LegacyIncomingCC with these fonts and widths (lines are now about 600 to 1,600 units wide) | UNKNOWN: only LegacyECDC, which compares in Lua, was seen |
| Widths on two clients at different UI scales | UNKNOWN; they depend on the pixel |

Rules that follow, the same in all three:

- An addon starts in the game's fonts and takes its own when all four pass the load check. Until
  then, and for good after thirty tries, it measures in the game's fonts as before and says so.
- When the fonts are taken late, everything measured before is dropped or measured again. A width
  in one set is never compared with a width or a range in the other.
- After installing or updating, the player restarts the game.
- What drives the tries differs: LegacyECDC and LegacyInterrupts try from their bar's tick
  (LegacyInterrupts only while its bar is drawn), LegacyIncomingCC from a chain of timers.

## 5. Installed together

One filter serves all three. The saved filter table is edited only at logout (a `/reload` counts).

| Moment | What each addon does | Result with all three |
|---|---|---|
| First login, no filter | each asks for one reload | three prompts; one reload is enough, all three write at that logout |
| That logout | each builds the filter anew and picks it (a filter marked newer is only picked) | one `Interrupts` filter, picked; whoever writes last, the content is the same |
| Every later logout | each rebuilds only a filter it finds not sound | nothing is rebuilt |
| Login before the game's filter table is loaded | each waits and looks again at the next entering-world (`LogSetup:AtLogin` marks itself greeted only once the table is there) | set up as soon as the table exists. TEST |
| Login with the filter **changed and not picked** | each asks for the reload and marks the filter to be picked (`pending = "on"`) | one reload rebuilds it and picks it. TEST |
| Login with a **changed copy** of the filter picked (a second filter named `Interrupts` whose settings, events or colours are not ours) | each reports it: `LogSetup:Health()` is `"copy"`, the `log` command and the tooltips say so. Nobody asks, nobody repairs (`LogFilter.ChangedCopy`) | the copy is the player's; `fix` picks the original again. A copy that is as we build it counts as picked, with or without the version mark. TEST |
| `/li log off`, `/ecdc log off`, `/licc log off` | stops that addon's own setup; **the filter stays while one of the other two is loaded** (`LogSetup:Sharer`) | no addon takes the filter from another. TEST |
| Login with the filter installed but **another one picked** (the player clicked it in the Combat Log tab) | each marks the filter to be picked again at the next logout (`pending = "on"`); only the first loaded of the three by name (`LogSetup:Leads`: LegacyECDC, then LegacyIncomingCC, then LegacyInterrupts) offers the reload | one dialog; at the reload the filter is picked again and built anew where it is, with the same content; nothing is added. TEST |
| `/li fix`, `/ecdc fix`, `/licc fix`, and LegacyInterrupts' Fix button under its warning (`LogSetup:Fix`) | marks the filter to be picked, ends that addon's `log off`, reloads | picked again after the reload. Nothing is applied during the session. TEST |
| Lines switched off by the game (its Combat Log tab hides) | each calls `C_CombatLog.SetFilteredEventsEnabled(true)` at entering world, entering combat and target change, while it wants lines | none switches them off |

**The pick is the one thing all three depend on.** The game uses one picked filter; with another
one picked none of the three gets a line, whatever else is right (a tester's report, 2026-11-26:
LegacyInterrupts warned on screen, the other two only in chat). Three filters would not help: only
one could be picked. So the rule is one filter and one way of getting it picked again:

- never during a session (`C_CombatLog.ApplyFilterSettings` from an addon breaks the game's log
  until a reload); only by marking it and reloading;
- "picked" means the picked filter carries the name `Interrupts` (`LogFilter.IsCurrent`, shared
  code), so a copy of it made in the game's chat settings counts too;
- an addon the player switched off with `log off` neither asks nor re-picks; if that one is the
  first by name, the others still re-pick at logout but no dialog is shown;
- an older build of one of the three beside newer ones only says so in chat; the newer ones repair.

`Tools/three_addons_test.lua` in LegacyInterrupts runs the three addons' own `LogFilter.lua` and
`LogSetup.lua` against one saved table: fresh install, later sessions (the table stays byte for byte
the same), another filter picked, the fix from each addon, every subset of the three, `log off`,
a picked copy, a picked copy that was changed. It is part of `dev.ps1 check` in all three (skipped
when the three repositories are not side by side), so it runs after any change to those files.

"Sound" is one rule, the same code in all three (`LogFilter.Sound`, since 2026-11-26):

| An installed filter | Is |
|---|---|
| not there | sound: nothing to repair |
| marked with a version newer than the addon's own | sound, whatever it holds. A newer addon built it; it is never rebuilt, and installing only picks it |
| marked with exactly the addon's version, all 34 settings right, every event of `KINDS` on and coloured as its kind | sound |
| anything else: older or unmarked, a setting changed, an event off, a colour changed or gone | not sound: rebuilt at the next logout, and the addon asks for the reload |

With all three at 4 nobody rebuilds. **Raise the version in all three in one release**: an addon
left behind keeps expecting the old lines. It no longer fights over the filter, because it leaves a
newer one alone.

What changed on 2026-11-26, checked by running the old and the new code side by side over a fresh
filter, the owner's real saved filter table and 24 ways of spoiling each (250 cases per addon):

| Addon | Answers differently only when | Before | Now |
|---|---|---|---|
| LegacyInterrupts, LegacyECDC | the mark is newer than 4 | rebuilt down to 4 | left alone |
| LegacyInterrupts, LegacyECDC | an event's colour was changed or is gone | not noticed, so the lines were no longer read as casts | rebuilt |
| LegacyIncomingCC | the mark is older than 4, missing or not a number | not looked at | rebuilt |
| LegacyIncomingCC | the interrupt or missed event is off or miscoloured | not looked at (it uses casts only, the other two need them) | rebuilt |
| LegacyIncomingCC | `/licc log on` over a filter that is already sound | left as it was | built anew with the same content, as the other two always did |

In every other case, and for the real saved filter as it is, old and new give the same answers and
leave the same table. Not part of the rule: the ten `SPELL_MISSED_<TYPE>` colours, the unit flags
of the two entries, the tooltip. Installing (`log on`) writes those anew.

LegacyIncomingCC needs nothing the filter lacks: it uses cast lines only.

## 6. Where the addons differ, and may

| | LegacyInterrupts | LegacyECDC | LegacyIncomingCC |
|---|---|---|---|
| Whose lines are expected | target and focus when players, not the player and not plainly friendly; a pet's interrupt under the pet's name | every enemy player once targeted (not friendly, class known), up to 40, the bar shows the target's; a pet's spell under the pet's name once the pet was seen | target, focus, nameplates: players, hostile unless friendly ones are wanted; 4 by default, 8 at most |
| Forms of a line | "[You]" and no destination | "[You]" and no destination | "[You]" and no destination; a party member's name for single-target class instants; for a defensive no destination or the caster's own name |
| Names of a spell | every name the client has for its ids | one name per catalog entry | every name the client has for its ids |
| A unit's name | `GetUnitName(unit, true)` | `GetUnitName(unit, true)`, guarded | `GetUnitName(unit, true)`, guarded, since 0.1.3; `UnitName` joined as "Name-Realm" only without it. Before, a two-word name was expected as "Grymm-Galecutter", which the log never writes (GAME, 2026-11-28: the game and LegacyInterrupts name that target "Grymm Galecutter") |
| Fonts matched | all loaded when the client strings are there; the first only with the fallback cut | all loaded | all loaded |
| Who an icon may be for | the caster expected | only a spell the enemy's race and class can have (its D-23) | the caster expected |
| Comparison | nested cells (`Cell.Chain`) | in Lua, plain numbers only (`Match.Find`) | nested cells (`Cell.Chain`) |
| Lines measured | every line, any kind | cast lines | cast lines |
| A cast line close to a cast event (a hard cast) | kept for the lanes; left out of the text feed and the prototype window, within 0.5 s | kept | kept |
| How long a lit icon survives further cast lines | six lines (the lane's ring) | until its cooldown ends (Lua knows the match) | five lines (the instant places), two seconds at most |

Until 2026-11-26 they also differed where they must not: LegacyInterrupts and LegacyIncomingCC
built their copies with the old cut, the filter's tooltip had three wordings, a filter was
judged sound by two different rules, and only LegacyIncomingCC kept the filter for another addon
(and only for LegacyInterrupts).

## 7. What is verified in game, and what is not

Verified: **LegacyECDC's cast lines light with the construction of section 3** (0.1.5, one duel
with a mage, 2026-11-26). Nothing else in this file has been seen on the client since the change.

Since 2026-11-28: the own fonts are in all three (LegacyECDC 0.2.6, LegacyInterrupts 0.1.11,
LegacyIncomingCC 0.1.3). Seen in game, as far as section 4a says: in LegacyECDC only.

Still to test, in this order:

| Addon | Test | Shows |
|---|---|---|
| LegacyInterrupts | target a mage, `/li check` | the nested cells light with four fonts at all. Never seen: its lane was only seen lit with one font |
| LegacyInterrupts | duel, enemy uses its interrupt on you and on nothing; `/reload`; read `widthLog` | the copy in both forms; a pet's line (Spell Lock) needs a warlock |
| LegacyIncomingCC | target an enemy player, `/licc test instant` | its nested cells light with four fonts (its Q-01) |
| LegacyIncomingCC | duel with a watched instant or item used on you; `/reload`; read `widthLog` | the copy; never compared with a real line before |
| LegacyIncomingCC | the same with a party member as the destination, and an enemy's defensive | the forms only this addon expects; the defensive forms are ASSUMED |
| all three together | install all, log in, one reload, `/li log`, `/ecdc log`, `/licc status`; then `/licc log off` and a reload | one filter, picked, kept |
| LegacyInterrupts, LegacyIncomingCC | the same two tests after the change to the own fonts; the status command says which fonts are in use | the cells with the own fonts and their wider lines |
| any | an enemy with a raid target marker | UNKNOWN: with `unitIcons` on, the game may put the marker's icon before the name, which the copy leaves out |
| any | a non-English client | the copy uses the client's words; never run |

## 8. Finding out why an icon did not light

Each addon saves this session's last 30 enemy cast lines as the client measured them, next to its
own copies (LegacyInterrupts only after `/li notes on`, since 0.1.8). Nothing in the addons reads these back. After the fight type `/reload`, then open
`WTF\Account\<account>\SavedVariables\<Addon>.lua`.

| | Where | A real line | Our copies |
|---|---|---|---|
| LegacyInterrupts | `LegacyInterruptsDB.widthLog` | `[n] = { at, widths = { four }, ours = { ... } }`, newest first; `sealed = true` when the client hid the widths | each note's `ours`: "w1 / w2 / w3 / w4  text" |
| LegacyECDC | `LegacyECDCDB.widthLog` | `lines[n] = { at, widths, target }`, oldest first | `ours`, `enemy` |
| LegacyIncomingCC | `LegacyIncomingCCDB.widthLog` | `lines[n] = { at, widths }` or `{ at, sealed = true }`, oldest first | `ours` |

All three also save `strings` (the eight client strings as read, or `"none"`) and `sample` (copies
with their markup, as they were measured).

Reading it:

1. `strings == "none"`: the client did not give the strings, the fallback cut is in use, and only
   the first font can agree. Find out which string is missing.
2. No real lines at all: the filter is not picked or lines are off (`/li log`, `/ecdc log`,
   `/licc status`).
3. Lines with `sealed`: the client hides the widths. Nothing can be diagnosed, and that is the finding.
4. Find the real line of the cast you saw, by its time (`at`) and its order. Find the copy with
   the same words in `ours`. Subtract, font by font.
5. All four within 0.25: the copy is right; look at the cells (`/li check`, `/licc test instant`) and at
   who was expected at that moment.
6. The first font equal and the others off by steps of one pixel (0.666 at the scale measured):
   the cut into runs is not the game's. Compare `sample` with the table in section 3.
7. All four off by about one space or one word: the wording differs (another form of the line, a
   filter setting changed by hand, another spell name for that id).

Write what you find into the addon's `docs/forever-api.md` with the date and the build.

## 9. Proposed, not done

| Proposal | Why not done now |
|---|---|
| LegacyECDC: match the first font only when the client strings are missing, as LegacyInterrupts now does | Its bar code is being worked on elsewhere |
| One layout of `widthLog` in all three | LegacyInterrupts' differs for no reason; changing it only moves fields |
| `unitIcons = false` in the filter, if a raid target marker turns out to widen a line | A filter change: version 5 in all three |
| LegacyECDC: every name the client has for a spell's ids, as the other two | Its catalog is by name; a separate task |
