#!/usr/bin/env python3
"""skins.py — keeps the skins you saved: how the whole desktop looks, under a name (services/SkinsService.qml).

  list                                every skin, newest first, what you had before the last change, and which one is on
  save NAME [PICTURE]                 a new skin from stdin (JSON: SkinLook.js, plus "ink"), newest first
  update ID [PICTURE]                 the skin becomes what stdin says
  picture ID PICTURE                  only its picture
  rename ID NAME
  remove ID                           put aside; undo brings back the last one removed
  undo
  worn ID|-                           which one is on
  before [PICTURE] [--worn ID|-]      stdin is what you had before the change that comes now, and which one was on then
  look OUTPUT FILE                    a picture of a screen in FILE, and where its windows are

Every call prints one line of JSON: {"ok": true, …} with the whole list, or {"ok": false, "error": "…"}. PICTURE is a file
the shell just made in $XDG_RUNTIME_DIR; it is moved in. They live in ~/.local/state/chameleon/skins, for you alone (0700).
"""
import fcntl
import json
import os
import re
import shutil
import subprocess
import sys
import time

HOME = os.path.expanduser("~")
DIR = os.path.join(os.environ.get("CHAMELEON_STATE_DIR") or os.path.join(HOME, ".local/state/chameleon"), "skins")
ASIDE = os.path.join(DIR, "removed")
RUN = os.environ.get("XDG_RUNTIME_DIR") or ""
ID = re.compile(r"s[0-9a-f]{6,16}\Z")
LIMIT = 2 * 1024 * 1024


class Refused(Exception):
    pass


def path_of(sid, folder=DIR):
    if sid != "before" and not ID.match(sid):
        raise Refused("no such skin")
    return os.path.join(folder, sid + ".json")


def read(path):
    try:
        with open(path, encoding="utf8") as f:
            doc = json.load(f)
    except (OSError, ValueError):
        return None
    ok = isinstance(doc, dict) and isinstance(doc.get("wall"), dict) and isinstance(doc.get("bars"), dict)
    return doc if ok else None


def write(path, doc):
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf8") as f:
        json.dump(doc, f, ensure_ascii=False, separators=(",", ":"))
        f.flush()
        os.fsync(f.fileno())
    os.replace(tmp, path)


def clean(name):
    name = re.sub(r"\s+", " ", re.sub(r"[\x00-\x1f\x7f\u2028\u2029\u202a-\u202e\u2066-\u2069]", " ", str(name))).strip()[:40].strip()
    if not name:
        raise Refused("a skin needs a name")
    return name


def stdin_doc():
    raw = sys.stdin.buffer.read(LIMIT + 1)
    try:
        doc = json.loads(raw) if len(raw) <= LIMIT else None
    except ValueError:
        doc = None
    if not (isinstance(doc, dict) and isinstance(doc.get("wall"), dict) and isinstance(doc.get("bars"), dict)):
        raise Refused("nothing to save")
    return {k: doc[k] for k in ("wall", "bars", "ink", "covered") if k in doc}


def take_picture(source, sid):
    """Moves a picture the shell made into the folder. Its name changes each time, so the shell never shows an old one."""
    if not source:
        return ""
    real = os.path.realpath(source)
    if not RUN or not real.startswith(os.path.realpath(RUN) + os.sep) or not os.path.isfile(real) or os.path.islink(source):
        return ""
    name = f"{sid}-{time.time_ns() // 1000000:x}.jpg"
    dest = os.path.join(DIR, name)
    tmp = dest + ".tmp"
    try:
        shutil.copyfile(real, tmp)
        os.replace(tmp, dest)
        os.unlink(real)
    except OSError:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        return ""
    return name


def drop_picture(doc, folder=DIR):
    name = str((doc or {}).get("picture") or "")
    if re.fullmatch(r"(before|s[0-9a-f]+)-[0-9a-f]+\.jpg", name):
        try:
            os.unlink(os.path.join(folder, name))
        except OSError:
            pass


def shown(sid, doc, folder=DIR):
    out = dict(doc, id=sid)
    name = os.path.basename(str(doc.get("picture") or ""))
    out["picture"] = os.path.join(folder, name) if name and os.path.isfile(os.path.join(folder, name)) else ""
    wall = str(doc["wall"].get("path") or "")
    out["gone"] = bool(wall) and wall != "horizon" and not os.path.isfile(wall)
    return out


def worn():
    try:
        with open(os.path.join(DIR, "worn"), encoding="utf8") as f:
            sid = f.read().strip()
    except OSError:
        return ""
    return sid if ID.match(sid) and os.path.isfile(path_of(sid)) else ""


def set_worn(sid):
    sid = "" if sid == "-" else sid
    if sid:
        path_of(sid)
    tmp = os.path.join(DIR, "worn.tmp")
    with open(tmp, "w", encoding="utf8") as f:
        f.write(sid)
    os.replace(tmp, os.path.join(DIR, "worn"))


def everything(**more):
    skins = []
    for name in os.listdir(DIR):
        sid = name[:-5]
        if name.endswith(".json") and ID.match(sid):
            doc = read(os.path.join(DIR, name))
            if doc:
                skins.append(shown(sid, doc))
    skins.sort(key=lambda s: (-float(s.get("saved") or 0), s["id"]))
    before = read(path_of("before"))
    return dict({"ok": True, "skins": skins, "worn": worn(), "before": shown("before", before) if before else None}, **more)


def must(sid, folder=DIR):
    doc = read(path_of(sid, folder)) if sid != "before" else None
    if not doc:
        raise Refused("that skin is not there any more")
    return doc


def save(name, picture=""):
    doc = stdin_doc()
    now = time.time()
    sid = f"s{time.time_ns() // 1000000:x}"
    doc.update(name=clean(name), saved=now, picture=take_picture(picture, sid))
    write(path_of(sid), doc)
    set_worn(sid)
    return everything(id=sid)


def update(sid, picture=""):
    was = must(sid)
    doc = stdin_doc()
    new = take_picture(picture, sid)
    doc.update(name=was.get("name") or "Skin", saved=was.get("saved") or 0, picture=new)
    write(path_of(sid), doc)
    drop_picture(was)
    set_worn(sid)
    return everything(id=sid)


def picture(sid, source):
    doc = must(sid)
    new = take_picture(source, sid)
    if not new:
        raise Refused("no picture")
    old = dict(doc)
    doc.update(picture=new, covered=False)
    write(path_of(sid), doc)
    drop_picture(old)
    return everything(id=sid)


def rename(sid, name):
    doc = must(sid)
    doc["name"] = clean(name)
    write(path_of(sid), doc)
    return everything(id=sid)


def remove(sid):
    doc = must(sid)
    was = worn()
    os.makedirs(ASIDE, mode=0o700, exist_ok=True)
    for old in os.listdir(ASIDE):            # only the last one removed can come back
        os.unlink(os.path.join(ASIDE, old))
    pic = os.path.basename(str(doc.get("picture") or ""))
    if pic and os.path.isfile(os.path.join(DIR, pic)):
        os.replace(os.path.join(DIR, pic), os.path.join(ASIDE, pic))
    os.replace(path_of(sid), path_of(sid, ASIDE))
    if was == sid:
        set_worn("-")
        with open(os.path.join(ASIDE, "worn"), "w", encoding="utf8"):
            pass
    return everything(removed=sid)


def undo():
    ids = [n[:-5] for n in os.listdir(ASIDE) if n.endswith(".json") and ID.match(n[:-5])] if os.path.isdir(ASIDE) else []
    if not ids:
        raise Refused("nothing to bring back")
    sid = ids[0]
    doc = must(sid, ASIDE)
    pic = os.path.basename(str(doc.get("picture") or ""))
    if pic and os.path.isfile(os.path.join(ASIDE, pic)):
        os.replace(os.path.join(ASIDE, pic), os.path.join(DIR, pic))
    os.replace(path_of(sid, ASIDE), path_of(sid))
    if os.path.exists(os.path.join(ASIDE, "worn")):
        os.unlink(os.path.join(ASIDE, "worn"))
        if not worn():
            set_worn(sid)
    return everything(id=sid)


def before(*args):
    args = list(args)
    was = None
    if "--worn" in args:
        at = args.index("--worn")
        was = args[at + 1] if at + 1 < len(args) else "-"
        del args[at:at + 2]
    doc = stdin_doc()
    old = read(path_of("before"))
    doc.update(saved=time.time(), picture=take_picture(args[0] if args else "", "before"), was=was if was and ID.match(was) else "")
    write(path_of("before"), doc)
    drop_picture(old)
    return everything()


def ask_hypr(what):
    try:
        res = subprocess.run(["hyprctl", what, "-j"], capture_output=True, timeout=3)
        data = json.loads(res.stdout) if res.returncode == 0 else None
    except (OSError, ValueError, subprocess.SubprocessError):
        return None
    return data if isinstance(data, list) else None


def windows_on(output):
    """[[x, y, w, h], …] of the windows to be seen on a screen, in its own coordinates, and if one fills it; None: not known"""
    monitors, clients = ask_hypr("monitors"), ask_hypr("clients")
    mon = next((m for m in monitors or [] if m.get("name") == output), None)
    if mon is None or clients is None:
        return None, False
    there = {(mon.get("activeWorkspace") or {}).get("id"), (mon.get("specialWorkspace") or {}).get("id") or None} - {None}
    out, full = [], False
    for c in clients:
        if c.get("mapped") is False or c.get("hidden") or c.get("monitor") != mon.get("id"):
            continue
        if (c.get("workspace") or {}).get("id") not in there and not c.get("pinned"):
            continue
        at, size = c.get("at") or [0, 0], c.get("size") or [0, 0]
        out.append([at[0] - mon.get("x", 0), at[1] - mon.get("y", 0), size[0], size[1]])
        full = full or int(c.get("fullscreen") or 0) >= 2
    return out, full


def look(output, target):
    if not re.fullmatch(r"[A-Za-z0-9_.-]+", output) or not RUN or not os.path.realpath(target).startswith(os.path.realpath(RUN) + os.sep):
        raise Refused("bad screen or file")
    first, full = windows_on(output)
    try:
        fd = os.open(target, os.O_WRONLY | os.O_CREAT | os.O_TRUNC | os.O_NOFOLLOW, 0o600)
        with os.fdopen(fd, "wb") as f:
            done = subprocess.run(["grim", "-t", "ppm", "-o", output, "-"], stdout=f, stderr=subprocess.DEVNULL, timeout=5).returncode == 0
    except (OSError, subprocess.SubprocessError):
        done = False
    again, full2 = windows_on(output)        # one that opened or moved in between counts at both places
    windows = None if first is None or again is None else first + [w for w in again if w not in first]
    return {"ok": True, "picture": target if done else "", "windows": windows, "full": full or full2}


COMMANDS = {"save": (save, 1, 2), "update": (update, 1, 2), "picture": (picture, 2, 2), "rename": (rename, 2, 2), "remove": (remove, 1, 1),
            "undo": (undo, 0, 0), "before": (before, 0, 3), "list": (everything, 0, 0)}


def main(argv):
    if len(argv) == 3 and argv[0] == "look":
        return look(argv[1], argv[2])
    os.makedirs(DIR, mode=0o700, exist_ok=True)
    os.chmod(DIR, 0o700)
    with open(os.path.join(DIR, ".lock"), "w", encoding="utf8") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if len(argv) == 2 and argv[0] == "worn":
            set_worn(argv[1])
            return everything()
        fn, least, most = COMMANDS.get(argv[0] if argv else "", (None, 0, 0))
        if not fn or not least <= len(argv) - 1 <= most:
            print(__doc__, file=sys.stderr)
            raise Refused("usage")
        return fn(*argv[1:])


if __name__ == "__main__":
    os.umask(0o077)
    try:
        answer = main(sys.argv[1:])
    except Refused as why:
        answer = {"ok": False, "error": str(why)}
    except OSError as why:
        answer = {"ok": False, "error": why.strerror or "could not write"}
    print(json.dumps(answer, ensure_ascii=False, separators=(",", ":")))
    sys.exit(0 if answer["ok"] else 1)
