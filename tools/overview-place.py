#!/usr/bin/env python3
"""overview-place.py ADDRESS WORKSPACE MODE — move a window to a workspace with the layout the overview drop chose.

MODE: split (side by side with its neighbour), stack (top / bottom) or float (floating, centred).
Hyprland Lua API (hyprctl eval). Dwindle picks a split direction from the space it divides, so after the move
the new pair is read back and, when it went the wrong way, togglesplit is run on the moved window
(focus it, toggle, give focus back, all in one eval so nothing visibly jumps).
Prints one JSON line {"ok": bool, "toggled": bool}; errors on stderr. Exit 0 ok, 2 bad arguments, 4 hyprctl failed.
"""
import json
import re
import subprocess
import sys
import time


def hypr_json(*args):
    out = subprocess.run(["hyprctl", "-j", *args], capture_output=True, text=True, timeout=5)
    return json.loads(out.stdout or "null")


def lua(code):
    r = subprocess.run(["hyprctl", "eval", code], capture_output=True, text=True, timeout=5)
    if r.returncode != 0 or "error" in (r.stdout or "").lower():
        raise RuntimeError((r.stdout or r.stderr or "hyprctl eval failed").strip())


def orientation(a, b, tol=40):
    """'row' when a and b sit side by side, 'col' when stacked, None when they are not a dwindle pair."""
    ax, ay = a["at"]; aw, ah = a["size"]
    bx, by = b["at"]; bw, bh = b["size"]
    if abs(ay - by) <= tol and abs(ah - bh) <= tol:
        return "row"
    if abs(ax - bx) <= tol and abs(aw - bw) <= tol:
        return "col"
    return None


def main(argv):
    if len(argv) != 4 or not re.fullmatch(r"0x[0-9a-fA-F]+", argv[1]) or not re.fullmatch(r"[1-9][0-9]{0,2}", argv[2]) \
            or argv[3] not in ("split", "stack", "float"):
        print("usage: overview-place.py 0xADDRESS WORKSPACE split|stack|float", file=sys.stderr)
        return 2
    addr, ws, mode = argv[1], int(argv[2]), argv[3]
    sel = json.dumps("address:" + addr)
    active = hypr_json("activewindow") or {}
    back = active.get("address") or ""
    clients = hypr_json("clients") or []
    me = next((c for c in clients if c.get("address") == addr), None)
    if me is None:
        print("window %s is gone" % addr, file=sys.stderr)
        return 4
    toggled = False
    try:
        if me.get("workspace", {}).get("id") != ws:
            lua("hl.dispatch(hl.dsp.window.move({ workspace = %d, window = %s, follow = false }))" % (ws, sel))
        if mode == "float":
            if not me.get("floating"):
                lua("hl.dispatch(hl.dsp.window.float({ action = \"enable\", window = %s }))" % sel)
                mon = next((m for m in (hypr_json("monitors") or []) if m.get("id") == me.get("monitor")), None)
                if mon:                     # a fresh float: 60 % x 65 % of the screen, centred
                    scale = float(mon.get("scale") or 1) or 1
                    w, h = int(mon["width"] / scale * 0.6), int(mon["height"] / scale * 0.65)
                    lua("hl.dispatch(hl.dsp.window.resize({ x = %d, y = %d, window = %s })) "
                        "hl.dispatch(hl.dsp.window.center({ window = %s }))" % (w, h, sel, sel))
            print(json.dumps({"ok": True, "toggled": False}))
            return 0
        if me.get("floating"):          # split / stack put a floating window back in the tiling
            lua("hl.dispatch(hl.dsp.window.float({ action = \"disable\", window = %s }))" % sel)
        want = "row" if mode == "split" else "col"
        for _ in range(8):              # the layout settles a few frames after the move
            time.sleep(0.05)
            clients = hypr_json("clients") or []
            me = next((c for c in clients if c.get("address") == addr), None)
            if me and me.get("workspace", {}).get("id") == ws:
                break
        mates = [c for c in clients if c.get("address") != addr and c.get("workspace", {}).get("id") == ws
                 and not c.get("floating") and c.get("mapped", True) and not c.get("hidden")]
        pair = [o for o in (orientation(me, c) for c in mates) if o] if me else []
        if pair and want not in pair:
            steps = ["hl.dispatch(hl.dsp.focus({ window = %s }))" % sel, "hl.dispatch(hl.dsp.layout(\"togglesplit\"))"]
            if back and back != addr:
                steps.append("hl.dispatch(hl.dsp.focus({ window = %s }))" % json.dumps("address:" + back))
            lua(" ".join(steps))
            toggled = True
    except (RuntimeError, subprocess.SubprocessError, ValueError) as e:
        print("[!] could not place the window: %s" % e, file=sys.stderr)
        return 4
    print(json.dumps({"ok": True, "toggled": toggled}))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
