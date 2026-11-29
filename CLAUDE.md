# LegacyInterrupts

A WoW Forever (interface 16001) addon that shows when enemy players and creatures have used their
interrupt, in the spirit of OmniBar (`D:\Games\World of Warcraft\_classic_era_\Interface\AddOns\OmniBar`,
v34). OmniBar is a reference for behavior, not code to copy: it reads the combat log and other units'
spell ids, and Forever gives addons neither (`docs/forever-api.md`). Structure, tooling and workflow
come from the maintainer's Summoner and LegacySettings addons (`../summoner`, `../LegacySettings`).
The earlier work on Forever's secret values is in `../weak_aura` (`PORTING.md`, `prototype/`).

`docs/combat-log-technique.md` is the reference for the technique (combat log lines, widths,
comparison cells), written to be reused by other addons. [docs/combat-log-alignment.md](docs/combat-log-alignment.md)
is the contract shared with LegacyECDC (`../legacyECDC`) and LegacyIncomingCC (`../legacyIncommingCc`):
the same file is in all three, and the filter, the fonts, the tolerance and how an expected line is
built change in all three or not at all. `docs/research-2026-11-26.md` is what Blizzard's source, the API declarations and Wowhead say about
seeing an enemy's interrupt. `docs/task.md` is the brief: what OmniBar does, what Forever allows, and the plan.

<!-- wiki:begin (same in every addon; edit it in ../forever-addon-wiki/template/CLAUDE.md, then run tools/sync-addons.ps1 there) -->
## Shared wiki

`../forever-addon-wiki` (`C:\Users\lmna\repositories\forever-addon-wiki`) is the knowledge base
shared by all the maintainer's addons. This repository reads from it and writes back to it. If the
folder is missing, say so and carry on; never guess what it would have said.

**Read before work.**

- Its `README.md` is the index. Before relying on client behaviour, read the page for the area
  under `docs/forever-api/` (WoW Forever, interface 16001) or `docs/classic-era-api.md` (Classic
  Era, 11509). They are different clients: never carry a fact from one to the other.
- Before designing something hard, read `docs/techniques/` and `docs/mistakes-and-dead-ends.md`.
  Before copying a file from another addon, find its best copy in `docs/source-map.md`.
- Where the wiki and this repository disagree, this repository's decisions and newer in-game
  observations win, and the wiki page is corrected in the same session.

**Write back when this addon learns something**, in the same session, without being asked:

| Discovery | Where it goes |
|---|---|
| A client fact (an API exists, is secret, is blocked; an event fires or does not) | This repository's own client-facts file first (`docs/forever-api.md` where there is one), then the matching wiki page, with date, build and evidence class |
| A technique or a reusable module | `docs/techniques/pattern-catalog.md` and `docs/source-map.md` |
| A mistake or a dead end | `docs/mistakes-and-dead-ends.md` |
| A better scaffold file (`Tools/`, `.claude/`, test support) | `template/`, then `pwsh template/Tools/dev.ps1 check` in the wiki |
| A new version, state, name or licence decision for this addon | `docs/01-addon-catalog.md` |

The wiki's own `CLAUDE.md` has the rules for editing it (evidence classes, citing
`../<repo>/path/File.lua`, privacy). The wiki is private: none of its text goes into this
repository's `README.md`, changelog or anything else that ships. List wiki edits in the final
summary; committing them is the maintainer's call.

**Update from the wiki.** This section, and the scaffold this repository started from, are kept
current from the wiki: `docs/08-keeping-addons-in-sync.md` there says how. Do not edit this section
here.
<!-- wiki:end -->

## Layout

| Path | What lives there |
|---|---|
| `LegacyInterrupts.toc` | Single source of truth: version, interface, SavedVariables, load order |
| `Domain/` | Pure rules (interrupt catalog, probe log). No client API |
| `Adapters/` | Wrappers around client APIs. Receive `api`, never read globals |
| `Application/` | Orchestration of domain rules and adapters (use cases) |
| `Presentation/` | Slash commands and UI |
| `Composition/` | Wiring helpers the root calls (`Spells.lua`, `Minimap.lua`, `Fonts.lua`). Receive `api` and ports as parameters, read other parts from `ns` only when called; never read `_G` |
| `LegacyInterrupts.lua` | Lifecycle, event routing and wiring. The only file that touches `_G` |
| `Fonts/` | The measuring fonts (D-34), byte for byte LegacyECDC's; built by `Tools/make_fonts.py`, loaded by path, not in the TOC |
| `Tests/**/*_test.lua` | Offline Lua 5.1 tests; each file returns a table of named test functions. `Tests/Support/fake_client.lua` is the shared fake client |
| `Tools/dev.ps1` | Every dev task: `check`, `format`, `test`, `lines`, `package`, `link` |
| `Tools/ledger.py`, `Tools/ledger_graph.py` | Task ledger: `new`, `move`, `ready`, `render`, `check` |
| `docs/ledger/` | Task files (backlog, active, completed) and the generated index |
| `docs/decisions.md` | Product decisions and open questions |
| `docs/forever-api.md` | What we know (and don't) about the Forever client API |
| `.claude/workflow.md`, `.claude/agents/` | Role flow, models, concurrency and evidence rules |
| `.claude/hooks/line_limit.py`, `.claude/skills/` | line-limit edit hook; skills from mattpocock/skills (MIT) |

## Architecture

Hexagonal (ports and adapters). Dependencies point inward only: Presentation and Adapters may use
Application and Domain, Application may use Domain, Domain uses nothing outside itself.

| Layer | Holds | Rule |
|---|---|---|
| `Domain/` | Pure rules and data | No `api`, no I/O, no frames; deterministic and fully testable |
| `Application/` | Use cases that orchestrate domain rules | Talks to the outside only through ports it receives in `New(deps)` |
| `Adapters/` | Driven adapters: client API behind a port | Receives `api` in `New`; never reads globals |
| `Presentation/` | Driving adapters: UI, slash commands | Calls use cases; client UI calls through the injected `api` |
| `LegacyInterrupts.lua` | Composition root: builds adapters from `_G`, injects them, routes events | The only file that touches `_G` |

A **port** is the table of functions a module receives in `New(deps)`; its header comment lists the
functions it calls. An adapter or a test fake is any table that provides them. Modules read other
modules from `ns` at load time, and only from their own or an inner layer. SOLID as in `../summoner/CLAUDE.md`.

### Feature folders

Within each layer, one folder per feature: `<Layer>/<Feature>/<Module>.lua`. No `Utils`/`Common`.

| Feature | Domain | Application | Adapters | Presentation |
|---|---|---|---|---|
| `Spells`: the interrupts and their cooldowns | `Interrupts.lua` | — | — | — |
| `Settings`: the bar's settings (D-06), kept in `LegacyInterruptsDB.settings` | `Settings.lua` (defaults, limits, `/li <word> <value>`) | — | — | `Commands/Commands.lua` |
| `Tracking`: which interrupts are on cooldown, per source; lanes (D-18) | `Cooldowns.lua`, `Lanes.lua` (a fixed place per interrupt of a known enemy) | `Bars/LaneWatch.lua` (lanes follow target and focus, rebuilt on `UNIT_PET` and `UNIT_FACTION`; cast line widths go to them) | `Sealed/Client.lua` `PlayerName`, `ClassOf`, `PetName`, `Hostile` | `Bar/Lane.lua` (dimmed icon, ring of comparison cells) |
| `Bars`: the bar (T-002) | `Layout.lua` (icon grid, shown by zone) | `BarModel.lua` (`View` with the name rule, `Test`, and `Used`: the port a detection calls) | `Bars/Client.lua` (time, zone, icons, timers) | `Bar/Icon.lua`, `Bar/Bar.lua` (handle, drag, redraw at the next expiry) |
| `Options`: the options panel (T-002), in the game's Settings window or its own window | — (edits through `Settings/Settings.lua`: `Option`, `Get`, `Set`, `SetTracked`) | — | — (`Bars/Client.lua` `SpellName`) | `Options/Widgets.lua` (check, slider with number box, choice, button), `Options/Options.lua` |
| `Minimap`: the minimap button (D-25) | — | — | — | `Minimap/MinimapButton.lua`; wired in `Composition/Minimap.lua` |
| `Feed`: the text feed under the bar (D-15) | `Lines.lua` (recent lines, expiry) | — (fed by `Sealed/LogFeed.lua`) | — | `Feed/FeedList.lua` |
| `Sealed`: recognising an enemy interrupt from combat log line widths, the production path (filter D-13, widths D-16, D-27); `/li proto` is its test window (D-11) | `Runs.lua` (ids as lo..hi runs), `LogFilter.lua` (our combat log filter, D-13), `Candidates.lua` (expected lines and widths, D-16) | `Watch.lua` (finished casts of target, focus, hostile nameplates), `LogFeed.lua` (combat log lines, D-12), `LogSetup.lua` (the filter set up by itself, D-17; written at logout), `WidthWatch.lua` (candidates for the width match, D-16), `Audit.lua` (`/li audit`, D-23), `FontWatch.lua` (the addon's own measuring fonts tried again, D-34; wired in `Composition/Fonts.lua`) | `Sealed/Client.lua` (secret-safe reads) | `Sealed/Cell.lua` (two bars, two clips), `Row.lua`, `WidthMatch.lua`, `LogLines.lua`, `Panel.lua`; `Setup/ReloadPrompt.lua` |
| `Probe`: `/li probe`, a recording of what the client reports (T-001) | `Describe.lua` (value to safe text), `Recorder.lua` (session, cap, counts) | `Events.lua` (what to listen to and keep), `Probe.lua` | `Calls.lua` (guarded calls), `Client.lua`, `Store.lua` (`LegacyInterruptsDB.probe`) | `Commands/Commands.lua` |

Add a row per feature as it appears.

**TOC load order:** layers inner to outer (Domain, Adapters, Application, Presentation, then
`LegacyInterrupts.lua` last); within a layer each file comes after every module it reads from `ns`.

## Rules

- Lua 5.1 syntax, formatted by StyLua, clean under Luacheck. `.luacheckrc` has no WoW globals on
  purpose: client access goes through the injected `api`.
- Every Lua file under `Domain/`, `Adapters/`, `Application/`, `Presentation/`, `Composition/` must be listed in the
  TOC (`dev.ps1` enforces it). Every `.lua`, `.ps1` and `.py` file is at most 300 lines.
- Version lives only in the TOC; code reads it with `C_AddOns.GetAddOnMetadata`.
- **Secret values.** Anything the client says about another unit may be secret. Ask `issecretvalue`
  before comparing, measuring, concatenating or saving a value; a secret is only passed on to a
  client function that accepts it. Never try to reveal one. Tests use `Fake.SECRET`, which raises
  when touched.
- Guard APIs that may not exist (`type(x) == "function"`). Never register
  `COMBAT_LOG_EVENT_UNFILTERED` (it raises "action blocked"). Don't work around protected actions.
- Offline tests prove logic, not client behavior. When a client fact matters, check it in game and
  write it down in `docs/forever-api.md` with the date and build. Unverified is `UNKNOWN`.
- Ask the maintainer before committing, pushing, tagging or publishing.

## Workflow

Start every session with the "Session start" steps in [.claude/workflow.md](.claude/workflow.md).
Task state lives only in task files under `docs/ledger/`; keep none of it in Claude memory.

```powershell
pwsh Tools/dev.ps1 link -AddOns 'D:\Games\World of Warcraft\_forever_\Interface\AddOns'   # done once
pwsh Tools/dev.ps1 check     # before every commit: format + lint + lines + TOC + tests + ledger
python Tools/ledger.py ready # what to work on next
pwsh Tools/dev.ps1 format    # fix formatting
```

Probe results are read from
`D:\Games\World of Warcraft\_forever_\WTF\Account\HOVSA\SavedVariables\LegacyInterrupts.lua` after
the owner has typed `/reload`.

## Release

As in `../summoner/CLAUDE.md`: bump `## Version` in the TOC, date the `CHANGELOG.md` entry,
`pwsh Tools/dev.ps1 package`, smoke test the zip in game, then commit and tag (maintainer).
