#!/usr/bin/env python3
"""privacy.py — what the Privacy panel shows and does (modules/PrivacyPanel.qml).

  state                    JSON: who uses the mic, camera and screen, mic muted, panic mode, and the settings below
  mic                      mute the default microphone, or turn it on again
  panic go|clear           go: mute every microphone, empty the clipboard and its history, lock the screen.
                           clear: turn on again the microphones it muted
  pref KEY true|false      share_mode     no pop-ups while the screen is shared (services/ContextProfile.qml)
                           clear_on_lock  empty the clipboard when the screen locks (tools/lock.sh)
                           lock_sound     a sound when the screen locks and unlocks (tools/sound.sh)
A computer that has its own ~/.config/hypr/backends/privacy-backend.py or scripts/panic.sh keeps using those: they get every
call but `pref`, and may add what needs root (a camera switch, a DNS shield).
The settings are in ~/.config/hypr/settings.json, with the idle times. Exit: 0 ok, 1 failed (stderr says why), 2 usage.
"""
import json
import os
import shutil
import subprocess
import sys
import time

HYPR = os.path.expanduser("~/.config/hypr")
SETTINGS = HYPR + "/settings.json"
BACKEND, PANIC = HYPR + "/backends/privacy-backend.py", HYPR + "/scripts/panic.sh"
RUN = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
FLAG = os.path.join(RUN, "chameleon-panic")
MIC = "@DEFAULT_AUDIO_SOURCE@"
PREFS = {"share_mode": ("privacy", "share_mode", True), "clear_on_lock": ("clipboard", "clear_on_lock", False),
         "lock_sound": ("sounds", "lock", True)}


def fail(text):
    print(text, file=sys.stderr)
    sys.exit(1)


def run(*cmd):
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=5)
        return r.returncode, r.stdout
    except (OSError, subprocess.SubprocessError):
        return 1, ""


def load(path, default):
    try:
        with open(path) as f:
            data = json.load(f)
        return data if isinstance(data, dict) else default
    except (OSError, ValueError):
        return default


def pref(data, key):
    group, name, default = PREFS[key]
    value = (data.get(group) if isinstance(data.get(group), dict) else {}).get(name)
    return value if isinstance(value, bool) else default


def set_pref(key, on):
    path = os.path.realpath(SETTINGS)      # a symlink to dotfiles stays one
    data = {}
    if os.path.exists(path):
        try:
            with open(path) as f:
                data = json.load(f)
        except (OSError, ValueError):
            data = None
        if not isinstance(data, dict):
            fail("~/.config/hypr/settings.json cannot be read, so nothing was changed")
    group, name, _ = PREFS[key]
    if not isinstance(data.get(group), dict):
        data[group] = {}
    data[group][name] = on
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path + ".tmp", "w") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
        f.write("\n")
    if os.path.exists(path):
        shutil.copymode(path, path + ".tmp")
    os.replace(path + ".tmp", path)


def muted(node):
    code, out = run("wpctl", "get-volume", node)
    return None if code else "[MUTED]" in out


def microphones():
    """{node name: id} of every microphone."""
    try:
        dump = json.loads(run("pw-dump", "--no-colors")[1] or "[]")
    except ValueError:
        return {}
    nodes = [(o.get("id"), (o.get("info") or {}).get("props") or {}) for o in dump if o.get("type") == "PipeWire:Interface:Node"]
    return {p.get("node.name"): str(i) for i, p in nodes if str(p.get("media.class")).startswith(("Audio/Source", "Audio/Duplex"))}


def state():
    data = load(SETTINGS, {})
    print(json.dumps({"builtin": True, "usage": load(RUN + "/hypr-privacy.json", {}), "mic_muted": muted(MIC),
                      "panic": load(FLAG, None), **{k: pref(data, k) for k in PREFS}}))


def panic_go():
    # a second press keeps the list of the first
    silenced = load(FLAG, {}).get("muted", [])
    failed = []
    for name, node in microphones().items():
        if muted(node) is False:
            if run("wpctl", "set-mute", node, "1")[0]:
                failed.append(name)
            else:
                silenced.append(name)
    with open(FLAG + ".tmp", "w") as f:
        json.dump({"t": int(time.time()), "muted": silenced}, f)
    os.replace(FLAG + ".tmp", FLAG)
    run("wl-copy", "--clear")
    run("wl-copy", "--primary", "--clear")
    if shutil.which("cliphist"):
        run("cliphist", "wipe")
    lock = os.path.join(os.path.dirname(os.path.realpath(__file__)), "lock.sh")
    subprocess.Popen([lock], start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if failed:
        fail("Could not mute " + ", ".join(failed))


def panic_clear():
    now, failed = microphones(), []
    for name in load(FLAG, {}).get("muted", []):
        if name in now and run("wpctl", "set-mute", now[name], "0")[0]:
            failed.append(name)
    if os.path.exists(FLAG):
        os.unlink(FLAG)
    if failed:
        fail("Could not turn on " + ", ".join(failed))


def main(a):
    if len(a) == 3 and a[0] == "pref" and a[1] in PREFS and a[2] in ("true", "false"):
        return set_pref(a[1], a[2] == "true")
    if a[:1] == ["panic"] and a[1:] in (["go"], ["clear"]):
        if os.access(PANIC, os.X_OK):
            os.execv(PANIC, [PANIC, a[1]])
        return panic_go() if a[1] == "go" else panic_clear()
    if os.path.exists(BACKEND):
        os.execvp("python3", ["python3", BACKEND, *a])
    if a == ["state"]:
        return state()
    if a == ["mic"]:
        if run("wpctl", "set-mute", MIC, "toggle")[0]:
            fail("No microphone to mute")
        return None
    print(__doc__, file=sys.stderr)
    return sys.exit(2)


if __name__ == "__main__":
    main(sys.argv[1:])
