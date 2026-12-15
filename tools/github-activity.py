#!/usr/bin/env python3
"""github-activity.py — the signed-in GitHub user's contribution calendar, via `gh api graphql`.

Prints one JSON object: {ok, stale, login, total, todayCount, weekCount, currentStreak, longestStreak,
weeks: [{start, total}] (latest 20), days: [{date, count, level}] (latest 140, Sunday-aligned), fetchedAt}
or {ok: false, error}. Cached 15 min in ~/.cache/chameleon/github-activity.json (atomic); --force skips the
cache. On a failed fetch the cache is returned with stale: true. Used by services/GitActivityService.qml."""
from __future__ import annotations

import datetime as dt
import json
import os
import subprocess
import sys
import tempfile
import time
from pathlib import Path

CACHE = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "chameleon" / "github-activity.json"
TTL_S = 15 * 60
DAYS, WEEKS = 140, 20
LEVELS = {"NONE": 0, "FIRST_QUARTILE": 1, "SECOND_QUARTILE": 2, "THIRD_QUARTILE": 3, "FOURTH_QUARTILE": 4}
QUERY = ("query { viewer { login pullRequests(states: OPEN) { totalCount } contributionsCollection { contributionCalendar { totalContributions "
         "weeks { contributionDays { date contributionCount contributionLevel } } } } } }")


def write_atomic(path: Path, data: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=path.parent, prefix=".github-activity.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w") as fh:
            json.dump(data, fh)
        os.replace(tmp, path)
    except OSError:
        try:
            os.unlink(tmp)
        except OSError:
            pass


def read_cache() -> dict | None:
    try:
        data = json.loads(CACHE.read_text())
        return data if isinstance(data, dict) and data.get("ok") else None
    except (OSError, ValueError):
        return None


def summarise(login: str, total: int, raw_days: list[dict], today: dt.date, open_prs: int = 0) -> dict:
    """raw_days: [{date, contributionCount, contributionLevel}] in date order. Pure, testable."""
    days = [{"date": d["date"], "count": int(d.get("contributionCount") or 0),
             "level": LEVELS.get(d.get("contributionLevel"), 0)} for d in raw_days if d["date"] <= today.isoformat()]
    by_date = {d["date"]: d["count"] for d in days}
    # the latest 140 days ending on the Saturday of this week, so column 0 starts on a Sunday
    end = today + dt.timedelta(days=(5 - today.weekday()) % 7)
    start = end - dt.timedelta(days=DAYS - 1)
    grid = []
    for i in range(DAYS):
        day = start + dt.timedelta(days=i)
        key = day.isoformat()
        level = next((d["level"] for d in days if d["date"] == key), 0) if key in by_date else 0
        grid.append({"date": key, "count": by_date.get(key, 0), "level": level})
    weeks = [{"start": grid[w * 7]["date"], "total": sum(c["count"] for c in grid[w * 7:w * 7 + 7])} for w in range(WEEKS)]
    week_start = today - dt.timedelta(days=(today.weekday() + 1) % 7)   # this week's Sunday
    week_count = sum(c for d, c in by_date.items() if week_start.isoformat() <= d <= today.isoformat())
    # streaks over every day GitHub returned; today with 0 doesn't break the current streak yet
    ordered = sorted(by_date.items())
    longest = run = 0
    for _, c in ordered:
        run = run + 1 if c > 0 else 0
        longest = max(longest, run)
    current = 0
    cursor = today if by_date.get(today.isoformat(), 0) > 0 else today - dt.timedelta(days=1)
    while by_date.get(cursor.isoformat(), 0) > 0:
        current += 1
        cursor -= dt.timedelta(days=1)
    return {"ok": True, "stale": False, "login": login, "total": int(total), "openPrs": int(open_prs),
            "todayCount": by_date.get(today.isoformat(), 0), "weekCount": week_count,
            "currentStreak": current, "longestStreak": longest, "weeks": weeks, "days": grid,
            "fetchedAt": int(time.time())}


def fetch() -> dict:
    out = subprocess.run(["gh", "api", "graphql", "-f", "query=" + QUERY],
                         capture_output=True, text=True, timeout=30)
    if out.returncode != 0:
        raise RuntimeError((out.stderr or out.stdout).strip().splitlines()[-1] if (out.stderr or out.stdout).strip() else "gh failed")
    viewer = json.loads(out.stdout)["data"]["viewer"]
    cal = viewer["contributionsCollection"]["contributionCalendar"]
    prs = int((viewer.get("pullRequests") or {}).get("totalCount") or 0)
    raw = [d for w in cal["weeks"] for d in w["contributionDays"]]
    return summarise(viewer["login"], cal["totalContributions"], raw, dt.date.today(), prs)


def main(argv: list[str]) -> int:
    force = "--force" in argv
    cached = read_cache()
    if cached and not force and time.time() - cached.get("fetchedAt", 0) < TTL_S:
        print(json.dumps(cached))
        return 0
    try:
        data = fetch()
        write_atomic(CACHE, data)
    except FileNotFoundError:
        data = dict(cached, stale=True) if cached else {"ok": False, "error": "gh is not installed"}
    except (subprocess.SubprocessError, RuntimeError, ValueError, KeyError, TypeError) as exc:
        data = dict(cached, stale=True) if cached else {"ok": False, "error": str(exc)[:200]}
    print(json.dumps(data))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
