#!/usr/bin/env bash
# theme-install.sh — download and validate a rice JSON theme pack without sh -c in QML.
# Usage: tools/theme-install.sh <https-url-to-theme.json> [target-dir]
set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "ERR missing theme URL" >&2
  exit 2
fi

url="$1"
target_dir="${2:-${XDG_DATA_HOME:-$HOME/.local/share}/chameleon/themes}"

if [[ "$url" != https://* ]] || [[ "$url" =~ [[:space:]] ]]; then
  echo "ERR only clean https:// URLs are permitted" >&2
  exit 2
fi

clean="${url%%\?*}"
clean="${clean%%\#*}"
base="${clean##*/}"
if [[ ! "$base" =~ ^[A-Za-z0-9_-][A-Za-z0-9_.-]*\.json$ ]] || [[ "$base" == *".."* ]]; then
  echo "ERR filename must match <name>.json" >&2
  exit 2
fi

if ! command -v curl >/dev/null 2>&1; then
  echo "ERR curl not installed" >&2
  exit 3
fi

mkdir -p "$target_dir"
tmp="$(mktemp "$target_dir/.tmp.XXXXXX")"
trap 'rm -f "$tmp"' EXIT

if ! curl -fsSL --proto =https --max-time 20 --max-filesize 262144 -o "$tmp" "$url"; then
  echo "ERR failed to fetch $url" >&2
  exit 4
fi

if command -v node >/dev/null 2>&1; then
  node -e '
    const fs = require("node:fs");
    const j = JSON.parse(fs.readFileSync(process.argv[1], "utf8"));
    if (!j || typeof j !== "object" || typeof j.colors !== "object" || typeof j.map !== "object") {
      console.error("ERR invalid theme pack schema (needs colors + map)");
      process.exit(5);
    }
  ' "$tmp"
elif command -v python3 >/dev/null 2>&1; then
  python3 -c '
import json, sys
j = json.load(open(sys.argv[1]))
if not isinstance(j, dict) or not isinstance(j.get("colors"), dict) or not isinstance(j.get("map"), dict):
    sys.stderr.write("ERR invalid theme pack schema (needs colors + map)\n")
    sys.exit(5)
' "$tmp"
fi

dest="$target_dir/$base"
mv "$tmp" "$dest"
echo "OK ${base%.json} $dest"
