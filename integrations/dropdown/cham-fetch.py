#!/usr/bin/env python3
# cham-fetch.py — fastfetch with a crisp Unicode half-block chameleon emblem coloured directly from the
# live Matugen palette (~/.cache/matugen/chameleon.json): prismPrimary -> prismTertiary -> prismSecondary
# across the casque/body/coiled tail, with a subtle Cheshire blink/grin fade that aborts immediately on
# any keypress so the terminal prompt is always usable at 0 ms. Run as python3 -I.
import json, os, select, shutil, subprocess, sys, tempfile, termios, tty

E = "\x1b["
RST = E + "0m"

def _hex_rgb(h, fb):
    s = str(h or "").strip().lstrip("#")
    if len(s) == 8:
        s = s[2:]
    if len(s) != 6:
        return fb
    try:
        return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16))
    except ValueError:
        return fb

def _mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return (
        int(round(a[0] + (b[0] - a[0]) * t)),
        int(round(a[1] + (b[1] - a[1]) * t)),
        int(round(a[2] + (b[2] - a[2]) * t)),
    )

def load_palette():
    p_def = {
        "primary": (140, 220, 120),
        "tertiary": (100, 200, 190),
        "secondary": (180, 140, 240),
        "text": (242, 242, 240),
        "base": (18, 20, 24),
        "reduced": False,
    }
    try:
        with open(os.path.expanduser("~/.config/quickshell/chameleon/state/theme.json")) as f:
            st = json.load(f)
        p_def["reduced"] = bool(st.get("reducedMotion")) or st.get("fetchAnim") is False
        is_light = st.get("mode") == "light"
    except Exception:
        is_light = False
    try:
        with open(os.path.expanduser("~/.cache/matugen/chameleon.json")) as f:
            m = json.load(f)
        src = m.get("light", m) if is_light else m
        p_def["primary"] = _hex_rgb(src.get("prismPrimary") or src.get("accentSignal"), p_def["primary"])
        p_def["tertiary"] = _hex_rgb(src.get("prismTertiary") or src.get("accentNominal"), p_def["tertiary"])
        p_def["secondary"] = _hex_rgb(src.get("prismSecondary") or src.get("accentSignal"), p_def["secondary"])
        p_def["text"] = _hex_rgb(src.get("textPrimary"), p_def["text"])
        p_def["base"] = _hex_rgb(src.get("chassisBase"), p_def["base"])
    except Exception:
        pass
    return p_def

# 28 cols × 18 pixel rows (rendered as 28 × 9 crisp Unicode half-blocks: ▀ ▄ █)
# '.' empty, 'R' ridge/casque, 'B' body, 'S' stripe/belly, 'T' curled tail,
# 'E' eye ring, 'P' pupil, 'M' grin/mouth, 'G' branch
ART_BASE = [
    "......RRR...................",
    "....RRRRRR..................",
    "...RRRBBBBB.................",
    "..RBBEEBBBBBB...............",
    ".RBBEPPEBBBBBBRR............",
    ".RBBEEBBBBBBRRBBBR..........",
    ".BBBBBBBBBBBSBBBBBB.........",
    ".BMMMBBBBBBBSBBBBBBBR.......",
    "..BBBBBBBBBBSBBBBBBBB....TT.",
    "...BBBBBBBBSBBBBBBBBBT..T..T",
    "....BBBBB..S..BBBBBBBT.T.TT.",
    ".....BB.B......BB..B.TT.T..T",
    ".....B..B......B...B..TTTTT.",
    "....BB..BB....BB...BB..TTT..",
    "..GGGGGGGGGGGGGGGGGGGGGGGG..",
    "............................",
    "............................",
    "............................",
]

W = 28
PIX_H = len(ART_BASE)
ROWS = PIX_H // 2

def _color_for(ch, x, y, pal, pupil_dx=0):
    if ch == ".":
        return None
    u = x / max(1, W - 1)
    grad = _mix(pal["primary"], pal["tertiary"], u * 2.0) if u < 0.5 else _mix(pal["tertiary"], pal["secondary"], (u - 0.5) * 2.0)
    if ch == "R":
        return _mix(grad, pal["text"], 0.18)
    if ch == "B":
        return grad
    if ch == "S":
        return _mix(grad, pal["text"], 0.34)
    if ch == "T":
        return _mix(pal["secondary"], pal["primary"], (y / max(1, PIX_H)) * 0.4)
    if ch == "E":
        return pal["text"]
    if ch == "P":
        return _mix(pal["secondary"], pal["base"], 0.65)
    if ch == "M":
        return pal["text"]
    if ch == "G":
        return _mix(pal["base"], pal["text"], 0.28)
    return grad

def _fg(c):
    return f"{E}38;2;{c[0]};{c[1]};{c[2]}m"

def _bg(c):
    return f"{E}48;2;{c[0]};{c[1]};{c[2]}m"

def render_grid(grid, pal):
    lines = []
    for ry in range(ROWS):
        top_row = grid[ry * 2]
        bot_row = grid[ry * 2 + 1]
        s = []
        last = None
        for x in range(W):
            tc = _color_for(top_row[x], x, ry * 2, pal)
            bc = _color_for(bot_row[x], x, ry * 2 + 1, pal)
            if tc is None and bc is None:
                key = None
                ch = " "
                code = RST
            elif tc is not None and bc is None:
                key = (tc, None)
                ch = "▀"
                code = RST + _fg(tc)
            elif tc is None and bc is not None:
                key = (None, bc)
                ch = "▄"
                code = RST + _fg(bc)
            elif tc == bc:
                key = (tc, None)
                ch = "█"
                code = RST + _fg(tc)
            else:
                key = (tc, bc)
                ch = "▀"
                code = _fg(tc) + _bg(bc)
            if key != last:
                s.append(code)
                last = key
            s.append(ch)
        s.append(RST)
        lines.append("".join(s))
    return lines

def make_grid(pupil_x=5, mouth_wide=False, ghost=False):
    g = [list(r.ljust(W, ".")[:W]) for r in ART_BASE]
    if ghost:
        for y in range(PIX_H):
            for x in range(W):
                if g[y][x] not in ("E", "P", "M"):
                    g[y][x] = "."
    # Clear old pupil and place new pupil
    for x in (4, 5, 6):
        if g[4][x] == "P":
            g[4][x] = "E"
    if 4 <= pupil_x <= 6:
        g[4][pupil_x] = "P"
    if mouth_wide:
        for x in (2, 3, 4, 5, 6):
            g[7][x] = "M"
    return g

def frames(pal):
    # Subtle alive eye-scan + Cheshire grin fade -> clean resting half-block chameleon
    return [
        render_grid(make_grid(pupil_x=4, mouth_wide=False, ghost=False), pal),
        render_grid(make_grid(pupil_x=5, mouth_wide=False, ghost=False), pal),
        render_grid(make_grid(pupil_x=6, mouth_wide=False, ghost=False), pal),
        render_grid(make_grid(pupil_x=6, mouth_wide=True, ghost=False), pal),
        render_grid(make_grid(pupil_x=5, mouth_wide=True, ghost=True), pal),
        render_grid(make_grid(pupil_x=5, mouth_wide=True, ghost=False), pal),
        render_grid(make_grid(pupil_x=5, mouth_wide=False, ghost=False), pal),
    ]

def main():
    pal = load_palette()
    fs = frames(pal)
    if "--preview" in sys.argv:
        for line in fs[-1]:
            print(line)
        return
    last = fs[-1]
    with tempfile.NamedTemporaryFile("w", delete=False, suffix=".txt") as t:
        t.write("\n".join(last) + "\n")
        logo = t.name
    shell = os.environ.get("CHAM_FISH_VERSION", "")
    if not shell:
        try:
            shell = subprocess.run(["fish", "--version"], capture_output=True, text=True).stdout.split()[-1]
        except Exception:
            shell = ""
    with tempfile.NamedTemporaryFile("w", delete=False, suffix=".jsonc") as t:
        json.dump({"modules": [{"type": "custom", "key": "Shell", "keyColor": "yellow", "format": ("fish " + shell).strip()}]}, t)
        cfg = t.name
    args = [
        "fastfetch", "--pipe", "false", "--logo", logo, "--logo-type", "file-raw",
        "--logo-width", str(W), "--logo-height", str(ROWS),
        "--logo-padding-left", "1", "--logo-padding-right", "2",
        "-c", cfg, "--structure", "Title:Separator:OS:Kernel:Uptime:Packages:Custom:WM:CPU:GPU:Memory:Disk:Battery",
    ]
    try:
        out = subprocess.run(args, capture_output=True, text=True).stdout
    except FileNotFoundError:
        out = "\n".join(last) + "\n"
    finally:
        os.unlink(logo)
        os.unlink(cfg)
    sys.stdout.write(out)
    sys.stdout.flush()
    n = out.count("\n")
    if not sys.stdout.isatty() or not sys.stdin.isatty() or pal["reduced"] or shutil.get_terminal_size().lines < n + 2:
        return
    fd = sys.stdin.fileno()
    old_tty = None
    try:
        old_tty = termios.tcgetattr(fd)
        tty.setcbreak(fd)
    except Exception:
        old_tty = None
    sys.stdout.write(E + "?25l")
    try:
        for f in fs:
            sys.stdout.write(E + str(n) + "A")
            for line in f:
                sys.stdout.write("\r" + E + "2G" + line + "\n")
            if n > ROWS:
                sys.stdout.write(E + str(n - ROWS) + "B")
            sys.stdout.flush()
            if select.select([fd], [], [], 0.08)[0]:
                sys.stdout.write(E + str(n) + "A")
                for line in last:
                    sys.stdout.write("\r" + E + "2G" + line + "\n")
                if n > ROWS:
                    sys.stdout.write(E + str(n - ROWS) + "B")
                break
    finally:
        if old_tty is not None:
            try:
                termios.tcsetattr(fd, termios.TCSADRAIN, old_tty)
            except Exception:
                pass
        sys.stdout.write(E + "?25h")
        sys.stdout.flush()

main()
