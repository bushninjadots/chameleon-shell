#!/usr/bin/env bash
# Chameleon Shell — install.sh: install the shell, update it, or change its extras. Run it as your own user, not as root:
#   curl -fsSL https://raw.githubusercontent.com/bushninjadots/chameleon-shell/main/install.sh | bash
#   ~/.config/quickshell/chameleon/install.sh             the same, from the copy you have. It updates without asking again
#   install.sh --ask                                      ask about the extras again
#   install.sh --yes | --all                              no questions: the usual answers | every extra
#   install.sh --dry-run                                  only say what would happen
#   install.sh status                                     show what is installed, connected and running
#   install.sh remove                                     take it out of Hyprland and stop it. Your settings and files stay
# It never changes your shell settings, your own edits to the shell, a chameleon.service or Hyprland setup of your own.
# A file it adds a line to gets a copy next to it first (….before-chameleon).
# Exit: 0 done, 1 stopped (stderr says why), 2 usage.
set -uo pipefail

REPO="${CHAMELEON_REPO:-https://github.com/bushninjadots/chameleon-shell.git}"
DEST="$HOME/.config/quickshell/chameleon"        # fixed: the shell's own scripts look for it here
STATE="$HOME/.local/state/chameleon"
CHOICES="$STATE/installer.conf"
UNIT=chameleon.service
UNIT_FILE="$HOME/.config/systemd/user/$UNIT"
MARK="# Written by Chameleon's install.sh"

# package, or package=command when the command alone will do (built by hand, or from another package)
CORE=(quickshell=qs hyprland=Hyprland git=git curl=curl jq=jq python=python3 imagemagick=magick ttf-jetbrains-mono qt6-svg
    qt6-imageformats kimageformats matugen=matugen awww=awww grim=grim slurp=slurp wl-clipboard=wl-copy libnotify=notify-send
    xdg-utils=xdg-open xdg-user-dirs=xdg-user-dir hyprlock=hyprlock hypridle=hypridle pipewire wireplumber=wpctl cava=cava zenity=zenity kitty=kitty fish=fish
    python-gobject python-pillow python-requests xdg-desktop-portal-hyprland diffutils=cmp hyprpicker=hyprpicker fastfetch=fastfetch
    pacman-contrib=checkupdates gallery-dl=gallery-dl)
CONTROLS=(networkmanager=nmcli bluez-utils=bluetoothctl bluez brightnessctl=brightnessctl power-profiles-daemon=powerprofilesctl)
CAPTURE=(satty=satty gpu-screen-recorder=gpu-screen-recorder tesseract=tesseract tesseract-data-eng zbar=zbarimg songrec=songrec)
CLIPBOARD=(cliphist=cliphist)
MILKDROP=(libprojectm libpipewire wayland libglvnd gcc=gcc pkgconf=pkg-config)

EXTRAS=(controls capture clipboard viewer subject radio milkdrop)
declare -A USUAL=([controls]=y [capture]=y [clipboard]=y [viewer]=n [subject]=n [radio]=n [milkdrop]=n)
declare -A ASK=(
    [controls]="Wi-Fi, Bluetooth, brightness and power controls?"
    [capture]="Screenshot editor, screen recorder, text and QR reader, and song finder?"
    [clipboard]="Clipboard history? It keeps what you copy on this computer."
    [viewer]="Open pictures in Chameleon by default?"
    [subject]="Subject finder for photos in Wallpaper Studio? (up to 150 MB)"
    [radio]="Pirate radio, with the hosts' voices? (600 MB)"
    [milkdrop]="Thousands of real MilkDrop presets for the visualiser screen? (130 MB)")
declare -A WANT=() KEPT=()      # KEPT: an earlier answer, not one of this run
notes=(); dry=0; ask=0; auto=""; changed=0; fresh=0; hypr=""

if [[ -t 1 ]]; then B=$'\e[1m' D=$'\e[2m' N=$'\e[0m'; else B="" D="" N=""; fi
say() { printf '%s\n' "$*"; }
step() { printf '\n%s%s%s\n' "$B" "$*" "$N"; }
note() { notes+=("$*"); }
die() { local n; for n in "${notes[@]}"; do say "[!] $n"; done; printf '[!] %s\n' "$*" >&2; exit 1; }
run() {   # its stdin is the terminal, not this script when that is piped in
    if (( dry )); then printf '%s  would run: %s%s\n' "$D" "$*" "$N"
    elif { : < /dev/tty; } 2>/dev/null; then "$@" < /dev/tty
    else "$@" < /dev/null; fi
}
have() { command -v "$1" >/dev/null 2>&1; }
sc() { systemctl --user "$@"; }
# piped from curl, stdin is this script: ask the terminal itself
yes_no() {
    local answer hint="[y/N]"; [[ "$2" == y ]] && hint="[Y/n]"
    printf '%s %s ' "$1" "$hint" > /dev/tty
    read -r answer < /dev/tty || answer=""
    [[ "${answer:-$2}" == [yY]* ]]
}

# ── the extras ────────────────────────────────────────────────────────────────────────────────────────────────────
installed_already() {   # an extra that is there needs no question
    local data="${XDG_DATA_HOME:-$HOME/.local/share}"
    case "$1" in
        viewer) [[ "$(xdg-mime query default image/png 2>/dev/null)" == chameleon-wallpaper-studio.desktop ]] ;;
        subject) [[ -f "$data/chameleon/subject/u2netp.onnx" ]] ;;
        radio) [[ -f "$data/systemma-fm/models/voices-v1.0.bin" ]] ;;
        milkdrop) [[ -f "$data/chameleon/milkdrop/list" ]] ;;
        *) return 1 ;;
    esac
}
choose_extras() {
    local x saved head=0
    for x in "${EXTRAS[@]}"; do
        saved="$(sed -n "s/^$x=\([yn]\)$/\1/p" "$CHOICES" 2>/dev/null | tail -n1)"
        if [[ "$auto" == all ]]; then WANT[$x]=y
        elif installed_already "$x"; then WANT[$x]=y
        elif [[ -n "$saved" ]] && (( ! ask )); then WANT[$x]="$saved"; KEPT[$x]=1
        elif [[ -n "$auto" ]]; then WANT[$x]="${saved:-${USUAL[$x]}}"
        else
            (( head++ )) || step "What would you like with it?"
            if yes_no "${ASK[$x]}" "${saved:-${USUAL[$x]}}"; then WANT[$x]=y; else WANT[$x]=n; fi
        fi
    done
}
save_choices() {
    local x
    (( ! dry )) || return 0
    mkdir -p "$STATE" && for x in "${EXTRAS[@]}"; do printf '%s=%s\n' "$x" "${WANT[$x]}"; done > "$CHOICES"
}
wants() { [[ "${WANT[$1]}" == y ]]; }

# ── packages ──────────────────────────────────────────────────────────────────────────────────────────────────────
missing_of() {   # the packages of a list that are not there; pacman -T also accepts one that stands in, such as quickshell-git
    local e
    for e in "$@"; do
        [[ "$e" == *=* ]] && have "${e#*=}" && continue
        if have pacman; then pacman -T "${e%%=*}" 2>/dev/null || true
        else printf '%s\n' "${e%%=*}"; fi
    done
}
packages() {
    local list=("${CORE[@]}") miss=() repo=() other=() p helper="" x
    wants controls && list+=("${CONTROLS[@]}")
    wants capture && list+=("${CAPTURE[@]}")
    wants clipboard && list+=("${CLIPBOARD[@]}")
    if fetch milkdrop; then list+=("${MILKDROP[@]}"); fi
    mapfile -t miss < <(missing_of "${list[@]}")
    step "Programs"
    if (( ${#miss[@]} == 0 )); then say "Everything the shell needs is here."; return 0; fi
    if ! have pacman; then
        say "Not found: ${miss[*]}"
        have qs && have git && have python3 && have jq || die "This installer adds programs on Arch Linux and its relatives only. Install those with your own package manager (names can differ), then run it again."
        note "These programs were not found, so what uses them stays off: ${miss[*]}"
        return 0
    fi
    for x in paru yay; do have "$x" && helper="$x"; done
    for p in "${miss[@]}"; do
        if [[ "$p" == power-profiles-daemon ]] && pacman -Qq tlp >/dev/null 2>&1; then continue      # tlp does that job; the two exclude each other
        elif pacman -Si "$p" >/dev/null 2>&1; then repo+=("$p"); else other+=("$p"); fi
    done
    if (( ${#repo[@]} )); then
        say "Installing: ${repo[*]}"
        local quiet=(); [[ -n "$auto" ]] && quiet=(--noconfirm)
        if ! run sudo pacman -S --needed "${quiet[@]}" "${repo[@]}"; then
            die "The programs were not installed. If pacman could not find or download a file, update the system first (sudo pacman -Syu), then run this again."
        fi
        changed=1
        if [[ " ${repo[*]} " == *" bluez "* ]]; then run sudo systemctl enable --now bluetooth.service || note "Bluetooth could not be switched on: sudo systemctl enable --now bluetooth"; fi
    fi
    if (( ${#other[@]} )); then
        if [[ -n "$helper" ]]; then
            say "From the AUR, with $helper: ${other[*]}"
            run "$helper" -S --needed "${other[@]}" || note "Not installed: ${other[*]}"
        else note "Your package sources do not have: ${other[*]}. They may be in the AUR."; fi
    fi
    if (( ! dry )) && ! { have qs && have git; }; then die "Quickshell or git is still missing, so the shell cannot start."; fi
    if wants controls && (( ! dry )) && ! systemctl is-active --quiet NetworkManager 2>/dev/null; then
        note "The Wi-Fi controls need NetworkManager, which is not running. If nothing else manages your network: sudo systemctl enable --now NetworkManager"
    fi
}

# ── the shell itself ──────────────────────────────────────────────────────────────────────────────────────────────
is_ours() { [[ -f "$DEST/shell.qml" && -d "$DEST/modules" ]] && git -C "$DEST" rev-parse --git-dir >/dev/null 2>&1; }
get_shell() {
    step "The shell"
    if [[ ! -e "$DEST" ]] || { [[ -d "$DEST" ]] && [[ -z "$(ls -A "$DEST")" ]]; }; then
        run mkdir -p "$(dirname "$DEST")"
        run git clone --quiet "$REPO" "$DEST" || die "The shell could not be downloaded. Check the internet connection, then try again."
        (( dry )) || say "Downloaded to $DEST"
        (( dry )) || python3 -I "$DEST/tools/starter.py" setup || note "The starting layout could not be set up, so the shell starts with its plain one."
        changed=1 fresh=1; return 0
    fi
    is_ours || die "$DEST exists, but it is not a copy of Chameleon Shell that git can update. Move it away first; nothing was changed."
    local g=(git -C "$DEST") branch before after
    branch="$("${g[@]}" symbolic-ref --quiet --short HEAD || echo "")"
    if [[ "$branch" != main ]]; then note "The shell was not updated: it is on ${branch:-no branch}, not on main."; return 0; fi
    if (( dry )); then say "Would update $DEST"; return 0; fi
    "${g[@]}" fetch --quiet origin main || { note "The shell was not updated: the download failed."; return 0; }
    before="$("${g[@]}" rev-parse HEAD)"
    # a fast-forward keeps edits in files the update does not touch, and refuses, changing nothing, when they would be lost
    if ! "${g[@]}" merge --quiet --ff-only FETCH_HEAD >/dev/null 2>&1; then
        note "The shell was not updated: your copy has changes of its own that the update would touch. Nothing in it was changed. See: git -C $DEST status"
        return 0
    fi
    after="$("${g[@]}" rev-parse HEAD)"
    if [[ "$before" == "$after" ]]; then say "Already up to date."; return 0; fi
    say "Updated: $("${g[@]}" rev-list --count "$before..$after") new."
    changed=1
}

# ── Hyprland, colours, starting ───────────────────────────────────────────────────────────────────────────────────
connect() {
    step "Hyprland and colours"
    local tool="$DEST/tools/install-config.py" out line
    mkdir -p "$HOME/Pictures/Wallpapers"
    if out="$(python3 -I "$tool" hypr status)" && [[ "$out" == new ]]; then
        if [[ -n "$auto" ]] || yes_no "Start the shell with Hyprland and add its keys (Super+Space and so on)? Keys you already use stay yours." y; then
            if out="$(python3 -I "$tool" hypr add 2>&1)"; then hypr=added; changed=1
            else note "The shell does not start with Hyprland yet. $out"; out="Hyprland was not changed."; fi
        else out="Hyprland was left alone. Start the shell with: systemctl --user start $UNIT"; fi
    elif [[ "$out" == own ]]; then out="Your own Hyprland setup for the shell stays as it is."
    else out="Hyprland already starts the shell."; fi
    while IFS= read -r line; do say "$line"; done <<< "$out"
    out="$(python3 -I "$tool" matugen add 2>&1)" && say "$out" || note "The colours from the wallpaper are not set up. ${out#\[!\] }"
}
service() {
    if ! sc show-environment >/dev/null 2>&1; then note "systemd is not running for your user, so start the shell with: qs -p $DEST"; return 0; fi
    if ! sc cat "$UNIT" >/dev/null 2>&1; then
        local qs_bin
        qs_bin="$(command -v quickshell || command -v qs || true)"
        [[ -n "$qs_bin" ]] || die "Quickshell is not in PATH, so $UNIT could not be written."
        mkdir -p "$(dirname "$UNIT_FILE")"
        printf '%s\n' "$MARK" '[Unit]' 'Description=Chameleon Shell' 'PartOf=graphical-session.target' '' '[Service]' \
            "ExecStart=$qs_bin -n -p %h/.config/quickshell/chameleon" 'Restart=on-failure' 'RestartSec=2' > "$UNIT_FILE" || die "$UNIT_FILE could not be written."
        sc daemon-reload; changed=1
    fi
    [[ -e "$HOME/.local/bin/chameleon-rescue" ]] || "$DEST/tools/rescue.sh" install >/dev/null 2>&1 || true
}
fetch() { wants "$1" && [[ -z "${KEPT[$1]:-}" ]] && ! installed_already "$1"; }   # what was taken away since is not fetched again by an update
extras() {
    local line
    if fetch viewer; then step "Pictures"; "$DEST/tools/register-image-viewer.sh" || note "Chameleon is not the default for pictures yet: tools/register-image-viewer.sh"; fi
    if fetch subject; then step "Subject finder"; "$DEST/tools/subject-helper.sh" || note "The subject finder is not installed; Wallpaper Studio offers it too."; fi
    if fetch milkdrop; then step "MilkDrop presets"; "$DEST/tools/milkdrop.sh" setup || note "The MilkDrop presets are not installed; the visualiser screen offers them too."; fi
    if fetch radio; then
        step "Pirate radio"
        "$DEST/integrations/radio/station.sh" setup | while IFS= read -r line; do
            line="${line#STEP }"
            if [[ -t 1 ]]; then printf '\r\e[K%s' "$line"; elif [[ "$line" != *% ]]; then say "$line"; fi
        done || note "The radio is not set up; its panel in the shell offers it again."
        [[ ! -t 1 ]] || say ""
        (( ! fresh )) || [[ ! -f "$DEST/state/layout.json" ]] || python3 -I "$DEST/tools/starter.py" radio || true
    fi
}
start() {
    step "Starting"
    if [[ -z "${WAYLAND_DISPLAY:-}" || -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then say "Log in to Hyprland to see the shell."; return 0; fi
    sc show-environment >/dev/null 2>&1 || return 0
    if (( ! changed )) && [[ "$(sc is-active "$UNIT")" == active ]]; then say "The shell is running."; return 0; fi
    if [[ -f "$UNIT_FILE" ]] && grep -qF "$MARK" "$UNIT_FILE"; then
        sc import-environment PATH WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP XDG_SESSION_TYPE 2>/dev/null || true
        if have dbus-update-activation-environment; then
            dbus-update-activation-environment --systemd PATH WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP XDG_SESSION_TYPE 2>/dev/null || true
        fi
    fi
    if [[ "$hypr" == added ]]; then
        # Hyprland's start hook has passed for this session
        if ! pgrep -u "$(id -u)" -x awww-daemon >/dev/null && have awww-daemon; then setsid -f awww-daemon >/dev/null 2>&1; fi
        if wants clipboard && have cliphist && ! pgrep -u "$(id -u)" -f 'wl-paste.*cliphist' >/dev/null; then setsid -f wl-paste --watch cliphist store >/dev/null 2>&1; fi
        hyprctl reload >/dev/null 2>&1 || true
    fi
    python3 -I "$DEST/tools/starter.py" wallpaper || true
    "$DEST/tools/rescue.sh" restart || note "The shell did not start. Try: chameleon-rescue safe"
    python3 -I "$DEST/tools/starter.py" welcome || true
}

status() {
    local tool="$DEST/tools/install-config.py" branch="none" h_state="unknown" m_state="unknown" u_state="not set up" x miss=() enabled=()
    step "Chameleon Shell status"
    if is_ours; then
        branch="$(git -C "$DEST" symbolic-ref --quiet --short HEAD || echo detached)"
        say "Shell:    $DEST (branch: $branch)"
    elif [[ -e "$DEST" ]]; then
        say "Shell:    $DEST (present, not a git copy of Chameleon Shell)"
    else
        say "Shell:    not installed"
    fi
    if sc show-environment >/dev/null 2>&1 && sc cat "$UNIT" >/dev/null 2>&1; then
        u_state="$(sc is-active "$UNIT" 2>/dev/null || echo inactive)"
    elif [[ -f "$UNIT_FILE" ]]; then
        u_state="unit file present (systemd user bus unavailable)"
    fi
    say "Service:  $u_state"
    if [[ -f "$tool" ]] && have python3; then
        h_state="$(python3 -I "$tool" hypr status 2>/dev/null || echo unknown)"
        m_state="$(python3 -I "$tool" matugen status 2>/dev/null || echo unknown)"
    fi
    say "Hyprland: $h_state"
    say "Matugen:  $m_state"
    for x in "${EXTRAS[@]}"; do
        if installed_already "$x" || [[ "$(sed -n "s/^$x=\([yn]\)$/\1/p" "$CHOICES" 2>/dev/null | tail -n1)" == y ]]; then enabled+=("$x"); fi
    done
    say "Extras:   ${enabled[*]:-none}"
    local list=("${CORE[@]}")
    mapfile -t miss < <(missing_of "${list[@]}")
    if (( ${#miss[@]} == 0 )); then say "Core:     all present"
    else say "Core:     missing ${miss[*]}"; fi
}

remove() {
    local tool="$DEST/tools/install-config.py"
    [[ -f "$tool" ]] || die "There is no Chameleon Shell in $DEST."
    if (( dry )); then say "Would stop the shell and take it out of Hyprland and Matugen."; return 0; fi
    if [[ -f "$UNIT_FILE" ]] && grep -qF "$MARK" "$UNIT_FILE"; then
        sc disable --now "$UNIT" 2>/dev/null || sc stop "$UNIT" 2>/dev/null || true
        rm -f -- "$UNIT_FILE"; sc daemon-reload 2>/dev/null || true
    elif sc cat "$UNIT" >/dev/null 2>&1; then say "Your own $UNIT stays: systemctl --user disable --now $UNIT"; fi
    [[ ! -x "$DEST/tools/idle-settings.sh" ]] || "$DEST/tools/idle-settings.sh" stop 2>/dev/null
    python3 -I "$tool" hypr remove; python3 -I "$tool" matugen remove
    [[ "$(readlink -f "$HOME/.local/bin/chameleon-rescue" 2>/dev/null)" != "$(readlink -f "$DEST")/tools/rescue.sh" ]] || rm -f -- "$HOME/.local/bin/chameleon-rescue"
    [[ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] || ! have hyprctl || say "Run 'hyprctl reload' to clear the old key bindings in this session."
    say "The shell is out of the way. Still there, for you to delete if you want: $DEST (with your settings), $STATE"
    [[ ! -d "${XDG_DATA_HOME:-$HOME/.local/share}/systemma-fm" ]] || say "The radio stays too: $DEST/integrations/radio/station.sh remove"
}

main() {
    local mode=install a n
    for a in "$@"; do
        case "$a" in
            --yes|-y) auto=usual ;; --all) auto=all ;; --ask) ask=1 ;; --dry-run) dry=1 ;; status) mode=status ;; remove) mode=remove ;;
            -h|--help) sed -n '2,13s/^# \{0,1\}//p' "${BASH_SOURCE[0]:-$DEST/install.sh}"; exit 0 ;;
            *) printf '[!] unknown option: %s (see --help)\n' "$a" >&2; exit 2 ;;
        esac
    done
    # CHAMELEON_INSTALL_AS_ROOT: for tools/install-check.mjs in a container
    [[ "$(id -u)" != 0 ]] || [[ "${CHAMELEON_INSTALL_AS_ROOT:-}" == 1 ]] || die "Run this as your own user, not as root. It asks for your password when it needs it."
    [[ "$mode" != status ]] || { status; exit 0; }
    [[ "$mode" != remove ]] || { remove; exit 0; }
    have python3 || die "python3 is required to configure the shell. Install python, then run this again."
    if [[ -z "$auto" ]] && ! { : < /dev/tty; } 2>/dev/null; then die "There is no terminal to ask in. Use --yes for the usual answers, or --all for every extra."; fi

    if is_ours; then
        # an update may bring a newer installer: fetch first, then let that one do the rest
        if [[ "${CHAMELEON_INSTALL_FRESH:-}" != 1 ]]; then
            get_shell
            if (( changed )) && [[ -x "$DEST/install.sh" ]]; then CHAMELEON_INSTALL_FRESH=1 exec "$DEST/install.sh" "$@"; fi
        else changed=1; fi
        choose_extras; packages
    else
        say "${B}Chameleon Shell${N}"; say "This installs the shell in $DEST. Your password is only needed for programs from your package manager."
        choose_extras; packages; get_shell
    fi
    if (( dry )); then step "Then"; say "Set up what is missing in Hyprland, Matugen and systemd, fetch the chosen extras and start the shell. Nothing was changed."; exit 0; fi
    save_choices; connect; service; extras; start
    step "Done"
    say "Update any time with: $DEST/install.sh"
    for n in "${notes[@]}"; do say "[!] $n"; done
    exit 0
}
main "$@"
