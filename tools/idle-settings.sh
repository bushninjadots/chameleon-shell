#!/usr/bin/env bash
# idle-settings.sh — SYS.CFG › SYSTEM › Screen & lock: what happens after a while without input, run by hypridle.
#   idle-settings.sh set <dim|lock|screen_off|suspend> <seconds>   (0 = never, at most 86400)
#   idle-settings.sh set suspend_on_ac <true|false>
#   idle-settings.sh start      make sure hypridle runs with these times; the shell calls it once when it starts
#   idle-settings.sh status     one word, see below
#   idle-settings.sh stop       stop the hypridle this script started (install.sh remove)
# The times are in ~/.config/hypr/settings.json. Who runs them (status), so that two never lock the same screen:
#   backend       hypr/backends/settings-backend.sh is there: it writes hypridle.conf and restarts hypridle, start does nothing
#   own           the user has an idle daemon of their own (hypridle.conf, swayidle, …): it is left alone, and set refuses
#   own-stopped   the same, but it is not running
#   copy          this is not the installed shell but a copy of it, for tests: it leaves the desktop alone
#   missing       hypridle is not installed
#   running       ours: hypridle with ~/.local/state/chameleon/hypridle.conf, in chameleon-idle.service. It outlives the
#                 shell, so the screen still locks while the shell restarts
#   stopped       ours, but it is not running
# The first write fills in every idle key the file lacks with the defaults below (suspend: never): the backend's own default
# for a missing suspend is 900 s and would bring it back.
# Exit: 0 ok · 3 jq or hypridle missing · 4 the user's own setup decides · 2 bad arguments · other failure.
set -uo pipefail
ROOT="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
HYPR="$HOME/.config/hypr"
JSON="$HYPR/settings.json"
BACKEND="$HYPR/backends/settings-backend.sh"
STATE="$HOME/.local/state/chameleon"
CONF="$STATE/hypridle.conf"
UNIT=chameleon-idle.service
DEFAULTS='{dim: 270, lock: 300, screen_off: 600, suspend: 0, suspend_on_ac: false}'

usage() { sed -n '3,7s/^# *//p' "$0" >&2; exit 2; }
has_systemd() { [[ -S "${XDG_RUNTIME_DIR:-/nonexistent}/systemd/private" ]] && command -v systemctl >/dev/null; }
sc() { systemctl --user "$@"; }
# the idle daemons of this user: "ours" prints the pids that run our file, "theirs" the others
daemons() {
  local p mine
  for p in $(pgrep -u "$(id -u)" -x 'hypridle|swayidle'); do
    mine=theirs; tr '\0' '\n' <"/proc/$p/cmdline" 2>/dev/null | grep -qxF -- "$CONF" && mine=ours
    [[ $mine != "$1" ]] || echo "$p"
  done
}
wired_in() {   # the user starts an idle daemon themselves: their own configuration, a service, or it simply runs
  [[ -e "${XDG_CONFIG_HOME:-$HOME/.config}/hypr/hypridle.conf" ]] && return 0
  [[ -n "$(daemons theirs)" ]] && return 0
  has_systemd && { sc is-enabled --quiet hypridle.service || sc is-enabled --quiet swayidle.service; } 2>/dev/null && return 0
  find -L "$HYPR" -name '*.lua' -type f -exec grep -hE 'hypridle|swayidle' {} + 2>/dev/null | grep -qv '^[[:space:]]*--'
}
status() {
  if [[ -e $BACKEND ]]; then echo backend
  elif [[ "$ROOT" != "$(readlink -f "$HOME/.config/quickshell/chameleon")" ]]; then echo copy
  elif wired_in; then if [[ -n "$(daemons theirs)" ]]; then echo own; else echo own-stopped; fi
  elif ! command -v hypridle >/dev/null; then echo missing
  elif [[ -n "$(daemons ours)" ]]; then echo running
  else echo stopped; fi
}

# ── ours ──────────────────────────────────────────────────────────────────────────────────────────────────────────
config() {   # hypridle.conf for the saved times; # starts a comment there unless doubled
  local do lock dim lck off sus
  printf -v do '%q' "$ROOT/tools/idle-do.sh"; printf -v lock '%q' "$ROOT/tools/lock.sh"
  do="${do//#/##}" lock="${lock//#/##}"
  read -r dim lck off sus < <(jq -r "$DEFAULTS"' + (.idle // {}) | [.dim, .lock, .screen_off, .suspend]
      | map(if type == "number" and . > 0 then round else 0 end) | join(" ")' "$JSON" 2>/dev/null || echo "270 300 600 0")
  echo "# Written by Chameleon (tools/idle-settings.sh) from Settings > System > Screen & lock. Changes made here are lost."
  # 3: sleep waits until the screen is locked. It locks before sleep whatever the times are
  printf 'general {\n    lock_cmd = %s\n    before_sleep_cmd = %s\n    after_sleep_cmd = %s screen-on\n    inhibit_sleep = 3\n}\n' "$lock" "$lock" "$do"
  listener() { (( $1 == 0 )) || printf 'listener {\n    timeout = %s\n    on-timeout = %s\n%s}\n' "$1" "$2" "${3:+    on-resume = $3$'\n'}"; }
  listener "$dim" "$do dim" "$do undim"
  listener "$lck" "$lock"
  listener "$off" "$do screen-off" "$do screen-on"
  listener "$sus" "$do suspend"
}
unit() {   # KillMode: the lock screen is started by hypridle and has to survive it. ExecStopPost: should it end while the screen is off
  local v
  printf '[Unit]\nDescription=Chameleon Shell: dim, lock and screen off when idle\nStartLimitIntervalSec=60\n\n[Service]\n'
  printf 'ExecStart="%s" -q -c "%s"\nExecStopPost="%s" wake\nKillMode=process\nRestart=on-failure\nRestartSec=2\n' "$(command -v hypridle)" "${CONF//%/%%}" "${ROOT//%/%%}/tools/idle-do.sh"
  for v in PATH WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP XDG_SESSION_ID; do
    [[ -z "${!v:-}" ]] || printf 'Environment="%s=%s"\n' "$v" "${!v//%/%%}"
  done
}
put() { local t; [[ "$(cat -- "$1" 2>/dev/null)" != "$2" ]] || return 1; mkdir -p "$(dirname "$1")" && t="$(mktemp "$1.XXXXXX")" && printf '%s\n' "$2" >"$t" && mv -- "$t" "$1"; }
end_ours() { local p; p="$(daemons ours)"; [[ -z "$p" ]] || kill $p 2>/dev/null; }
run() {   # start it, or start it again when something changed
  local fresh=0 i
  put "$CONF" "$(config)" && fresh=1
  if has_systemd; then
    if put "$XDG_RUNTIME_DIR/systemd/user/$UNIT" "$(unit)"; then fresh=1; sc daemon-reload; fi
    (( ! fresh )) && [[ -n "$(daemons ours)" ]] && return 0
    sc reset-failed "$UNIT" 2>/dev/null
    sc restart "$UNIT" || return 1
  else
    (( ! fresh )) && [[ -n "$(daemons ours)" ]] && return 0
    end_ours
    setsid -f hypridle -q -c "$CONF" </dev/null >/dev/null 2>&1 9>&-
  fi
  for i in {1..10}; do sleep 0.1; [[ -n "$(daemons ours)" ]] && break; done
  sleep 0.3; [[ -n "$(daemons ours)" ]]      # still there: it reached the compositor
}

case "${1:-}" in
  status) status; exit 0 ;;
  start|stop|set) ;;
  *) usage ;;
esac
mkdir -p "$STATE" && exec 9>"$STATE/idle.lock" && flock -w 10 9
if [[ $1 == stop ]]; then
  if has_systemd; then sc stop "$UNIT" 2>/dev/null; rm -f -- "$XDG_RUNTIME_DIR/systemd/user/$UNIT"; sc daemon-reload; fi
  end_ours; rm -f -- "$CONF"; exit 0
fi
who="$(status)"
if [[ $1 == start ]]; then
  [[ -n "${WAYLAND_DISPLAY:-}" ]] || exit 0      # no desktop: an offscreen test
  case "$who" in running|stopped) run || { echo "[!] hypridle did not start" >&2; exit 1; } ;; esac
  exit 0
fi

command -v jq >/dev/null || { echo "[!] jq is missing (pacman -S jq)" >&2; exit 3; }
[[ $who != own* ]] || { echo "[!] Your own idle setup decides these, so nothing was changed." >&2; exit 4; }
key="${2:-}" val="${3:-}"
case "$key" in
  dim|lock|screen_off|suspend)
    [[ $val =~ ^[0-9]{1,5}$ ]] && (( 10#$val <= 86400 )) || { echo "[!] $key: seconds 0-86400, got '$val'" >&2; exit 2; }
    jval="$((10#$val))" ;;
  suspend_on_ac)
    [[ $val == true || $val == false ]] || { echo "[!] suspend_on_ac: true or false, got '$val'" >&2; exit 2; }
    jval="$val" ;;
  *) echo "[!] unknown idle setting '$key'" >&2; exit 2 ;;
esac

mkdir -p "$HYPR"
[[ -s $JSON ]] || echo '{}' > "$JSON"
tmp="$(mktemp "$JSON.XXXXXX")" || exit 1
if ! jq --arg k "$key" --argjson v "$jval" ".idle = ($DEFAULTS"' + (.idle // {}) + {($k): $v})' "$JSON" > "$tmp"; then
  rm -f -- "$tmp"; echo "[!] could not update $JSON (is it valid JSON?)" >&2; exit 1
fi
mv -- "$tmp" "$JSON"
case "$who" in
  backend) "$BACKEND" apply idle 9>&- ;;
  missing) echo "[!] saved, but hypridle is not installed" >&2; exit 3 ;;
  copy) true ;;
  *) run ;;
esac || { echo "[!] saved, but hypridle did not restart" >&2; exit 1; }
