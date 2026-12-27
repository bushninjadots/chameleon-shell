#!/usr/bin/env python3
"""Chameleon · tools/deck-keys.py — change a Hyprland shortcut from the Command Deck, without touching your settings files.

  move DESC FROM TO [swap]   give the shortcut called DESC the keys TO. swap: whoever has TO gets FROM
  reset DESC                 back to the keys in your Hyprland settings
  give ID NAME TO COMMAND…   new keys for a deck row: they run COMMAND. Keys that ID had before are let go
  take ID                    no keys for that row any more
  apply                      after a Hyprland reload or a shell start: make the saved changes again
  list                       the saved changes
FROM and TO are MODMASK:KEY as `hyprctl binds -j` gives them ("64:slash", "65:code:61"). DESC may be empty for a bind without one.
Prints one JSON object: {"ok": true} or {"ok": false, "error": "taken" | "same" | "unnamed" | "gone" | "refused" | "submap" | "mouse" | "hyprland" | "key"}.

The changes live in ~/.local/state/chameleon/deck-keys.json. Hyprland keeps the function behind each Lua bind in its Lua
registry, and `hyprctl binds` names the slot, so the same function is bound to the new keys. Nothing is saved until Hyprland
shows the new keys; if it does not take them, its own settings are loaded again. A script that never runs leaves your keys as they were.
"""
import json
import os
import re
import shlex
import subprocess
import sys

STATE = os.path.join(os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state"), "chameleon", "deck-keys.json")
MODS = [(64, "SUPER"), (4, "CTRL"), (8, "ALT"), (1, "SHIFT")]
KNOWN = sum(bit for bit, _ in MODS)
FLAGS = {"locked": "locked", "release": "release", "repeat": "repeating", "longPress": "long_press", "non_consuming": "non_consuming",
         "allow_input_capture": "allow_input_capture", "transparent": "transparent", "ignore_mods": "ignore_mods", "dont_inhibit": "dont_inhibit",
         "submap_universal": "submap_universal"}


class Refused(Exception):
    pass


def hyprctl(*args):
    try:
        return subprocess.run(["hyprctl", *args], capture_output=True, text=True, timeout=4).stdout
    except (OSError, subprocess.SubprocessError):
        return ""


def key_of(bind):
    name = bind.get("key") or ("code:%s" % bind["keycode"] if bind.get("keycode") else "")
    return "%d:%s" % (bind.get("modmask", 0), name.lower())


def read_binds():
    try:
        rows = json.loads(hyprctl("binds", "-j"))
    except ValueError:
        rows = []
    if not rows:
        raise Refused("hyprland")
    return rows


def desc_of(bind):
    return (bind.get("description") or "").strip()


def load(part="moves"):
    """"moves": your settings' shortcuts with other keys. "own": deck rows that were given keys."""
    wants = ("desc", "from", "to") if part == "moves" else ("id", "name", "to")
    try:
        with open(STATE) as fh:
            rows = json.load(fh).get(part, [])
        return [m for m in rows if isinstance(m, dict) and all(isinstance(m.get(k), str) for k in wants) and (part == "moves" or isinstance(m.get("run"), list))]
    except (OSError, ValueError, AttributeError, TypeError):
        return []


def save(moves=None, own=None):
    data = {"moves": load() if moves is None else moves, "own": load("own") if own is None else own}
    os.makedirs(os.path.dirname(STATE), exist_ok=True)
    with open(STATE + ".tmp", "w") as fh:
        json.dump(data, fh, indent=1)
    os.replace(STATE + ".tmp", STATE)


def title(own):
    return "Deck: " + " ".join(own["name"].split())


def lua_keys(combo):
    """"65:slash" → "SUPER + SHIFT + slash"."""
    mask, _, key = combo.partition(":")
    if not mask.isdigit() or int(mask) & ~KNOWN or not re.fullmatch(r"code:\d{1,3}|[A-Za-z0-9_]{1,40}", key):
        raise Refused("key")
    return " + ".join([name for bit, name in MODS if int(mask) & bit] + [key])


def lua_text(text):
    if "]==]" in text or "\n" in text:
        raise Refused("refused")
    return "[==[%s]==]" % text


def rebind(binds, pairs, fresh=(), gone=()):
    """Move everything on each FROM to its TO, all at once, so that two shortcuts can swap. fresh: deck rows to bind as
    new. gone: keys to let go."""
    lua = ["local R = debug.getregistry()", "local h = {}"]
    drop, add = ["hl.unbind(%s)" % lua_text(lua_keys(combo)) for combo in gone], []
    for old, new in pairs:
        here = [b for b in binds if key_of(b) == old]
        if any(b.get("submap") for b in here):
            raise Refused("submap")
        drop.append("hl.unbind(%s)" % lua_text(lua_keys(old)))
        for b in here:
            if b.get("mouse"):
                raise Refused("mouse")
            slot, name = str(b.get("arg", "")), desc_of(b)
            n = len(add) + 1
            if slot.isdigit():
                lua.append("h[%d] = R[%s]" % (n, slot))
            # an older Hyprland names no slot: go through the function that also runs the deck's rows
            if name:
                lua.append("if type(h[%d]) ~= 'function' and chameleon_run_bind then h[%d] = function() chameleon_run_bind(%s) end end" % (n, n, lua_text(name)))
            lua.append("if type(h[%d]) ~= 'function' then error('no function') end" % n)
            opts = ["%s = true" % opt for flag, opt in FLAGS.items() if b.get(flag)]
            if name:
                opts.append("description = " + lua_text(name))
            add.append("hl.bind(%s, h[%d], { %s })" % (lua_text(lua_keys(new)), n, ", ".join(opts)))
    add += ["hl.bind(%s, hl.dsp.exec_cmd(%s), { description = %s })" % (lua_text(lua_keys(o["to"])), lua_text(shlex.join(map(str, o["run"]))), lua_text(title(o)))
            for o in fresh]
    hyprctl("eval", " ".join(["do"] + lua + drop + add + ["end"]))


def has(binds, desc, combo):
    return any(key_of(b) == combo and desc_of(b) == desc for b in binds)


def do(binds, wanted, fresh=(), gone=()):
    """wanted: [(desc, from, to)]. Raises Refused, with Hyprland back as it was, unless every one of them took."""
    if not (wanted or fresh or gone):
        return
    rebind(binds, list(dict.fromkeys((old, new) for _, old, new in wanted)), fresh, gone)
    after = read_binds()
    if all(has(after, d, new) and not has(after, d, old) for d, old, new in wanted) and all(has(after, title(o), o["to"]) for o in fresh):
        return
    if len(after) != len(binds) or any(has(after, d, new) for d, _, new in wanted):
        hyprctl("reload")      # half done: your settings again (the shell then calls apply)
    raise Refused("refused")


def remember(moves, desc, old, new):
    """One entry per shortcut, from the keys in your settings to the keys it has now; none when those are the same."""
    was = next((m for m in moves if m["desc"] == desc and m["to"] == old), None)
    moves = [m for m in moves if m is not was]
    origin = was["from"] if was else old
    return moves if origin == new else moves + [{"desc": desc, "from": origin, "to": new}]


def move(desc, old, new, swap):
    old, new = old.lower(), new.lower()
    if ":mouse" in old:
        raise Refused("mouse")
    lua_keys(old), lua_keys(new)
    if old == new:
        return
    binds = read_binds()
    if not has(binds, desc, old):
        raise Refused("gone")
    there = [b for b in binds if key_of(b) == new]
    if any(desc_of(b) == desc for b in there):
        raise Refused("same" if desc else "unnamed")
    if there and not swap:
        raise Refused("taken")
    pairs = [(desc_of(b), old, new) for b in binds if key_of(b) == old] + [(desc_of(b), new, old) for b in there]
    do(binds, pairs)
    moves, own = load(), load("own")
    # a deck row's own keys have no older ones to remember
    for o in own:
        hit = next((p for p in dict.fromkeys(pairs) if p[0] == title(o) and p[1] == o["to"]), None)
        if hit:
            pairs = [p for p in pairs if p != hit]
            o["to"] = hit[2]
    # both halves of a swap are looked up in the list as it was, or the second would find the first's new entry
    kept = [m for m in moves if (m["desc"], m["to"]) not in {(d, o) for d, o, _ in pairs}]
    for d, o, n in dict.fromkeys(pairs):
        kept += remember([m for m in moves if m["desc"] == d and m["to"] == o], d, o, n)
    save(kept, own)


def give(ident, name, new, command):
    new = new.lower()
    lua_keys(new)
    row = {"id": ident, "name": name, "to": new, "run": command}
    lua_text(title(row)), lua_text(shlex.join(command))
    binds, own = read_binds(), load("own")
    before = [o for o in own if o["id"] == ident and has(binds, title(o), o["to"])]
    if any(key_of(b) == new and new not in [o["to"] for o in before] for b in binds):
        raise Refused("taken")
    do(binds, [], [row], [o["to"] for o in before])
    save(own=[o for o in own if o["id"] != ident] + [row])


def take(ident):
    binds, own = read_binds(), load("own")
    do(binds, [], [], [o["to"] for o in own if o["id"] == ident and has(binds, title(o), o["to"])])
    save(own=[o for o in own if o["id"] != ident])


def reset(desc):
    moves = load()
    back = [m for m in moves if m["desc"] == desc]
    if not back:
        return
    # someone else may have been given those keys: they go back too
    grown = True
    while grown:
        homes = {m["from"] for m in back}
        more = [m for m in moves if m not in back and m["to"] in homes]
        back += more
        grown = bool(more)
    binds = read_binds()
    live = [m for m in back if has(binds, m["desc"], m["to"])]
    leaving = {m["to"] for m in live}
    if any(key_of(b) == m["from"] and m["from"] not in leaving for b in binds for m in live):
        raise Refused("taken")
    do(binds, [(m["desc"], m["to"], m["from"]) for m in live])
    save([m for m in moves if m not in back])


def apply():
    moves, own = load(), load("own")
    if not moves and not own:
        return
    binds = read_binds()
    todo = [m for m in moves if has(binds, m["desc"], m["from"]) and not has(binds, m["desc"], m["to"])]
    # keys that your settings gave to something else meanwhile stay with it. Leaving one out can block another: repeat
    while True:
        leaving = {m["from"] for m in todo}
        busy = {key_of(b) for b in binds} - leaving
        fits = [m for m in todo if m["to"] not in busy]
        if len(fits) == len(todo):
            break
        todo = fits
    # after the moves: which keys are still free for the deck rows
    busy = ({key_of(b) for b in binds} - {m["from"] for m in todo}) | {m["to"] for m in todo}
    fresh = [o for o in own if o["to"] not in busy]
    if not todo and not fresh:
        return
    # forget them first: if they fail, Hyprland loads your settings again, which calls apply again
    save([m for m in moves if m not in todo], [o for o in own if o not in fresh])
    try:
        do(binds, [(m["desc"], m["from"], m["to"]) for m in todo], fresh)
    except Refused as why:
        if str(why) == "hyprland":      # no answer is not a no: they are tried again with the next reload
            save(moves, own)
        raise
    save(moves, own)


def main():
    args = sys.argv[1:]
    try:
        if args[:1] == ["list"] and len(args) == 1:
            print(json.dumps({"ok": True, "moves": load(), "own": load("own")}))
            return
        if args[:1] == ["move"] and len(args) in (4, 5):
            move(args[1], args[2], args[3], args[4:] == ["swap"])
        elif args[:1] == ["reset"] and len(args) == 2:
            reset(args[1])
        elif args[:1] == ["give"] and len(args) > 4:
            give(args[1], args[2], args[3], args[4:])
        elif args[:1] == ["take"] and len(args) == 2:
            take(args[1])
        elif args == ["apply"]:
            apply()
        else:
            sys.exit(__doc__)
        print(json.dumps({"ok": True}))
    except Refused as why:
        print(json.dumps({"ok": False, "error": str(why)}))
        sys.exit(1)


if __name__ == "__main__":
    main()
