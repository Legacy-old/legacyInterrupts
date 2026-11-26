---
name: prototype
description: Build a throwaway prototype to answer a design question. Use when the user wants to sanity-check whether a state model or logic feels right, or explore what a UI should look like.
---

# Prototype

## LegacyInterrupts mapping

There is no issue tracker: read "issue" as the task file under `docs/ledger/`, and "main" as the task's commit. Whether to keep the prototype on a throwaway branch is the owner's call (rule 6); `LOGIC.md` and `UI.md` follow that wording. Keep prototype files out of `Domain/`, `Adapters/`, `Application/` and `Presentation/` (`dev.ps1 check` requires Lua files there in the TOC) and keep any `.lua`, `.ps1` or `.py` file at most 300 lines. A logic prototype as one HTML file works as written. `UI.md` assumes a web app (routes, `?variant=`); the addon's UI is client frames, so an HTML mock can compare layouts but the real look must be checked in game. Never push or publish a prototype.

A prototype is **throwaway code that answers a question**. The question decides the shape.

## Pick a branch

Identify which question is being answered, using the user's prompt, the surrounding code, or by asking if the user is around:

- **"Does this logic / state model feel right?"** → [LOGIC.md](LOGIC.md). Build a single shareable HTML file (free-play buttons plus tabbed guided walkthroughs) that pushes the state machine through cases that are hard to reason about on paper, and that a non-developer can drive.
- **"What should this look like?"** → [UI.md](UI.md). Generate several radically different UI variations on a single route, switchable via a URL search param and a floating bottom bar.

The two branches produce very different artifacts, so getting this wrong wastes the whole prototype. If the question is genuinely ambiguous and the user isn't reachable, default to whichever branch better matches the surrounding code (a backend module → logic; a page or component → UI) and state the assumption at the top of the prototype.

## Rules that apply to both

1. **Throwaway from day one, and clearly marked as such.** Locate the prototype code close to where it will actually be used (next to the module or page it's prototyping for) so context is obvious, but name it so a casual reader can see it's a prototype, not production. For throwaway UI routes, obey whatever routing convention the project already uses; don't invent a new top-level structure.
2. **Trivial to run.** A UI prototype starts from one command in the project's task runner: `pnpm <name>`, `python <path>`, `bun <path>`, etc. A logic demo is a single HTML file the user double-clicks. Either way, no thinking required to start it.
3. **No persistence by default.** State lives in memory. Persistence is the thing the prototype is _checking_, not something it should depend on. If the question explicitly involves a database, hit a scratch DB or a local file with a clear "PROTOTYPE, wipe me" name.
4. **Skip the polish.** No tests, no error handling beyond what makes the prototype _runnable_, no abstractions. The point is to learn something fast.
5. **Surface the state.** After every action (logic) or on every variant switch (UI), print or render the full relevant state so the user can see what changed.
6. **Capture it when done.** Fold any validated decision into the real code, then capture the prototype itself as a **primary source**: keep it out of the task's commit and leave a context pointer to where it lives (a throwaway branch only if the owner asks for one, otherwise a scratch path) in the ledger task file under `docs/ledger/`. Capture the answer too (the verdict and the question it settled) in the task's Evidence or the commit message. The task's commit keeps only the validated decision.
