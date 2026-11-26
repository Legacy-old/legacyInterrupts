# Workflow: one task, one reviewed local commit

The main Claude Code thread is the **Architect** on Claude Opus 5.5 (`claude-opus-5-5`, the owner's
model setting; never change it silently). Spawned roles are project agents in `.claude/agents/`; their
frontmatter fixes model, effort and tools. This is the only role table.

| Role | `subagent_type` | Model | Edits | May spawn | Use for |
|---|---|---|---|---|---|
| Architect | main thread | Opus 5.5 | ledger, decisions, small fixes | any role | Scoping, packets, decisions, integration, commits, the owner |
| Investigator | `investigator` | Haiku 5.5 | no | no | Reading: finding code, OmniBar, ForeverCast or Blizzard sources, read-only checks |
| Implementor | `implementor` | Sonnet 5.5 | yes | helpers | Common and simple development |
| Complex implementor | `implementor-complex` | Opus 5.5 | yes | helpers | Cross-layer work, wire protocol and sync, saved-variable migration, secure/combat code, restructuring, a failed Sonnet attempt |
| Reviewer | `reviewer` | Opus 5.5 | no | `investigator` | Independent PASS / CHANGES_REQUIRED / BLOCKED on the actual diff |

The Architect does work itself only when spawning would clearly cost more (one command, a one-line
fix, a ledger move, a commit). When unsure, delegate; pick the cheapest role that can do it well.

## Evidence (YOLO: you only look once)

- Inspect a source once, record what it showed (`path:line`, or command and result), and reuse that
  record while the source is unchanged. Do not re-read to re-confirm; do not re-run a check that
  already passed on the same tree.
- Every action rests on evidence: a file, a command result, a primary doc URL, or an owner decision.
  No guessing. Label inference as inference.
- In doubt, ask the actor who owns the fact: the owner for product and policy, the agent that
  produced a fact for that fact. Unknown client behavior is `UNKNOWN` in `docs/forever-api.md`.

## Agents and concurrency

- **Nesting.** The Architect spawns threads. A thread whose parent is the Architect may spawn helpers,
  one at a time; helpers cannot spawn (`CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH=2` in
  `.claude/settings.json`: Claude Code withholds `Agent` at the depth limit). Only roles with `Agent` in
  their `tools` can nest. A parent owns and verifies its helpers' output.
- **Cap.** At most 5 agents run at once, all depths counted (`CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS=5`
  backs it up). Reserve a slot for every running parent that may nest.
- **No interference.** Each task owns `paths` globs in its frontmatter. `python Tools/ledger.py move
  T-NNN active` refuses a task whose paths overlap an active task's, and `ready` lists blocked tasks
  with the reason. One writer per file, always. Ledger task files and the index belong to the Architect.
- **Minimum context (packet rule).** Every parent, at every depth, passes only what the child needs:
  a self-contained packet with `path:line` pointers and established facts, never conversation history.

## Session start

1. `git status` and `git log --oneline -5`. Never discard or stash the owner's uncommitted work.
2. `python Tools/ledger.py ready`, then the active tasks and the last completed task's `## Handoff`.
3. `docs/decisions.md` for decisions and open questions that touch the task.
4. State the actual situation (what is done, what is next, what blocks) before acting.

## Task flow

1. **Scope.** Take the first task from `python Tools/ledger.py ready`. Make sure it has an objective,
   owned `paths`, scope and testable acceptance. When the objective or a design choice is unclear,
   run the `grill-me` skill (`.claude/skills/grill-me/`) with the owner before writing the packet.
   `python Tools/ledger.py move T-NNN active`.
2. **Investigate (optional).** Send an `investigator` a narrow question with a word limit. Settle
   uncertainty before implementation; product choices go to the owner.
3. **Implement.** Send the packet to `implementor` or, for complex work, `implementor-complex`. It
   implements the smallest complete change with tests, runs `pwsh Tools/dev.ps1 check`, and returns
   changed files and results. It does not commit.
4. **Integrate.** The Architect reads the diff and the check output, fixes scope gaps, and makes sure
   README, CHANGELOG, `docs/forever-api.md` and `docs/decisions.md` match the change.
5. **Review.** Send the `reviewer` the task path and the diff range. Never the agent that wrote the
   code. CHANGES_REQUIRED goes back to step 3.
6. **Close.** Fill Evidence, Review and Handoff, `move T-NNN completed`, run `pwsh Tools/dev.ps1
   check`, and make one local commit `T-NNN: <title>`.
7. **Next.** Fill free slots with ready, non-overlapping tasks while the owner has said to continue;
   otherwise stop and report.

Skills (`.claude/skills/`): the Architect invokes them; implementors have no `Skill` tool, so their packet
lists `.claude/skills/<name>/SKILL.md` under Context to read. `tdd` for implementation with tests (seams
come from the packet), `diagnosing-bugs` for bug tasks; `codebase-design` for interface or seam design; `domain-modeling`
when terms or decisions change (`docs/glossary.md`, `docs/decisions.md`); `prototype` for a design
question a throwaway answers; `improve-codebase-architecture` only when the owner asks.

After one failed repair, re-investigate (and consider `implementor-complex`) instead of retrying.
After three review rounds, re-scope with the owner. Never weaken a test to pass review.

## Delegation packet

```text
Task: T-NNN (docs/ledger/active/<file>) — role, model
Objective / non-goals:
Established facts (with sources) and open unknowns:
Allowed files: (the task's paths, or a subset)
Acceptance: (copy the task's checklist)
Checks to run: pwsh Tools/dev.ps1 check (+ focused tests)
Context to read: (exact paths and line ranges)
Helpers: none | one at a time, role
Stop and report if: (scope change, unknown client behavior, failing check you cannot fix)
Return: changed files, check output summary, open risks — under N words.
```

## Handoff (task `## Handoff` at close, or `IN PROGRESS` before stopping mid-task)

```text
Task-close checkpoint: COMPLETED | IN PROGRESS | BLOCKED
Role/model: Architect Opus 5.5; <roles and models used>
Changed: <paths>
Checks: <commands and results; say what was not run>
Review: PASS (<reviewer>) | n/a for IN PROGRESS
Not verified: <in-game checks still open>
Commit subject: T-NNN: <title>
Next lookup: <next ready task id and path, or what blocks it>
```

## Definition of done

Acceptance boxes ticked with evidence, `dev.ps1 check` passing, docs updated where behavior changed,
reviewer PASS on the integrated diff, task in `completed/` with its handoff, index regenerated, and
one local commit. Offline tests never prove client behavior: in-game checks stay listed as
"Not verified" until the owner reports them, then go into `docs/forever-api.md`.
