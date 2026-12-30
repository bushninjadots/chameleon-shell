#!/usr/bin/env bash
# Chameleon · tools/upgrade-system.sh — run a full system upgrade (yay, else paru, else pacman), then refresh the shell's
# update count. In a terminal it waits for Enter at the end: the window closed with the last line, and an error went with it.
set -u

if command -v yay >/dev/null 2>&1; then yay -Syu
elif command -v paru >/dev/null 2>&1; then paru -Syu
else sudo pacman -Syu; fi
upgrade_status=$?

# The terminal runs outside the shell service. Ask the live shell to refresh as soon as the upgrade exits.
qs ipc call chameleon-updates upgradeFinished >/dev/null 2>&1 || true
if [ -t 0 ]; then
  if [ "$upgrade_status" -eq 0 ]; then printf '\nDone. Press Enter to close.'; else printf '\n[!] The update stopped with an error, see above. Press Enter to close.'; fi
  read -r _
fi
exit "$upgrade_status"
