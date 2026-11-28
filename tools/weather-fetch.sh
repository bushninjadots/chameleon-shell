#!/usr/bin/env bash
set -euo pipefail
url="${1:?missing url}"
cache_path="${2:?missing cache path}"
mkdir -p "$(dirname "$cache_path")"
if out="$(curl -sS --max-time 8 "$url")" && [ -n "$out" ]; then
  printf '%s\n' "$out" > "${cache_path}.tmp"
  mv "${cache_path}.tmp" "$cache_path"
  printf '%s' "$out"
fi
