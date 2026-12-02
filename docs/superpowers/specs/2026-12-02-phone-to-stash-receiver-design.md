# Phone → Stash Receiver — design

**Date:** 2026-12-02
**Status:** implemented

## Intent

Send a file, image, link or text from the phone and have it appear in the existing
**Stash Box**, not in a separate inbox or a Downloads folder. No LocalSend GUI on
the PC.

## Chosen approach

Use **localgo** 0.6.9 as a headless LocalSend v2.2 receiver:

- `chameleon-inbox.service` (systemd user unit) runs
  `localgo serve --auto-accept --no-clipboard --dir ~/.local/share/chameleon/stash-incoming --alias <hostname>`.
- `chameleon-stash-ingest.timer` runs `tools/stash-ingest.py` every 2 s. The script
  sees each settled drop (`.part` ignored), copies it into the Stash store through
  `tools/stash-box.py add`, and removes the staging file.
- Text sent from LocalSend arrives as `clipboard*.txt` and is imported as a **text**
  stash item; files become **file** items; links become **link** items through the
  same `stash-box.py` path.
- `StashService` runs `list` when the drawer opens and every 4 s while it is open,
  so a phone drop appears without restarting the shell.
- Sending from the Stash uses the same `localgo` binary (`localgo send`) so send and
  receive share one protocol implementation and do not fight over port 53317.

Rejected: the official LocalSend GUI (not wanted); the official CLI receiver (its
receive mode is interactive); a non-default receive port (phone discovery uses
53317).

## Security

`--auto-accept` accepts any LocalSend transfer that can reach port 53317 on the
current network. That is intentional for a home LAN, but anyone on the same Wi-Fi
can drop files into the Stash. Add `--pin <code>` to the unit if that changes.

## Files

| File | Role |
|---|---|
| `services/PhoneSendService.qml` | outbound Stash → phone queue (localgo) |
| `services/phone/PhoneSendLogic.js` | send argv/stdin logic |
| `services/StashService.qml` | refresh on open and while open |
| `tools/stash-ingest.py` | move received staging files into the Stash |
| `tools/stash-box.py` | existing stash store |
| `systemd/chameleon-inbox.service` | receiver service template |
| `systemd/chameleon-stash-ingest.service` | one-shot importer |
| `systemd/chameleon-stash-ingest.timer` | 2 s importer cadence |

## Success

Phone → LocalSend → **bender-ender** → the file/link/text appears in the Stash Box
within a few seconds. PC → Stash right-click → `SEND TO PHONE` still works while the
receiver is running.
