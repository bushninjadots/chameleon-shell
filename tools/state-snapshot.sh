#!/usr/bin/env bash
# Chameleon · tools/state-snapshot.sh — good-state snapshots of state/*.json (no sh -c; QML calls this with argv).
#   state-snapshot.sh save    <state-dir> [label]   copy the five domain files to <state-dir>/snapshots/good-1 (keeps 5;
#                                                  skipped when good-1 already holds the same files)
#   state-snapshot.sh restore <state-dir> [n]       copy the newest snapshot that differs from the live files (or good-n)
#                                                  back over state/*.json; a running shell reloads them by itself
#   state-snapshot.sh list    <state-dir>           one line per snapshot: name, date, label
#   state-snapshot.sh alert   <state-dir> <shell-dir> <text>   critical notification with a RESTORE LAST GOOD action
# Exit: 0 ok · 1 nothing to do (no snapshot / identical) · 2 usage
set -u
FILES=(theme geometry layout hud hypr)
KEEP=5
cmd="${1:-}"; dir="${2:-}"
[[ -n "$cmd" && -d "$dir" ]] || { echo "usage: state-snapshot.sh save|restore|list|alert <state-dir> …" >&2; exit 2; }
snaps="$dir/snapshots"

same_as() {   # same_as <snapshot-dir>: 0 when every domain file matches the live one
  local f
  for f in "${FILES[@]}"; do
    if [[ -f "$dir/$f.json" ]]; then cmp -s "$dir/$f.json" "$1/$f.json" || return 1
    else [[ ! -f "$1/$f.json" ]] || return 1; fi
  done
}

case "$cmd" in
  save)
    label="${3:-manual}"
    [[ "$label" =~ ^[A-Za-z0-9._-]{1,32}$ ]] || label=manual
    mkdir -p "$snaps"
    if [[ -d "$snaps/good-1" ]] && same_as "$snaps/good-1"; then echo "unchanged"; exit 1; fi
    tmp="$snaps/.new"; rm -rf "$tmp"; mkdir -p "$tmp"
    for f in "${FILES[@]}"; do [[ -f "$dir/$f.json" ]] && cp -p "$dir/$f.json" "$tmp/"; done
    printf '%s %s\n' "$(date -Iseconds)" "$label" > "$tmp/meta"
    rm -rf "$snaps/good-$KEEP"
    for ((i = KEEP - 1; i >= 1; i--)); do [[ -d "$snaps/good-$i" ]] && mv "$snaps/good-$i" "$snaps/good-$((i + 1))"; done
    mv "$tmp" "$snaps/good-1"
    echo "$snaps/good-1"
    ;;
  restore)
    pick=""
    if [[ -n "${3:-}" ]]; then
      [[ "$3" =~ ^[1-9]$ && -d "$snaps/good-$3" ]] && pick="$snaps/good-$3"
    else
      for ((i = 1; i <= KEEP; i++)); do
        [[ -d "$snaps/good-$i" ]] || continue
        same_as "$snaps/good-$i" || { pick="$snaps/good-$i"; break; }
      done
    fi
    [[ -n "$pick" ]] || { echo "no snapshot that differs from the current settings" >&2; exit 1; }
    for f in "${FILES[@]}"; do
      [[ -f "$pick/$f.json" ]] || continue
      cp -p "$pick/$f.json" "$dir/.$f.json.restore" && mv -f "$dir/.$f.json.restore" "$dir/$f.json"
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
      qs ipc -p "$shelldir" call chameleon restoreGood >/dev/null 2>&1 || "$0" restore "$dir"
    fi
    ;;
  *) echo "unknown command: $cmd" >&2; exit 2 ;;
esac
