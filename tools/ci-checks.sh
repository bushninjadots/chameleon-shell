#!/usr/bin/env bash
# Chameleon · tools/ci-checks.sh — run every tools/*-check.mjs and compare two runs.
#
#   tools/ci-checks.sh run <repoDir> <out.tsv> [checkName…]   run checks in <repoDir>, write "name<TAB>PASS|FAIL|ABSENT"
#   tools/ci-checks.sh compare <head.tsv> <base.tsv>          markdown table on stdout; exit 1 when a check that passes
#                                                              on base fails on head (a regression)
#
# Without a Hyprland session, DBus, an icon theme or the author's Qt build, some offscreen checks fail on every
# commit. Comparing head with base records historical failures. Required portable checks have a separate hard CI gate.
# Logs: <out.tsv>.logs/<name>.log
set -uo pipefail

checks_in() {   # the check scripts a tree has, by file name
    local dir="$1"
    ( cd "$dir/tools" && ls -1 ./*-check.mjs lint-contract.mjs audit-sweep-verify.mjs 2>/dev/null | sed 's|^\./||' | sort -u )
}

cmd_run() {
    local repo="$1" out="$2"; shift 2
    local logs="$out.logs" names name
    mkdir -p "$logs"; : > "$out"
    if (( $# )); then names=("$@"); else mapfile -t names < <(checks_in "$repo"); fi
    for name in "${names[@]}"; do
        if [[ ! -f "$repo/tools/$name" ]]; then printf '%s\tABSENT\n' "$name" >> "$out"; continue; fi
        if ( cd "$repo" && timeout 300 node "tools/$name" ) > "$logs/${name%.mjs}.log" 2>&1
        then printf '%s\tPASS\n' "$name" >> "$out"
        else printf '%s\tFAIL\n' "$name" >> "$out"
            # the artifact is not always reachable; the job log always is
            printf '::group::%s failed\n' "$name"; tail -n 60 "$logs/${name%.mjs}.log" | cut -c1-4000; printf '::endgroup::\n'
        fi
    done
}

cmd_compare() {
    local head="$1" base="$2" name h b regressions=0 fixed=0 known=0 passing=0 new=0
    declare -A was
    while IFS=$'\t' read -r name b; do was["$name"]="$b"; done < "$base"
    local rows=""
    while IFS=$'\t' read -r name h; do
        b="${was[$name]:-ABSENT}"
        if [[ "$h" == PASS ]]; then
            if [[ "$b" == FAIL ]]; then fixed=$((fixed + 1)); rows+="| \`$name\` | fixed (base failed) |"$'\n'
            elif [[ "$b" == ABSENT ]]; then new=$((new + 1)); rows+="| \`$name\` | new, passes |"$'\n'
            else passing=$((passing + 1)); fi
        elif [[ "$b" == PASS ]]; then
            regressions=$((regressions + 1)); rows+="| \`$name\` | **[!] REGRESSION: passes on base, fails here** |"$'\n'
        elif [[ "$b" == ABSENT ]]; then
            regressions=$((regressions + 1)); rows+="| \`$name\` | **[!] new check, fails** |"$'\n'
        else
            known=$((known + 1)); rows+="| \`$name\` | fails on base too (unclassified; inspect logs) |"$'\n'
        fi
    done < "$head"
    echo "### Chameleon checks"
    echo
    echo "**$passing pass · $fixed fixed · $new new · $known known failures · $regressions regressions**"
    echo
    if [[ -n "$rows" ]]; then
        echo "| Check | Result |"
        echo "|---|---|"
        printf '%s' "$rows"
    fi
    (( regressions == 0 ))
}

case "${1:-}" in
    run) shift; [[ $# -ge 2 ]] || { echo "usage: $0 run <repoDir> <out.tsv> [check…]" >&2; exit 2; }; cmd_run "$@" ;;
    compare) shift; [[ $# -eq 2 ]] || { echo "usage: $0 compare <head.tsv> <base.tsv>" >&2; exit 2; }; cmd_compare "$@" ;;
    *) echo "usage: $0 run <repoDir> <out.tsv> [check…] | compare <head.tsv> <base.tsv>" >&2; exit 2 ;;
esac
