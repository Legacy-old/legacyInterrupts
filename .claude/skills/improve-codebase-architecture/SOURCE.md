# Source

- Upstream: https://github.com/mattpocock/skills, `skills/engineering/improve-codebase-architecture/` at commit `4ae2317ddb22b046e26455e4f9c9b3aaaf62212d`
  (fetched 2026-11-07).
- License: MIT, Copyright (c) 2026 Matt Pocock. The full notice is in [LICENSE](LICENSE) and must stay
  with this skill.
- Files copied: `SKILL.md`, `HTML-REPORT.md`. Not copied: the upstream `agents/` UI metadata file (unused here).
  Frontmatter is unchanged, including `disable-model-invocation: true` (kept: the owner invokes it with `/improve-codebase-architecture`).

## Changes for this repo

- `SKILL.md`: added a "LegacyInterrupts mapping" section (candidates become ledger tasks; `CLAUDE.md` is the
  baseline).
- `SKILL.md`: `GLOSSARY.md` -> `docs/glossary.md`; ADRs and "ADR conflicts" -> decisions in
  `docs/decisions.md` and rules in `CLAUDE.md` (example `ADR-0007` -> `D-03`); offering an ADR ->
  offering a decision row that needs owner approval; the uninstalled `grilling` skill -> `grill-me`
  (which carries the same body, see `.claude/skills/grill-me/SOURCE.md`).
- `HTML-REPORT.md`: "ADR callout" -> "Decision callout". Everything else is unchanged.
