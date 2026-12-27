#!/usr/bin/env python3
"""Chameleon · tools/deck-chain.py ID — run one of your chains (Command Deck, "Your chains"): its commands one after the
other, each as if typed in fish. It stops at the first one that fails and says which; the exit code is that command's.
The chains are in ~/.local/state/chameleon/deck-chains.json, written by the deck."""
import json
import os
import subprocess
import sys

STATE = os.path.join(os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state"), "chameleon", "deck-chains.json")


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    try:
        with open(STATE) as fh:
            chain = next(c for c in json.load(fh)["chains"] if c["id"] == sys.argv[1])
        steps = [(str(s["name"]), str(s["run"])) for s in chain["steps"]]
    except (OSError, ValueError, KeyError, TypeError, StopIteration):
        sys.exit("[!] This chain is not there any more.")
    bold, plain = ("\033[1m", "\033[0m") if sys.stdout.isatty() else ("", "")
    for n, (name, run) in enumerate(steps, 1):
        print("%s%d/%d  %s%s" % (bold, n, len(steps), name, plain), flush=True)
        try:
            code = subprocess.run(["fish", "-c", run]).returncode
        except KeyboardInterrupt:
            code = 130
        except OSError as error:
            sys.exit("[!] fish did not start: %s" % error)
        if code:
            left = len(steps) - n
            print("[!] Stopped: %s ended with code %d.%s" % (name, code, " %d not run." % left if left else ""), flush=True)
            sys.exit(code if 0 < code < 256 else 1)
    print("%sDone: %s%s" % (bold, chain.get("name", ""), plain))


if __name__ == "__main__":
    main()
