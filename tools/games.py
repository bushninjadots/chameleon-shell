#!/usr/bin/env -S python3 -I
# Chameleon · tools/games.py — the games on this computer, for services/GameLibrary.qml. Reads local files only: Steam (and
# the other programs added to it), Heroic, Lutris, Faugus, Anker Launcher, and folders in which every folder is a game. No network.
#
#   games.py list [--folder DIR]…    one JSON line: {games, folders, runner}; also kept in the cache
#   games.py cached                  the last list, at once
#   games.py start ID                start a game from the last list; exit 3 + one line on stderr when it can't
#   games.py watch [ID]              one JSON line each time the running game changes; ends when nothing has run for a while
#   games.py played ID               remember that an installed app (app:…) was started now
#   games.py stop ID                 ask a running game to quit (SIGTERM)
#   games.py program ID              a folder game: use the next of its programs
import glob, json, os, re, shlex, signal, sqlite3, struct, subprocess, sys, time

HOME = os.path.expanduser("~")
CONFIG = os.environ.get("XDG_CONFIG_HOME") or HOME + "/.config"
DATA = os.environ.get("XDG_DATA_HOME") or HOME + "/.local/share"
CACHE = (os.environ.get("XDG_CACHE_HOME") or HOME + "/.cache") + "/chameleon/games.json"
STATE = (os.environ.get("XDG_STATE_HOME") or HOME + "/.local/state") + "/chameleon/games-played.json"
IMAGE = (".jpg", ".jpeg", ".png", ".webp")
SHOTS = 8

# ── small helpers ──
def read_json(path, default=None):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError, RecursionError):
        return default

def write_json(path, value):
    tmp = "%s.%d" % (path, os.getpid())
    try:
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(tmp, "w", encoding="utf-8") as f:
            json.dump(value, f)
        os.replace(tmp, path)
    except OSError as e:
        print("[!] could not save %s: %s" % (path, e.strerror), file=sys.stderr)

def num(v):
    try:
        return max(0, int(float(v)))
    except (TypeError, ValueError, OverflowError):
        return 0

def rows(v):
    return [x for x in v if isinstance(x, dict)] if isinstance(v, list) else []

def listdir(path):
    try:
        return sorted(os.listdir(path))
    except OSError:
        return []

def first(*paths):
    return next((p for p in paths if p and os.path.isfile(p)), "")

def with_image_ext(base):
    return first(*[base + e for e in IMAGE])

def inside(path, folder):
    return bool(folder) and (path == folder or path.startswith(folder.rstrip("/") + "/"))

def real(path):
    return os.path.realpath(path) if path else ""

def game(id, name, source, **more):
    g = {"id": id, "name": " ".join(str(name).split())[:120], "source": source, "cover": "", "hero": "", "shots": [],
         "last": 0, "secs": 0, "installed": True, "progress": -1, "dir": ""}
    g.update(more)
    return g

# ── Valve's own file format, as text and as bytes ──
TOKEN = re.compile(r'"((?:[^"\\]|\\.)*)"|([{}])|//[^\n]*')

def vdf(path):
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            text = f.read(32 << 20)
    except OSError:
        return {}
    top = {}
    stack, key = [top], None
    for m in TOKEN.finditer(text):
        word, brace = m.group(1), m.group(2)
        if brace == "{":
            child = {}
            if key is not None:
                stack[-1][key.lower()] = child
            stack.append(child)
            key = None
        elif brace == "}":
            if len(stack) > 1:
                stack.pop()
            key = None
        elif word is not None:
            word = re.sub(r"\\(.)", r"\1", word)
            if key is None:
                key = word
            else:
                stack[-1][key.lower()] = word
                key = None
    return top

def dig(tree, *keys):
    for k in keys:
        tree = tree.get(k) if isinstance(tree, dict) else None
    return tree if isinstance(tree, dict) else {}

def binary_vdf(data):
    at = 0
    def text():
        nonlocal at
        end = data.index(b"\0", at)
        s = data[at:end].decode("utf-8", "replace")
        at = end + 1
        return s
    def level(depth):
        nonlocal at
        out = {}
        while at < len(data) and depth < 32:
            kind = data[at]
            at += 1
            if kind == 8:
                break
            key = text().lower()
            if kind == 0:
                out[key] = level(depth + 1)
            elif kind == 1:
                out[key] = text()
            elif kind == 2:
                out[key] = struct.unpack_from("<I", data, at)[0]
                at += 4
            elif kind == 7:
                out[key] = struct.unpack_from("<Q", data, at)[0]
                at += 8
            else:
                raise ValueError("unknown field")
        return out
    return level(0)

# ── Steam ──
STEAM_TOOL = re.compile(r"^(Proton( |$)|Steam Linux Runtime|Steamworks Common|SteamVR|Steam Controller Configs)", re.I)

def steam_roots():
    out = []
    for p, cmd in ((HOME + "/.steam/root", ["steam"]), (HOME + "/.steam/steam", ["steam"]), (DATA + "/Steam", ["steam"]),
                   (HOME + "/.var/app/com.valvesoftware.Steam/data/Steam", ["flatpak", "run", "com.valvesoftware.Steam"])):
        r = real(p)
        if os.path.isdir(r) and r not in [o[0] for o in out]:
            out.append((r, cmd))
    return out

def steam_art(root, appid):
    old = root + "/appcache/librarycache/" + appid
    cover, hero = first(old + "_library_600x900.jpg"), first(old + "_library_hero.jpg", old + "_header.jpg", old + "_library_header.jpg")
    if cover and hero:
        return cover, hero
    files = sorted(glob.glob(glob.escape(old) + "/*") + glob.glob(glob.escape(old) + "/*/*"))
    def named(*ends):
        return next((f for e in ends for f in files if os.path.basename(f).startswith(e) and f.endswith(IMAGE)), "")
    return cover or named("library_600x900", "library_capsule"), hero or named("library_hero.", "library_hero_2x", "header", "library_header")

def steam(played):
    games, dirs = [], []
    for root, cmd in steam_roots():
        users = [u for u in glob.glob(glob.escape(root) + "/userdata/*") if os.path.basename(u).isdigit() and os.path.basename(u) != "0"]
        users.sort(key=lambda u: -(os.path.getmtime(u + "/config/localconfig.vdf") if os.path.isfile(u + "/config/localconfig.vdf") else 0))
        stats = {}
        for u in users:
            apps = dig(vdf(u + "/config/localconfig.vdf"), "userlocalconfigstore", "software", "valve", "steam", "apps")
            for k, v in apps.items():
                if isinstance(v, dict) and num(v.get("lastplayed")) >= stats.get(k, (0, 0))[0]:
                    stats[k] = (num(v.get("lastplayed")), num(v.get("playtime")) * 60)
        def shots(appid):
            found = [f for u in users for f in glob.glob(glob.escape(u + "/760/remote/" + appid + "/screenshots") + "/*.jpg")]
            return sorted(found, key=os.path.basename, reverse=True)[:SHOTS]
        libs = [root]
        for d in ("/steamapps", "/Steamapps"):
            for v in dig(vdf(root + d + "/libraryfolders.vdf"), "libraryfolders").values():
                p = v.get("path") if isinstance(v, dict) else v
                if isinstance(p, str) and p.startswith("/"):
                    libs.append(p)
        seen = set()
        for lib in dict.fromkeys(real(p) for p in libs):
            for man in glob.glob(glob.escape(lib) + "/[sS]teamapps/appmanifest_*.acf"):
                a = dig(vdf(man), "appstate")
                appid, name = str(a.get("appid") or ""), a.get("name")
                if not appid.isdigit() or appid in seen or not isinstance(name, str) or not name or STEAM_TOOL.match(name):
                    continue
                seen.add(appid)
                place = os.path.join(os.path.dirname(man), "common", str(a.get("installdir") or ""))
                dirs.append(place)
                want, got = num(a.get("bytestodownload")), num(a.get("bytesdownloaded"))
                flags = num(a.get("stateflags"))   # 4 installed, 256 and 1024 an update runs, 512 it is paused, 1048576 downloading
                loads = want > got and not flags & 512 and (not flags & 4 or flags & 0x100500)   # an update that only waits is not on its way
                last, secs = stats.get(appid, (0, 0))
                cover, hero = steam_art(root, appid)
                games.append(game("steam:" + appid, name, "Steam", cover=cover, hero=hero, shots=shots(appid), dir=place,
                                  last=max(last, num(a.get("lastplayed"))), secs=secs, installed=bool(flags & 4),
                                  progress=round(got / want, 3) if loads else -1, start=cmd + ["steam://rungameid/" + appid]))
        for u in users:   # programs the person added to Steam
            try:
                with open(u + "/config/shortcuts.vdf", "rb") as f:
                    items = dig(binary_vdf(f.read(8 << 20)), "shortcuts").values()
            except (OSError, ValueError, struct.error, RecursionError):
                continue
            for s in items:
                appid, name = (s.get("appid"), s.get("appname")) if isinstance(s, dict) else (None, None)
                if not isinstance(appid, int) or not appid or not name or str(appid) in seen:
                    continue
                seen.add(str(appid))
                grid = u + "/config/grid/%d" % appid
                exe = str(s.get("exe") or "").strip('"')
                dirs.append(exe)
                run = (appid << 32) | 0x02000000
                games.append(game("steam:%d" % appid, name, "Steam", cover=with_image_ext(grid + "p"), hero=with_image_ext(grid + "_hero") or with_image_ext(grid),
                                  shots=shots(str(run)) or shots(str(appid)), last=num(s.get("lastplaytime")), start=cmd + ["steam://rungameid/%d" % run]))
    return games, dirs

# ── Heroic: Epic, GOG, Amazon and programs added by hand ──
def heroic(played):
    games, dirs = [], []
    for base, cmd in ((CONFIG + "/heroic", ["heroic"]), (HOME + "/.var/app/com.heroicgameslauncher.hgl/config/heroic", ["flatpak", "run", "com.heroicgameslauncher.hgl"])):
        if not os.path.isdir(base):
            continue
        times = read_json(base + "/store/timestamp.json", {})
        found = []
        for f, runner in (("legendary", "legendary"), ("nile", "nile")):
            lib = read_json(base + "/store_cache/%s_library.json" % f, {})
            for g in rows(lib.get("library") if isinstance(lib, dict) else None):
                if g.get("is_installed") is True and not (g.get("install") or {}).get("is_dlc"):
                    found.append((runner, g.get("app_name"), g.get("title"), (g.get("install") or {}).get("install_path")))
        gog = read_json(base + "/store_cache/gog_library.json", {})
        titles = {g.get("app_name"): g.get("title") for g in rows(gog.get("games") if isinstance(gog, dict) else None)}
        inst = read_json(base + "/gog_store/installed.json", {})
        for g in rows(inst.get("installed") if isinstance(inst, dict) else None):
            if not g.get("is_dlc"):
                path = str(g.get("install_path") or "")
                found.append(("gog", g.get("appName"), titles.get(g.get("appName")) or os.path.basename(path.rstrip("/")), path))
        side = read_json(base + "/sideload_apps/library.json", {})
        for g in rows(side.get("games") if isinstance(side, dict) else None):
            if g.get("is_installed") is not False:
                found.append(("sideload", g.get("app_name"), g.get("title"), g.get("folder_name")))
        for runner, app, title, path in found:
            if not isinstance(app, str) or not re.fullmatch(r"[\w.\-]{1,128}", app) or not title:
                continue
            t = times.get(app) if isinstance(times, dict) and isinstance(times.get(app), dict) else {}
            place = path if isinstance(path, str) and path.startswith("/") else ""
            dirs.append(place)
            games.append(game("heroic:" + app, title, "Heroic", cover=with_image_ext(base + "/icons/" + app), dir=place, last=iso(t.get("lastPlayed")),
                              secs=num(t.get("totalPlayed")) * 60, start=cmd + ["heroic://launch/%s/%s" % (runner, app)]))
    return games, dirs

def iso(v):
    m = re.match(r"(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d):(\d\d)", v) if isinstance(v, str) else None
    try:
        import calendar
        return calendar.timegm(tuple(int(x) for x in m.groups()) + (0, 0, 0)) if m else 0
    except ValueError:
        return 0

# ── Lutris ──
def lutris(played):
    games, dirs = [], []
    flat = HOME + "/.var/app/net.lutris.Lutris/data/lutris"
    for base, cmd in ((DATA + "/lutris", ["env", "LUTRIS_SKIP_INIT=1", "lutris"]), (flat, ["flatpak", "run", "net.lutris.Lutris"])):
        db = first(base + "/pga.db", CONFIG + "/lutris/pga.db" if base != flat else "")
        if not db:
            continue
        try:
            con = sqlite3.connect("file:%s?mode=ro" % re.sub(r"([%?#])", lambda m: "%%%02X" % ord(m.group(1)), db), uri=True, timeout=2)
            con.row_factory = sqlite3.Row
            table = [dict(r) for r in con.execute("select * from games where installed = 1")]
            con.close()
        except sqlite3.Error as e:
            print("[!] Lutris: %s" % e, file=sys.stderr)
            continue
        for r in table:
            if r.get("runner") == "steam" or not r.get("name") or not num(r.get("id")):
                continue
            slug, place = os.path.basename(str(r.get("slug") or "")), str(r.get("directory") or "")
            art = [d + "/coverart/" + slug for d in (base, HOME + "/.cache/lutris")]
            banner = [d + "/banners/" + slug for d in (base, HOME + "/.cache/lutris")]
            dirs.append(place)
            games.append(game("lutris:%d" % num(r["id"]), r["name"], "Lutris", cover=first(*map(with_image_ext, art)) if slug else "", hero=first(*map(with_image_ext, banner)) if slug else "",
                              dir=place, last=num(r.get("lastplayed")), secs=num(float(r.get("playtime") or 0) * 3600), start=cmd + ["lutris:rungameid/%d" % num(r["id"])]))
    return games, dirs

# ── Faugus ──
def faugus(played):
    games, dirs = [], []
    base = DATA + "/faugus-launcher"
    for g in rows(read_json(base + "/games.json", [])):
        gid, path = g.get("gameid"), str(g.get("path") or "")
        if not isinstance(gid, str) or not gid or gid.startswith("-") or not g.get("title") or g.get("hidden") in (True, "true") or g.get("runner") == "steam":
            continue
        dirs.append(path)
        cover = str(g.get("cover") or "")
        games.append(game("faugus:" + gid, g["title"], "Faugus", cover=first(cover) or with_image_ext(base + "/covers/" + os.path.basename(gid)), hero=with_image_ext(base + "/banners/" + os.path.basename(gid)),
                          dir=os.path.dirname(path), secs=num(g.get("playtime")), start=["faugus-launcher", "--game", gid]))
    return games, dirs

# ── Anker Launcher: started through the launcher itself, which knows each game's Windows folder (its saves) and settings ──
def anker_launcher():
    import shutil
    if shutil.which("anker-launcher"):
        return "anker-launcher"
    seen = []
    for entry in glob.glob(glob.escape(DATA) + "/applications/*.desktop"):
        try:
            with open(entry, encoding="utf-8", errors="replace") as f:
                line = next((x[5:] for x in f if x.startswith("Exec=") and "anker" in x.lower()), "")
            seen.append((shlex.split(line) or [""])[0])
        except (OSError, ValueError):
            continue
    for spot in ("", "/Applications", "/Games", "/games", "/Downloads"):
        seen += glob.glob(glob.escape(HOME + spot) + "/*.AppImage")
    # a name with a dot in front is the launcher's own backup of an older version
    fits = [p for p in seen if re.match(r"anker[ _.-]?launcher", os.path.basename(p), re.I) and os.path.isabs(p) and os.path.isfile(p) and os.access(p, os.X_OK)]
    return max(fits, key=os.path.getmtime, default="")

def anker_art(app, kind):
    if not str(app or "").isdigit():
        return ""
    own = DATA + "/net.ankergames.launcher/custom-art/steam-%s-%s-" % (app, kind)
    kept = os.path.dirname(os.path.dirname(CACHE)) + "/net.ankergames.launcher/artwork/%s-%s-" % (app, kind)
    return next((f for p in (own, kept) for f in sorted(glob.glob(glob.escape(p) + "*")) if f.endswith(IMAGE)), "")

def anker(played):
    base, art = CONFIG + "/net.ankergames.launcher", DATA + "/net.ankergames.launcher/custom-art/"
    lib, own = read_json(base + "/library.json", {}), read_json(base + "/custom_games.json", {})
    found = []
    for g in rows(list(dig(lib, "games").values())):
        place = str(g.get("root") or "")
        app = dig(g, "source", "source").get("steam_app_id")
        steam_cover, steam_hero = next(((c, h) for c, h in (steam_art(r, app) for r, _ in steam_roots()) if c or h), ("", "")) if str(app or "").isdigit() else ("", "")
        if g.get("uninstalling") is not True and os.path.isdir(place):
            found.append((g.get("game_id"), g, place, anker_art(app, "portrait") or steam_cover or folder_cover(place, ""), anker_art(app, "hero") or steam_hero))
    for g in rows(list(dig(own, "games").values())):   # programs added by hand
        prog = str(g.get("program") or "")
        if os.path.isfile(prog):
            cover, hero = (first(art + os.path.basename(str(g.get(k) or "-"))) for k in ("art", "hero"))
            found.append((g.get("id"), g, os.path.dirname(prog), cover, hero))
    cmd = anker_launcher() if found else ""
    if not cmd:
        return [], []   # the folders themselves are still looked through
    return [game("anker:%d" % i, g["title"], "Anker", cover=c, hero=h, dir=p, last=num(g.get("last_played_at")), secs=num(g.get("playtime_minutes")) * 60, start=[cmd, "--launch-game=%d" % i])
            for i, g, p, c, h in found if isinstance(i, int) and g.get("title")], [p for _, _, p, _, _ in found]

# ── folders of games: every folder in them is a game, such as the ready-to-play ones from Anker Games ──
ANKER = re.compile(r"^anker[ _.-]?games?$", re.I)
ANKER_TAIL = re.compile(r"[\s_.\-(\[]*anker[\s_.-]?games?(\.(com|net|org))?[)\]]*", re.I)
NOT_A_GAME = re.compile(r"^(heroic|umu|lutris|steam|steamlibrary|steamapps|bottles|prefix(es)?|wine|\..*)$", re.I)
NOT_THE_PROGRAM = re.compile(r"unins|setup|install|redist|vcredist|vc_|dxsetup|directx|dotnet|crash|report|handler|helper|updat|cefprocess|webhelper|notification|benchmark|config|settings|server|editor|quicksfv|unitycrash|"
                             r"easyanticheat|eac_|battleye|be_?service|7z|touchup|cleanup|dowser|python|oalinst|physx|language|register|activation", re.I)
SKIP_DIR = re.compile(r"^(_?_?commonredist|_?redist(ributables?)?|directx|dotnet|support|__installer|installers?|engine|monobleedingedge|mono|jre|jdk|.*_data|plugins?|docs?|manual|soundtrack|ost|bonus|\..*)$", re.I)

def tidy(name):
    n = ANKER_TAIL.sub("", name)
    if " " not in n:
        n = re.sub(r"[_.]+", " ", n)
        n = re.sub(r"(?<=[a-z])(?=[A-Z])", " ", n)
    n = re.sub(r"[\s\-(\[]*\b(v\d+([ .]\d+)*[a-z]?|build[ .]?\d+)\b[)\]]*.*$", "", n, flags=re.I)
    return " ".join(n.replace("_", " ").split()).strip(" -") or name

def words(s):
    return re.sub(r"[^a-z0-9]", "", s.lower())

def programs(folder):
    """What could start the game in this folder, best first: paths relative to it."""
    title = tidy(os.path.basename(folder))
    name, short = words(title), "".join(x[0] for x in re.findall(r"[a-z]+|\d+", title.lower()))
    out, looked = [], 0
    for top, subs, files in os.walk(folder):
        rel = os.path.relpath(top, folder)
        depth = 0 if rel == "." else rel.count("/") + 1
        looked += 1
        subs[:] = sorted(s for s in subs if not SKIP_DIR.match(s)) if depth < 5 and looked < 400 else []
        if "drive_c" in subs:
            subs.remove("drive_c")
        for f in files:
            low, path = f.lower(), os.path.join(top, f)
            stem = low.rsplit(".", 1)[0]
            native = low.endswith((".x86_64", ".x86", ".appimage")) or low in ("start.sh", "run.sh", "launch.sh", "play.sh") or (low.endswith(".sh") and words(stem) == name)
            w = words(stem)
            if not (low.endswith(".exe") or native) or (w != name and NOT_THE_PROGRAM.search(stem)):
                continue
            score = -12 * depth
            score += 40 if w == name else 25 if w and name and (w in name or name in w) else 12 if w == short else 0
            score += 20 if os.path.isdir(os.path.join(top, f.rsplit(".", 1)[0] + "_Data")) else 0
            score += 30 if native else 0
            score -= 10 if re.search(r"launcher|32|x86$", stem) and not native else 0
            try:
                score += min(10, os.path.getsize(path) >> 20)
            except OSError:
                continue
            out.append((-score, os.path.relpath(path, folder)))
    return [p for _, p in sorted(out)][:12]

def is_prefix(folder):
    return os.path.isdir(folder + "/drive_c") or os.path.isfile(folder + "/system.reg")

def folder_cover(folder, prog):
    places = dict.fromkeys([folder, os.path.dirname(os.path.join(folder, prog))])
    for want in ("cover", "poster", "boxart", "box", "folder", "capsule", "library_600x900", "banner", "header"):
        for p in places:
            for f in listdir(p):
                if f.lower().endswith(IMAGE) and f.lower().rsplit(".", 1)[0] == want:
                    return os.path.join(p, f)
    return ""

def steam_number(folder, prog):
    top = os.path.dirname(os.path.join(folder, prog))
    for f in [top + "/steam_appid.txt", folder + "/steam_appid.txt"] + glob.glob(glob.escape(folder) + "/**/steam_settings/steam_appid.txt", recursive=True)[:1]:
        try:
            with open(f, encoding="ascii", errors="ignore") as h:
                n = h.read(32).strip()
            if n.isdigit() and n != "480":   # 480 is Steam's own test number
                return n
        except OSError:
            pass
    return ""

def game_folders(extra):
    """The folders that hold games, and single game folders lying around. Both lists hold real paths."""
    holders, single = [], []
    def add(p, to):
        r = real(p)
        if os.path.isdir(r) and r not in to:
            to.append(r)
    for p in extra:
        p = os.path.expanduser(p)
        if os.path.isabs(p):
            add(p, holders)
    for p in (HOME + "/Games", HOME + "/games"):
        add(p, holders)
    user = os.path.basename(HOME)
    for spot in [HOME, HOME + "/Downloads", HOME + "/Games", HOME + "/games"] + glob.glob("/mnt/*") + glob.glob("/run/media/%s/*" % glob.escape(user)):
        for d in listdir(spot):
            if "anker" in d.lower() and os.path.isdir(os.path.join(spot, d)):
                if ANKER.match(d):
                    add(os.path.join(spot, d), holders)
                    add(os.path.join(spot, d, "Games"), holders)   # where Anker Launcher puts them
                elif ANKER_TAIL.search(d):
                    add(os.path.join(spot, d), single)
    return holders, single

def folders(played, extra, taken):
    holders, single = game_folders(extra)
    chosen = played.get("programs") if isinstance(played.get("programs"), dict) else {}
    todo, pointed = list(single), []
    for h in holders:
        if any(f.lower().endswith((".exe", ".x86_64")) and not NOT_THE_PROGRAM.search(f) for f in listdir(h)):
            todo.append(h)   # one game, not a folder of them
            pointed.append(h)
        else:
            todo += [real(os.path.join(h, d)) for d in listdir(h) if not NOT_A_GAME.match(d)]
    taken = [t for t in (real(t) for t in taken) if t and t != "/"]
    out = []
    for d in dict.fromkeys(todo):
        if not os.path.isdir(d) or is_prefix(d) or (d in holders and d not in pointed) or any(inside(t, d) for t in taken) or any(inside(d, t) and t not in holders for t in taken):
            continue
        progs = programs(d)
        if not progs:
            continue
        gid = "folder:" + d
        prog = chosen.get(gid) if chosen.get(gid) in progs else progs[0]
        art = steam_number(d, prog)
        cover, hero = next(((c, h) for c, h in (steam_art(r, art) for r, _ in steam_roots()) if c or h), ("", "")) if art else ("", "")
        out.append(game(gid, tidy(os.path.basename(d)), "Folder", cover=folder_cover(d, prog) or cover, hero=hero, dir=d, program=prog, programs=progs))
    return out, holders

# ── all of it ──
def runner():
    import shutil
    return next((r for r in ("umu-run", "wine") if shutil.which(r)), "")

def library(extra):
    played = read_json(STATE, {})
    played = played if isinstance(played, dict) else {}
    games, taken = [], []
    for find in (steam, heroic, lutris, faugus, anker):
        try:
            g, d = find(played)
        except (OSError, ValueError, TypeError, AttributeError, KeyError) as e:   # one unreadable launcher never hides the others
            print("[!] %s: %s" % (find.__name__, e), file=sys.stderr)
            continue
        games += g
        taken += d
    g, holders = folders(played, extra, taken)
    games += g
    log = played.get("games") if isinstance(played.get("games"), dict) else {}
    for g in games:
        mine = log.get(g["id"]) if isinstance(log.get(g["id"]), dict) else {}
        g["last"] = max(g["last"], num(mine.get("last")))
        g["secs"] = max(g["secs"], num(mine.get("secs")))
    games.sort(key=lambda g: (-g["last"], g["name"].lower()))
    out = {"games": games[:3000], "folders": holders, "runner": runner(), "log": {k: v for k, v in log.items() if k.startswith("app:") and isinstance(v, dict)}}
    write_json(CACHE, out)
    return out

def known():
    c = read_json(CACHE, {})
    return rows(c.get("games")) if isinstance(c, dict) else []

def find_game(gid):
    g = next((g for g in known() if g.get("id") == gid), None)
    if not g:
        fail("That game is no longer in the list.")
    return g

def fail(text):
    print(text, file=sys.stderr)
    sys.exit(3)

def note(gid, secs=0):
    s = read_json(STATE, {})
    s = s if isinstance(s, dict) else {}
    all_games = s.setdefault("games", {})
    if not isinstance(all_games, dict):
        all_games = s["games"] = {}
    g = all_games.get(gid) if isinstance(all_games.get(gid), dict) else {}
    all_games[gid] = {"last": int(time.time()), "secs": num(g.get("secs")) + int(secs)}
    write_json(STATE, s)

def start(gid):
    import shutil
    g = find_game(gid)
    env, where = dict(os.environ), HOME
    if g.get("source") == "Folder":
        prog = os.path.join(g["dir"], g.get("program") or "")
        if not os.path.isfile(prog):
            fail("%s is no longer in its folder." % os.path.basename(prog))
        where = os.path.dirname(prog)
        if prog.lower().endswith(".exe"):
            use = runner()
            if not use:
                fail("This is a Windows game. Install umu-launcher or Wine to play it.")
            if use == "umu-run":
                env.setdefault("GAMEID", "umu-default")
            cmd = [use, prog]
        else:
            if not os.access(prog, os.X_OK):   # unpacking an archive often loses this
                try:
                    os.chmod(prog, os.stat(prog).st_mode | 0o100)
                except OSError:
                    fail("%s is not allowed to run." % os.path.basename(prog))
            cmd = [prog]
    else:
        cmd = g.get("start")
        if not isinstance(cmd, list) or not cmd:
            fail("That game can't be started from here.")
        name = "lutris" if "lutris" in cmd else cmd[0]
        if not shutil.which(name):
            fail("%s is not installed." % {"steam": "Steam", "heroic": "Heroic", "lutris": "Lutris", "flatpak": "Flatpak"}.get(name, os.path.basename(name)))
    note(gid)
    # its own scope: a restart of the shell never touches a running game
    subprocess.Popen([os.path.join(os.path.dirname(os.path.abspath(__file__)), "app-run.sh")] + cmd, cwd=where, env=env, start_new_session=True,
                     stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

# ── what runs now ──
WINE_OWN = {"wineserver", "wineserver64", "services.exe", "winedevice.exe", "explorer.exe", "plugplay.exe", "svchost.exe", "rpcss.exe", "tabtip.exe", "start.exe", "conhost.exe", "wineboot.exe", "winemenubuilder.exe", "steam.exe"}

def proc_file(pid, name):
    try:
        with open("/proc/%d/%s" % (pid, name), "rb") as f:
            return f.read(1 << 18)
    except OSError:
        return b""

def processes():
    out, me = {}, os.getuid()
    for d in os.listdir("/proc"):
        if d.isdigit():
            pid = int(d)
            try:
                if os.stat("/proc/" + d).st_uid != me:
                    continue
            except OSError:
                continue
            stat = proc_file(pid, "stat").decode("utf-8", "replace").rpartition(")")[2].split()
            if len(stat) < 20 or stat[0] == "Z":
                continue
            args = [a.decode("utf-8", "replace") for a in proc_file(pid, "cmdline").split(b"\0") if a]
            if args:
                out[pid] = {"parent": int(stat[1]), "born": int(stat[19]), "args": args}
    return out

def base_name(arg):
    return re.split(r"[/\\]", arg)[-1].lower()

def unix_path(arg):
    return arg[2:].replace("\\", "/") if re.match(r"[zZ]:[\\/]", arg) else arg

def boot():
    m = re.search(r"^btime (\d+)", open("/proc/stat").read(), re.M)
    return int(m.group(1)) if m else 0

def running(games):
    """{id: {pids, since}} of every game that runs now."""
    procs, found, tick = processes(), {}, os.sysconf("SC_CLK_TCK")
    kids = {}
    for pid, p in procs.items():
        kids.setdefault(p["parent"], []).append(pid)
    ids = {g["id"] for g in games}
    # the whole folder with its slash; longest first, so a game inside another's folder wins
    places = sorted(((real(g["dir"]).rstrip("/") + "/", g["id"]) for g in games if g.get("dir") and not inside(HOME, real(g["dir"])) and real(g["dir"]) != real(HOME + "/Games")), key=lambda x: -len(x[0]))
    def put(gid, pid):
        found.setdefault(gid, set()).add(pid)
    for pid, p in procs.items():
        a = p["args"]
        if pid == os.getpid() or base_name(a[0]) in WINE_OWN:
            continue
        if "SteamLaunch" in a[:4]:
            appid = next((x[6:] for x in a[:8] if x.startswith("AppId=")), "")
            if "steam:" + appid in ids:
                todo = [pid]
                while todo:
                    q = todo.pop()
                    if q not in found.get("steam:" + appid, ()):
                        put("steam:" + appid, q)
                        todo += kids.get(q, [])
            continue
        try:
            exe = os.readlink("/proc/%d/exe" % pid)
        except OSError:
            exe = ""
        hit = next((gid for d, gid in places if exe.startswith(d)), None)
        if not hit:   # a Windows program: the file it was started with
            prog = next((unix_path(x) for x in a[:3] if x.lower().endswith(".exe")), "")
            if prog and not prog.startswith("/"):
                try:
                    prog = os.path.join(os.readlink("/proc/%d/cwd" % pid), prog)
                except OSError:
                    prog = ""
            if prog:
                prog = real(prog)
                hit = next((gid for d, gid in places if prog.startswith(d)), None)
        if hit:
            put(hit, pid)
    start_of = boot()
    return {gid: {"pids": sorted(p), "since": start_of + min(procs[x]["born"] for x in p) // tick} for gid, p in found.items()}

def watch(want):
    games, said, seen, quiet, last_note = known(), None, None, time.monotonic(), time.monotonic()
    if want and all(g["id"] != want for g in games):
        return
    # a launcher may need minutes (an update first); without a start to wait for, one look at a window that just opened is enough
    patience = 240 if want else 12
    while True:
        now = running(games)
        gid = want if want in now else max(now, key=lambda k: now[k]["since"]) if now else None
        if gid:
            line = {"id": gid, "since": now[gid]["since"], "pids": now[gid]["pids"]}
            if gid != seen:
                last_note = time.monotonic()
                note(gid)
            elif time.monotonic() - last_note >= 60:
                note(gid, time.monotonic() - last_note)
                last_note = time.monotonic()
            seen, quiet = gid, time.monotonic()
        else:
            line = {"id": ""}
            if seen:
                note(seen, time.monotonic() - last_note)
                seen, want, patience, quiet = None, None, 8, time.monotonic()
        if line != said:
            print(json.dumps(line), flush=True)
            said = line
        if not gid and time.monotonic() - quiet > patience:
            return
        time.sleep(5 if gid else 2)

def stop(gid):
    now = running([find_game(gid)])
    for pid in now.get(gid, {}).get("pids", []):
        try:
            os.kill(pid, signal.SIGTERM)
        except OSError:
            pass

def next_program(gid):
    g = find_game(gid)
    progs = g.get("programs") or []
    if len(progs) > 1:
        s = read_json(STATE, {})
        s = s if isinstance(s, dict) else {}
        at = progs.index(g["program"]) if g.get("program") in progs else -1
        if not isinstance(s.get("programs"), dict):
            s["programs"] = {}
        s["programs"][gid] = progs[(at + 1) % len(progs)]
        write_json(STATE, s)

def main(argv):
    cmd = argv[0] if argv else ""
    if cmd == "list":
        extra = [argv[i + 1] for i in range(1, len(argv) - 1) if argv[i] == "--folder"]
        print(json.dumps(library(extra)))
    elif cmd == "cached":
        c = read_json(CACHE, None)
        print(json.dumps(c if isinstance(c, dict) else {}))
    elif cmd == "watch":
        watch(argv[1] if len(argv) > 1 else None)
    elif cmd in ("start", "stop", "program", "played") and len(argv) == 2:
        {"start": start, "played": note, "stop": stop, "program": next_program}[cmd](argv[1])
    else:
        print("usage: games.py list [--folder DIR]… | cached | start ID | watch [ID] | stop ID | program ID | played ID", file=sys.stderr)
        return 2
    return 0

if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except (BrokenPipeError, KeyboardInterrupt):
        os._exit(0)
