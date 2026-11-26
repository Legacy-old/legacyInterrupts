# Source

- Upstream: https://github.com/mattpocock/skills, `skills/engineering/tdd/` at commit `4ae2317ddb22b046e26455e4f9c9b3aaaf62212d`
  (fetched 2026-11-07).
- License: MIT, Copyright (c) 2026 Matt Pocock. The full notice is in [LICENSE](LICENSE) and must stay
  with this skill.
- Files copied: `SKILL.md`, `tests.md`, `mocking.md`. Not copied: the upstream `agents/` UI metadata file (unused here).
  Frontmatter is unchanged.

## Changes for this repo

- `SKILL.md`: added a "LegacyInterrupts mapping" section (offline Lua tests, fakes for the injected ports,
  where seams come from in the role flow, no issue tracker).
- `SKILL.md`: `GLOSSARY.md` -> `docs/glossary.md`; "ADRs" -> decisions in `docs/decisions.md`; the
  uninstalled `code-review` skill -> refactoring as a separate step after green, or a Reviewer
  CHANGES_REQUIRED (`.claude/workflow.md`).
- `tests.md` and `mocking.md` are unchanged (TypeScript examples; the mapping says so).
