# WoW Forever client API notes

What we know about the client LegacyInterrupts targets, and where it came from. The tables came
first, from other repos and sources; this addon's own in-game observations are the dated entries
further down. **GAME** = an in-game observation recorded in another repo or addon,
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
panel fits its page (560 by 588) and works with a controller.

## The minimap button (D-25)

The same calls as LegacySummoner's button (in game there since its 0.5.0): a `Button` parented to
`Minimap`, textures `Interface\Minimap\MiniMap-TrackingBorder`, `UI-Minimap-Background`,
`UI-Minimap-ZoomButton-Highlight`, `GetCursorPosition`, `GameTooltip`, plus `IsShiftKeyDown`. The
icon is the first interrupt's (`C_Spell.GetSpellTexture(1766)`). In-game checks open for this
addon: the button shows with the Kick icon; the three clicks; the tooltip's two status lines;
dragging and the place after `/reload`; a square minimap puts it off the edge, as there.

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

## The addon's own measuring fonts (D-34, 0.1.11)

Lines are measured in `Fonts/LegacyWidth1..4.ttf` (`Presentation/Sealed/WidthMatch.lua`), the same
files as LegacyECDC's. What is known was seen by LegacyECDC on 2026-11-28 (its `docs/forever-api.md`,
"Observations", 10:12 to 11:28; build not recorded), not by this addon:

| Fact | Evidence |
|---|---|
| `SetFont("Interface\\AddOns\\<addon>\\Fonts\\LegacyWidth1.ttf", 20, "")` loads a TrueType file from the addon's own folder; `GetFont()` then names that path | GAME (LegacyECDC) |
| Not reliably at `ADDON_LOADED`: sometimes the font string keeps its previous font (after a `/reload`, all four named `Fonts\FRIZQT__.TTF`). Setting it again once a second works: taken at try 1 to 3. `SetFont` answered true when taken | GAME (LegacyECDC) |
| New font files are only seen after a full restart of the game, not after a `/reload` | GAME (LegacyECDC) |
| Each letter's width is rounded up to whole pixels, so the check ratio is not exact (7.67 for 8.417); the reach is 30 %, the game's fonts give about 1 | GAME (LegacyECDC) |
| Widths measured at `ADDON_LOADED` are in other units than widths measured later (the UI scale is probably not applied yet; inference) | GAME (LegacyECDC) |
| Lines are roughly 600 to 1,600 units wide, about 1.5 to 4 times wider than in the game's fonts | GAME (LegacyECDC) |
| A real creature's cast line measured the same every time and matched its copy exactly in all four fonts, compared in Lua | GAME (LegacyECDC) |

| Question for this addon | How to see it | Answer |
|---|---|---|
| Are the fonts taken here too? | `/li log`: "Measuring in the addon's own 4 fonts."; `widthLog.fonts` in the saved file | UNKNOWN |
| Do the nested four-link comparison cells light with these fonts and widths? This addon never compares in Lua; the cells' `StatusBar` ranges are now 600 to 1,600 wide with a tolerance of 0.25 and a span of 0.02 | `/li check`, then a real interrupt of a targeted enemy player | UNKNOWN |
| Does a late switch (fonts taken at try 2 or 3) leave the lanes right? | Restart the game, `/reload`, target an enemy at once, `/li log`, then an interrupt | UNKNOWN |
| Is the warning shown when they never load (row under the bar, minimap tooltip)? | Remove the `Fonts` folder and restart | UNKNOWN |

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

- 2026-11-28 12:08 to 12:10, owner, chat output and a screenshot on 0.1.11 after a restart of the
  game (build not recorded).
  - **The own fonts are taken in this addon too**: `/li log` says "Measuring in the addon's own 4
    fonts." At which try is not known (no saved file was read).
  - `/li check` with an enemy shaman targeted ("Grymm Galecutter", 60) answered "Grymm
    Galecutter's Earth Shock should now show on the bar, counting down." The screenshot shows a
    purple swirl icon (Earth Shock's) in the middle of the screen, under LegacyIncomingCC's test
    label; whether it is this addon's lane and whether it counted down was not confirmed by the
    owner. So the nested cells with the own fonts: probably lit, not established.
  - With a friendly player targeted `/li check` says "Target a player of a class with an
    interrupt first", though the reason is that the player is friendly (D-31). Wording only.
  - Not seen: a real interrupt of an enemy lighting its lane in the own fonts.

## Lanes on the bar (D-18)

Per lane six ring places (`RING = 6`), each with one cell per way the line can read ("... [You]." and without a
destination), a `Cooldown` in each cell. In-game checks open: targeting an enemy player puts their
class's interrupts on the bar, dimmed; using one lights it with the right countdown; another instant
does not; the icon goes dim again when the cooldown ends; the lane survives five further enemy
casts (the sixth overwrites it); frame cost when switching targets often (lane icons are reused,
never freed). Open since 0.1.10: `UNIT_PET` comes for the target's pet (a targeted warlock changes
pets: the Spell Lock lane follows without targeting again, D-30); `UNIT_FACTION` comes when a duel
starts and ends (the opponent's lanes appear and go, D-31); the hitch when first targeting a player
whose class the client hides (seven lanes each, built two per frame, D-32).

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

- 2026-11-26, owner, a tester's screenshot of the Combat Log tab on our filter: lines read "Shaafenn
  cast Spell Lock You." and "Shaafenn Spell Lock Missed You. (Missed)", in our cast and missed
  colours but **without brackets**. Our filter was built on a copy of the tester's own filter, whose
  text settings (`braces` off) it inherited, so no candidate could match there. Also seen: the
  caster of Spell Lock is the pet (Shaafenn), and a use that misses writes a cast line and then a
  missed line. Fixed in 0.1.1 (D-21): fixed settings, pet lanes. The miss wording
  ("<source> <spell> Missed <dest>. (Missed)") is noted, not used.

- 2026-11-26 02:29, owner, saved `widthLog`: with the extra space our copy of "[opponent] cast
  Counterspell [You]." measures 183.22 against the real 183.2188, and 154.57 without the
  destination. The copy is exact, so " [You]" with its space is 28.65 wide in this font.
- 2026-11-26, a tester's report (no numbers): "Feral Charge popped when a druid went swim form."
  The drill (D-23) found three weaknesses that allow a wrong icon, without proving which line did
  it: the tolerance was still 1.5 around a copy exact to 0.005; one font only; and Feral Charge was
  expected only as "Feral Charge (Bear)" (id 16979), while Forever's talent 1238122 is named "Feral
  Charge" (ForeverAuras `SpellNameData.lua:1355`), so a real Feral Charge could not match at all.
  An earlier screenshot fits the first: a 15 s interrupt's cell lit for a Counterspell line, and
  "Feral Charge (Bear)." and "Counterspell [You]." are then within 1.5 of each other. Changed in
  0.1.3. In-game checks open: Q-09, Q-10.

- 2026-11-26 11:08, owner, `/li audit` on 0.1.3 (two fonts, tolerance 0.25), saved list: 17,285
  distinct spell names in the id ranges asked. As wide as an interrupt's name: 1,770 in the first
  font, 110 in both. So `Fonts\ARIALN.TTF` loads and measures differently from the default font.
  Per name, both fonts: Shield Bash 11, Feral Charge 15, Silence 13, Kick 8, Pummel 19,
  Counterspell 10, Feral Charge (Bear) 2, Spell Lock 21, Earth Shock 11. Most are creature spells
  and items. Castable by the interrupt's own class: **Execute = Pummel** and **Shield Slam = Shield
  Bash** (both "same", so whenever they have the same destination); Savage Roar = Feral Charge if
  druids have it here. "Aquatic Form" is not in Feral Charge's list, in either font count that was
  kept (the one-font list is cut at 40 names), so what lit the tester's icon stays unproven.

- 2026-11-26 11:13, owner, `/li audit` on 0.1.4 (four fonts, tolerance 0.25), saved list: the same
  17,285 names. As wide as an interrupt's name using the first 1, 2, 3, 4 fonts: **1,770, 110, 3,
  0**. All four fonts load (`Fonts\ARIALN.TTF`, `MORPHEUS.TTF`, `SKURRI.TTF` beside the default) and
  measure independently enough that each removes most of what the others leave. No spell name in
  the ranges asked has a line as wide as any interrupt's line in all four, for the three ways
  compared (same destination, with / without "[You]"). Not covered by this: a destination that is
  another player's name, names outside the id ranges, and whether the nested cells light in a
  fight (Q-10).- 2026-11-26 13:25, owner, duel against a mage on 0.1.4 (four fonts), saved `widthLog`: nine cast
  lines with plain widths in all four fonts over 33 seconds, none a Counterspell line (none is
  183.22 or 154.57 wide in the first font). Read by their order they are Blink, Cone of Cold,
  Frost Nova, an unknown, Frostbolt [You], Arcane Power, Arcane Explosion, Blink, Will of the
  Forsaken (ASSUMED from the widths and the owner's screenshot). The owner then reloaded and
  duelled again; in that duel "[Apolo Wiz] cast Counterspell [You]." is in the combat log and no
  icon lit. Nothing of that duel was saved, so the cause is UNKNOWN (Q-10). Two lines of that log
  are 177.89 / 269.17 wide in fonts one and two and differ in three and four (325.13 / 282.49 and
  316.47 / 279.16): the further fonts do tell lines apart that the first two do not.
- 2026-11-26, from LegacyECDC (`../legacyECDC/docs/forever-api.md`, same client and owner; build
  not recorded there): its saved widths of a second duel, read beside the `widthLog` above, show
  **our hand-cut copy exact in the first font and off in the other three**, for both forms. Real
  minus ours, fonts 1 to 4: Blink, Frost Nova, Cone of Cold (no destination) and Counterspell
  [You] 0.000 / +1.333 / +0.666 / -0.666; Arcane Power 0.000 / +0.666 / +0.666 / -0.666. Steps
  of 0.666 are whole screen pixels at that UI scale. This is why the Counterspell above did not
  light with four fonts. The "one extra space" of the first font was rounding, not a space the
  game writes.
  - LegacyECDC 0.1.5 builds its copies from the client's format strings (`TEXT_MODE_A_STRING_2`,
    `_SOURCE_UNIT`, `_DEST_UNIT`, `_SPELL`, `_ACTION`, `_BRACE_UNIT`, `ACTION_SPELL_CAST_SUCCESS`,
    `UNIT_YOU_DEST`) and its icons then lit in a duel, matched in four fonts (owner's
    screenshot). So Forever has those strings and builds its cast lines from them.
  - This addon builds its copies the same way since D-27. **Not yet seen in game here**: whether
    a lane lights with four fonts (`/li check` for the cells, a duel for the copy), and a pet's
    line. `widthLog` now also holds `strings` (the client's strings as read, or "none") and
    `sample` (the first lane's copies with their markup). How to read it:
    `combat-log-alignment.md`, section 8.
- 2026-11-26 14:17, owner, duel against a rogue. Before the reload (the tree as loaded at 13:51,
  copies already built from the client's strings): "[Jedi Mind] cast Sprint." and "[Jedi Mind]
  cast Kick [You]." are in the combat log, no icon lit, and `widthLog` holds ONE line (115.93 /
  177.89 / 203.87 / 181.89, neither of ours: 135.25 and 106.60 in the first font; Sprint by its
  length, ASSUMED). The Kick line never reached the lanes. The only place a cast line is dropped
  before them is the 0.5 s window after a watched unit's cast event (`LogFeed`): ASSUMED cause,
  the event itself was not recorded. The lanes now get every line (0.1.7).
  `widthLog.strings` as read from the client: format "%1$s %3$s %2$s %4$s %5$s. %6$s", source and
  dest "%s|Hunit:%s:%s|h%s|h", spell "|Hspell:%s:%s:%s|h%s|h", action "|Haction:%s|h%s|h",
  braceUnit "|c%s[|r%s|c%s]|r", cast "cast", you "You". GAME.
- 2026-11-26 14:18, owner, after `/reload` with 0.1.6 (four fonts, copies from the client's
  strings), screenshot: the rogue's Kick icon is on the bar with a countdown ("5") and the name
  cut to the icon ("Jedi M..."). GAME: the nested four-link cells light, the Cooldown and the name
  show inside them, and the copy built from the client's strings matches a real "cast Kick [You]"
  line in all four fonts. Not saved: the widths of that line (no reload after it).
