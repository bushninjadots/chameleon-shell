#!/usr/bin/env bash
# Chameleon · tools/ci-checks.sh — run every tools/*-check.mjs and *-check.py, and compare two runs.
#
#   tools/ci-checks.sh run <repoDir> <out.tsv> [checkName…]   run checks in <repoDir>, write "name<TAB>PASS|FAIL|SKIP|ABSENT[<TAB>what was skipped]"
#   tools/ci-checks.sh compare <head.tsv> <base.tsv>          markdown table on stdout; exit 1 when a check that passes
#                                                              on base fails, or stops running, on head (a regression)
#
# A check that needs something this machine lacks (a live Hyprland, a GPU, a program) prints "SKIP <reason>" and exits
# 77 (tools/check-env.mjs). It is listed with its reason, apart from the failures. A check that passes but prints
# "SKIP <what>" for one of its parts counts as passed, and that part is listed too. What no machine without a desktop can
# check, and how to check it by hand: docs/TESTING.md. A failure the base already had is
# still listed, but does not fail the run. Required portable checks have a separate hard CI gate.
# Logs: <out.tsv>.logs/<name>.log
set -uo pipefail

# These read the running shell, which no test machine has: there they could only ever be skipped. docs/TESTING.md says how to run them.
LIVE_ONLY=(perf-active-check.py reload-check.sh)

checks_in() {   # the check scripts a tree has, by file name
    local dir="$1"
    ( cd "$dir/tools" && ls -1 ./*-check.mjs ./*-check.py lint-contract.mjs audit-sweep-verify.mjs 2>/dev/null | sed 's|^\./||' | grep -vxF "$(printf '%s\n' "${LIVE_ONLY[@]}")" | sort -u )
}

cmd_run() {
    local repo="$1" out="$2"; shift 2
    local logs="$out.logs" names name log rc why with
    mkdir -p "$logs"; : > "$out"
    if (( $# )); then names=("$@"); else mapfile -t names < <(checks_in "$repo"); fi
    for name in "${names[@]}"; do
        if [[ ! -f "$repo/tools/$name" ]]; then printf '%s\tABSENT\n' "$name" >> "$out"; continue; fi
        log="$logs/${name%.*}.log"; rc=0
        with=(node); [[ "$name" == *.py ]] && with=(python3 -I)
        ( cd "$repo" && timeout 300 "${with[@]}" "tools/$name" ) > "$log" 2>&1 || rc=$?
        why="$(sed -n 's/^SKIP //p' "$log" | tr '\t|' ' /' | paste -sd ';' | sed 's/; */; /g')"
        if (( rc == 0 )); then { printf '%s\tPASS' "$name"; [[ -n "$why" ]] && printf '\t%s' "$why"; echo; } >> "$out"
        elif (( rc == 77 )) && [[ -n "$why" ]]; then printf '%s\tSKIP\t%s\n' "$name" "$why" >> "$out"
        else   # exit 77 without a reason counts as a failure too
            printf '%s\tFAIL\n' "$name" >> "$out"
            # the artifact is not always reachable; the job log always is
            printf '::group::%s failed\n' "$name"; tail -n 60 "$log" | cut -c1-4000; printf '::endgroup::\n'
        fi
    done
}

cmd_compare() {
    local head="$1" base="$2" name h b why regressions=0 fixed=0 known=0 passing=0 new=0 skipped=0
    declare -A was
    while IFS=$'\t' read -r name b why; do was["$name"]="$b"; done < "$base"
    local rows="" skips="" parts=""
    while IFS=$'\t' read -r name h why; do
        b="${was[$name]:-ABSENT}"
        if [[ "$h" == PASS ]]; then
            if [[ -n "$why" ]]; then parts+="| \`$name\` | $why |"$'\n'; fi
            if [[ "$b" == FAIL || "$b" == SKIP ]]; then fixed=$((fixed + 1)); rows+="| \`$name\` | fixed (base: $b) |"$'\n'
            elif [[ "$b" == ABSENT ]]; then new=$((new + 1)); rows+="| \`$name\` | new, passes |"$'\n'
            else passing=$((passing + 1)); fi
        elif [[ "$h" == SKIP && "$b" == PASS ]]; then
            regressions=$((regressions + 1)); rows+="| \`$name\` | **[!] STOPPED RUNNING: passes on base, skipped here** ($why) |"$'\n'
        elif [[ "$h" == SKIP ]]; then
            skipped=$((skipped + 1)); skips+="| \`$name\` | $why |"$'\n'
        elif [[ "$b" == PASS ]]; then
            regressions=$((regressions + 1)); rows+="| \`$name\` | **[!] REGRESSION: passes on base, fails here** |"$'\n'
        elif [[ "$b" == ABSENT || "$b" == SKIP ]]; then
            regressions=$((regressions + 1)); rows+="| \`$name\` | **[!] fails here (base: $b)** |"$'\n'
        else
            known=$((known + 1)); rows+="| \`$name\` | fails on base too |"$'\n'
        fi
    done < "$head"
    echo "### Chameleon checks"
    echo
    echo "**$passing pass · $fixed fixed · $new new · $skipped skipped · $known known failures · $regressions regressions**"
    echo
    if [[ -n "$rows" ]]; then
        echo "| Check | Result |"
        echo "|---|---|"
        printf '%s' "$rows"
        echo
    fi
    if [[ -n "$skips" ]]; then
        echo "Skipped, not failed: this machine lacks what the check needs."
        echo
        echo "| Check | Why |"
        echo "|---|---|"
        printf '%s' "$skips"
        echo
    fi
    if [[ -n "$parts" ]]; then
        echo "Passed, but a part was skipped:"
        echo
        echo "| Check | Part not run |"
        echo "|---|---|"
        printf '%s' "$parts"
    fi
    printf '\nNever run here, only on a desktop with the shell running: %s. How: docs/TESTING.md.\n' "$(printf '`%s` ' "${LIVE_ONLY[@]}" | sed 's/ $//; s/ /, /g')"
    (( regressions == 0 ))
}

case "${1:-}" in
    run) shift; [[ $# -ge 2 ]] || { echo "usage: $0 run <repoDir> <out.tsv> [check…]" >&2; exit 2; }; cmd_run "$@" ;;
    compare) shift; [[ $# -eq 2 ]] || { echo "usage: $0 compare <head.tsv> <base.tsv>" >&2; exit 2; }; cmd_compare "$@" ;;
    *) echo "usage: $0 run <repoDir> <out.tsv> [check…] | compare <head.tsv> <base.tsv>" >&2; exit 2 ;;
esac
