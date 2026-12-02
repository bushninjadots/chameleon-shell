#!/usr/bin/env python3
"""ai-usage.py [DAYS] — local AI usage per day, for the Zen start page wellbeing grid.

Sources (all local, read-only): Claude Code (~/.claude/projects/*/*.jsonl), Codex (~/.codex/sessions/**/*.jsonl),
OpenCode (~/.local/share/opencode/opencode.db), Antigravity (~/.gemini/antigravity-cli/conversations, file times only).
Active time = gaps of <= 5 min between a session's events, plus 1 min per burst. Per-file results are cached in
~/.cache/chameleon/ai-usage-cache.json keyed by (size, mtime), so only changed logs are re-read.
stdout: one JSON object {generated, days:[{date, tools:{name:{minutes, sessions, messages, tokens}}}], hours:[24], tools:[...]}
"""
import glob, json, os, sqlite3, sys, time
from datetime import datetime, timedelta

DAYS = max(1, min(30, int(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].isdigit() else 7))
HOME = os.path.expanduser("~")
CACHE = os.path.join(HOME, ".cache/chameleon/ai-usage-cache.json")
GAP = 300
since = (datetime.now() - timedelta(days=DAYS - 1)).replace(hour=0, minute=0, second=0, microsecond=0)
since_ts = since.timestamp()


def iso_ts(text):
    try:
        return datetime.fromisoformat(text.replace("Z", "+00:00")).timestamp()
    except Exception:
        return None


def summarise(events):
    """events: list of (ts, tokens, is_message) for one session -> {day: [seconds, messages, tokens, hour-buckets]}"""
    out = {}
    events.sort()
    prev = None
    for ts, tokens, is_msg in events:
        local = datetime.fromtimestamp(ts)
        day = local.strftime("%Y-%m-%d")
        d = out.setdefault(day, [0.0, 0, 0, [0.0] * 24])
        step = ts - prev if prev is not None and 0 <= ts - prev <= GAP else 60.0
        d[0] += step
        d[3][local.hour] += step
        d[1] += 1 if is_msg else 0
        d[2] += tokens
        prev = ts
    return out


def claude_file(path):
    events = []
    with open(path, "rb") as fh:
        for raw in fh:
            if b'"timestamp"' not in raw or (b'"assistant"' not in raw and b'"user"' not in raw):
                continue
            try:
                row = json.loads(raw)
            except Exception:
                continue
            ts = iso_ts(row.get("timestamp", ""))
            if ts is None:
                continue
            msg = row.get("message") if isinstance(row.get("message"), dict) else {}
            usage = msg.get("usage") or {}
            tokens = sum(int(usage.get(k) or 0) for k in ("input_tokens", "output_tokens", "cache_creation_input_tokens"))
            events.append((ts, tokens, row.get("type") == "assistant" and bool(usage)))
    return summarise(events)


def codex_file(path):
    events, last_total = [], 0
    with open(path, "rb") as fh:
        for raw in fh:
            try:
                row = json.loads(raw)
            except Exception:
                continue
            ts = iso_ts(row.get("timestamp", ""))
            if ts is None:
                continue
            payload = row.get("payload") or {}
            tokens, is_msg = 0, False
            if payload.get("type") == "token_count" and isinstance(payload.get("info"), dict):
                total = int((payload["info"].get("total_token_usage") or {}).get("total_tokens") or 0)
                tokens, last_total = max(0, total - last_total), max(total, last_total)
                is_msg = tokens > 0
            events.append((ts, tokens, is_msg))
    return summarise(events)


def cached(cache, key, path, reader):
    try:
        st = os.stat(path)
    except OSError:
        return {}
    if st.st_mtime < since_ts:
        return {}
    stamp = [st.st_size, int(st.st_mtime)]
    hit = cache.get(key)
    if hit and hit.get("stamp") == stamp:
        return hit["days"]
    try:
        days = reader(path)
    except Exception:
        days = {}
    cache[key] = {"stamp": stamp, "days": days}
    return days


def opencode():
    db = os.path.join(HOME, ".local/share/opencode/opencode.db")
    if not os.path.exists(db):
        return []
    try:
        con = sqlite3.connect(f"file:{db}?mode=ro", uri=True, timeout=2)
        rows = con.execute(
            "SELECT id, time_created, time_updated, tokens_input + tokens_output + tokens_cache_write FROM session_v2 "
            "WHERE time_updated >= ?", (int(since_ts * 1000),)).fetchall()
        msgs = dict(con.execute(
            "SELECT session_id, group_concat(time_created) FROM session_message WHERE time_created >= ? GROUP BY session_id",
            (int(since_ts * 1000),)).fetchall())
        con.close()
    except Exception:
        return []
    out = []
    for sid, created, updated, tokens in rows:
        stamps = sorted(int(x) / 1000 for x in (msgs.get(sid) or "").split(",") if x)
        if not stamps:
            stamps = [created / 1000, updated / 1000]
        per = tokens / max(1, len(stamps))
        out.append(summarise([(t, per, True) for t in stamps]))
    return out


def antigravity():
    out = []
    for path in glob.glob(os.path.join(HOME, ".gemini/antigravity-cli/conversations/*")):
        try:
            st = os.stat(path)
        except OSError:
            continue
        if st.st_mtime >= since_ts:
            out.append(summarise([(st.st_mtime, 0, True)]))
    return out


def main():
    try:
        with open(CACHE) as fh:
            cache = json.load(fh)
    except Exception:
        cache = {}
    per_tool = {"Claude Code": [], "Codex": [], "OpenCode": opencode(), "Antigravity": antigravity()}
    for path in glob.glob(os.path.join(HOME, ".claude/projects/*/*.jsonl")):
        per_tool["Claude Code"].append(cached(cache, "c:" + path, path, claude_file))
    for path in glob.glob(os.path.join(HOME, ".codex/sessions/**/*.jsonl"), recursive=True):
        per_tool["Codex"].append(cached(cache, "x:" + path, path, codex_file))
    live = {k for k in cache if os.path.exists(k[2:])}
    cache = {k: v for k, v in cache.items() if k in live}
    os.makedirs(os.path.dirname(CACHE), exist_ok=True)
    tmp = CACHE + ".tmp"
    with open(tmp, "w") as fh:
        json.dump(cache, fh)
    os.replace(tmp, CACHE)

    dates = [(since + timedelta(days=i)).strftime("%Y-%m-%d") for i in range(DAYS)]
    today = dates[-1]
    days = {d: {} for d in dates}
    hours = [0.0] * 24
    for tool, sessions in per_tool.items():
        for session in sessions:
            for day, (secs, msgs, tokens, buckets) in session.items():
                if day not in days:
                    continue
                t = days[day].setdefault(tool, {"minutes": 0.0, "sessions": 0, "messages": 0, "tokens": 0})
                t["minutes"] += secs / 60
                t["sessions"] += 1
                t["messages"] += msgs
                t["tokens"] += int(tokens)
                if day == today:
                    hours = [a + b / 60 for a, b in zip(hours, buckets)]
    for d in days.values():
        for t in d.values():
            t["minutes"] = round(t["minutes"], 1)
    print(json.dumps({
        "generated": int(time.time()),
        "tools": list(per_tool),
        "days": [{"date": d, "tools": days[d]} for d in dates],
        "hours": [round(h, 1) for h in hours],
    }))


if __name__ == "__main__":
    main()
