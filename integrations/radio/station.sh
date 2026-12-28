#!/usr/bin/env bash
# station.sh — puts the radio (this folder) on the air for the current user, without root. The shell runs it by itself.
#   station.sh start         install or update what is missing and start the station; 3 = the voices must be fetched first (600 MB)
#   station.sh setup [--ai]  the same, and fetch the voices. --ai also fetches the model for open questions (2.5 GB)
#   station.sh voices        fetch only the voices (400 MB), for the spoken news. The station itself is not touched
#   station.sh stop          switch it off. start brings it back
#   station.sh add|drop ai|ears   fetch or delete one part: the AI model, or the speech recogniser for phoning in by voice
#   station.sh size          four numbers: the bytes it takes on the disk, then 1 for each that is here: voices, ears, AI model
#   station.sh remove        take everything away again, voices included. Your settings file stays
# "STEP words" on stdout says what is happening. Exit: 0 on the air, 1 failed (stderr says why), 2 usage, 3 see above.
set -euo pipefail
here="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
data="${XDG_DATA_HOME:-$HOME/.local/share}"; conf="${XDG_CONFIG_HOME:-$HOME/.config}"; app="$data/systemma-fm"
bin="$HOME/.local/bin/systemma-fm"; unit="$conf/systemd/user/systemma-fm.service"; sock="${XDG_RUNTIME_DIR:-/tmp}/systemma-fm.sock"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/systemma-fm"; desktop="$data/applications/systemma-fm.desktop"; icon="$data/icons/hicolor/scalable/apps/systemma-fm.svg"
packages=("kokoro-onnx==0.6.1" "mutagen>=1.47,<2" "sherpa-onnx==2.0.4")
step() { printf 'STEP %s\n' "$*"; }
die() { printf '%s\n' "$*" >&2; exit 1; }
arch="$(uname -m)"

has_systemd() { systemctl --user show-environment >/dev/null 2>&1; }
stop_station() {
    if has_systemd; then systemctl --user stop systemma-fm.service 2>/dev/null || true; fi
    pkill -TERM -u "$(id -u)" -f "^$app/venv/bin/python -m systemma_fm serve" 2>/dev/null || true
    for _ in {1..40}; do pgrep -u "$(id -u)" -f "^$app/venv/bin/python -m systemma_fm serve" >/dev/null || break; sleep 0.1; done
}

voices_here() { [[ -f "$app/models/kokoro-v1.0.onnx" && -f "$app/models/voices-v1.0.bin" ]]; }
ears_here() { [[ -f "$app/models/ears/tokens.txt" ]]; }
ai_here() { [[ -f "$app/models/brain.gguf" && -x "$app/models/llama/llama-server" ]]; }

mode="${1:-}"; ai=0
case "$mode ${2:-}" in
    "start "|"setup ") ;;
    "setup --ai") ai=1 ;;
    "add ai"|"add ears"|"voices ") ;;
    "drop ai"|"drop ears")
        [[ -d "$app/models" ]] || exit 0
        exec 9>"$app/.lock-part"; flock 9
        if [[ "$2" == ai ]]; then rm -rf -- "$app/models/llama" "$app/models/brain.gguf" "$app/models/brain.gguf.part"; else rm -rf -- "$app/models/ears" "$app/models/ears.tar.bz2.part"; fi
        exit 0 ;;
    "stop ")
        [[ -d "$app" ]] || exit 0
        exec 9>"$app/.lock"; flock 9      # after a set-up that was cut short
        if has_systemd; then systemctl --user disable --quiet systemma-fm.service 2>/dev/null || true; fi
        stop_station; exit 0 ;;
    "size ")
        v=0; e=0; b=0; if voices_here; then v=1; fi; if ears_here; then e=1; fi; if ai_here; then b=1; fi
        { du -scB1 -- "$app" "$cache" 2>/dev/null || true; } | awk -v p="$v $e $b" 'END { print $1 + 0, p }'; exit 0 ;;
    "remove ")
        if [[ -d "$app" ]]; then exec 9>"$app/.lock"; flock 9; fi      # after a set-up that was cut short
        if has_systemd; then systemctl --user disable systemma-fm.service 2>/dev/null || true; fi
        stop_station
        rm -f -- "$unit" "$bin" "$desktop" "$icon"
        rm -rf -- "$app" "$cache" "${XDG_STATE_HOME:-$HOME/.local/state}/systemma-fm"
        echo "Systemma FM is off the air."; exit 0 ;;
    *) sed -n '2,10s/^# \{0,1\}//p' "${BASH_SOURCE[0]}" >&2; exit 2 ;;
esac

mkdir -p "$app/models"
lock="$app/.lock"; tmp="$app/tmp"; if [[ "$mode" == add ]]; then lock="$app/.lock-part"; tmp="$app/part"; fi      # a part is fetched on the side: the radio can start meanwhile
exec 9>"$lock"; flock 9      # one at a time: two shells, or a second click
rm -rf -- "$tmp".*           # left by a run that was cut short

# get <url> <sha256> <file> <words> [curl options]: an unfinished file is picked up where it stopped
get() {
    local url="$1" sum="$2" out="$3" words="$4" pid now size; shift 4
    step "$words"
    size="$(curl -fsSLI "$@" "$url" 2>/dev/null | tr -d '\r' | awk 'tolower($1) == "content-length:" { n = $2 } END { print n + 0 }')" || size=0
    curl -fsSL --retry 3 -C - "$@" -o "$out.part" "$url" 9>&- & pid=$!
    trap 'kill "$pid" 2>/dev/null || true' EXIT
    while kill -0 "$pid" 2>/dev/null; do
        sleep 1; now="$(stat -c %s "$out.part" 2>/dev/null || echo 0)"
        if (( size > 0 )); then step "$words, $(( now * 100 / size ))%"; fi
    done
    trap - EXIT
    wait "$pid" || { [[ "$(stat -c %s "$out.part" 2>/dev/null || echo 0)" == "$size" && "$size" != 0 ]] || die "A download did not finish. Check the internet connection, then try again."; }
    sha256sum -c --quiet <<< "$sum  $out.part" >/dev/null 2>&1 || { rm -f -- "$out.part"; die "A download arrived damaged. Try again."; }
    mv -f -- "$out.part" "$out"
}

version_of() { sed -n 's/^VERSION = \([0-9]*\).*/\1/p' "$1/systemma_fm/__init__.py" 2>/dev/null || true; }

python_ok() {
    [[ -x "$app/venv/bin/python" ]] && "$app/venv/bin/python" - 2>/dev/null <<'PY'
from importlib.metadata import version
assert version('kokoro-onnx') == '0.6.1' and version('sherpa-onnx') == '2.0.4' and version('mutagen')
import numpy, onnxruntime
PY
}
make_python() {   # the voice engine needs Python 3.11 to 3.13. Without one, uv fetches it privately
    local c py="" uv t f a
    step "Installing the voice engine"
    for c in python3 python3.13 python3.12 python3.11; do
        if command -v "$c" >/dev/null && "$c" -c 'import sys,venv,ensurepip; sys.exit(not (3,11)<=sys.version_info[:2]<=(3,13))' 2>/dev/null; then py="$(command -v "$c")"; break; fi
    done
    rm -rf -- "$app/venv"
    if [[ -n "$py" ]]; then
        "$py" -m venv "$app/venv"; "$app/venv/bin/pip" install --quiet --disable-pip-version-check "${packages[@]}" >&2 || die "The voice engine could not be installed. Check the internet connection, then try again."
        return
    fi
    uv="$(command -v uv || true)"; [[ -n "$uv" || ! -x "$app/uv" ]] || uv="$app/uv"
    if [[ -z "$uv" ]]; then
        a="$arch"; f="uv-$a-unknown-linux-gnu.tar.gz"; t="$(mktemp -d "$tmp.XXXX")"
        curl -fsSL --retry 3 -o "$t/$f.sha256" "https://github.com/astral-sh/uv/releases/latest/download/$f.sha256" || die "Python 3.11 to 3.13 is missing and could not be fetched."
        get "https://github.com/astral-sh/uv/releases/latest/download/$f" "$(cut -d' ' -f1 "$t/$f.sha256")" "$t/$f" "Fetching a Python installer"
        tar xzf "$t/$f" -C "$app" --strip-components=1; rm -rf -- "$t"; uv="$app/uv"
        step "Installing the voice engine"
    fi
    { "$uv" venv --quiet --python-preference managed --python 3.12 "$app/venv" && "$uv" pip install --quiet --python "$app/venv/bin/python" "${packages[@]}"; } >&2 || die "The voice engine could not be installed. Check the internet connection, then try again."
}

get_voices() {
    local from=https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0
    [[ -f "$app/models/kokoro-v1.0.onnx" ]] || get "$from/kokoro-v1.0.onnx" 7d5df8ecf7d4b1878015a32686053fd0eebe2bc377234608764cc0ef3636a6c5 "$app/models/kokoro-v1.0.onnx" "Fetching the voices (325 MB)"
    [[ -f "$app/models/voices-v1.0.bin" ]] || get "$from/voices-v1.0.bin" bca610b8308e8d99f32e6fe4197e7ec01679264efed0cac9140fe9c29f1fbf7d "$app/models/voices-v1.0.bin" "Fetching the voices (28 MB)"
}
get_ears() {
    local t
    if ! ears_here; then
        get https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-moonshine-base-en-int8.tar.bz2 21870cecaa2e44e4e2bf63e02d1072bed183ccd10284871353bd9d24dad14e5e "$app/models/ears.tar.bz2" "Fetching the ears, for phoning in (250 MB)"
        t="$(mktemp -d "$tmp.XXXX")"
        "$app/venv/bin/python" -c 'import sys,tarfile; tarfile.open(sys.argv[1]).extractall(sys.argv[2], filter="data")' "$app/models/ears.tar.bz2" "$t"
        rm -rf -- "$app/models/ears"; mv "$t"/sherpa-onnx-*/ "$app/models/ears"; rm -rf -- "$t" "$app/models/ears.tar.bz2"
    fi
}

node_ok() { [[ -x "$app/node/bin/node" ]] && (( $("$app/node/bin/node" -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0) >= 20 )); }
get_node() {   # the player runs on Node.js 20 or later: the system's, or one of its own
    local n t f=node-v22.24.0-linux-x64
    mkdir -p "$app/node/bin"; rm -f -- "$app/node/bin/node"
    if n="$(command -v node)" && n="$("$n" -p process.execPath 2>/dev/null)"; then ln -sfn "$n" "$app/node/bin/node"; ! node_ok || return 0; rm -f -- "$app/node/bin/node"; fi
    t="$(mktemp -d "$tmp.XXXX")"
    get "https://nodejs.org/dist/v22.24.0/$f.tar.xz" d97f6cf3dcda8aac8401ffc168b0e6b6debb387a10816752e40e4bc88de33fa2 "$t/n.tar.xz" "Fetching the player's engine (30 MB)"
    tar xJf "$t/n.tar.xz" -C "$t" "$f/bin/node" "$f/LICENSE"; mv "$t/$f/bin/node" "$app/node/bin/node"; mv "$t/$f/LICENSE" "$app/node/LICENSE"; rm -rf -- "$t"
}

get_ai() {
    local t token sum=3605803b982cb64aead44f6c1b2ae36e3acdb41d8e46c8a94c6533bc4c67e597
    if [[ ! -x "$app/models/llama/llama-server" ]]; then
        t="$(mktemp -d "$tmp.XXXX")"
        get https://github.com/ggml-org/llama.cpp/releases/download/b13709/llama-b13709-bin-ubuntu-x64.tar.gz 6e81430f8bfb9dc2f9e9f5d3441e9968207486a23ddf1647714fce43ab1db2d8 "$t/l.tgz" "Fetching the AI program"
        rm -rf -- "$app/models/llama"; mkdir "$app/models/llama"; tar xzf "$t/l.tgz" -C "$app/models/llama" --strip-components=1; rm -rf -- "$t"
    fi
    "$app/models/llama/llama-server" --version >/dev/null 2>&1 || die "The AI program does not run on this system. The rest of the radio does."
    [[ ! -f "$app/models/brain.gguf" ]] || return 0
    token="$(curl -fsSL 'https://auth.docker.io/token?service=registry.docker.io&scope=repository:ai/qwen3:pull' | "$app/venv/bin/python" -c 'import json,sys; print(json.load(sys.stdin)["token"])')"
    get "https://registry-1.docker.io/v2/ai/qwen3/blobs/sha256:$sum" "$sum" "$app/models/brain.gguf" "Fetching the AI model (2.5 GB)" -H "Authorization: Bearer $token"
}

put_app() {   # copied, not run from here: a second copy of the shell or a half-finished pull never touches the station
    local exe="$bin"
    step "Putting the station together"
    rm -rf -- "$app/app.new"; mkdir -p "$app/app.new" "$(dirname "$bin")" "$(dirname "$desktop")" "$(dirname "$icon")"
    cp -r "$here/systemma_fm" "$app/app.new/"
    rm -rf -- "$app/app"; mv "$app/app.new" "$app/app"
    printf '#!/bin/sh\nexport PYTHONSAFEPATH=1 PYTHONPATH="%s/app"\nexec "%s/venv/bin/python" -m systemma_fm "$@"\n' "$app" "$app" > "$bin.new"; chmod +x "$bin.new"; mv -f -- "$bin.new" "$bin"
    cp "$here/systemma_fm/web/icon.svg" "$icon"
    exe="$conf/quickshell/chameleon"; [[ "$exe" != *[!A-Za-z0-9_./-]* ]] || exe="\"$exe\""      # quoted only when needed: some launchers cannot read it
    printf '%s\n' '[Desktop Entry]' Type=Application 'Name=Systemma FM' 'Comment=A pirate radio station broadcasting from inside your computer' \
        "Exec=quickshell ipc -p $exe call radio toggle" Terminal=false Icon=systemma-fm 'Categories=AudioVideo;Audio;Player;' 'Keywords=radio;music;pirate;system;monitor;' > "$desktop"
    if command -v update-desktop-database >/dev/null; then update-desktop-database -q "$(dirname "$desktop")" 2>/dev/null || true; fi
}

go_on_air() {
    step "Starting the station"
    rm -f -- "$sock"
    if has_systemd; then
        systemctl --user disable --quiet systemma-fm.service 2>/dev/null || true      # it used to start at every login; now it runs while someone listens
        mkdir -p "$(dirname "$unit")"
        printf '%s\n' '[Unit]' 'Description=Systemma FM transmitter' '' '[Service]' "ExecStart=\"$bin\" serve" Restart=on-failure RestartSec=5 > "$unit"
        systemctl --user daemon-reload; systemctl --user restart systemma-fm.service
    else setsid "$bin" serve >/dev/null 2>&1 < /dev/null 9>&- &
    fi
    for _ in {1..80}; do [[ ! -S "$sock" ]] || return 0; sleep 0.25; done
    die "The station did not start. Run \"systemma-fm serve\" in a terminal to see why."
}

[[ "$arch" == x86_64 ]] || die "The radio needs a 64-bit Intel or AMD processor."
command -v curl >/dev/null || die "The radio needs curl to set itself up."
if [[ "$mode" == start ]] && ! voices_here; then exit 3; fi
if [[ "$mode" == add ]]; then      # the station looks for its parts at every call, so it need not restart
    [[ -x "$app/venv/bin/python" ]] || die "Open the radio once, then try again."
    "get_$2"; exit 0
fi
python_ok || make_python
if [[ "$mode" == voices ]]; then get_voices; exit 0; fi
if ! voices_here; then get_ears; get_voices; fi      # the ears first: without the voices the question is asked again
node_ok || get_node
(( ! ai )) || get_ai
have="$(version_of "$app/app")"; mine="$(version_of "$here")"
if (( ${have:-0} < mine )) || [[ ! -x "$bin" ]]; then put_app; stop_station; go_on_air
elif ! "$app/venv/bin/python" -c 'import socket,sys; socket.socket(socket.AF_UNIX).connect(sys.argv[1])' "$sock" 2>/dev/null; then stop_station; go_on_air
fi
