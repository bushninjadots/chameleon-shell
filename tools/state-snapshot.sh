#!/usr/bin/env bash
# Chameleon · tools/state-snapshot.sh — good-state snapshots of state/*.json (no sh -c; QML calls this with argv).
#   state-snapshot.sh save    <state-dir> [label]   copy the five domain files to <state-dir>/snapshots/good-1 (keeps 5;
#                                                  skipped when good-1 already holds the same files). A domain that was
#                                                  never changed has no file yet and is stored as {}: all defaults
#   state-snapshot.sh restore <state-dir> [n]       copy the newest snapshot that differs from the live files (or good-n)
#                                                  back over state/*.json; a running shell reloads them by itself
#   state-snapshot.sh list    <state-dir>           one line per snapshot: name, date, label
#   state-snapshot.sh alert   <state-dir> <shell-dir> <text>   critical notification with a RESTORE LAST GOOD action
# Exit: 0 ok · 1 nothing to do (no snapshot / identical) · 2 usage
set -uo pipefail
umask 077
FILES=(theme geometry layout hud hypr)
KEEP=5
cmd="${1:-}"; dir="${2:-}"
nothing_yet() { echo "nothing changed yet: every setting is at its default"; exit 1; }
[[ "$cmd" == save && -n "$dir" && ! -e "$dir" ]] && nothing_yet
[[ -n "$cmd" && -d "$dir" ]] || { echo "usage: state-snapshot.sh save|restore|list|alert <state-dir> …" >&2; exit 2; }
snaps="$dir/snapshots"

# Serialize snapshot readers, rotation and offline restores. The alert waits outside the lock.
if [[ "$cmd" != alert ]]; then
  mkdir -p -- "$snaps" || exit 3
  exec 8>"$snaps/.guard" || exit 3
  flock -w 3 8 || { echo "snapshot operation busy" >&2; exit 3; }
fi

valid_snapshot() {   # valid_snapshot <dir> [live]: every domain file is a JSON object; a live folder may lack some
  python3 -I - "$1" "${2:-}" <<'PY'
import json, os, pathlib, sys
root = pathlib.Path(sys.argv[1])
live = sys.argv[2] == "live"
for name in ("theme", "geometry", "layout", "hud", "hypr"):
    p = root / (name + ".json")
    if live and not os.path.lexists(p): continue
    if p.is_symlink() or not p.is_file() or p.stat().st_size > 2 * 1024 * 1024:
        raise SystemExit(2)
    try:
        data = json.loads(p.read_text(encoding="utf-8"), parse_constant=lambda value: (_ for _ in ()).throw(ValueError(value)))
        if not isinstance(data, dict): raise ValueError("not a state object")
    except (OSError, ValueError): raise SystemExit(2)
PY
}

choose_snapshot() {
  local n="$1" i
  if [[ -n "$n" ]]; then
    [[ "$n" =~ ^[1-5]$ && -d "$snaps/good-$n" ]] && valid_snapshot "$snaps/good-$n" && printf '%s\n' "$snaps/good-$n"
    return
  fi
  for ((i=1; i<=KEEP; i++)); do
    [[ -d "$snaps/good-$i" ]] || continue
    if valid_snapshot "$snaps/good-$i" && ! same_as "$snaps/good-$i"; then printf '%s\n' "$snaps/good-$i"; return; fi
  done
}


same_as() {   # same_as <snapshot-dir>: 0 when every domain file matches the live one
  local f
  for f in "${FILES[@]}"; do
    if [[ -f "$dir/$f.json" ]]; then cmp -s "$dir/$f.json" "$1/$f.json" || return 1
    else [[ "$(cat -- "$1/$f.json" 2>/dev/null)" == "{}" ]] || return 1; fi   # no live file: the defaults
  done
}

case "$cmd" in
  save)
    label="${3:-manual}"
    [[ "$label" =~ ^[A-Za-z0-9._-]{1,32}$ ]] || label=manual
    found=0; for f in "${FILES[@]}"; do [[ -e "$dir/$f.json" || -L "$dir/$f.json" ]] && found=1; done
    (( found )) || nothing_yet
    mkdir -p "$snaps"
    if [[ -d "$snaps/good-1" ]] && same_as "$snaps/good-1"; then echo "unchanged"; exit 1; fi
    valid_snapshot "$dir" live || { echo "a settings file is unreadable" >&2; exit 3; }
    tmp="$(mktemp -d "$snaps/.new.XXXXXXXX")" || exit 3
    trap 'rm -rf -- "$tmp"' EXIT
    for f in "${FILES[@]}"; do
      if [[ -e "$dir/$f.json" ]]; then cp -p -- "$dir/$f.json" "$tmp/" || exit 3
      else printf '{}\n' > "$tmp/$f.json" || exit 3; fi
    done
    valid_snapshot "$tmp" && same_as "$tmp" || { echo "state changed during snapshot" >&2; exit 3; }
    printf '%s %s\n' "$(date -Iseconds)" "$label" > "$tmp/meta" || exit 3
    rm -rf -- "$snaps/good-$KEEP" || exit 3
    for ((i = KEEP - 1; i >= 1; i--)); do [[ -d "$snaps/good-$i" ]] && { mv -- "$snaps/good-$i" "$snaps/good-$((i + 1))" || exit 3; }; done
    mv -- "$tmp" "$snaps/good-1" || exit 3
    echo "$snaps/good-1"
    ;;
  read)
    pick="$(choose_snapshot "${3:-}")"
    [[ -n "$pick" ]] || { echo "no valid snapshot that differs from live settings" >&2; exit 1; }
    python3 -I - "$pick" <<'PY'
import json, pathlib, sys
root = pathlib.Path(sys.argv[1])
print(json.dumps({name: json.loads((root / (name + ".json")).read_text(encoding="utf-8"))
                  for name in ("theme", "geometry", "layout", "hud", "hypr")}, allow_nan=False))
PY
    ;;
  restore)
    # Offline recovery only. The running shell uses "read" and validates/publishes all domains itself.
    pick="$(choose_snapshot "${3:-}")"
    [[ -n "$pick" ]] || { echo "no valid snapshot that differs from live settings" >&2; exit 1; }
    stage="$(mktemp -d "$dir/.restore.XXXXXXXX")" || exit 3
    trap 'rm -rf -- "$stage"' EXIT
    mkdir "$stage/old" "$stage/new" || exit 3
    for f in "${FILES[@]}"; do
        [[ ! -e "$dir/$f.json" ]] || cp -p -- "$dir/$f.json" "$stage/old/" || exit 3
        cp -p -- "$pick/$f.json" "$stage/new/" || exit 3
    done
    valid_snapshot "$stage/new" || exit 3
    changed=()
    for f in "${FILES[@]}"; do
        if mv -f -- "$stage/new/$f.json" "$dir/$f.json"; then changed+=("$f"); else
            for old in "${changed[@]}"; do
                if [[ -f "$stage/old/$old.json" ]]; then mv -f -- "$stage/old/$old.json" "$dir/$old.json" || { echo "rollback failed: $stage" >&2; trap - EXIT; exit 4; }
                else rm -f -- "$dir/$old.json" || { echo "rollback failed: $stage" >&2; trap - EXIT; exit 4; }; fi
            done
            echo "restore failed, rolled back" >&2; exit 3
        fi
    done
    echo "$pick $(cat "$pick/meta" 2>/dev/null)"
    ;;
  list)
    for ((i = 1; i <= KEEP; i++)); do [[ -d "$snaps/good-$i" ]] && echo "good-$i $(cat "$snaps/good-$i/meta" 2>/dev/null)"; done
    exit 0
    ;;
  alert)
    shelldir="${3:-}"; text="${4:-Settings look broken}"
    command -v notify-send >/dev/null || exit 3
    choice="$(notify-send -u critical -a Chameleon -w -A restore="Restore last good" "[!] Chameleon settings look broken" "$text")"
    if [[ "$choice" == restore ]]; then
      qs ipc -p "$shelldir" call chameleon restoreGood >/dev/null 2>&1 || { echo "Shell recovery IPC unavailable; stop the shell before offline restore" >&2; exit 3; }
    fi
    ;;
  *) echo "unknown command: $cmd" >&2; exit 2 ;;
esac
