# Source

- Upstream: https://github.com/mattpocock/skills, `skills/engineering/domain-modeling/` at commit `4ae2317ddb22b046e26455e4f9c9b3aaaf62212d`
  (fetched 2026-11-07).
- License: MIT, Copyright (c) 2026 Matt Pocock. The full notice is in [LICENSE](LICENSE) and must stay
  with this skill.
- Files copied: `SKILL.md`, `ADR-FORMAT.md`, `GLOSSARY-FORMAT.md`. Not copied: the upstream `agents/` UI metadata file (unused here).
  Frontmatter is unchanged.

## Changes for this repo

- No `setup-matt-pocock-skills` config exists here, so the documented paths are remapped: glossary
  `GLOSSARY.md` -> `docs/glossary.md` (created lazily, single context); ADRs in `docs/adr/` -> rows
  `D-NN` in the `docs/decisions.md` table, added only after the owner agrees.
- `SKILL.md`: added a "LegacyInterrupts mapping" section; rewrote the "File structure" section (dropped the
  multi-context `GLOSSARY-MAP.md` tree); renamed the file in the text and the description; the
  heading "Update GLOSSARY.md inline" -> "Update the glossary inline".
- `ADR-FORMAT.md`: new intro, template (a table row) and numbering for `docs/decisions.md`; the
  Status option now lives in the decision text. "When to offer an ADR" is unchanged.
- `GLOSSARY-FORMAT.md`: title and file name; the "Single vs multi-context repos" section is replaced
  by a single-context note.
