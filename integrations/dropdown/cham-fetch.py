#!/usr/bin/env python3
# cham-fetch.py — fastfetch for the dropdown terminal with Cham, the desk pet, as an animated ASCII logo: he looks
# about with his independent turret eyes, grins, and fades into the Cheshire chameleon (floating googly eyes + grin),
# one eye left wonky. fastfetch prints first with the last frame as its logo; the animation then plays in the logo's
# place (~1.8 s). Not a terminal, a small one, reduced motion on in Chameleon or its fetchAnim switch off: just the
# still last frame.
# Colours are terminal palette slots, so they follow the Matugen kitty theme. Run as python3 -I. (2026-12-11)
import json, os, random, select, shutil, subprocess, sys, tempfile, termios, time, tty

W, H = 26, 9
BODY = [
    "        _/\\/\\/\\_         ",
    "     .-'        '-.      ",
    "    (                )   ",
    "    |                |   ",
    "    |                |  _",
    "    |   .   ..   .   | ( ",
    "     \\    .    .    /__/ ",
    "      '-.________.-'---' ",
    "       ^^   ^^  ^^  ^^   ",
]
BODY = [r.ljust(W)[:W] for r in BODY]
EYE_ROW, EYE_L, EYE_R = 2, 7, 15          # eyes: "( o)" four cells each
# pupil: (column inside the eye 1|2, char: ° up, o middle, . down)
GAZE = {"l": (1, "o"), "r": (2, "o"), "u": (1, "°"), "ur": (2, "°"), "d": (1, "."), "dr": (2, ".")}
MOUTHS = [  # (row, col, text) per grin stage
    [(4, 9, "`-.__.-`")],
    [(4, 8, "\\`-.__.-`/")],
    [(4, 7, "\\ vVvVvVv /"), (5, 8, "'-^^^^^-'")],
    [(3, 7, "\\          /"), (4, 8, "\\vVvVvVvV/"), (5, 9, "'^^^^^^'"), (6, 10, "'-..-'")],
]
E = "\x1b["
BODYC, EYEC, PUPC, GRINC, RST = E + "32m", E + "1;97m", E + "1;35m", E + "1;97m", E + "0m"

def frame(gl, gr, grin, keep):
    # gl, gr: GAZE keys; grin: MOUTHS index; keep: set of body cells still shown (None = all)
    cells = [[(ch, BODYC) if ch != " " and (keep is None or (y, x) in keep) else (" ", "") for x, ch in enumerate(row)]
             for y, row in enumerate(BODY)]
    for (row, col, text) in MOUTHS[grin]:
        for i, ch in enumerate(text):
            if ch != " ": cells[row][col + i] = (ch, GRINC)
    for col, g in ((EYE_L, gl), (EYE_R, gr)):
        pc, pch = GAZE[g]
        for i, ch in enumerate("(  )"): cells[EYE_ROW][col + i] = (ch, EYEC)
        cells[EYE_ROW][col + pc] = (pch, PUPC)
    out = []
    for row in cells:
        s, cur = "", None
        for ch, c in row:
            if c != cur: s += (c or RST); cur = c
            s += ch
        out.append(s + RST)
    return out

def frames():
    rnd = random.Random(7)
    body_cells = [(y, x) for y, row in enumerate(BODY) for x, ch in enumerate(row) if ch != " "]
    rnd.shuffle(body_cells)
    fs = []
    for gl, gr in (("l", "r"), ("u", "r"), ("u", "dr"), ("l", "dr"), ("r", "ur"), ("r", "r")):   # eyes scan on their own
        fs.append(frame(gl, gr, 0, None))
    for g in (1, 2, 3):                                                                          # the grin spreads
        fs.append(frame("r", "l", g, None))
    for k in (0.8, 0.6, 0.4, 0.2, 0.0):                                                          # the body fades away
        fs.append(frame("r", "l", 3, set(body_cells[:int(len(body_cells) * k)])))
    for gl, gr in (("r", "u"), ("r", "ur"), ("r", "dr"), ("r", "d"), ("r", "ur")):              # one eye goes wonky
        fs.append(frame(gl, gr, 3, set()))
    return fs

def reduced():   # Chameleon's reduced motion, or its "Animated Cham in fastfetch" switch off (theme.fetchAnim)
    try:
        p = os.path.expanduser("~/.config/quickshell/chameleon/state/theme.json")
        with open(p) as f: t = json.load(f)
        return bool(t.get("reducedMotion")) or t.get("fetchAnim") is False
    except Exception: return False

def main():
    fs = frames()
    if "--preview" in sys.argv:
        for f in fs: print("\n".join(f)); print("-" * W)
        return
    last = fs[-1]
    with tempfile.NamedTemporaryFile("w", delete=False, suffix=".txt") as t:
        t.write("\n".join(last) + "\n"); logo = t.name
    shell = os.environ.get("CHAM_FISH_VERSION", "")
    if not shell:
        try: shell = subprocess.run(["fish", "--version"], capture_output=True, text=True).stdout.split()[-1]
        except Exception: shell = ""
    # fastfetch would name this script as the shell: the Shell line is a custom module filled in by hand
    with tempfile.NamedTemporaryFile("w", delete=False, suffix=".jsonc") as t:
        json.dump({"modules": [{"type": "custom", "key": "Shell", "keyColor": "yellow", "format": ("fish " + shell).strip()}]}, t)
        cfg = t.name
    args = ["fastfetch", "--pipe", "false", "--logo", logo, "--logo-type", "file-raw", "--logo-width", str(W),
            "--logo-height", str(H), "--logo-padding-left", "1", "--logo-padding-right", "2",
            "-c", cfg, "--structure", "Title:Separator:OS:Kernel:Uptime:Packages:Custom:WM:CPU:GPU:Memory:Disk:Battery"]
    try: out = subprocess.run(args, capture_output=True, text=True).stdout
    except FileNotFoundError: out = "\n".join(last) + "\n"
    finally: os.unlink(logo); os.unlink(cfg)
    sys.stdout.write(out); sys.stdout.flush()
    n = out.count("\n")
    if not sys.stdout.isatty() or not sys.stdin.isatty() or reduced() or shutil.get_terminal_size().lines < n + 2: return
    fd = sys.stdin.fileno()
    old_tty = None
    try:
        old_tty = termios.tcgetattr(fd)
        tty.setcbreak(fd)
    except Exception:
        old_tty = None
    sys.stdout.write(E + "?25l")                                    # hide the cursor while he plays
    try:
        for f in fs:
            sys.stdout.write(E + str(n) + "A")                      # back to the logo's top row
            for line in f: sys.stdout.write("\r" + E + "2G" + line + "\n")
            if n > H: sys.stdout.write(E + str(n - H) + "B")         # and down past the info again
            sys.stdout.flush()
            # Abort instantly on the first keypress (key stays queued for Fish)
            if select.select([fd], [], [], 0.045)[0]:
                # Snap to the resting Cheshire frame before handing back the prompt
                sys.stdout.write(E + str(n) + "A")
                for line in last: sys.stdout.write("\r" + E + "2G" + line + "\n")
                if n > H: sys.stdout.write(E + str(n - H) + "B")
                break
    finally:
        if old_tty is not None:
            try: termios.tcsetattr(fd, termios.TCSADRAIN, old_tty)
            except Exception: pass
        sys.stdout.write(E + "?25h"); sys.stdout.flush()

main()
