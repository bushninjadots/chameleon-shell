#!/usr/bin/env bash
set -euo pipefail

# hyprimate-apply.sh <load:0|1> <lua_code>
# Loads hyprimate.so when enabled and present (checks standard Chameleon and evil-disco paths),
# never unloads mid-session, and evaluates the generated Lua config.
load="${1:-0}"
lua_code="${2:-}"
candidates=(
    "${HOME}/.local/lib/hyprland/plugins/hyprimate.so"
    "${XDG_DATA_HOME:-${HOME}/.local/share}/evil-disco/hyprimate/hyprimate.so"
)

plugin=""
for p in "${candidates[@]}"; do
    if [[ -f "$p" ]]; then plugin="$p"; break; fi
done

if [[ "$load" == "1" ]]; then
    if [[ -z "$plugin" ]]; then
        echo "hyprimate-apply: plugin not found (build https://github.com/JustinBacher/hyprimate)" >&2
        exit 0
    fi
    # Disable Hyprland's built-in wobble BEFORE loading hyprimate.so, otherwise PluginRuntime throws
    hyprctl eval 'hl.config({ decoration = { wobble = { enabled = false } } })' >/dev/null 2>&1 || true
    if ! hyprctl plugin list 2>/dev/null | grep -qi "hyprimate"; then
        load_out="$(hyprctl plugin load "$plugin" 2>&1 || true)"
        if [[ "$load_out" != "ok" && -n "$load_out" ]]; then
            echo "hyprimate-apply: plugin load returned: $load_out" >&2
        fi
    fi
fi

if [[ -n "$lua_code" ]] && hyprctl plugin list 2>/dev/null | grep -qi "hyprimate"; then
    exec hyprctl eval "$lua_code"
fi
