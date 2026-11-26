# Seeing enemy spell casts on WoW Forever through the combat log

A reference for addon authors. It describes the technique LegacyInterrupts uses to show that an
enemy player has cast a particular instant spell, on a client that hides other units' spells from
addons. It is written to be reused for other addons (cooldown trackers, cast warnings).

Status of each claim: **GAME** = seen in game for LegacyInterrupts (dates and builds in
`forever-api.md`), **SOURCE** = read in Blizzard's UI source (`Gethe/wow-ui-source`, branch
`forever`, commit `d9c22e3`, build 1.60.1.71139), **ASSUMED** = reasoned, not yet seen.

## 1. The problem

On WoW Forever (interface 16001) the addon API is the restricted one of retail 12.0:

- `COMBAT_LOG_EVENT_UNFILTERED` has no payload, and registering it raises "action blocked". GAME
- `UNIT_SPELLCAST_*` events of other units carry a **secret** spell id. A secret value can be handed
  to certain client functions but not compared, measured or stored. GAME
- For an enemy **player's instant** spell no `UNIT_SPELLCAST_*` event arrives at all. GAME
- Enemy auras are secret in combat; enemy power values are secret always. GAME

So "this rogue just used Kick" cannot be learned from events, auras or power.

## 2. What is still there

| Fact | Status |
|---|---|
| The game's own combat log writes a line for every spell cast it is filtered to show, including an enemy player's instants and casts that hit nothing | GAME |
| An addon receives each such line as the event `COMBAT_LOG_MESSAGE(message, r, g, b, order)` | GAME |
| `message` cannot be read by the addon, but it can be shown: `FontString:SetText(message)` | GAME |
| `r, g, b` (the line's colour) are plain numbers | GAME |
| Which lines exist, how they are worded and how they are coloured is decided by the **combat log filter picked in the game**, a plain saved table the addon can edit | GAME, SOURCE |
| `FontString:GetStringWidth()` of a font string holding the line returns a plain number | GAME |
| `StatusBar:SetValue` accepts any value, and frames with `SetClipsChildren` anchored to the bar's fill show or hide their content by that value, without Lua reading it | GAME |

The technique chains these: **make the game write the lines we need, tell the kind of line from its
colour, and let the game's own drawing decide whether a line is the one we expect, by its width.**

## 3. The pipeline

```
enemy casts an instant
  -> the client makes a combat log entry
  -> Blizzard's log code (secure) formats it under the picked filter: text + colour
  -> COMBAT_LOG_MESSAGE(text, r, g, b, order) reaches the addon
       colour  -> which kind of line (cast / interrupt landed / missed)      [Lua knows]
       time    -> when                                                         [Lua knows]
       text    -> hidden font strings, one per font -> width in each          [handed on]
  -> the widths are fed to comparison cells, one per line we expect
  -> the client shows the cell whose expected widths equal the line's
       (icon + cooldown started at the line's time)
```

Lua knows that *an* enemy cast finished and when. Which spell it was is decided by drawing: the
addon prepares an icon for every line it expects, and only the matching one becomes visible.

## 4. Step by step

### 4.1 A combat log filter of our own

`Blizzard_CombatLog_Filters` is the saved table of the game's combat log: a list of filters and
`currentFilter`, the index of the one in use. SOURCE: `Blizzard_CombatLog/Mainline/Blizzard_CombatLog.lua`.

Add one filter and pick it (`Domain/Sealed/LogFilter.lua`):

```lua
{
  name = "Interrupts", quickButtonName = "Interrupts", hasQuickButton = true, onQuickBar = true,
  filters = {
    -- only the FIRST entry's eventList counts (processor :132)
    { eventList = { SPELL_CAST_SUCCESS = true, SPELL_INTERRUPT = true, SPELL_MISSED = true },
      sourceFlags = { [COMBATLOG_FILTER_HOSTILE_PLAYERS] = true, [COMBATLOG_FILTER_HOSTILE_UNITS] = true } },
    -- must exist: Blizzard's chat settings index filters[2].destFlags
    { eventList = { ...same... }, destFlags = { [COMBATLOG_FILTER_MINE] = true } },
  },
  settings = { ...every text setting, fixed... },
  colors = { eventColoring = { SPELL_CAST_SUCCESS = { r = 1, g = 128/255, b = 0, a = 1 }, ... },
             highlightedEvents = {} , ...the rest copied from an existing filter... },
}
```

Rules that cost us time:

- **Never apply a filter during a session.** `C_CombatLog.ApplyFilterSettings` from addon code broke
  Blizzard's log until a reload (seen by another addon on 70374). Edit the saved table at
  `PLAYER_LOGOUT` (a `/reload` counts); the game applies it by itself as its combat log loads. GAME
- **Set every text setting yourself.** Our first version copied the player's own filter, so a tester
  whose filter had `braces` off got "Name cast Spell You." where we expected "[Name] cast Spell
  [You].", and nothing matched. `LogFilter.SETTINGS` lists all 34 settings; `LogFilter.Sound` checks
  an installed filter against them and the addon rebuilds it when it differs. GAME
- **Colour by event** needs `settings.lineColoring = true` and `settings.lineColorPriority = 3`.
  No Blizzard menu offers 3; it can only come from the saved table. With it the line's colour is
  `colors.eventColoring[event]`. A line's colour is the event **or** the unit type, never both, and
  never the spell school. SOURCE: `Blizzard_CombatLogProcessor.lua:1065-1078`.
- A missed spell is coloured under `SPELL_MISSED_<TYPE>` (ten types): give each the colour.
- Colours arrive rounded to whole 255ths: compare with a tolerance of 1/255.
- `timestamp = false`, or every line starts with a clock whose width changes.
- The filter is shared. The player sees it in the Combat Log chat tab, and can pick another one
  there, which silently stops our lines. Read `currentFilter` and warn (`LogSetup:Health`).
  Other addons may read the current filter's colours too (GangWinrate does).

### 4.2 Keeping the lines coming

Lines only come while "filtered events" are on. Blizzard turns them on when its Combat Log chat
frame shows and off when it hides (SOURCE: `Blizzard_CombatLog.lua:1458-1473`). An addon may call
`C_CombatLog.SetFilteredEventsEnabled(true)` (no restriction declared; GAME: works). Call it again
at `PLAYER_ENTERING_WORLD`, `PLAYER_REGEN_DISABLED` and `PLAYER_TARGET_CHANGED`, because the player
opening and leaving the Combat Log tab turns it off.

### 4.3 Receiving a line

```lua
frame:RegisterEvent("COMBAT_LOG_MESSAGE")
-- handler(message, r, g, b, order)
```

- `order == 1` is a line replayed from history when the game re-reads its log: skip it. `0` is live.
- Kind: compare `r, g, b` with your own palette (`LogFilter.KindOf`).
- **Hard casts and channels** also produce a "cast" line, and they do send `UNIT_SPELLCAST_SUCCEEDED`
  / `UNIT_SPELLCAST_CHANNEL_START` for units you can see. A cast line within 0.5 s of such an event
  is not an instant (`LogFeed:CastSeen`). The 0.5 s is a guess. ASSUMED
- A use that misses writes the cast line too, then a "missed" line. GAME (Spell Lock)
- A pet's spell names the pet as the caster ("[Shaafenn] cast Spell Lock [You]."). GAME

### 4.4 Showing a line as text

The simplest product: `fontString:SetText(message)` with a counter of how long ago it came
(`Presentation/Feed/FeedList.lua`). The game draws caster and spell; the addon knows neither. It
lists every enemy instant, in any language.

### 4.5 Recognising a line by its width

`GetStringWidth()` of a font string holding the line is a plain number. LegacyInterrupts does not
compare it in Lua (see section 6); it hands it to comparison cells.

**Build the expected line exactly as the game does: from the client's own format strings.**
(`Domain/Sealed/Candidates.lua`, `faithful`; the contract shared with LegacyECDC and
LegacyIncomingCC is `combat-log-alignment.md`.)

1. The game draws a line as runs: a run ends where a colour code or a link starts. Letters do not
   tuck together across runs, and **each run's width is rounded to whole screen pixels**. A copy
   measures like the real line only when it is cut into the same runs. The colour does not matter,
   the boundaries do. A plain copy measured 2.7 to 3 units narrower. GAME
2. Blizzard's log code builds a line as `format(TEXT_MODE_A_STRING_2, source, spell, action, dest,
   ...)` from `TEXT_MODE_A_STRING_SOURCE_UNIT`, `_DEST_UNIT`, `_SPELL`, `_ACTION`, `_BRACE_UNIT`,
   `ACTION_SPELL_CAST_SUCCESS` and `UNIT_YOU_DEST`, then collapses runs of spaces and removes a
   space before a full stop (SOURCE: Classic's public `Blizzard_CombatLog.lua`,
   `CombatLog_OnEvent`). Under our filter's settings the name is three coloured runs inside a
   link, the spell one coloured run inside a link, and the action word with the spaces round it
   is **not** coloured. Read those strings from the client and fill them the same way.
3. A copy built so, matched in all four fonts, lights. GAME (LegacyECDC 0.1.5, one duel,
   2026-11-26; not yet repeated for LegacyInterrupts)

What we did first, and why it was wrong: every part a coloured run of its own
(`"|cffffffff[|r|cffffffffApolo Wiz|r|cffffffff]|r |cffffffffcast|r ..."`) plus "one extra space"
before the full stop, explained as a space that survives the game's clean-up. That copy measured
183.22 against the real 183.2188 in the default font. GAME. But there is no such space: the game
removes a space before a full stop. The cut was not the game's (the action is not a run of its
own, the links were missing), the rounding of each run came out differently, and the extra space
happened to make up for it in one font. In the other three the same copy is one or two pixels off:
real minus ours 0.000 / +1.333 / +0.666 / -0.666 for Blink, Frost Nova, Cone of Cold and
Counterspell [You], and 0.000 / +0.666 / +0.666 / -0.666 for Arcane Power (0.666 is one pixel at
that UI scale). GAME, saved widths of two duels. The old cut is kept only as the fallback for a
client without the strings, and is then matched in the first font alone.

The tolerance only has to cover rounding: **0.25**, not more. A wide tolerance is the classic
mistake here: at 1.5 any spell name about as long as the expected one matched. A copy that needs a
wider tolerance is a wrong copy.

**Measure in several fonts.** Two different spell names are quite often equally wide in one
typeface (many names have the same number of letters). Measured on the real client against 17,285
spell names: one font left 1,770 names as wide as one of nine interrupt names, two fonts 110,
including spells of the same class (Execute and Pummel, Shield Slam and Shield Bash). A third
font left 3 and a fourth none; LegacyInterrupts uses four. A line's *signature* is its width in every font; a cell matches only
when every width does (`Presentation/Sealed/WidthMatch.lua`, `FONTS`). Use different typefaces, not
two sizes of one. Each font needs its own font string for the hidden line and one for your copies.

**Expect every form of the line:**

| Variation | What to do |
|---|---|
| Aimed at the player, or with no destination | Two lines: "... [You]." and "...". GAME |
| Aimed at someone else | "... [Their Name]." Unknown name: not covered |
| The spell's name differs between ids | Ask the client for the name of every id and expect each distinct name. Feral Charge is "Feral Charge (Bear)" under 16979 and "Feral Charge" under Forever's 1238122. |
| Cast by a pet | The caster is the pet's name (`UnitName("targetpet")`) |
| Other languages | The copy is built from the client's own strings, so its words are the client's. Never run on a non-English client. ASSUMED |

**Who can be expected.** The expected line contains the caster's name, so you can only prepare
lines for units whose name you know: target, focus, nameplates, group. LegacyInterrupts uses target
and focus, and their class to leave out interrupts they cannot have.

### 4.6 The comparison cell

A cell shows its content only when a number lies in a range, with no Lua reading the number
(`Presentation/Sealed/Cell.lua`; the idea is from the maintainer's Enemy Cast Warn aura):

```
bar A: StatusBar, min = lo - span, max = lo     -> filled completely when value >= lo
bar B: StatusBar, min = hi,        max = hi + span -> empty completely when value <= hi
clip A: frame, SetClipsChildren(true), SetAllPoints(bar A's fill texture)
clip B: child of clip A, SetClipsChildren(true), from bar B's fill's right edge to bar B's right edge
content (icon, Cooldown): children of clip B, anchored to the square, not to clip B
```

Both bars cover the same square, so each clip is the whole square or nothing; the content shows
only when `lo <= value <= hi`. For several numbers (fonts), nest one such pair inside the previous
one's clip B: the content shows only when every number is in its range. GAME for one pair with
plain and with secret values, and for a `CooldownFrameTemplate` inside (swipe and countdown are
clipped with it). ASSUMED for the nested pairs: LegacyECDC's four-font match was seen to light,
but it lays its bars out differently (`Gate.lua`); `/li check` shows it for these cells.

Details:

- `span` must be small against the tolerance (0.02), or a value just outside shows a sliver.
- Bars are invisible (`SetAlpha(0)`); only their geometry is used.
- Frames cannot be freed: keep a pool and give cells new ranges (`SetMinMaxValues`) instead.
- Start the cooldown on **every** candidate cell at the line's time, with plain numbers
  (`Cooldown:SetCooldown(GetTime(), duration)`); only the matching one is seen.
- A cell remembers one value. To keep several casts at once, use a ring of cells per icon and feed
  each new line to the next place; empty a place when its cooldown time has passed.

### 4.7 What the addon can and cannot do with the result

Lua never learns which cell is showing. So:

- An icon has a fixed place (a "lane"); the addon cannot pack or sort by what is lit.
- The addon cannot play a sound or send a message for "Kick was used".
- It can clear a lane after its cooldown time, because it knows when lines came.

## 5. Failure modes, in the order we met them

| Symptom | Cause | Remedy |
|---|---|---|
| No lines at all | The picked filter does not pass enemy casts | Own filter (4.1) |
| Lines stop | The player picked another filter, or left the Combat Log tab | Warn; re-enable (4.2) |
| A line shown twice | History replayed | Skip `order == 1` |
| Hard casts in the list | They are casts too | Drop lines that have a cast event (4.3) |
| Icon never lights | Copy narrower than the line: it was plain text, not cut into runs | Build the copy as in 4.5 |
| Icon lights with one font, never with four | The copy was cut into runs by hand: exact in one font, a pixel or two off in the others | Build the copy from the client's format strings (4.5) |
| Works for the author, not the tester | Filter text settings inherited from the player | Fixed settings, self-repair (4.1) |
| A pet's interrupt never lights | The line names the pet | Expect the pet's name |
| Icon goes when the target changes | Lanes belonged to the current target only | Keep a lane until its cooldown time has passed |
| **Wrong icon lights** (Feral Charge on another druid spell) | Tolerance far wider than needed, one font only, and the spell expected under one of its names only | Tolerance 0.25, signature in two fonts, every name of the spell (D-23) |

**Verify a copy in every font before matching on it.** Our first copy was compared with a real
line in the first font only. Matching on all four was shipped on the strength of the audit, and a
Counterspell then did not light: the copy was off in the other three fonts (4.5). Every addon
using this writes each cast line's real widths beside its own to the saved variables, so one
fight shows font by font whether a copy is exact (`combat-log-alignment.md`, section 8).
LegacyInterrupts matches all four fonts when its copies come from the client's strings (D-27) and
the first only when they do not (D-26).

Use `/li audit` to see, with the real fonts, which spell names are as wide as the ones you expect,
and how many remain with one, two, three and four fonts. Knowing the caster's class removes most
of them (a mage cannot cast a warrior's spell); the audit shows what is left within a class.

## 6. Where the line is drawn

The client hides the content of these lines from addons on purpose. This technique shows them and
lets the client's drawing compare them; it does not have Lua work out their content. The width is
returned as a plain number, so an addon *could* compare it itself and know the spell. LegacyInterrupts
does not: that would be reading what is hidden (D-18). Decide this for your own addon knowingly; it
is also the part most likely to be closed by a patch.

Everything here depends on client behaviour that is not a documented contract: the log's wording,
the fonts, `GetStringWidth` answering for such text, the saved filter table's shape
(`COMBATLOG_FILTER_VERSION`, 4.3 here; a higher one resets all filters).

## 7. Files

| File | Holds |
|---|---|
| `Domain/Sealed/LogFilter.lua` | The filter, its fixed settings, install / repair / remove |
| `Application/Sealed/LogSetup.lua` | When the filter is written (logout), the reload prompt, health |
| `Application/Sealed/LogFeed.lua` | Receiving lines, kinds, replayed lines, hard casts |
| `Domain/Sealed/Candidates.lua` | The expected lines built from the client's strings, tolerance, signatures |
| `Adapters/Sealed/Client.lua` | `LogStrings`: the client's format strings |
| `docs/combat-log-alignment.md` | What LegacyInterrupts, LegacyECDC and LegacyIncomingCC must keep the same |
| `Presentation/Sealed/WidthMatch.lua` | The fonts, measuring, a pool of cells |
| `Presentation/Sealed/Cell.lua` | The comparison cell |
| `Presentation/Bar/Lane.lua`, `Application/Bars/LaneWatch.lua` | Lanes on the bar |
| `Application/Sealed/Audit.lua` | Which spell names collide with the expected ones |
| `docs/forever-api.md`, `docs/research-2026-11-26.md` | Every observation and source reading |
