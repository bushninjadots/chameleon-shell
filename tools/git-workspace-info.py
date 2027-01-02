#!/usr/bin/env python3
"""git-workspace-info.py — status of the local git repos the user works in, for services/GitActivityService.qml.

Scans ~/.config/quickshell/chameleon, ~/Projects/* and the paths in ~/.config/chameleon/git-repos.json (a JSON
array) if it exists. Skips linked worktrees (.git is a file) that are clean. Prints
{ok, repos: [{name, path, branch, ahead, behind, staged, modified, untracked, stashes, dirty, lastCommitTs,
commits: [{hash, subject, age}]}] (dirty first, then most recent commit; at most 10), localGitDays: {"YYYY-MM-DD": n}}
where localGitDays counts commits over the last 140 days across every discovered repo.

A folder can bring Git settings of its own that name a program to run (a project unzipped with its .git in it), and here
nobody chose to run one. So those settings are off, and Git neither downloads nor looks into submodules, which have
settings of their own."""
from __future__ import annotations

import functools
import json
import os
import subprocess
import sys
from pathlib import Path

HOME = Path.home()
MAX_REPOS = 10
GIT = ["git", "-c", "core.quotepath=off", "--no-optional-locks"]
OFF = [("core.fsmonitor", "false"), ("core.hooksPath", "/dev/null"), ("log.showSignature", "false")]
NO_DOWNLOADS = {"GIT_NO_LAZY_FETCH": "1", "GIT_ALLOW_PROTOCOL": "none", "GIT_TERMINAL_PROMPT": "0"}


@functools.cache
def own_filters(path: Path) -> list[tuple[str, str]]:
    """The file filters this folder brings itself, switched off. The user's own (Git LFS in ~/.gitconfig) stay on."""
    out = subprocess.run(["git", "-C", str(path), "config", "--show-scope", "--includes", "--name-only", "-z",
                          "--get-regexp", r"^filter\."], capture_output=True, text=True, timeout=5)
    if out.returncode not in (0, 1):      # 1: there are none
        raise OSError("git config could not be read")
    words = out.stdout.split("\0")
    names = {key[:key.rindex(".")] for scope, key in zip(words[::2], words[1::2]) if scope in ("local", "worktree")}
    return [(f"{name}.{what}", value) for name in sorted(names)
            for what, value in (("clean", ""), ("smudge", ""), ("process", ""), ("required", "false"))]


def environment(path: Path) -> dict:
    """Git's settings by environment: unlike `-c name=value`, a name with "=" in it cannot slip through."""
    env = {**os.environ, **NO_DOWNLOADS}
    settings = OFF + own_filters(path)
    env["GIT_CONFIG_COUNT"] = str(len(settings))
    for i, (key, value) in enumerate(settings):
        env[f"GIT_CONFIG_KEY_{i}"], env[f"GIT_CONFIG_VALUE_{i}"] = key, value
    return env


def git(path: Path, *args: str, timeout: float = 5) -> str | None:
    try:
        out = subprocess.run([*GIT, "-C", str(path), *args], capture_output=True, text=True, timeout=timeout, env=environment(path))
        return out.stdout if out.returncode == 0 else None
    except (subprocess.SubprocessError, OSError):
        return None


def candidates() -> list[Path]:
    paths = [HOME / ".config/quickshell/chameleon"]
    projects = HOME / "Projects"
    if projects.is_dir():
        paths += sorted(p for p in projects.iterdir() if p.is_dir() and not p.name.startswith("."))
    extra = HOME / ".config/chameleon/git-repos.json"
    try:
        listed = json.loads(extra.read_text())
        if isinstance(listed, list):
            paths += [Path(os.path.expanduser(str(p))) for p in listed if isinstance(p, str)]
    except (OSError, ValueError):
        pass
    seen, out = set(), []
    for p in paths:
        try:
            real = p.resolve()
        except OSError:
            continue
        if real not in seen and (real / ".git").exists():
            seen.add(real)
            out.append(real)
    return out


def parse_status(text: str) -> dict:
    """`git status --porcelain=v2 --branch` → branch, ahead, behind, staged, modified, untracked. Pure, testable."""
    info = {"branch": "", "ahead": 0, "behind": 0, "staged": 0, "modified": 0, "untracked": 0}
    for line in text.splitlines():
        if line.startswith("# branch.head "):
            info["branch"] = line[14:]
        elif line.startswith("# branch.ab "):
            parts = line.split()
            info["ahead"], info["behind"] = abs(int(parts[2])), abs(int(parts[3]))
        elif line[:2] in ("1 ", "2 "):
            xy = line[2:4]
            info["staged"] += xy[0] != "."
            info["modified"] += xy[1] != "."
        elif line.startswith("u "):
            info["modified"] += 1
        elif line.startswith("? "):
            info["untracked"] += 1
    if info["branch"] == "(detached)":
        info["branch"] = "detached"
    return info


def repo_info(path: Path) -> dict | None:
    status = git(path, "status", "--porcelain=v2", "--branch", "--ignore-submodules=dirty")
    if status is None:
        return None
    info = parse_status(status)
    dirty = info["staged"] + info["modified"] + info["untracked"] > 0
    if (path / ".git").is_file() and not dirty:
        return None                       # a clean linked worktree adds nothing
    stash = git(path, "stash", "list")
    log = git(path, "log", "-12", "--format=%h%x1f%s%x1f%cr%x1f%ct") or ""
    commits, last_ts = [], 0
    for line in log.splitlines():
        h, s, age, ts = (line.split("\x1f") + ["", "", "", "0"])[:4]
        commits.append({"hash": h, "subject": s, "age": age})
        last_ts = max(last_ts, int(ts or 0))
    return {"name": path.name, "path": str(path), **info,
            "stashes": len(stash.splitlines()) if stash else 0, "dirty": dirty,
            "lastCommitTs": last_ts, "commits": commits}


def local_days(paths: list[Path]) -> dict[str, int]:
    days: dict[str, int] = {}
    for p in paths:
        out = git(p, "log", "--all", "--since=140 days ago", "--format=%cs", timeout=10) or ""
        for d in out.split():
            days[d] = days.get(d, 0) + 1
    return days


def main() -> int:
    paths = candidates()
    repos = [r for r in (repo_info(p) for p in paths) if r]
    repos.sort(key=lambda r: (not r["dirty"], -r["lastCommitTs"]))
    print(json.dumps({"ok": True, "repos": repos[:MAX_REPOS], "localGitDays": local_days(paths)}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
