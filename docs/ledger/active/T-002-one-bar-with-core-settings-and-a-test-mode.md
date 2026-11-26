---
id: "T-002"
title: "One bar with core settings and a test mode"
status: "active"
priority: "P1"
depends_on: []
paths: ["Domain/**", "Adapters/**", "Application/**", "Presentation/**", "Tests/**", "LegacyInterrupts.lua", "LegacyInterrupts.toc"]
---

# T-002 — One bar with core settings and a test mode

## Objective

The bar of D-06, independent of how an interrupt is detected: icons with cooldowns, one movable bar,
core settings, a test mode. `BarModel:Used(interrupt, source)` is the port a detection will call.
Non-goals: detecting interrupts, more bars. The owner added names per caster and the options panel on 2026-11-26.

## Scope

Settings, Tracking and Bars in all layers, the commands, the composition root, the TOC, tests.

## Acceptance

- [x] `/li test` shows every interrupt on cooldown; icons leave when their time is up
- [x] Size, columns, padding, grow direction, names, show unused, world and battleground visibility
- [x] Lock, unlock, drag by the handle, position saved, `/li reset`
- [x] The probe still works and the bar keeps its events when the probe stops
- [x] One icon per player who used an interrupt; names shown when an interrupt repeats (`names auto`)
- [x] Options panel (`/li`): all settings, per-interrupt switches, test and reset buttons
- [x] Sliders with a number box for size, columns and padding; players / creatures / both (D-10)
- [x] Sealed id prototype window, `/li proto` (D-11); its in-game questions are in `docs/forever-api.md`
- [x] `pwsh Tools/dev.ps1 check` passes
- [ ] In-game checks of `docs/forever-api.md` ("APIs the bar uses") done by the owner

## Evidence

2026-11-26: `pwsh Tools/dev.ps1 check` PASS (17 test files, 152 tests; four fonts). Not run in game.

## Review

PENDING. No independent review yet.

## Handoff

Task-close checkpoint: IN PROGRESS
Role/model: built in the bootstrap session (single thread)
Changed: Domain/Settings, Domain/Tracking, Domain/Bars, Application/Bars, Adapters/Bars,
Presentation/Bar, Presentation/Commands, LegacyInterrupts.lua, the TOC, tests, docs
Checks: dev.ps1 check PASS; not run in the client
Not verified: everything visual (pictures, swipe, countdown, drag) and SetCooldown in combat
Next lookup: owner's in-game report; then an options panel task, and T-001's duel recording