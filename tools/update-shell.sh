#!/usr/bin/env bash
# Chameleon · tools/update-shell.sh — the Command Deck's "Update Chameleon": get the newest version from GitHub, say what is
# new and start the shell again. Only the shell: install.sh also looks after programs and extras.
# Your own edits stay: when the update would touch a file you changed, nothing at all is changed.
set -uo pipefail
ROOT="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
say() { printf '%s\n' "$*"; }
die() { printf '[!] %s\n' "$*" >&2; exit 1; }
g() { git -C "$ROOT" "$@"; }

main() {   # read whole before it runs: the update may replace this file
    command -v git >/dev/null || die "git is missing."
    g rev-parse --git-dir >/dev/null 2>&1 || die "$ROOT was not made with git, so it can't be updated this way."
    local branch before after n
    branch="$(g symbolic-ref --quiet --short HEAD)" || branch=""
    [[ "$branch" == main ]] || die "Not updated: the shell is on ${branch:-no branch}, not on main."
    say "Looking for a new version…"
    g fetch --quiet origin main || die "Not updated: the download failed. Is the internet connection working?"
    before="$(g rev-parse HEAD)"; after="$(g rev-parse FETCH_HEAD)"
    if g merge-base --is-ancestor "$after" "$before"; then say "You already have the newest version."; exit 0; fi
    g merge-base --is-ancestor "$before" "$after" || die "Not updated: your copy has commits of its own that are not on GitHub. Nothing was changed. Try: git -C $ROOT pull --rebase"
    if ! g merge --quiet --ff-only "$after" >/dev/null 2>&1; then
        say "[!] Not updated: you changed files that the update changes too. Nothing was changed. Your changes:" >&2
        g status --short --untracked-files=no | head -n 12 >&2
        exit 1
    fi
    n="$(g rev-list --count --first-parent "$before..$after")"
    say "Updated. New ($n):"
    g log --first-parent --format='  · %s' -n 10 "$before..$after"
    (( n > 10 )) && say "  and $((n - 10)) more"
    say "Starting the shell again…"
    "$ROOT/tools/rescue.sh" restart || die "The shell did not start. To go back: git -C $ROOT reset --keep ${before:0:10}, then restart it."
    exit 0
}
main "$@"
