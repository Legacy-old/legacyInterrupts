"""PreToolUse hook for Write and Edit: deny a change that leaves a .lua, .ps1 or .py file of this
project longer than 300 lines (rule in CLAUDE.md; `pwsh Tools/dev.ps1 lines` checks the whole tree).

An edit that does not grow an already oversized file is allowed, so a split can proceed step by step.
Fails open: any error or unexpected input exits 0 with no output. Never prints file contents.
"""
import json
import os
import sys

LIMIT = 300
EXTENSIONS = {".lua", ".ps1", ".py"}
SKIPPED_DIRS = {".git", "dist", ".worktrees"}


def count_lines(text):
    """Physical lines, counted like PowerShell Get-Content: a final newline adds no line."""
    return text.count("\n") + (1 if text and not text.endswith("\n") else 0)


def in_scope(path):
    if os.path.splitext(path)[1].lower() not in EXTENSIONS:
        return False
    root = os.environ.get("CLAUDE_PROJECT_DIR")
    if not root:
        return True
    try:
        relative = os.path.relpath(os.path.abspath(path), os.path.abspath(root))
    except ValueError:
        return False  # another drive: not this project
    first = relative.replace("\\", "/").split("/")[0]
    return first != ".." and first not in SKIPPED_DIRS


def read(path):
    try:
        with open(path, encoding="utf-8", newline="") as handle:
            return handle.read()
    except FileNotFoundError:
        return ""


def lines_after(tool, tool_input, before):
    """Line count the file will have after the call, or None when it cannot be told."""
    if tool == "Write":
        content = tool_input.get("content")
        return count_lines(content) if isinstance(content, str) else None
    old, new = tool_input.get("old_string"), tool_input.get("new_string")
    if not isinstance(old, str) or not isinstance(new, str) or not old:
        return None
    if old in before:
        count = None if tool_input.get("replace_all") else 1
        return count_lines(before.replace(old, new) if count is None else before.replace(old, new, count))
    # Line endings may differ (CRLF file, LF strings): estimate from the newline delta.
    return count_lines(before) + new.count("\n") - old.count("\n")


def decide(payload):
    """Return a deny reason for one PreToolUse payload, or None to allow."""
    tool = payload.get("tool_name")
    tool_input = payload.get("tool_input")
    if tool not in ("Write", "Edit") or not isinstance(tool_input, dict):
        return None
    path = tool_input.get("file_path")
    if not isinstance(path, str) or not in_scope(path):
        return None
    before = read(path)
    after = lines_after(tool, tool_input, before)
    current = count_lines(before)
    if after is None or after <= LIMIT or after <= current:
        return None
    return (
        f"Line-limit hook: {path} would have {after} lines (limit {LIMIT}, now {current}). "
        "Split it along a single responsibility (CLAUDE.md, Architecture) instead of growing it."
    )


def main():
    try:
        payload = json.loads(sys.stdin.buffer.read().decode("utf-8-sig"))
        reason = decide(payload) if isinstance(payload, dict) else None
        if reason:
            sys.stdout.write(json.dumps({"hookSpecificOutput": {
                "hookEventName": "PreToolUse",
                "permissionDecision": "deny",
                "permissionDecisionReason": reason,
            }}))
            sys.stdout.flush()
    except BaseException:
        pass  # fail open: no output, exit 0


if __name__ == "__main__":
    main()
    sys.exit(0)
