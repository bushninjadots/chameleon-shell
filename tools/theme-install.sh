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

if ! command -v node >/dev/null 2>&1; then
  echo "ERR Node.js is required to validate theme packs" >&2
  exit 3
fi
root="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
node --input-type=module - "$root/services/theme/ThemePack.js" "$tmp" <<'JS'
import fs from "node:fs"
import vm from "node:vm"
const source = fs.readFileSync(process.argv[2], "utf8").replace(/^\.pragma library\s*$/m, "")
const context = vm.createContext({})
vm.runInContext(source, context, {timeout: 1000})
const result = context.parseThemePack(fs.readFileSync(process.argv[3], "utf8"))
if (!result || result.error) {
  console.error("ERR " + (result?.error || "invalid theme pack"))
  process.exit(5)
}
JS

dest="$target_dir/$base"
# Atomic no-overwrite publication; an existing theme is never silently replaced.
if ! ln -- "$tmp" "$dest" 2>/dev/null; then
  echo "ERR theme already exists or could not be installed: $base" >&2
  exit 6
fi
echo "OK ${base%.json} $dest"
