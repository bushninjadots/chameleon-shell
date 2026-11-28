#!/usr/bin/env python3
import datetime
import json
import os
import subprocess
import sys


def run(cmd, timeout=5):
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return r.returncode, r.stdout
    except Exception:
        return 1, ""


def main():
    if len(sys.argv) < 3:
        print("[]")
        return
    try:
        cfg = json.loads(sys.argv[1])
    except Exception:
        print("[]")
        return

    cache_path = sys.argv[2]
    out = []
    today = datetime.date.today()
    days = [(today - datetime.timedelta(days=i)).isoformat() for i in range(13, -1, -1)]

    for item in cfg:
        slug = item if isinstance(item, str) else str(item.get("slug", ""))
        raw_path = "" if isinstance(item, str) else str(item.get("path", ""))
        path = os.path.expanduser(raw_path) if raw_path else ""
        name = slug.split("/")[-1] if slug else (os.path.basename(path) if path else "repo")
        branch, dirty, unpushed = "main", 0, 0
        commits = {d: 0 for d in days}

        if path and os.path.isdir(os.path.join(path, ".git")):
            rc, st = run(["git", "-C", path, "status", "--porcelain", "-b"], 3)
            if rc == 0:
                lines = st.splitlines()
                if lines and lines[0].startswith("## "):
                    hdr = lines[0][3:]
                    branch = hdr.split("...")[0].split(" ")[0]
                    if "ahead " in hdr:
                        try:
                            unpushed = int(hdr.split("ahead ")[1].split("]")[0].split(",")[0])
                        except Exception:
                            pass
                dirty = sum(1 for l in lines[1:] if l.strip())
            rc2, gl = run(["git", "-C", path, "log", "--since=14 days ago", "--format=%ad", "--date=short"], 3)
            if rc2 == 0:
                for d in gl.splitlines():
                    d = d.strip()
                    if d in commits:
                        commits[d] += 1

        open_prs, open_issues, ci_status = 0, 0, "success"
        if slug:
            rc, rj = run(["gh", "api", f"repos/{slug}", "--jq", "{issues:.open_issues_count}"], 5)
            if rc == 0:
                try:
                    open_issues = int(json.loads(rj).get("issues", 0))
                except Exception:
                    pass
            rc, pj = run(["gh", "api", f"repos/{slug}/pulls?state=open&per_page=30", "--jq", "length"], 5)
            if rc == 0:
                try:
                    open_prs = int(pj.strip())
                except Exception:
                    pass
            open_issues = max(0, open_issues - open_prs)
            rc, cj = run(
                ["gh", "api", f"repos/{slug}/actions/runs?per_page=1", "--jq", ".workflow_runs[0] | [.status, .conclusion] | @tsv"],
                5,
            )
            if rc == 0 and cj.strip():
                parts = cj.strip().split("\t")
                st_v = parts[0] if len(parts) > 0 else ""
                co_v = parts[1] if len(parts) > 1 else ""
                if st_v in ("queued", "in_progress"):
                    ci_status = "pending"
                elif co_v in ("failure", "timed_out", "cancelled"):
                    ci_status = "failure"
                else:
                    ci_status = "success"

        out.append({
            "slug": slug,
            "name": name,
            "path": raw_path,
            "expandedPath": path,
            "branch": branch,
            "dirtyCount": dirty,
            "unpushedCount": unpushed,
            "openPRs": open_prs,
            "openIssues": open_issues,
            "ciStatus": ci_status,
            "commits14d": [commits[d] for d in days],
        })

    payload = {"ts": int(datetime.datetime.now().timestamp()), "repos": out}
    try:
        os.makedirs(os.path.dirname(cache_path), exist_ok=True)
        with open(cache_path, "w") as f:
            json.dump(payload, f)
    except Exception:
        pass
    print(json.dumps(out))


if __name__ == "__main__":
    main()
