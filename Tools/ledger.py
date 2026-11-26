#!/usr/bin/env python3
"""Task ledger. Task files under docs/ledger/<state>/ are the only source of task state;
docs/ledger/index.md is a generated view. Standard library only.

    python Tools/ledger.py new "Title" [--priority P2] [--depends T-001,T-002] [--paths "A/**,B.lua"]
    python Tools/ledger.py move T-004 active|completed|backlog
    python Tools/ledger.py ready      # startable tasks in pick order, then blocked ones with the reason
    python Tools/ledger.py render     # regenerate docs/ledger/index.md
    python Tools/ledger.py check      # validate tasks, active overlap, and that the index is fresh

Frontmatter is one `key: <JSON value>` per line between `---` markers (not general YAML).
`paths` lists the globs a task owns (relative to the repo root); two active tasks may not overlap.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

from ledger_graph import STATES, active, blocked, conflicts, ready, render_index

ROOT = Path(__file__).resolve().parents[1]
LEDGER = ROOT / "docs" / "ledger"
INDEX = LEDGER / "index.md"
TEMPLATE = LEDGER / "TEMPLATE.md"
PRIORITIES = ("P1", "P2", "P3")
REQUIRED = ("id", "title", "status", "priority", "depends_on", "paths")
WIP_LIMIT = 3


class LedgerError(Exception):
    pass


def parse(path: Path) -> dict:
    text = path.read_text(encoding="utf-8")
    parts = text.split("---\n", 2)
    if not text.startswith("---\n") or len(parts) != 3:
        raise LedgerError(f"{path.name}: missing or unclosed frontmatter")
    meta = {}
    for line in parts[1].splitlines():
        if not line.strip():
            continue
        key, sep, value = line.partition(":")
        key = key.strip()
        if not sep or key in meta:
            raise LedgerError(f"{path.name}: bad or duplicate key: {line}")
        try:
            meta[key] = json.loads(value.strip())
        except json.JSONDecodeError as exc:
            raise LedgerError(f"{path.name}: value is not JSON: {line}") from exc
    missing = [key for key in REQUIRED if key not in meta]
    if missing:
        raise LedgerError(f"{path.name}: missing {missing}")
    if not re.fullmatch(r"T-\d{3}", str(meta["id"])):
        raise LedgerError(f"{path.name}: id must look like T-001")
    if meta["status"] != path.parent.name:
        raise LedgerError(f"{path.name}: status {meta['status']!r} but file is in {path.parent.name}/")
    if meta["priority"] not in PRIORITIES:
        raise LedgerError(f"{path.name}: priority must be one of {PRIORITIES}")
    for key in ("depends_on", "paths"):
        if not isinstance(meta[key], list) or not all(isinstance(v, str) and v.strip() for v in meta[key]):
            raise LedgerError(f"{path.name}: {key} must be a list of non-empty strings")
    meta["path"] = path
    meta["body"] = parts[2]
    return meta


def load() -> dict[str, dict]:
    tasks: dict[str, dict] = {}
    for state in STATES:
        for path in sorted((LEDGER / state).glob("T-*.md")):
            task = parse(path)
            if task["id"] in tasks:
                raise LedgerError(f"duplicate id {task['id']}")
            tasks[task["id"]] = task
    for task in tasks.values():
        for dep in task["depends_on"]:
            if dep not in tasks:
                raise LedgerError(f"{task['id']} depends on unknown {dep}")
    return tasks


def write_index(tasks: dict) -> None:
    INDEX.write_text(render_index(tasks), encoding="utf-8", newline="\n")


def split_list(value: str) -> list[str]:
    return [item.strip() for item in value.split(",") if item.strip()] if value else []


def slug(title: str) -> str:
    return re.sub(r"[^a-z0-9]+", "-", title.lower()).strip("-")[:60]


def cmd_new(args, tasks):
    number = max((int(t[2:]) for t in tasks), default=0) + 1
    task_id = f"T-{number:03d}"
    depends = split_list(args.depends)
    for dep in depends:
        if dep not in tasks:
            raise LedgerError(f"unknown dependency {dep}")
    body = TEMPLATE.read_text(encoding="utf-8").split("---\n", 2)[2]
    front = {
        "id": task_id,
        "title": args.title,
        "status": "backlog",
        "priority": args.priority,
        "depends_on": depends,
        "paths": split_list(args.paths),
    }
    header = "".join(f"{k}: {json.dumps(v, ensure_ascii=False)}\n" for k, v in front.items())
    path = LEDGER / "backlog" / f"{task_id}-{slug(args.title)}.md"
    text = f"---\n{header}---\n" + body.replace("T-NNN — Title", f"{task_id} — {args.title}")
    path.write_text(text, encoding="utf-8", newline="\n")
    write_index(load())
    print(path.relative_to(ROOT))


def cmd_move(args, tasks):
    task = tasks.get(args.id)
    if not task:
        raise LedgerError(f"unknown task {args.id}")
    if args.state == "active" and task["status"] != "active":
        if len(active(tasks)) >= WIP_LIMIT:
            raise LedgerError(f"WIP limit {WIP_LIMIT} reached; finish an active task first")
        waiting = [d for d in task["depends_on"] if tasks[d]["status"] != "completed"]
        if waiting:
            raise LedgerError(f"{args.id} waits for {', '.join(waiting)}")
        if not task["paths"]:
            raise LedgerError(f"{args.id} has no owned paths; add `paths` to its frontmatter first")
        clash = conflicts(task, active(tasks))
        if clash:
            raise LedgerError(f"{args.id} paths overlap active {'; '.join(clash)}; wait or narrow the paths")
    old = task["path"]
    text = old.read_text(encoding="utf-8")
    text = re.sub(r'^status: ".*"$', f'status: "{args.state}"', text, count=1, flags=re.M)
    new = LEDGER / args.state / old.name
    new.write_text(text, encoding="utf-8", newline="\n")
    if new != old:
        old.unlink()
    write_index(load())
    print(new.relative_to(ROOT))


def cmd_ready(args, tasks):
    for task in ready(tasks):
        print(f"{task['id']}  {task['status']:<8} {task['priority']}  {task['title']}")
    rows = blocked(tasks)
    if rows:
        print("blocked:")
        for task, reasons in rows:
            print(f"{task['id']}  {task['priority']}  {task['title']}: {'; '.join(reasons)}")


def cmd_render(args, tasks):
    write_index(tasks)


def cmd_check(args, tasks):
    for task in active(tasks):
        clash = conflicts(task, active(tasks))
        if clash:
            raise LedgerError(f"active {task['id']} paths overlap active {'; '.join(clash)}")
    if not INDEX.exists() or INDEX.read_text(encoding="utf-8") != render_index(tasks):
        raise LedgerError("docs/ledger/index.md is stale; run: python Tools/ledger.py render")
    print(f"ledger ok: {len(tasks)} tasks")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    new = sub.add_parser("new")
    new.add_argument("title")
    new.add_argument("--priority", default="P2", choices=PRIORITIES)
    new.add_argument("--depends", default="")
    new.add_argument("--paths", default="", help="comma-separated globs the task owns")
    move = sub.add_parser("move")
    move.add_argument("id")
    move.add_argument("state", choices=STATES)
    for name in ("ready", "render", "check"):
        sub.add_parser(name)
    args = parser.parse_args()
    commands = {"new": cmd_new, "move": cmd_move, "ready": cmd_ready, "render": cmd_render, "check": cmd_check}
    try:
        for state in STATES:
            (LEDGER / state).mkdir(parents=True, exist_ok=True)
        commands[args.command](args, load())
    except LedgerError as exc:
        print(f"ledger: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
