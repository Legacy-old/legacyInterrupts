# Decisions

Product decisions with who made them and when, and the questions still open. Client API facts go in
[forever-api.md](forever-api.md).

## Decisions

| ID | Decision | By / date |
|---|---|---|
| D-01 | Target WoW Forever, interface 16001. A version of OmniBar in concept; no Ace3. Structure, tooling and workflow copied in full from `../summoner` (layers, `dev.ps1`, ledger, agents, skills, 300-line limit). | Owner, 2026-11-25 |
| D-02 | Name `LegacyInterrupts`, slash `/li`, SavedVariables `LegacyInterruptsDB`. | Owner, 2026-11-25 |
| D-03 | The addon must know when an interrupt is **used**, whether it lands or not. Seeing only interrupts that land does not meet the goal. | Owner, 2026-11-25 |
| D-04 | Whose interrupts: enemy players and enemy creatures. Not the player's own, not group members'. | Owner, 2026-11-25 |
| D-05 | Catalog: interrupts only (Kick, Pummel, Shield Bash, Counterspell, Earth Shock, Feral Charge, Spell Lock, Silence). | Owner, 2026-11-25 |
| D-06 | First version of the bar: one bar with core settings (size, columns, padding, grow direction, names, show unused, lock, test mode, zone visibility). More bars later. | Owner, 2026-11-25 |
| D-08 | Several players' same interrupt each get an icon; the name shows on an icon only when that interrupt is on the bar more than once (`names auto`, the default), or always, or never. | Owner, 2026-11-26 |
| D-09 | A full options panel in the game's Settings window; UI implemented directly, no mock-up. Each interrupt can be left off the bar. | Owner, 2026-11-26 |
| D-10 | The owner chooses whose interrupts get on the bar: players, creatures, or both (default both). Numbers in the options are sliders with a box to type the value. | Owner, 2026-11-26 |
| D-11 | Prototype the Enemy Cast Warn principle for interrupts (`/li proto`): on a watched unit's finished cast, feed the sealed spell id to comparison cells and start every interrupt's timer; the client shows the matching one. A prototype to learn from, not the tracker: it only helps where a cast event arrives at all. | Owner, 2026-11-26 |
| D-12 | Prepare the combat log route next to the cast-event route, as augmentation or fallback: the prototype window also shows each `COMBAT_LOG_MESSAGE` line (text drawn by the client, colour and age known to Lua). The addon keeps the game's log lines coming while the window is open and never changes the combat log filter; the owner picks the filter in the game's Combat Log tab. | Owner, 2026-11-26 |
| D-13 | For testing the combat log route the addon may add its own filter, "Interrupts", to Blizzard's saved combat log filters and pick it: enemy players and creatures as source, spell cast start / success / interrupt / missed, coloured by event. Only on `/li log on`, written at the next logout or /reload, removed by `/li log off`. The owner's own filters are never changed. While it is picked, GangWinrate's fight recordings cannot read their own colours. | Owner, 2026-11-26 |
| D-14 | The feed shows enemy instants only: cast-start lines are no longer in our filter (version 2, rebuilt by itself at logout), lines replayed from history are skipped, and a cast line with a cast event within 0.5 s is left out. | Owner asked for less noise, 2026-11-26 |
| D-15 | First working version: a text feed under the bar. Each enemy instant from the combat log is a row with its age and the line as the client draws it (caster and spell are in that text; the addon cannot read them). No icons, no countdown, and instants that are not interrupts are listed too. On by default (`/li feed`), 5 rows (`/li feedrows`), 30 seconds (`/li feedtime`). Needs `/li log on`. An icon version is a later experiment. | Owner, 2026-11-26 |
| D-07 | Probe first, as one in-game command (`/li probe`), no pasted scripts. The repo is junctioned into the Forever AddOns folder so results are read from the SavedVariables file. | Owner, 2026-11-25 |

## Open questions

| ID | Question | Status |
|---|---|---|
| Q-01 | Is there any signal for an enemy interrupt that hits nothing (D-03)? Candidates: a cast event for Kick specifically, an energy / rage / mana drop on the target, the damage it does to me, a combat log line. | Partly answered 2026-11-26 (one Counterspell, see forever-api.md): no cast event; enemy power is secret, so no cost; the timing of the target's power updates is plain; an aura appeared on the caster. Documentation read the same day (research-2026-11-26.md): no documented signal names an enemy's instant; the aura on the caster marks the talent silence only. Still open: whether the combat log has a line for enemy instants (Q-07), melee interrupts |
| Q-02 | Is `interruptedBy` readable (not secret) on my own interrupted cast, on a party member's, on a nameplate unit's? | UNKNOWN: T-001 probe |
| Q-03 | Do creatures' interrupts reach addons as cast events with a readable spell id? | UNKNOWN: T-001 probe |
| Q-04 | Forever's own spell ids for the interrupts (new ranks beyond the vanilla ids). | UNKNOWN: probe lists names per id; `../weak_aura/tools/build_spells.py` can list ids by name |
| Q-05 | If Q-01 finds only a heuristic (for example a 25 energy drop), is a tracker that is sometimes wrong acceptable? | Ask the owner with the probe results |
| Q-07 | Does the combat log have a line for an enemy player's instant (Kick used on nothing)? With which filter picked? Is the line's colour plain? | YES for Counterspell used on the player, with a plain colour (screenshot 2026-11-26, forever-api.md). Open: an interrupt aimed at someone else, melee interrupts, battlegrounds, why one line came twice |
| Q-08 | If Q-07 is yes: may the addon give hostile spell casts their own line colour (written to `Blizzard_CombatLog_Filters` at logout, as GangWinrate does for its own lines) so Lua can tell them from other lines? It changes the owner's combat log look and must not fight GangWinrate's setup. | Ask the owner with the results |
| Q-06 | UI mock-up before the bar is built, and the test route (Witchcraft in game or UIForever). | Ask when the bar task starts |
