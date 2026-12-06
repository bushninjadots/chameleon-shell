#!/usr/bin/env bash
# Chameleon · tools/upgrade-system.sh — run a full system upgrade, then refresh the shell's update count.
set -u

yay -Syu
upgrade_status=$?

# The terminal runs outside the shell service. Ask the live shell to refresh as soon as yay exits.
qs ipc call chameleon-updates upgradeFinished >/dev/null 2>&1 || true
exit "$upgrade_status"
