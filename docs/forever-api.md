# WoW Forever client API notes

What we know about the client LegacyInterrupts targets, and where it came from. Nothing below was
observed by this addon yet. **GAME** = an in-game observation recorded in another repo or addon,
**SRC** = read in addon source, **DOC** = Blizzard API declaration, **UNKNOWN** = not established.
Add this addon's own observations at the bottom with the date, client build and what was done.

## What addons cannot see

| Fact | Evidence |
|---|---|
| The combat log is closed: `COMBAT_LOG_EVENT_UNFILTERED` has no payload and registering it raises "action blocked" | GAME 2026-11-07 (`../absorb/docs/decisions.md:34`, `forever-api.md:177`); SRC Plater, Spy, Details, ForeverAuras |
| Another unit's spell id is secret in cast events and `UnitCastingInfo`, in and out of combat, group members included | GAME (ForeverAuras `Prototypes.lua:2494-2498`); ForeverCast `Core.lua:1041` (comparing it errored on 70790) |
| Enemy players' instants send addons no spell event: 3 hard casts seen, 0 instants in a duel; Corruption, Arcane Shot, Shadow Word: Pain unseen in battlegrounds | GAME (`../weak_aura/PORTING.md:89-91`; ForeverCast `Trace.lua:4-9`, `142-148`). Kick, Pummel, Counterspell themselves: UNKNOWN (Q-01) |
| The player's loss of control type and school are secret in combat; the count is plain | GAME 70707 (GangWinrate `Fights.lua:1054`) |
| Addon messages are locked during a battleground match | SRC FojjiCore `Messages.lua:44`, GangWinrate `Comms.lua:4-11` |

## What addons can see or do

| Fact | Evidence |
|---|---|
| Own casts have a plain spell id | GAME 2026-11-08 (`../absorb/docs/forever-api.md:166`) |
| `UNIT_SPELLCAST_INTERRUPTED` and `UNIT_SPELLCAST_CHANNEL_STOP` carry `interruptedBy` (a GUID) as their 4th value; live names the interrupter of your own cast | DOC; GAME (ForeverCast `Trace.lua:109-115`). Other units: UNKNOWN (Q-02) |
| A secret spell id can be drawn: `C_Spell.GetSpellName` / `GetSpellTexture` accept it, and two status bars per id range show an icon only for a matching id. Lua never learns the match | GAME: Polymorph in a duel (`../weak_aura/prototype/README.md:9-13`, `aura/init.lua:80-129`) |
| Hard casts of hostile units arrive on `target`, `focus`, `nameplateN` | GAME (same) |
| `C_PvP.GetScoreInfo` gives enemy name and class plainly; `UnitClass` of enemies is secret in battlegrounds | DOC; GAME 70245 (GangBGT `Roster.lua`) |
| `Cooldown:SetCooldown(start, duration)` with plain numbers on addon frames | SRC ForeverCast `Icons.lua:259-261`; in combat UNKNOWN |
| `COMBAT_LOG_MESSAGE(text, r, g, b, order)`: the text is secret, the colour plain | SRC GangWinrate `LogSetup.lua`; for hostile lines UNKNOWN |
| Interface 16001 | GAME 2026-11-15, 1.60.1.70938 (`../LegacySettings/docs/forever-api.md:13`) |

## The probe (T-001)

`/li probe` records, per line: seconds since start, the event, its arguments (a secret one as
`<secret>`), then extra reads as `label=value` (`<missing>` = the function does not exist,
`<error>` = the client refused the call). It never registers `COMBAT_LOG_EVENT_UNFILTERED`.

| Line | Answers |
|---|---|
| `STATIC`, `ENUM`, `SPELL <id>` | Build, restriction state, the secrecy level of each interrupt id, its name on this client (Q-04) |
| `REFUSED` | Which candidate events the client does not know or will not register |
| `UNIT_SPELLCAST_*` on non-group units | Does anything arrive when an enemy uses an interrupt (Q-01, Q-03); is the id plain |
| `UNIT_SPELLCAST_INTERRUPTED`, `CHANNEL_STOP` with `by=`, `byClass=`, `byName=` | Q-02 |
| `UNIT_POWER_UPDATE` / `FREQUENT` on target and focus with `power=` | Is an enemy's energy, rage or mana readable, and does it drop by the interrupt's cost (Q-01) |
| `UNIT_COMBAT`, `COMBAT_TEXT_UPDATE`, `COMBAT_LOG_MESSAGE` | What a kick that hits me while I am not casting leaves behind |
| `LOSS_OF_CONTROL_*`, `UNIT_AURA` | What a landed interrupt leaves behind |
| `SEND`, `CHAT_MSG_ADDON` | Whether addon messages are accepted and delivered where the probe ran |

## APIs the bar uses (T-002)

Functions that may be missing are guarded. None confirmed in game for this addon yet.

| API | Used for | Fallback if missing | In-game confirmed |
|---|---|---|---|
| `CreateFrame("Cooldown", nil, icon, "CooldownFrameTemplate")`, `SetCooldown(start, duration)` with plain `GetTime` numbers, `Clear`, `SetDrawEdge` | Swipe and countdown on each icon | None | UNKNOWN, also in combat |
| `C_Spell.GetSpellTexture(id)` (else `GetSpellTexture`) | Icon picture, from each interrupt's first id | Question mark icon | UNKNOWN; wrong ids show as a question mark |
| `C_Timer.After` | Redraw when the next cooldown ends | Redraw on the next event or command | UNKNOWN |
| `IsInInstance()` second value (`pvp`, `arena`, else world) | Where the bar shows | Counts as world | UNKNOWN |
| `SetMovable`, `RegisterForDrag`, `StartMoving`, `StopMovingOrSizing`, `GetPoint(1)`, `SetClampedToScreen`, `EnableMouse` on a plain frame | Handle drag, position in `LegacyInterruptsDB.settings.position` | — | UNKNOWN |
| `SetColorTexture`, fonts `GameFontNormalSmall`, `GameFontHighlightSmall` | Handle and name text | — | UNKNOWN |
| `PLAYER_ENTERING_WORLD`, `ZONE_CHANGED_NEW_AREA` | Recheck where the bar shows | Event skipped | UNKNOWN |

In-game checks open: `/li test` shows eight icons with the right pictures and running countdowns,
each leaves when its time is up; the same in combat; `/li unlock` then dragging the handle moves the
bar and the place survives `/reload`; each setting changes the bar at once; `/li bg off` hides it in
a battleground.

## Observations

None yet.
