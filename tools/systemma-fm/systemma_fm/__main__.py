import argparse, json, os, re, shutil, subprocess, sys, time, urllib.request

H = os.path.expanduser
CONFIG = os.path.join(os.environ.get('XDG_CONFIG_HOME') or H('~/.config'), 'systemma-fm', 'config.json')
DATA = os.path.join(os.environ.get('XDG_DATA_HOME') or H('~/.local/share'), 'systemma-fm')
STATE = os.path.join(os.environ.get('XDG_STATE_HOME') or H('~/.local/state'), 'systemma-fm', 'log.json')

CACHE = os.path.join(os.environ.get('XDG_CACHE_HOME') or H('~/.cache'), 'systemma-fm')


def music_folder():
    try:
        with open(os.path.join(os.environ.get('XDG_CONFIG_HOME') or H('~/.config'), 'user-dirs.dirs')) as f:
            if m := re.search(r'^XDG_MUSIC_DIR="(.+)"', f.read(), re.M): return m[1].replace('$HOME', H('~'))
    except OSError: pass
    return H('~/Music')


def up(port):
    try:
        with urllib.request.build_opener(urllib.request.ProxyHandler({})).open(f'http://127.0.0.1:{port}/api/hello', timeout=3) as r: return json.load(r).get('live')
    except (OSError, ValueError): return False


def socket_path(port, usual):
    d = os.environ.get('XDG_RUNTIME_DIR')      # private to this user. Without it there is no remote control
    return d and os.path.join(d, 'systemma-fm.sock' if port == usual else f'systemma-fm-{port}.sock')


def window(url):
    for b in ('chromium', 'google-chrome-stable', 'google-chrome', 'brave', 'brave-browser', 'chromium-browser', 'microsoft-edge-stable', 'vivaldi'):
        if shutil.which(b): return subprocess.Popen([b, f'--app={url}', '--window-size=1100,720'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    if shutil.which('xdg-open'): return subprocess.Popen(['xdg-open', url], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    print('Open', url)


def main():
    cfg = dict(port=8893, music=music_folder(), ignore=[])
    try:
        with open(CONFIG) as f: cfg.update(json.load(f))
    except FileNotFoundError: pass
    except ValueError as e: sys.exit(f'{CONFIG} is not valid JSON: {e}')
    a = argparse.ArgumentParser(prog='systemma-fm', description='A pirate radio station that broadcasts from inside your computer.')
    a.add_argument('what', nargs='?', default='open', choices=['open', 'serve', 'start'], help='open the radio (default), only run the transmitter, or start the transmitter in the background')
    a.add_argument('--port', type=int, default=cfg['port']); a.add_argument('--root', default='/', help=argparse.SUPPRESS); a.add_argument('--models', default=os.path.join(DATA, 'models'), help=argparse.SUPPRESS)
    o = a.parse_args()
    if o.what == 'serve':
        from .server import Station, serve
        import signal; signal.signal(signal.SIGTERM, lambda *a: sys.exit(0))      # so the AI model is stopped too
        try: return serve(Station(o.models, H(cfg['music']), STATE, o.root, cfg['ignore'], cfg.get('ai'), CACHE), o.port, socket_path(o.port, cfg['port']), os.path.join(DATA, 'node'))
        except OSError as e: sys.exit(f'Could not start on port {o.port}: {e}')
        except KeyboardInterrupt: return
    if not up(o.port):
        subprocess.Popen([sys.executable, '-m', 'systemma_fm', 'serve', '--port', str(o.port)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        for _ in range(40):
            if up(o.port): break
            time.sleep(.25)
        else: sys.exit('The transmitter did not start. Run "systemma-fm serve" to see why.')
    if o.what == 'open': window(f'http://127.0.0.1:{o.port}/')


if __name__ == '__main__': main()
