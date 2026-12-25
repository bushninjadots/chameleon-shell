#!/usr/bin/env python3
"""launcher-files.py — Fast local directory browser & fuzzy file finder for Chameleon Launcher."""
import json
import os
import shutil
import subprocess
import sys


def fmt_size(n: int) -> str:
    for unit in ("B", "KB", "MB", "GB"):
        if n < 1024 or unit == "GB":
            return f"{n} B" if unit == "B" else f"{n:.1f} {unit}"
        n /= 1024.0
    return f"{n:.1f} GB"


def short_dir(path: str) -> str:
    home = os.path.expanduser("~")
    if path == home:
        return "~"
    if path.startswith(home + "/"):
        return "~/" + path[len(home) + 1 :]
    return path


def cmd_list(raw: str) -> list:
    raw = (raw or "~").strip() or "~"
    exp = os.path.expanduser(raw)
    if os.path.isdir(exp) and (raw.endswith("/") or raw in ("~", "/")):
        base_dir, filt = os.path.abspath(exp), ""
    else:
        base_dir = os.path.abspath(os.path.dirname(exp) or "/")
        filt = os.path.basename(exp)

    if not os.path.isdir(base_dir):
        return [{"kind": "WARN", "name": "Folder not found", "sub": short_dir(base_dir), "path": "", "file": True}]

    out = []
    if not filt:
        out.append({"kind": "OPEN", "fileKind": "open", "file": True, "smart": True,
                    "name": "Open " + short_dir(base_dir), "sub": "File manager", "path": base_dir})
        parent = os.path.dirname(base_dir)
        if parent and parent != base_dir:
            out.append({"kind": "DIR", "fileKind": "dir", "file": True, "smart": True,
                        "name": "..", "sub": "Parent · " + short_dir(parent), "path": parent})

    dirs, files = [], []
    q = filt.lower()
    show_hidden = filt.startswith(".")
    try:
        with os.scandir(base_dir) as it:
            for entry in it:
                name = entry.name
                if not show_hidden and name.startswith("."):
                    continue
                if q and q not in name.lower():
                    continue
                is_dir = False
                try:
                    is_dir = entry.is_dir(follow_symlinks=True)
                except OSError:
                    continue
                rank = 0 if (not q or name.lower().startswith(q)) else 1
                if is_dir:
                    dirs.append((rank, name.lower(), {
                        "kind": "DIR", "fileKind": "dir", "file": True, "smart": True,
                        "name": name + "/", "sub": "Folder", "path": entry.path
                    }))
                else:
                    sz = ""
                    try:
                        sz = fmt_size(entry.stat(follow_symlinks=False).st_size)
                    except OSError:
                        pass
                    files.append((rank, name.lower(), {
                        "kind": "FILE", "fileKind": "file", "file": True, "smart": True,
                        "name": name, "sub": sz or "File", "path": entry.path
                    }))
    except OSError as exc:
        return [{"kind": "WARN", "name": "Cannot read folder", "sub": str(exc), "path": "", "file": True}]

    dirs.sort(key=lambda x: (x[0], x[1]))
    files.sort(key=lambda x: (x[0], x[1]))
    items = [d[2] for d in dirs] + [f[2] for f in files]
    return (out + items)[:36]


def cmd_find(term: str) -> list:
    term = (term or "").strip()
    home = os.path.expanduser("~")
    if not term:
        defaults = [("Home ~", home), ("Documents", os.path.join(home, "Documents")),
                    ("Downloads", os.path.join(home, "Downloads")), ("Pictures", os.path.join(home, "Pictures")),
                    ("Config ~/.config", os.path.join(home, ".config"))]
        return [{"kind": "DIR", "fileKind": "dir", "file": True, "smart": True,
                 "name": label, "sub": short_dir(p), "path": p}
                for label, p in defaults if os.path.isdir(p)]

    fd_bin = shutil.which("fd") or shutil.which("fdfind")
    paths = []
    if fd_bin:
        try:
            res = subprocess.run(
                [fd_bin, "--max-results", "25", "--max-depth", "5", "--exclude", ".git", "--exclude", "node_modules", "--color", "never", "--fixed-strings", "--", term, home],
                capture_output=True, text=True, timeout=2.0
            )
            paths = [line.rstrip("/") for line in res.stdout.splitlines() if line.rstrip("/")]   # fd ends folders with "/"
        except Exception:
            paths = []
    if not paths:
        q = term.lower()
        for root_dir, dirnames, filenames in os.walk(home):
            dirnames[:] = [d for d in dirnames if not d.startswith(".") and d != "node_modules"]
            rel_depth = root_dir[len(home):].count(os.sep)
            if rel_depth >= 4:
                dirnames[:] = []
            for d in dirnames:
                if q in d.lower():
                    paths.append(os.path.join(root_dir, d))
            for f in filenames:
                if not f.startswith(".") and q in f.lower():
                    paths.append(os.path.join(root_dir, f))
            if len(paths) >= 25:
                break

    out = []
    for p in paths[:25]:
        is_dir = os.path.isdir(p)
        parent = short_dir(os.path.dirname(p))
        base = os.path.basename(p) or p
        out.append({
            "kind": "DIR" if is_dir else "FILE",
            "fileKind": "dir" if is_dir else "file",
            "file": True, "smart": True,
            "name": base + ("/" if is_dir else ""),
            "sub": parent,
            "path": p
        })
    return out


def main() -> int:
    mode = sys.argv[1] if len(sys.argv) > 1 else "list"
    arg = sys.argv[2] if len(sys.argv) > 2 else "~/"
    try:
        rows = cmd_find(arg) if mode == "find" else cmd_list(arg)
        print(json.dumps(rows))
        return 0
    except Exception as exc:
        print(json.dumps([{"kind": "WARN", "name": "File search error", "sub": str(exc), "path": "", "file": True}]))
        return 0


if __name__ == "__main__":
    raise SystemExit(main())
