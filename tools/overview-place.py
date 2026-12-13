#!/usr/bin/env python3
"""overview-place.py ADDRESS WORKSPACE MODE — move a window to a workspace with the layout the overview drop chose.

MODE: split (side by side with its neighbour), stack (top / bottom) or float (floating, centred).
Hyprland Lua API (hyprctl eval). Verify the destination and tiling orientation from the
compositor's window geometry. A move can succeed even when Hyprland declines the requested split.
Print one JSON line on success; report incomplete placement on stderr with a nonzero exit.
"""
import json
import re
import subprocess
import sys
import time


def hypr_json(*args):
    out = subprocess.run(["hyprctl", "-j", *args], capture_output=True, text=True, timeout=5, check=True)
    return json.loads(out.stdout or "null")


def lua(code):
    r = subprocess.run(["hyprctl", "eval", code], capture_output=True, text=True, timeout=5)
    if r.returncode != 0 or "error" in (r.stdout or "").lower():
        raise RuntimeError((r.stdout or r.stderr or "hyprctl eval failed").strip())


def orientation(a, b, tol=40):
    """'row' when a and b sit side by side, 'col' when stacked, None when they are not a dwindle pair."""
    ax, ay = a["at"]; aw, ah = a["size"]
    bx, by = b["at"]; bw, bh = b["size"]
    horizontal_gap = max(ax, bx) - min(ax + aw, bx + bw)
    vertical_gap = max(ay, by) - min(ay + ah, by + bh)
    if -2 <= horizontal_gap <= tol and abs(ay - by) <= tol and abs(ah - bh) <= tol:
        return "row"
    if -2 <= vertical_gap <= tol and abs(ax - bx) <= tol and abs(aw - bw) <= tol:
        return "col"
    return None


def workspace_id(client):
    return client.get("workspace", {}).get("id")


def tiled_neighbors(clients, addr, ws):
    return [c for c in clients if c.get("address") != addr and workspace_id(c) == ws
            and not c.get("floating") and c.get("mapped", True) and not c.get("hidden")]


def placement(addr, ws, want):
    """Wait for dispatch and geometry updates. Return (window, matching layout, opposite layout)."""
    last = (None, False, False)
    for _ in range(8):
        time.sleep(0.06)
        clients = hypr_json("clients") or []
        window = next((c for c in clients if c.get("address") == addr), None)
        if not window or workspace_id(window) != ws:
            continue
        if want == "float":
            last = (window, bool(window.get("floating")), False)
        elif not window.get("floating"):
            mates = tiled_neighbors(clients, addr, ws)
            pairs = [orientation(window, c) for c in mates]
            last = (window, not mates or want in pairs, any(pair and pair != want for pair in pairs))
        if last[1]:
            return last
    return last


def main(argv):
    if len(argv) != 4 or not re.fullmatch(r"0x[0-9a-fA-F]+", argv[1]) or not re.fullmatch(r"[1-9][0-9]{0,2}", argv[2]) \
            or argv[3] not in ("split", "stack", "float"):
        print("usage: overview-place.py 0xADDRESS WORKSPACE split|stack|float", file=sys.stderr)
        return 2
    addr, ws, mode = argv[1], int(argv[2]), argv[3]
    sel = json.dumps("address:" + addr)
    toggled = False
    try:
        active = hypr_json("activewindow") or {}
        back = active.get("address") or ""
        back_ws = (hypr_json("activeworkspace") or {}).get("id")
        clients = hypr_json("clients") or []
        me = next((c for c in clients if c.get("address") == addr), None)
        if me is None:
            raise RuntimeError("The window is gone.")
        if workspace_id(me) != ws:
            lua("hl.dispatch(hl.dsp.window.move({ workspace = %d, window = %s, follow = false }))" % (ws, sel))
        if mode == "float":
            if not me.get("floating"):
                lua("hl.dispatch(hl.dsp.window.float({ action = \"enable\", window = %s }))" % sel)
            moved, matched, _ = placement(addr, ws, "float")
            if matched and not me.get("floating"):
                mon = next((m for m in (hypr_json("monitors") or []) if m.get("id") == moved.get("monitor")), None)
                if mon:
                    scale = float(mon.get("scale") or 1) or 1
                    w, h = int(mon["width"] / scale * 0.6), int(mon["height"] / scale * 0.65)
                    lua("hl.dispatch(hl.dsp.window.resize({ x = %d, y = %d, window = %s })) "
                        "hl.dispatch(hl.dsp.window.center({ window = %s }))" % (w, h, sel, sel))
        else:
            if me.get("floating"):
                lua("hl.dispatch(hl.dsp.window.float({ action = \"disable\", window = %s }))" % sel)
            want = "row" if mode == "split" else "col"
            moved, matched, opposite = placement(addr, ws, want)
            if moved and not matched and opposite:
                try:
                    lua("hl.dispatch(hl.dsp.focus({ window = %s })) hl.dispatch(hl.dsp.layout(\"togglesplit\"))" % sel)
                    toggled = True
                    moved, matched, _ = placement(addr, ws, want)
                finally:
                    if back and back != addr:
                        lua("hl.dispatch(hl.dsp.focus({ window = %s }))" % json.dumps("address:" + back))
                    elif isinstance(back_ws, int) and back_ws > 0 and back_ws != ws:
                        lua("hl.dispatch(hl.dsp.focus({ workspace = %d }))" % back_ws)
        if not moved:
            raise RuntimeError("The move to workspace %d could not be verified." % ws)
        if not matched:
            raise RuntimeError("Moved to workspace %d. Hyprland did not confirm the requested %s." % (ws, mode))
    except (RuntimeError, subprocess.SubprocessError, ValueError) as e:
        print("[!] could not place the window: %s" % e, file=sys.stderr)
        return 4
    print(json.dumps({"ok": True, "toggled": toggled}))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
