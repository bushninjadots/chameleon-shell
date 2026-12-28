#!/usr/bin/env bash
# Chameleon · tools/check-all.sh — every fast check in one go (CLAUDE.md "Verify"): the node and Python checks, a QML parse
# of every file (changed ones only with --changed), bash -n on tools/*.sh and py_compile on tools/*.py.
# Exit 0 = all green, 1 = something failed (listed at the end), 3 = qmlformat or node missing.
# Does not touch the live shell (tools/smoke.sh does that; ask first).
set -uo pipefail
cd "$(dirname "$0")/.."
QMLFORMAT=/usr/lib/qt6/bin/qmlformat
command -v node >/dev/null || { echo "[!] node missing (pacman -S nodejs)" >&2; exit 3; }
[[ -x $QMLFORMAT ]] || { echo "[!] qmlformat missing (pacman -S qt6-declarative)" >&2; exit 3; }
fail=() skipped=()
for c in tools/*-check.mjs tools/*-check.py; do
  with=(node); [[ $c == *.py ]] && with=(python3 -I)
  out=$("${with[@]}" "$c" 2>/dev/null); rc=$?
  if ((rc != 0 && rc != 77)); then fail+=("$c"); fi
  while IFS= read -r why; do [[ -n $why ]] && skipped+=("$c: $why"); done < <(sed -n 's/^SKIP //p' <<<"$out")
done
if [[ "${1:-}" == "--changed" ]]; then
  mapfile -t qml < <({ git diff --name-only HEAD; git ls-files --others --exclude-standard; } | grep '\.qml$' | sort -u)
else
  mapfile -t qml < <(git ls-files '*.qml'; git ls-files --others --exclude-standard '*.qml')
fi
for f in "${qml[@]}"; do [[ -f $f ]] && { "$QMLFORMAT" "$f" >/dev/null 2>&1 || fail+=("$f"); }; done
for f in tools/*.sh; do bash -n "$f" 2>/dev/null || fail+=("$f"); done
for f in tools/*.py; do python3 -m py_compile "$f" 2>/dev/null || fail+=("$f"); done
if ((${#skipped[@]})); then printf '[-] not run: %s\n' "${skipped[@]}"; fi
if ((${#fail[@]})); then printf '[!] failed: %s\n' "${fail[@]}" >&2; exit 1; fi
echo "all checks green, apart from what is listed as not run (${#qml[@]} QML files parsed)"
