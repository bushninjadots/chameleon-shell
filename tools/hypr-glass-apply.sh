#!/usr/bin/env bash
set -euo pipefail

# hypr-glass-apply.sh <load:0|1> <lua_code>
# Ensures hyprglass.so is loaded via hyprctl when enabled (Hyprland 0.57's Lua hl.plugin.load
# may return ok without populating hl.plugin.hyprglass), then evaluates the generated Lua config.
load="${1:-0}"
lua_code="${2:-}"
plugin="${HOME}/.local/lib/hyprland/plugins/hyprglass.so"

if [[ "$load" == "1" && -f "$plugin" ]]; then
    if ! hyprctl plugin list 2>/dev/null | grep -q "Plugin hyprglass"; then
        if ! load_out="$(hyprctl plugin load "$plugin" 2>&1)"; then
            echo "hypr-glass-apply: failed to load $plugin: $load_out" >&2
        elif [[ "$load_out" != "ok" && -n "$load_out" ]]; then
            echo "hypr-glass-apply: plugin load returned: $load_out" >&2
        fi
    fi
fi

if [[ -n "$lua_code" ]]; then
    exec hyprctl eval "$lua_code"
fi
