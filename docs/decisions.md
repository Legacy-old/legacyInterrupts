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
| D-07 | Probe first, as one in-game command (`/li probe`), no pasted scripts. The repo is junctioned into the Forever AddOns folder so results are read from the SavedVariables file. | Owner, 2026-11-25 |

## Open questions

| ID | Question | Status |
|---|---|---|
| Q-01 | Is there any signal for an enemy interrupt that hits nothing (D-03)? Candidates: a cast event for Kick specifically, an energy / rage / mana drop on the target, the damage it does to me, a combat log line. | UNKNOWN: T-001 probe, needs a duel |
| Q-02 | Is `interruptedBy` readable (not secret) on my own interrupted cast, on a party member's, on a nameplate unit's? | UNKNOWN: T-001 probe |
| Q-03 | Do creatures' interrupts reach addons as cast events with a readable spell id? | UNKNOWN: T-001 probe |
| Q-04 | Forever's own spell ids for the interrupts (new ranks beyond the vanilla ids). | UNKNOWN: probe lists names per id; `../weak_aura/tools/build_spells.py` can list ids by name |
| Q-05 | If Q-01 finds only a heuristic (for example a 25 energy drop), is a tracker that is sometimes wrong acceptable? | Ask the owner with the probe results |
| Q-06 | UI mock-up before the bar is built, and the test route (Witchcraft in game or UIForever). | Ask when the bar task starts |
