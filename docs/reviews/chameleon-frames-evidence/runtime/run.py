import base64, json, os, pathlib, subprocess as sp, time, sys
R = pathlib.Path(sys.argv[1]); CAPS = R / "caps"; LOG = (R / "run.log").open("w")
def log(*a): print(*a, file=LOG, flush=True); print(*a, flush=True)
RUN = os.environ["XDG_RUNTIME_DIR"]; HYPRDIR = pathlib.Path(RUN) / "hypr"
live_sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", ""); live_way = os.environ.get("WAYLAND_DISPLAY", "")
base = dict(os.environ, HOME=str(R / "home"), XDG_CONFIG_HOME=str(R / "home/.config"), XDG_CACHE_HOME=str(R / "home/.cache"), XDG_STATE_HOME=str(R / "home/.local/state"))
before = set(p.name for p in HYPRDIR.iterdir()) if HYPRDIR.exists() else set()
hyp = sp.Popen(["Hyprland", "-c", str(R / "hyprland.lua")], env=base, stdout=(R / "hypr.log").open("w"), stderr=sp.STDOUT)
sig = sock = None
for _ in range(80):
    time.sleep(0.25)
    new = [p for p in HYPRDIR.iterdir() if p.name not in before] if HYPRDIR.exists() else []
    for d in new:
        lk = d / "hyprland.lock"
        if lk.exists():
            lines = lk.read_text().split()
            if lines and lines[0] == str(hyp.pid) and len(lines) > 1: sig, sock = d.name, lines[1]
    if sig: break
    if hyp.poll() is not None: break
# ours = the instance's lock file names the Hyprland we started; never the live compositor's signature or socket
ok = bool(sig) and sig != live_sig and sock != live_way and (pathlib.Path(RUN) / sock).exists()
log("nested", {"pid": hyp.pid, "sig": sig, "sock": sock, "live_sig_differs": sig != live_sig, "sock_not_live": sock != live_way, "lock_pid_is_ours": True, "ok": ok})
if not ok:
    hyp.terminate(); sys.exit("ABORT: could not prove the nested instance is ours")
env = dict(base, WAYLAND_DISPLAY=sock, HYPRLAND_INSTANCE_SIGNATURE=sig)
def run(a, check=False): return sp.run(a, env=env, text=True, capture_output=True, check=check)
QS = ["qs", "-p", str(R / "config")]
def call(*a):
    p = run(QS + ["ipc", "call", "chameleon", *a]); return (p.stdout.strip() or p.stderr.strip())
def put(f, path, v): return call("setb64", f, path, base64.b64encode(json.dumps(v).encode()).decode())
def ev(expr): p = run(["hyprctl", "eval", expr]); return (p.stdout + p.stderr).strip()
def shot(n, wait=0.8):
    time.sleep(wait); run(["grim", str(CAPS / (n + ".png"))]); log("shot", n)
def clients():
    p = run(["hyprctl", "clients", "-j"])
    try: return [{k: c.get(k) for k in ("class", "at", "size", "floating", "fullscreen", "focusHistoryID")} for c in json.loads(p.stdout)]
    except Exception: return p.stdout[:300]
procs = []
try:
    procs.append(sp.Popen(["awww-daemon"], env=env, stdout=sp.DEVNULL, stderr=sp.DEVNULL)); time.sleep(0.6)
    run(["awww", "clear", "20242b"])
    qs = sp.Popen(QS, env=env, stdout=(R / "qs.log").open("w"), stderr=sp.STDOUT); procs.append(qs)
    for i in range(60):
        time.sleep(0.25)
        if run(QS + ["ipc", "call", "chameleon", "get", "layout", "bars.top.shape"]).returncode == 0: break
    log("qs ipc up after", i * 0.25, "s; top shape", call("get", "layout", "bars.top.shape"))
    for t in ("A", "B"):
        procs.append(sp.Popen(["kitty", "--class", "audit" + t, "-o", "background=#1b1f27", "sh", "-c", "printf 'window %s\\n' " + t + "; sleep 600"], env=env, stdout=sp.DEVNULL, stderr=sp.DEVNULL)); time.sleep(0.9)
    log("hypr general", run(["hyprctl", "getoption", "general:border_size"]).stdout.strip()[:120])
    log("clients tiled", clients())
    log("frame state", call("get", "geometry", "frame"), call("get", "geometry", "windowFocus"), call("get", "geometry", "hyprBorder"))
    shot("01-tiled-current")
    for m in ("none", "hairline", "brackets", "double-bevel", "stepped"):
        put("geometry", "frame.activeFrameMode", m); put("geometry", "windowFocus.mode", "clamps" if m == "brackets" else m)
        shot("02-tiled-frame-" + m)
    put("geometry", "frame.activeFrameMode", "brackets"); put("geometry", "windowFocus.mode", "clamps")
    log("float", ev('hl.dispatch(hl.dsp.window.float({ action = "toggle" }))')); log("clients float", clients()); shot("03-floating-active")
    log("float back", ev('hl.dispatch(hl.dsp.window.float({ action = "toggle" }))'))
    for label, expr in (("maximized", 'hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized" }))'), ("maximized-1", 'hl.dispatch(hl.dsp.window.fullscreen({ mode = 1 }))')):
        r = ev(expr); log(label, r); log("clients " + label, clients()); shot("04-" + label); ev(expr.replace("})", "})") if False else expr)
        time.sleep(0.4)
    log("unmax", clients())
    r = ev('hl.dispatch(hl.dsp.window.fullscreen())'); log("fullscreen", r); log("clients fs", clients()); shot("05-fullscreen"); ev('hl.dispatch(hl.dsp.window.fullscreen())')
    put("hud", "multiWindow", True); shot("06-multiwindow"); put("hud", "multiWindow", False)
    put("geometry", "bezel.enabled", True); put("geometry", "bezel.mode", "cockpit")
    for top, bottom in (("fused", "tabs"), ("tabs", "floating"), ("floating", "fused"), ("fused", "fused")):
        put("geometry", "bezel.frameModes", {"top": top, "bottom": bottom}); put("layout", "bars.bottom.enabled", True)
        shot(f"07-bezel-{top}-{bottom}", 1.0)
    log("clients bezel", clients())
    put("theme", "source", "static"); shot("08-static-palette")
    put("theme", "source", "matugen"); run(["awww", "clear", "e8e4db"]); shot("09-light-wallpaper", 1.2)
    log("layers", run(["hyprctl", "layers", "-j"]).stdout[:1500])
finally:
    for p in reversed(procs):
        if p.poll() is None: p.terminate()
    time.sleep(0.6)
    hyp.terminate()
    try: hyp.wait(timeout=8)
    except Exception: hyp.kill()
    log("teardown: hyprland exit", hyp.poll(), "instance dir still present:", (HYPRDIR / sig).exists() if sig else None)
