#!/usr/bin/env python3
"""sys-activity-seed.py — estimated minutes the machine was up per day over the last 140 days, from
`journalctl --list-boots`, to seed services/SystemActivityService.qml before it has its own history.
Prints {"ok": true, "days": {"YYYY-MM-DD": minutes}}; a boot spanning midnight is split across its days."""
from __future__ import annotations

import datetime as dt
import json
import re
import subprocess
import sys

DAYS = 140
STAMP = re.compile(r"(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})")


def parse(text: str, today: dt.date) -> dict[str, int]:
    """Pure: the --list-boots table → {date: minutes} for the last 140 days."""
    first = today - dt.timedelta(days=DAYS - 1)
    minutes: dict[str, float] = {}
    for line in text.splitlines():
        stamps = STAMP.findall(line)
        if len(stamps) < 2:
            continue
        try:
            start, end = (dt.datetime.strptime(s, "%Y-%m-%d %H:%M:%S") for s in stamps[:2])
        except ValueError:
            continue
        while start < end:
            midnight = dt.datetime.combine(start.date() + dt.timedelta(days=1), dt.time())
            stop = min(end, midnight)
            if start.date() >= first:
                key = start.date().isoformat()
                minutes[key] = minutes.get(key, 0) + (stop - start).total_seconds() / 60
            start = stop
    return {k: min(1440, round(v)) for k, v in sorted(minutes.items())}


def main() -> int:
    try:
        out = subprocess.run(["journalctl", "--list-boots", "--no-pager"], capture_output=True, text=True, timeout=20)
        text = out.stdout if out.returncode == 0 else ""
    except (subprocess.SubprocessError, OSError) as exc:
        print(json.dumps({"ok": False, "error": str(exc)[:200], "days": {}}))
        return 0
    print(json.dumps({"ok": True, "days": parse(text, dt.date.today())}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
