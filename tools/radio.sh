#!/usr/bin/env bash
# Chameleon · tools/radio.sh start|adopt|stop|open|voices [--with-ai]|remove — the station that ships with the shell (tools/systemma-fm).
#   start    put the transmitter on the air if it is not (exit 3: no Python 3.11 or later)
#   adopt    the same, but first stop a station that was installed apart or that an update left behind
#   stop     take it off the air until someone asks for it again
#   open     the station in a browser window
#   voices   fetch what git cannot carry, once: the voice engine and its voices, the ears for phone-ins, and Node.js if the
#            system has none (about 600 MB, into ~/.local/share/systemma-fm). --with-ai adds a small AI model (2.5 GB)
#   remove   delete everything `voices` fetched, and the log
set -euo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"; APP="$DATA/systemma-fm"
say() { printf '%s\n' "$*"; }

old_enough='import sys; sys.exit(sys.version_info < (3, 11))'
find_python() {   # the voice engine's own Python where it is installed, else the system's: enough for the music, adverts and jingles
    local p
    for p in "$APP/venv/bin/python" python3; do
        if command -v "$p" >/dev/null 2>&1 && "$p" -c "$old_enough" 2>/dev/null; then printf '%s' "$p"; return; fi
    done
    say "[!] radio: Python 3.11 or later is needed" >&2; exit 3
}
station() { local py; py=$(find_python); PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$here/systemma-fm" exec "$@" "$py" -m systemma_fm "${what[@]}"; }
sock="${XDG_RUNTIME_DIR:-/nonexistent}/systemma-fm.sock"
answers() { python3 -c 'import socket, sys; s = socket.socket(socket.AF_UNIX); s.settimeout(3); s.connect(sys.argv[1])' "$sock" 2>/dev/null; }
mine() { pgrep -u "$(id -u)" -f -- '-m systemma_fm serve' || true; }

stop() {
    if systemctl --user cat systemma-fm.service >/dev/null 2>&1; then systemctl --user disable --now systemma-fm.service >/dev/null 2>&1 || true; fi   # the station from its own installer
    local pids; pids=$(mine)
    if [[ -n "$pids" ]]; then
        # shellcheck disable=SC2086
        kill $pids 2>/dev/null || true
        for _ in $(seq 40); do [[ -z "$(mine)" ]] && return; sleep 0.1; done
    fi
}
start() {
    answers && return
    find_python >/dev/null
    what=(serve)
    ( station "$here/app-run.sh" ) </dev/null >/dev/null 2>&1 &
    disown
    for _ in $(seq 60); do answers && return; sleep 0.2; done
    say "[!] radio: the station did not start; \"tools/radio.sh serve\" in a terminal says why" >&2; exit 1
}

KOKORO=https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0
fetch() {   # file, sha256
    if [[ -f "$APP/models/$1" ]] && echo "$2  $APP/models/$1" | sha256sum -c --quiet 2>/dev/null; then return; fi
    curl -fsSL --retry 3 -C - -o "$APP/models/$1.part" "$KOKORO/$1" || { rm -f "$APP/models/$1.part"; curl -fsSL --retry 3 -o "$APP/models/$1.part" "$KOKORO/$1"; }
    echo "$2  $APP/models/$1.part" | sha256sum -c --quiet || { rm -f "$APP/models/$1.part"; say "[!] radio: $1 arrived damaged, try again" >&2; exit 1; }
    mv "$APP/models/$1.part" "$APP/models/$1"
}
voices() {
    local ai=${1:-} py='' c uv a f t pkgs=("kokoro-onnx==0.6.1" "mutagen>=1.47,<2" "sherpa-onnx==2.0.4")
    command -v curl >/dev/null || { say "[!] radio: curl is needed" >&2; exit 1; }
    mkdir -p "$APP/models" "$APP/node/bin"
    T=$(mktemp -d "$APP/tmp.XXXX"); trap 'rm -rf "$T"' EXIT; t=$T

    # sound without a browser runs on Node.js 20 or later
    if c=$(command -v node) && [[ "$("$c" -p 'process.versions.node.split(".")[0]')" -ge 20 ]] 2>/dev/null; then ln -sfn "$("$c" -p process.execPath)" "$APP/node/bin/node"
    elif [[ ! -x "$APP/node/bin/node" || -L "$APP/node/bin/node" ]]; then
        case "$(uname -m)" in x86_64) a=x64; c=d97f6cf3dcda8aac8401ffc168b0e6b6debb387a10816752e40e4bc88de33fa2 ;; aarch64) a=arm64; c=2c80687029b236cb3db838be270e061391b6cee0bf32ac9aa303a3f15c405152 ;; *) say "[!] radio: no Node.js for $(uname -m)" >&2; exit 1 ;; esac
        say "Step 1 of 4: the sound, 30 MB"; f="node-v22.24.0-linux-$a"
        curl -fsSL --retry 3 -o "$t/n.tar.xz" "https://nodejs.org/dist/v22.24.0/$f.tar.xz"; echo "$c  $t/n.tar.xz" | sha256sum -c --quiet
        tar xJf "$t/n.tar.xz" -C "$t" "$f/bin/node" "$f/LICENSE"; rm -f "$APP/node/bin/node"; mv "$t/$f/bin/node" "$APP/node/bin/node"; mv "$t/$f/LICENSE" "$APP/node/LICENSE"
    fi

    if ! "$APP/venv/bin/python" -c 'import kokoro_onnx, sherpa_onnx, mutagen' 2>/dev/null; then
        say "Step 2 of 4: the voice engine"
        for c in python3 python3.13 python3.12 python3.11; do
            if command -v "$c" >/dev/null && "$c" -c 'import sys, venv, ensurepip; sys.exit(not (3, 11) <= sys.version_info[:2] <= (3, 13))' 2>/dev/null; then py=$(command -v "$c"); break; fi
        done
        if [[ -n "$py" ]]; then "$py" -m venv --clear "$APP/venv"; "$APP/venv/bin/pip" install --quiet --disable-pip-version-check "${pkgs[@]}"
        else   # the engine needs Python 3.11 to 3.13; uv fetches one privately, without touching the system
            uv=$(command -v uv || true)
            if [[ -z "$uv" ]]; then
                f="uv-$(uname -m)-unknown-linux-gnu.tar.gz"; a=https://github.com/astral-sh/uv/releases/latest/download
                curl -fsSL -o "$t/$f" "$a/$f"; curl -fsSL -o "$t/$f.sha256" "$a/$f.sha256"; (cd "$t" && sha256sum -c --quiet "$f.sha256")
                tar xzf "$t/$f" -C "$APP" --strip-components=1; uv="$APP/uv"
            fi
            rm -rf "$APP/venv"; "$uv" venv --quiet --python-preference managed --python 3.12 "$APP/venv"; "$uv" pip install --quiet --python "$APP/venv/bin/python" "${pkgs[@]}"
        fi
    fi

    say "Step 3 of 4: the voices, 350 MB"
    fetch kokoro-v1.0.onnx 7d5df8ecf7d4b1878015a32686053fd0eebe2bc377234608764cc0ef3636a6c5
    fetch voices-v1.0.bin bca610b8308e8d99f32e6fe4197e7ec01679264efed0cac9140fe9c29f1fbf7d

    if [[ ! -f "$APP/models/ears/tokens.txt" ]]; then
        say "Step 4 of 4: the ears for phone-ins, 250 MB"
        curl -fsSL --retry 3 -o "$t/ears.tar.bz2" https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-moonshine-base-en-int8.tar.bz2
        echo "21870cecaa2e44e4e2bf63e02d1072bed183ccd10284871353bd9d24dad14e5e  $t/ears.tar.bz2" | sha256sum -c --quiet
        "$APP/venv/bin/python" -c 'import sys, tarfile; tarfile.open(sys.argv[1]).extractall(sys.argv[2], filter="data")' "$t/ears.tar.bz2" "$t"
        rm -rf "$APP/models/ears"; mv "$t"/sherpa-onnx-*/ "$APP/models/ears"
    fi
    if [[ "$ai" == "--with-ai" ]]; then brain "$t"; fi
    say "The voices are here"
}
brain() {   # Qwen3 4B through llama.cpp, for open questions on the phone
    local t=$1 l s token b=3605803b982cb64aead44f6c1b2ae36e3acdb41d8e46c8a94c6533bc4c67e597
    if [[ ! -x "$APP/models/llama/llama-server" ]]; then
        case "$(uname -m)" in x86_64) l=x64; s=6e81430f8bfb9dc2f9e9f5d3441e9968207486a23ddf1647714fce43ab1db2d8 ;; aarch64) l=arm64; s=b36f2d5aa255b77c1301164e3c389dd6de71bd6706ff759cc7ad81c2feabe563 ;; *) say "[!] radio: no AI build for $(uname -m)" >&2; exit 1 ;; esac
        curl -fsSL --retry 3 -o "$t/l.tgz" "https://github.com/ggml-org/llama.cpp/releases/download/b13709/llama-b13709-bin-ubuntu-$l.tar.gz"
        echo "$s  $t/l.tgz" | sha256sum -c --quiet; rm -rf "$APP/models/llama"; mkdir "$APP/models/llama"; tar xzf "$t/l.tgz" -C "$APP/models/llama" --strip-components=1
    fi
    "$APP/models/llama/llama-server" --version >/dev/null 2>&1 || { say "[!] radio: the AI program does not run on this system" >&2; exit 1; }
    [[ -f "$APP/models/brain.gguf" ]] && return
    say "The AI model, 2.5 GB"
    token=$(curl -fsSL 'https://auth.docker.io/token?service=registry.docker.io&scope=repository:ai/qwen3:pull' | "$APP/venv/bin/python" -c 'import json, sys; print(json.load(sys.stdin)["token"])')
    curl -fsSL --retry 3 -C - -H "Authorization: Bearer $token" -o "$APP/models/brain.part" "https://registry-1.docker.io/v2/ai/qwen3/blobs/sha256:$b"
    echo "$b  $APP/models/brain.part" | sha256sum -c --quiet || { rm -f "$APP/models/brain.part"; say "[!] radio: the AI model arrived damaged, try again" >&2; exit 1; }
    mv "$APP/models/brain.part" "$APP/models/brain.gguf"
}

case "${1:-}" in
    start) start ;;
    adopt) stop; start ;;
    stop) stop ;;
    serve | open) what=("$1"); station env ;;
    voices) voices "${2:-}" ;;
    remove) stop; rm -rf "$APP" "${XDG_CACHE_HOME:-$HOME/.cache}/systemma-fm" "${XDG_STATE_HOME:-$HOME/.local/state}/systemma-fm" ;;
    *) say "usage: radio.sh start|adopt|stop|serve|open|voices [--with-ai]|remove" >&2; exit 2 ;;
esac
