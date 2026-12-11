#!/usr/bin/env bash
# Chameleon · tools/preview-setup.sh — install what tools/preview.sh and the offscreen checks need on a plain
# Ubuntu 24.04 box (a cloud session, CI): sway + grim + JetBrains Mono from apt, Quickshell 0.3.2 / qsb / matugen
# from a pinned nixpkgs (Ubuntu's Qt 6.4 is too old for Quickshell). Run as root. Idempotent.
# Prints a line to eval for PATH:  eval "$(tools/preview-setup.sh)"
set -euo pipefail
REV=f13cc2263db2091fb4650f8029eb334455cbde33   # keep in step with .github/workflows/checks.yml
out="${XDG_CACHE_HOME:-$HOME/.cache}/chameleon-preview"
mkdir -p "$out"

need=()
for b in sway grim nix; do command -v "$b" >/dev/null || need+=("$b"); done
fc-list 2>/dev/null | grep -qi jetbrains || need+=(font)
if (( ${#need[@]} )); then
    # nix-bin's post-install step fails without systemd; the binary still works single-user, so ignore dpkg's exit
    apt-get install -y -q sway grim fonts-jetbrains-mono nix-bin qt6-declarative-dev-tools >"$out/apt.log" 2>&1 || true
fi
command -v nix >/dev/null || { echo "[!] nix did not install; see $out/apt.log" >&2; exit 1; }

export NIX_REMOTE=
# git+https, not github: — a cloud session's GitHub API access may be scoped to this repo; plain git reads work
src="git+https://github.com/NixOS/nixpkgs?rev=$REV&shallow=1"
nix --extra-experimental-features 'nix-command flakes' --option build-users-group '' \
    build --no-link --print-out-paths "$src#quickshell" "$src#qt6.qtshadertools" "$src#matugen" > "$out/nix-paths" 2>"$out/nix.log" \
    || { echo "[!] nix build failed; see $out/nix.log" >&2; exit 1; }

# offscreen checks also want no-op stand-ins for desktop tools the shell calls at start
mkdir -p "$out/stubs"
for b in hyprctl nmcli bluetoothctl wpctl brightnessctl powerprofilesctl cava; do
    printf '#!/bin/sh\nexit 0\n' > "$out/stubs/$b"; chmod +x "$out/stubs/$b"
done
while read -r p; do [[ -x "$p/bin/qsb" && -d /usr/lib/qt6/bin ]] && ln -sf "$p/bin/qsb" /usr/lib/qt6/bin/qsb; done < "$out/nix-paths"

echo "export LANG=C.UTF-8 LC_ALL=C.UTF-8 PATH=\"$out/stubs:$(sed 's|$|/bin|' "$out/nix-paths" | paste -sd:):\$PATH\""
