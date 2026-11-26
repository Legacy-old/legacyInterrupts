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
| `Settings.RegisterCanvasLayoutCategory`, `RegisterAddOnCategory`, `OpenToCategory(category:GetID())` | Options panel under Options > AddOns | Standalone movable window | UNKNOWN here; the same code ships in LegacySummoner 1.0.0 |
| `UICheckButtonTemplate`, `InputBoxTemplate`, `UIPanelButtonTemplate`, `UIPanelCloseButton` | Panel controls | None | UNKNOWN here; as in LegacySummoner |
| `CreateFrame("DropdownButton", …, "WowStyle1DropdownTemplate")`, `SetupMenu`, `CreateRadio`, `GenerateMenu` | The names choice | A button that moves to the next choice | UNKNOWN here; as in LegacySummoner |
| `C_Spell.GetSpellName(id)` (else `GetSpellInfo`) | Interrupt names in the panel | English name from the catalog | UNKNOWN |
| Font `GameFontRedSmall` | The panel's error line | — | UNKNOWN |

In-game checks open: `/li test` shows eight icons with the right pictures and running countdowns,
each leaves when its time is up; the same in combat; `/li unlock` then dragging the handle moves the
bar and the place survives `/reload`; each setting changes the bar at once; `/li bg off` hides it in
a battleground. `/li test 2` shows two icons per interrupt, each with its name. `/li` opens the
panel; each control changes the bar at once; unticking an interrupt removes it from the bar; the
panel fits its page (560 by 560) and works with a controller.

## The text feed (D-15)

Rows are `FontString`s on a frame parented to the bar''s handle; the line goes to `SetText` as it
came (sealed). `C_CombatLog.SetFilteredEventsEnabled(true)` is called again at
`PLAYER_ENTERING_WORLD`, `PLAYER_REGEN_DISABLED` and `PLAYER_TARGET_CHANGED` while the feed is on,
because Blizzard''s Combat Log tab turns the lines off when it hides. In-game checks open: `/li
test` shows three rows under the handle; in a duel each enemy instant adds a row and hard casts do
not; rows count up and leave after 30 s; the feed still works after opening and leaving the Combat
Log tab; no "action blocked" from calling `SetFilteredEventsEnabled` in combat.

## The width match experiment (D-16)

In the prototype window each combat log line has a 24 px square at its right end with 32 cells
(`Sealed/WidthMatch.lua`). The line goes to a hidden `FontString` with `SetText`; `GetStringWidth()`
of it is handed to the cells' `StatusBar:SetValue` without being looked at. A second font string of
the same font measures our candidate lines. The grey line under each log line says what the client
answered: `width sealed`, `width plain` or `width refused`.

| Question | How to see it | Answer |
|---|---|---|
| Does the client give a width for sealed text? | The words after `width` under a line | UNKNOWN |
| Does the right icon show? | Target the opponent, open `/li proto`, they use their interrupt: its icon with a timer in the square | UNKNOWN |
| Does a different instant leave the square empty? | Frost Nova, Fire Blast and the like | UNKNOWN |
| How many candidates are equally wide? | The note at the bottom: "n candidates, m alike" | UNKNOWN (font dependent) |

## The sealed id prototype (D-11)

`/li proto` shows the last six finished casts (`UNIT_SPELLCAST_SUCCEEDED`) of target, focus and
nameplate units that are not known to be friendly. Per cast: the left square and the name are drawn
by the client from the id (`C_Spell.GetSpellTexture`, `GetSpellName`, which accept a secret); the
right square holds 13 cells (one per run of interrupt ids), each two `StatusBar`s fed the id with
`SetValue` and two `SetClipsChildren` frames, with the interrupt's icon and a `Cooldown` started with
plain numbers inside. Mechanism from `../weak_aura/prototype/aura/init.lua:80-129`.

| Question | How to see it | Answer |
|---|---|---|
| Do the cells work on this client at all? | `/li proto test`: each press shows the next interrupt's icon in the right square | YES for plain ids (GAME 2026-11-26) |
| Is a cooldown swipe and its number clipped with the icon? | Same: exactly one icon and one timer in the right square, nothing in it for a non-interrupt | YES: one icon, one swipe, one number per row (GAME 2026-11-26); the empty case not yet seen |
| Do a creature's casts arrive, sealed? | Target a casting mob: rows appear with the spell's icon and name, "id sealed" | UNKNOWN |
| Is a creature's interrupt recognised? | A mob that uses Pummel, Kick, Shield Bash or Counterspell: the right square lights with a timer | UNKNOWN |
| Does a player's instant arrive? | Target a player (a friend works) who uses any instant: a row appears or not | UNKNOWN (Q-01) |
| Is a player's interrupt recognised? | That player uses an interrupt, on a cast and on nothing | UNKNOWN (Q-01) |

### Combat log lines in the prototype (D-12)

`COMBAT_LOG_MESSAGE(text, r, g, b, order)`: the text is sealed and goes straight to `SetText`; the
colour is kept as 0..255 per channel when plain. Lines come only while the game's filtered events
are on (`C_CombatLog.AreFilteredEventsEnabled`, `SetFilteredEventsEnabled`; Blizzard's combat log
turns them on and off with its window), and only those the filter picked in Blizzard's combat log
lets through. Lua can tell a line's kind from its colour only when that filter colours lines by
event (`settings.lineColorPriority = 3`, `colors.eventColoring`), which no Blizzard menu offers; it
can only be written to the saved table `Blizzard_CombatLog_Filters` at logout. `ApplyFilterSettings`
from an addon broke Blizzard's log until a reload on 70374. All SRC: GangWinrate `LogSetup.lua`.

| Question | How to see it | Answer |
|---|---|---|
| Do lines arrive and draw? | Open `/li proto`, hit a mob: lines appear in the lower half | UNKNOWN |
| Is the colour plain? | The grey line under each says `rgb …` or `colour sealed` | UNKNOWN |
| Is there a line for an enemy player's instant? | Pick "Everything" in the Combat Log tab, have a player use instants near you | UNKNOWN (Q-07) |
| And for an interrupt that hits nothing? | Same, with Kick / Counterspell on a non-casting target | UNKNOWN (Q-07) |

## Observations

- 2026-11-26, owner, screenshot of `/li test 2` (client build not recorded): 16 icons in two rows of
  eight above the handle, each with the right spell picture, a running countdown number and swipe.
  Confirms on this client: `CooldownFrameTemplate` with plain `SetCooldown(GetTime(), duration)`,
  `C_Spell.GetSpellTexture` for the first id of all eight interrupts, the handle, grow up. The names
  were drawn under the swipe and hard to read; they moved to a frame above the cooldown.
  Not yet reported: combat, expiry, drag and `/reload`.
- 2026-11-26, owner, screenshot of the options panel (client build not recorded): the panel draws
  with `UICheckButtonTemplate`, `InputBoxTemplate`, `UIPanelButtonTemplate` and the
  `WowStyle1DropdownTemplate` dropdown; `C_Spell.GetSpellName` names all eight first ids (16979 is
  "Feral Charge (Bear)"). The number rows were minus / box / plus then; they are sliders now
  (template-less `Slider` with `Interface\Buttons\UI-SliderBar-Button-Horizontal`, as in Absorb),
  not yet seen in game.
- 2026-11-26, owner, screenshot of `/li proto test` pressed six times (client build not recorded):
  each row's right square shows exactly the fed interrupt's icon (Kick, Pummel, Shield Bash,
  Counterspell, Earth Shock, Feral Charge) out of 13 stacked cells, and the running ones show one
  swipe and one countdown number (15, 3, 22); finished ones show the bare icon. So two `StatusBar`s
  with `SetClipsChildren` frames select a cell by a plain id on this client, and a
  `CooldownFrameTemplate` inside the clip is clipped with it, number included. Sealed ids from real
  casts: not yet tested.
- 2026-11-26, owner, `/li duel` recording, build 1.60.1.71139, interface 16001, open world. Player:
  warlock 54; target and duel opponent: mage 60. 23 seconds; the mage used Counterspell once, on the
  player who was not casting (no `UNIT_SPELLCAST_*` of the player in the recording). One sample each:
  - **No cast event for a player's Counterspell.** Not one `UNIT_SPELLCAST_*` arrived for `target` or
    `nameplate1` in the whole recording. Answers Q-01's first candidate: no.
  - `C_Secrets.GetSpellCastSecrecy`, `GetSpellAuraSecrecy` and `GetSpellCooldownSecrecy` are 2
    (`ContextuallySecret`; `NeverSecret` = 0, `AlwaysSecret` = 1) for all 21 interrupt ids.
    `C_Spell.GetSpellName` names all 21 as expected.
  - `C_Secrets.ShouldUnitSpellCastingBeSecret("target")` true for the enemy player, before and
    during the duel; false for `player`. `ShouldUnitIdentityBeSecret` false for both: name, class
    token and GUID of the enemy were plain, also through `nameplate1`.
  - `UnitPower` is secret for the enemy and for the player himself, out of combat too; `UnitPowerMax`
    is secret for the enemy, plain for the player. `UnitPowerType` is plain. So no cost can be read.
  - `UNIT_POWER_UPDATE` / `UNIT_POWER_FREQUENT` for `target` do arrive, with plain timing: one at
    +0.12 s after the Counterspell, then one about every 2.05 s (9.75, 11.72, 13.83, 15.88, 17.89),
    which reads as regeneration ticks. Inference: an update off that rhythm is mana spent.
  - The Counterspell silenced the player (Improved Counterspell): `UNIT_AURA` on `player` with
    `addedAuras[1].spellId` 18469 ("Counterspell - Silenced"), plain, because it came 0.12 s before
    combat began (`PLAYER_REGEN_DISABLED` and `ADDON_RESTRICTION_STATE_CHANGED 0 1`). In combat the
    update's fields were secret (`isFullUpdate` secret, measuring `removedAuraInstanceIDs` raised).
  - At the same instant `UNIT_AURA` on `target` (the mage) reported an added aura 1324401, which
    ForeverAuras' spell data also names "Counterspell - Silenced" (`SpellNameData.lua:731`); it left
    4.07 s later, with the player's. It is the hidden companion of the Improved Counterspell
    silence, not a mark of Counterspell itself (research-2026-11-26.md).
  - `LOSS_OF_CONTROL_ADDED` came for `player` and for `targettarget`, with a plain count of 1; type,
    spell, school and duration secret. `COMBAT_TEXT_UPDATE` `SPELL_AURA_START_HARMFUL` with a secret
    name. No `UNIT_COMBAT` (Counterspell does no damage).
  - **No `COMBAT_LOG_MESSAGE` at all**, though the event registered. Whether the game was sending
    lines, and which filter was picked, was not recorded; the probe records both from now on.
  - Addon whispers to oneself are accepted and delivered, also right after the duel.
  - A second recording 59 s later repeated it (one Counterspell on the idle player, combat starting
    at the same instant): again no cast event, `UNIT_POWER_UPDATE` for `target` at the very instant,
    `UNIT_AURA` for `player` and `target` together and again 4.01 s later. In combat `isFullUpdate`
    was secret and measuring `addedAuras` raised. Two of two for the aura change on the caster.
  - What 1324401 is, and why no combat log lines came (neither of the owner's two filters passes
    enemy casts), is in [research-2026-11-26.md](research-2026-11-26.md).
  - `CHAT_MSG_SPELL_HOSTILEPLAYER_DAMAGE`, `_BUFF` and `CHAT_MSG_COMBAT_HOSTILEPLAYER_HITS` do not
    exist on this client.

- 2026-11-26 about 01:27 to 01:29, owner, screenshot of the prototype window in a duel with another
  level 60 mage, our "Interrupts" combat log filter picked (D-13; build 71139). No recording was
  saved for this duel (the saved file was last written at 01:25, before it), so this rests on the
  screenshot alone:
  - **The combat log has a line for an enemy player's instant.** Four lines "[opponent] cast
    Counterspell [You]." arrived as `COMBAT_LOG_MESSAGE`, drawn by the client from the sealed text,
    each with the plain colour 255 128 0 that our filter gives `SPELL_CAST_SUCCESS`. Answers Q-07:
    yes, for Counterspell used on the player. At the same time the top half showed no row for
    them: still no cast event.
  - A hard cast gives both: "began to cast Frostbolt." in the `SPELL_CAST_START` colour
    (0 200 255), "cast Frostbolt [You]." in the cast colour, and a row in the top half from
    `UNIT_SPELLCAST_SUCCEEDED` on `nameplate1` with a sealed id, its interrupt square empty.
  - Writing a third filter into `Blizzard_CombatLog_Filters` at logout works: after the reload the
    game used it, with `lineColorPriority = 3` and our event colours. `SetTextColor` and `SetText`
    showed the lines with Blizzard's own inline colours and timestamp.
  - Two of the four Counterspell lines carry the same second (01:27:05). One cast reported twice
    (both filter entries matching: enemy as source, me as destination) or a replay of history is
    not told apart by a screenshot. UNKNOWN.
  - Not shown: an interrupt aimed at someone else, a melee interrupt, a battleground.
- Same duel, two more screenshots (Blizzard's Combat Log tab on the "Interrupts" filter, and the
  prototype window later):
  - Casts with no target arrive too: "cast Blizzard.", "cast Conjure Mana Ruby." So the filter's
    first entry (enemy as source) matches a duel opponent, and a cast needs no destination.
  - Blizzard's own tab shows three Counterspell lines where our window showed four: the extra one
    was not a cast. The feed now skips lines with `order` 1 (history replayed by the game); whether
    that was the cause is UNKNOWN.
  - Hard casts and the channel came as log lines and, for the hard casts, as cast events in the top
    half (Frostbolt, Conjure Mana Ruby, Conjure Mana Citrine on `nameplate1`, ids sealed). The
    channelled Blizzard gave no `UNIT_SPELLCAST_SUCCEEDED` row. The feed now leaves out a cast line
    that has a cast event (`UNIT_SPELLCAST_SUCCEEDED` or `UNIT_SPELLCAST_CHANNEL_START`) within
    0.5 s of it, so only instants remain; the 0.5 s is a guess, not measured.
  - The filter cannot pick spells and Lua cannot read the line, so instants that are not interrupts
    (Frost Nova, Fire Blast, ...) stay on the feed. The caster's name is inside the sealed text too.

- 2026-11-26, owner, screenshot in a duel (build not recorded; same session as above): the text feed
  works without the prototype window. Under the handle one row: "23s  [opponent] cast Counterspell
  [You]." with Blizzard's inline colours and no timestamp, so the version 3 filter (no timestamp)
  was written at logout and picked up, the age counts, and the feed frame parented to the bar's
  handle draws a sealed line through `SetText`. Not yet reported: hard casts staying off, a cast
  shown twice, the feed after opening and leaving the Combat Log tab, a battleground.

- 2026-11-26 about 01:52, owner, screenshot of the prototype window in a duel: no lines at all, the
  note "width match: 16 candidates, 2 alike" (so the window built, the target's candidates were
  measured, and two of sixteen are within a pixel of another interrupt's). The saved
  `Blizzard_CombatLog.lua` of 01:51 has `currentFilter = 1` ("My actions"), with our filter still
  third and at version 3: the combat log was on another filter, so no enemy lines could come. What
  changed the pick is UNKNOWN (a click on a filter name in the Combat Log tab does it). The feed now
  shows a warning row under the bar while that is so. The width match itself is still untested.

- 2026-11-26, owner, screenshot in a duel with the "Interrupts" filter picked again (Blizzard's tab
  shows it active): the width match works. Under the Counterspell line: "#1 CAST rgb 255 128 0
  width plain 1s ago", and the square beside it shows a lit icon with a countdown.
  - **`FontString:GetStringWidth()` of a combat log line returns a plain number**, not a secret.
    The addon still only hands it to `StatusBar:SetValue` (D-18).
  - The countdown read 14 one second after the cast: a 15 s interrupt's cell was lit, so
    "Feral Charge" and "Counterspell" are within a pixel in this font (the note says 2 alike), and
    the square stacks every interrupt for the target. Lanes use the target's class, which removes
    that pair for a mage.
  - The text feed under the bar showed the same line at "1s", so both displays get each line.
  - Blizzard's tab also lists "cast Arcane Intellect [other player]": a destination can be a third
    player's name, which no candidate line covers yet.

## Lanes on the bar (D-18)

Per lane ten ring places, each with one cell per way the line can read ("... [You]." and without a
destination), a `Cooldown` in each cell. In-game checks open: targeting an enemy player puts their
class's interrupts on the bar, dimmed; using one lights it with the right countdown; another instant
does not; the icon goes dim again when the cooldown ends; the lane survives ten further enemy
casts; frame cost when switching targets often (lane icons are reused, never freed).

- 2026-11-26, owner, screenshot with lanes on the bar: the Counterspell lane's dimmed icon sits
  above the handle and the text row reads "7s [opponent] cast Counterspell [You].", but the lane is
  NOT lit (no countdown), though the prototype square lit a cell for the same kind of line. That
  cell belonged to a 15 s interrupt, one of the "2 alike". Inference: the game's line is up to
  about 1.5 units wider or narrower than our plain copy of it (its colour codes and links split the
  text into runs), so a 0.5 tolerance missed Counterspell's own cell and hit a neighbour. The
  tolerance is 1.5 now; the prototype shows a plain width as a number and `/li proto widths` lists
  our lines' widths, to measure the real difference. UNKNOWN until seen.

- 2026-11-26, owner, screenshot with the tolerance at 1.5 (the note reads "16 candidates, 10
  alike"): the Counterspell line measures **183.22** (`GetStringWidth`, plain). The prototype square
  shows a countdown of 15 at 0 s, so a 15 s interrupt's cell holds that width; nothing lit on the
  bar, whose only lane is Counterspell. So our plain copy "[name] cast Counterspell [You]." is more
  than 1.5 from 183.22. Inference: the game draws the line as separately coloured runs (braces,
  name, action, spell, full stop), and letters do not tuck together across a run boundary, so the
  real line is wider than the same words in one run. Candidates are now measured split into the
  same runs. Our own widths were not captured; from now on the last ten plain widths and our lanes'
  widths at that moment are saved in `LegacyInterruptsDB.widthLog` for reading after a reload.

- 2026-11-26 02:06, owner, saved `widthLog` after a duel: the real line "[opponent] cast
  Counterspell [You]." is 183.2188 wide; ours, split into colour runs, 180.55 (and 151.90 without
  the destination). The difference, 2.67, is about one space in this font. Inference: one extra
  space survives in the game's line (it builds the line from parts and only collapses spaces that
  touch). Candidates now carry one extra space. The prototype square again showed another
  interrupt's countdown (14 at 1 s), and no lane lit, as these numbers predict. Whether the line
  without a destination has the same extra space is UNKNOWN.

- 2026-11-26, owner, screenshot in a duel: **the lane lights.** Above the handle the Counterspell
  icon with the countdown 29, and the prototype square beside the log line also reads 29 (the line
  again 183.22 wide, "0s ago"). So a candidate split into colour runs with one extra space matches
  the real line within 1.5, on the bar as in the window. One enemy, one spell, the "[You]" form.
  Not yet seen: the form without a destination, other classes, the icon leaving at 0, a wrong
  icon from another instant, a battleground.