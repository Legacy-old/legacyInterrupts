# LegacyInterrupts: task brief (2026-11-25)

A WoW Forever (interface 16001) addon in the spirit of OmniBar v34: bars of icons that show
other players' cooldowns, interrupts first. Decisions taken since are in `decisions.md`; nothing has been tested in game for this addon.

Evidence labels: **GAME** = recorded in-game observation in an existing repo or addon,
**SRC** = read in addon source, **DOC** = Blizzard API declaration, **UNKNOWN** = not established.

## 1. What OmniBar does (the reference)

Source: `D:\Games\World of Warcraft\_classic_era_\Interface\AddOns\OmniBar` (v34, Ace3).

- **Detection:** `COMBAT_LOG_EVENT_UNFILTERED` (`SPELL_CAST_SUCCESS`, `SPELL_AURA_APPLIED`: source
  GUID, name, flags, spell ID) plus `UNIT_SPELLCAST_SUCCEEDED` with a readable spell ID. Every
  cast by every player goes in one table keyed by caster name; bars filter at draw time.
- **Data:** `Cooldowns[spellID] = {class, duration, default, parent}`; rank IDs alias to a parent;
  `Resets` (Cold Snap, Preparation). Vanilla table: 59 spells; the six on by default are the
  interrupts: Kick 10 s, Pummel 10 s, Shield Bash 12 s, Counterspell 30 s, Earth Shock 5 s (Flame
  and Frost Shock share it), Feral Charge 15 s. Spell Lock 30 s and Silence 45 s are off by default.
- **Bars:** any number, each with its own spell selection and tracked unit (all enemies, player,
  target, focus, group, partyN, arenaN), 27 settings (size, columns, padding, alignment, grow
  direction, show unused, "as enemies appear", sort, max icons, names, glow, tooltips, swipe and
  unused alpha, target highlight, zone visibility for world / battleground / arena), lock, drag,
  test mode.
- **Options:** AceConfig tree (bars, per-bar settings / position / visibility / spells, custom
  spells, profiles), import/export string. Slash `/ob`. No sounds or announcements.

## 2. What the Forever client allows

The combat log is closed and other units' spell IDs are secret, so OmniBar's detection cannot be
ported. What is left:

| # | Signal | What it gives | Evidence |
|---|---|---|---|
| S1 | Own casts: `UNIT_SPELLCAST_SUCCEEDED("player")`, plain spell ID | Exact own cooldowns, timers started by addon code | GAME 2026-11-08 (absorb), SRC ForeverCast / ForeverAuras |
| S2 | `interruptedBy` GUID on `UNIT_SPELLCAST_INTERRUPTED` / `CHANNEL_STOP` | Who interrupted a cast. On your own cast, live names the interrupter. GUID to class gives which interrupt went on cooldown | GAME for own cast (ForeverCast `Trace.lua:109-115`); for party and nameplate units UNKNOWN (may be secret: then drawable, not usable as a key) |
| S3 | Enemy hard casts on target, focus, nameplates: secret spell ID fed to the two-status-bar comparison (your Enemy Cast Warn aura, `weak_aura\prototype\aura\init.lua:80-129`), or name and icon drawn straight from the secret ID | A picture of which watched spell is being cast. Lua never learns the match, so it cannot branch on it | GAME: Polymorph in a duel (v0.3.3); battlegrounds UNKNOWN |
| S4 | Addon messages between group members running the addon (each knows its own casts, S1) | Group cooldowns | GAME 2026-11-23 whispers in the open world; locked during battleground matches (SRC FojjiCore, GangWinrate); dungeons and raids UNKNOWN |
| S5 | `LOSS_OF_CONTROL_ADDED` on the player | Something locked me out; the count is plain, type and school are secret in combat | GAME 70707 (GangWinrate) |
| S6 | `COMBAT_LOG_MESSAGE` line colour, after rewriting the player's combat-log filter colours | "Some hostile interrupt happened", no source, no spell | SRC GangWinrate for own lines only; hostile lines UNKNOWN; changing the filter broke Blizzard's log until reload (GAME 70374) |
| S7 | Enemy roster and class: `C_PvP.GetScoreInfo` (name, class plain), `UnitClass` (secret on enemies in battlegrounds, paintable as a colour) | Placeholder icons per enemy class | DOC + SRC GangBGT, GAME 70245 |
| S8 | Plain `Cooldown:SetCooldown(start, duration)` on addon frames | Timers with fixed durations | SRC ForeverCast ships it; combat UNKNOWN but expected |

**Not possible, by any known route:**

- Seeing an enemy use an instant: Kick, Pummel, Shield Bash, Counterspell, Earth Shock, Spell
  Lock, PvP trinket, most of OmniBar's list. No event reaches addons (GAME: own duel test,
  `weak_aura\PORTING.md:89-91`; ForeverCast traces). Every interrupt in the game is an instant.
- Reading a group member's spell ID from their cast events (GAME, ForeverAuras
  `Prototypes.lua:2494`). Group tracking needs S4.
- Cooldown resets (Preparation, Cold Snap), charges, per-caster attribution for enemies.

**Consequence.** An enemy's interrupt is only ever learned when it lands on a cast we can see
(S2). A kick that hits nothing, or one used on a player we have no unit token for, stays
invisible. The addon would show "this rogue kicked 4 s ago, Kick is back in 6 s" after a
successful kick on me (and, if S2 turns out readable, on party members and visible nameplates).

## 3. Proposed shape (to be confirmed)

Working name **LegacyInterrupts**, folder and TOC `LegacyInterrupts`, SavedVariables
`LegacyInterruptsDB`, structure copied from `../summoner` (hexagonal layers, feature folders,
`Tools/dev.ps1`, ledger, 300-line limit, offline Lua 5.1 tests, `docs/forever-api.md`,
`docs/decisions.md`, `.claude` workflow and agents). No Ace3.

| Layer | Modules (first cut) |
|---|---|
| Domain | `Spells/Catalog.lua` (interrupts and other cooldowns: ids, ranks, class, duration), `Tracking/Cooldowns.lua` (who has what on cooldown until when), `Tracking/Interrupters.lua` (GUID and class to spell), `Bars/Layout.lua` (grid maths), `Bars/Sorting.lua`, `Settings/Settings.lua`, `Settings/Profiles.lua` |
| Adapters | `Casts/OwnCasts.lua` (S1), `Casts/Interrupted.lua` (S2), `Units/Identity.lua` (GUID to name and class), `Group/Comm.lua` (S4), `Zone/Zone.lua`, `Store/Store.lua` |
| Application | `Tracking/Track.lua` (events to cooldowns), `Tracking/GroupSync.lua`, `Bars/Bars.lua` (what each bar shows), `Diagnostics/Probe.lua` |
| Presentation | `Bars/Bar.lua`, `Icon.lua`, `Anchor.lua`, `Options/` (native Settings panel), `Commands/Commands.lua` (`/lint` or `/li`), test mode |

**Phase 0, before any feature:** a `/li probe` build that records, in a duel, a party and a
battleground: whether `interruptedBy` is plain for `player`, `partyN`, `nameplateN`, `target`;
whether `GetPlayerInfoByGUID` accepts it; whether any event at all arrives for an enemy instant;
`C_Secrets.GetSpellCastSecrecy` for every interrupt ID; plain `SetCooldown` in combat; addon
message results in a dungeon and in a battleground. The answers go to `docs/forever-api.md` and
decide which of S2, S4 and S6 the addon is built on.

## 4. Decisions and open questions

See [decisions.md](decisions.md). The owner's goal (D-03) is to know when an interrupt is used whether it
lands or not, for enemy players and creatures (D-04). No known signal does that for enemy players;
the probe (T-001) looks for one. Section 3's layer table is a first cut and will follow the probe results.
