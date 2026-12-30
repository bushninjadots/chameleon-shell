#!/usr/bin/env bash
# dropdown.sh toggle | tall | run CMD... — the kitty dropdown terminal, a kitty panel hung straight under the bar strip.
#   toggle → show / hide it (starts it the first time)
#   tall   → switch between the normal 22 lines and a tall 40, and show it
#   run    → run CMD in a new tab of the dropdown (Command Deck: tools/deck-run.sh), showing it;
#            run --split CMD: in a new split pane beside the current one instead (the deck's Alt+Enter)
#   popout → the focused pane into a normal kitty window: same folder, its screen and scrollback replayed (colours
#            kept), at a fresh prompt; the pane closes in the dropdown. A program still running in it does not move:
#            kitty cannot hand a live terminal from the panel's process to another window. (Ctrl+Shift+O in the dropdown)
# Launched as `kitty +kitten panel` (what `kitten quick-access-terminal` runs) but with --exclusive-zone=-1, so it
# ignores the 118px the bar reserves for its centre notch and sits right under the strip (TOP_PX), over the notch. (2026-12-11)
# Talks to the running dropdown on its own remote-control socket (unix:@chameleon-dropdown). (2026-12-10)
set -uo pipefail
# kitty appends its PID to the socket name: find the running dropdown's PID first
PID="$(pgrep -f -- "--instance-group=quick-access" | head -n 1)"
SOCK="unix:@chameleon-dropdown-$PID"
STATE="${XDG_RUNTIME_DIR:-/tmp}/chameleon-dropdown-tall"
NORMAL=27 TALL=49   # lines at the dropdown's 9pt font (about the old 22 / 40 at 11pt)
GEO_FILE="${XDG_RUNTIME_DIR:-/tmp}/chameleon-dropdown-geo"
# the sheet's "x,y,w,h" while it is shown (empty when hidden)
geo() { hyprctl layers -j 2>/dev/null | jq -r '[.[].levels[][] | select(.namespace=="kitty-quick-access")][0] | select(.) | "\(.x),\(.y),\(.w),\(.h)"'; }
# Chameleon's Inkform ink around the sheet (modules/DropInk.qml); in the background so the terminal never waits
ink() { qs ipc -p "$HOME/.config/quickshell/chameleon" call chameleon dropInk "$1" "$2" >/dev/null 2>&1 & }
# bottom of the top bar strip: the shell says where that is (modules/DropInk.qml); 42 = islands, 30px + 6px gap + rim
TOP_PX="$(cat "${XDG_RUNTIME_DIR:-/tmp}/chameleon-dropdown-top" 2>/dev/null)"; [[ "$TOP_PX" =~ ^[0-9]{1,3}$ ]] || TOP_PX=42
# 15 % of the screen free on each side: 288 on 1920
SIDE_PX="$(hyprctl monitors -j 2>/dev/null | jq -r '[.[] | select(.focused)][0] | select(.) | (if .transform % 2 == 1 then .height else .width end) / .scale * 0.15 | floor')"; [[ "$SIDE_PX" =~ ^[0-9]{1,4}$ ]] || SIDE_PX=288
command -v kitty >/dev/null || { notify-send -a chameleon -u critical "[!] Dropdown terminal" "It needs kitty (sudo pacman -S kitty)"; exit 127; }
# the same panel kitten quick-access-terminal starts, same instance group, plus the margin past the bar's reserved zone
panel() {
  exec kitty +kitten panel --toggle-visibility --single-instance --instance-group=quick-access \
    --edge=top --layer=overlay --focus-policy=exclusive --app-id=kitty-quick-access \
    --override-exclusive-zone --exclusive-zone=-1 \
    --margin-top=$TOP_PX --margin-left=$SIDE_PX --margin-right=$SIDE_PX --columns=80 "$@"
}
OVR=(--override="listen_on unix:@chameleon-dropdown" --override="allow_remote_control socket-only"
     --override="font_size 9" --override="window_padding_width 6 12" --override="tab_bar_min_tabs 2" --override="tab_bar_edge bottom"
     --override="tab_bar_style powerline" --override="tab_powerline_style slanted" --override=background_opacity=0.82
     # splits inside the sheet (new panes skip the fastfetch greeting): Ctrl+Shift+\ side by side, Ctrl+Shift+Enter stacked, Alt+arrows to move, Ctrl+Shift+W closes one
     --override="enabled_layouts splits,stack"
     --override="map ctrl+shift+backslash launch --location=vsplit --cwd=current fish -C 'function fish_greeting; end'"
     --override="map ctrl+shift+enter launch --location=hsplit --cwd=current fish -C 'function fish_greeting; end'"
     --override="map alt+left neighboring_window left" --override="map alt+right neighboring_window right"
     --override="map alt+up neighboring_window up" --override="map alt+down neighboring_window down"
     --override="map ctrl+shift+z toggle_layout stack"
     # pop out: Ctrl+Shift+O → `dropdown.sh popout` (below)
     --override="map ctrl+shift+o launch --type=background $(readlink -f "$0") popout"
     # fish where there is one, whatever shell started the dropdown (its greeting in config.fish: cham-fetch.py)
     --override="shell $(command -v fish || echo "${SHELL:-bash}")")
running() { [[ -n "$PID" ]] && kitten @ --to "$SOCK" ls >/dev/null 2>&1; }
case "${1:-toggle}" in
  toggle)
    G="$(geo)"
    if [[ -n "$G" ]]; then
      echo "$G" >"$GEO_FILE"; ink close "$G"
    else
      ink open "$(cat "$GEO_FILE" 2>/dev/null)"
      # remember where it lands, for the next open's ink
      ( sleep 0.3; g="$(geo)"; [[ -n "$g" ]] && echo "$g" >"$GEO_FILE" ) >/dev/null 2>&1 &
    fi
    panel --lines=$NORMAL "${OVR[@]}" ;;
  tall)
    if ! running; then
      : >"$STATE"
      panel --lines=$TALL "${OVR[@]}"
    fi
    if [[ -e "$STATE" ]]; then rm -f "$STATE"; L=$NORMAL; else : >"$STATE"; L=$TALL; fi
    kitten @ --to "$SOCK" resize-os-window --action=os-panel --incremental lines=$L
    kitten @ --to "$SOCK" resize-os-window --action=show
    # the shell's border follows the new size
    ( sleep 0.3; g="$(geo)"; [[ -n "$g" ]] && echo "$g" >"$GEO_FILE" ) >/dev/null 2>&1 & ;;
  run)
    shift
    if [[ "${1:-}" == --split ]]; then
      shift
      if running; then
        # the command, then a prompt without the fastfetch greeting (kitty's --hold shell would greet again)
        kitten @ --to "$SOCK" launch --location=vsplit --cwd=current bash -c '"$@"; CHAM_NOFETCH=1 exec fish' _ "$@" >/dev/null 2>&1
        kitten @ --to "$SOCK" resize-os-window --action=show >/dev/null 2>&1
        exit 0
      fi
    fi
    ink open "$(cat "$GEO_FILE" 2>/dev/null)"
    panel --lines=$NORMAL "${OVR[@]}" --if-running=new-tab --hold "$@" ;;
  popout)
    running || exit 0
    CWD="$(kitten @ --to "$SOCK" ls 2>/dev/null | jq -r '[.[].tabs[].windows[] | select(.is_focused)][0] | (.foreground_processes[-1].cwd // .cwd // empty)')"
    SNAP="$(mktemp "${XDG_RUNTIME_DIR:-/tmp}/chameleon-popout.XXXXXX")"
    kitten @ --to "$SOCK" get-text --match state:focused --extent all --ansi >"$SNAP" 2>/dev/null
    setsid -f kitty --directory "${CWD:-$HOME}" fish -C "function fish_greeting; end; cat '$SNAP'; rm -f '$SNAP'" >/dev/null 2>&1
    kitten @ --to "$SOCK" close-window --match state:focused >/dev/null 2>&1
    kitten @ --to "$SOCK" resize-os-window --action=hide >/dev/null 2>&1
    G="$(geo)"; [[ -n "$G" ]] && ink close "$G" ;;
  *) echo "usage: dropdown.sh toggle|tall|run CMD...|popout" >&2; exit 2 ;;
esac
