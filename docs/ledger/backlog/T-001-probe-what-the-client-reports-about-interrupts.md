---
id: "T-001"
title: "Probe what the client reports about interrupts"
status: "backlog"
priority: "P1"
depends_on: []
paths: ["Domain/**", "Adapters/**", "Application/**", "Presentation/**", "Tests/**", "LegacyInterrupts.lua", "LegacyInterrupts.toc"]
---

# T-001 — Probe what the client reports about interrupts

## Objective

Bootstrap the repository from `../summoner` and ship `/li probe`: one command that records what the
Forever client reports around interrupts, so the tracker is designed on observed facts (D-03, D-07;
Q-01 to Q-04 in `docs/decisions.md`). Non-goals: any bar, any tracking.

## Scope

The probe feature in all four layers, the composition root, the TOC and their tests (`paths`).

## Acceptance

- [x] `/li probe` starts and stops a recording; `/li mark <note>` notes a moment
- [x] A secret value is never compared, measured or saved (tests use `Fake.SECRET`)
- [x] `COMBAT_LOG_EVENT_UNFILTERED` is never registered
- [x] `pwsh Tools/dev.ps1 check` passes
- [ ] The owner has run it in a duel (landed and missed interrupts), against a creature that
      interrupts, and in a battleground; results are in `docs/forever-api.md` under Observations
- [ ] Q-01 to Q-04 answered from the recording

## Evidence

2026-11-26: `pwsh Tools/dev.ps1 check` PASS (5 test files, 26 tests). Junction created at
`D:\Games\World of Warcraft\_forever_\Interface\AddOns\LegacyInterrupts`. Not run in game.

## Review

PENDING. No independent review yet.

## Handoff

Task-close checkpoint: IN PROGRESS
Role/model: built in the bootstrap session (single thread)
Changed: whole repository (first content), nothing committed
Checks: dev.ps1 check PASS; not run in the client
Not verified: that the addon loads on Forever; every line the probe records
Next lookup: read `WTF\Account\HOVSA\SavedVariables\LegacyInterrupts.lua` after the owner's run