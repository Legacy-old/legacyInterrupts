# Source

- Upstream: https://github.com/mattpocock/skills, `skills/engineering/diagnosing-bugs/` at commit `4ae2317ddb22b046e26455e4f9c9b3aaaf62212d`
  (fetched 2026-11-07).
- License: MIT, Copyright (c) 2026 Matt Pocock. The full notice is in [LICENSE](LICENSE) and must stay
  with this skill.
- Files copied: `SKILL.md`, `scripts/hitl-loop.template.sh`. Not copied: the upstream `agents/` UI metadata file (unused here).
  Frontmatter is unchanged.

## Changes for this repo

- `SKILL.md`: added a "LegacyInterrupts mapping" section (offline Lua test as the usual loop; the owner in
  game as the human in the loop; client facts go to `docs/forever-api.md`; no PRs).
- `SKILL.md`: `GLOSSARY.md` -> `docs/glossary.md`; "ADRs" -> `docs/decisions.md`; "commit / PR
  message" -> "commit message and the task's Evidence".
- `scripts/hitl-loop.template.sh` is unchanged (a template; its steps are edited per use).
