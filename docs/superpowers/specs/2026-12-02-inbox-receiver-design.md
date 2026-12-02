# INBOX Receiver — design

**Date:** 2026-12-02
**Status:** implemented

## Intent

Receive files from the phone to this PC with no LocalSend GUI: the phone opens
LocalSend, picks **bender-ender**, and sends. A new `INBOX` bar module shows the
received files.

## Chosen approach

Use **localgo** 0.6.9 as a headless LocalSend v2.2 node:

- `chameleon-inbox.service` (systemd user unit) runs
  `localgo serve --auto-accept --no-clipboard --dir ~/Downloads/LocalSend --alias bender-ender`.
- `InboxService` reads that folder (`tools/inbox-list.py`) and checks the unit state.
- `INBOX` bar module opens `InboxPopup` with the newest files, size, Open and
  Open folder. Received text becomes `clipboard.txt` because clipboard capture is
  disabled for a predictable inbox.
- Sending from the Stash uses the same `localgo` binary (`localgo send`) so sending
  and receiving share one protocol implementation and no longer fight over port
  53317. The official `localsend-cli` refuses to send while a receiver owns the port.

Rejected: the official LocalSend GUI (not wanted), and a receiver on a non-default
port (devices discover on 53317, so the phone would not see it).

## Security

`--auto-accept` accepts any LocalSend transfer that can reach port 53317 on the
current network. That is intentional for a home LAN, but it means anyone on the
same Wi-Fi can drop files into `~/Downloads/LocalSend`. Run it only on trusted
networks, or add `--pin <code>` to the unit if that changes.

## Files

| File | Role |
|---|---|
| `services/InboxService.qml` | inbox folder list, receiver state, open actions |
| `services/phone/PhoneSendLogic.js` | send argv/stdin logic (localgo) |
| `services/PhoneSendService.qml` | send queue using localgo |
| `modules/bar/InboxModule.qml` | `INBOX` bar chip + count |
| `modules/inbox/InboxPopup.qml` | received files popup |
| `tools/inbox-list.py` | JSON folder listing |
| `tools/inbox-list-check.mjs` | listing check |
| `~/.config/systemd/user/chameleon-inbox.service` | receiver service (machine config, not in repo) |

## Success

Phone → LocalSend → **bender-ender** → file appears in `~/Downloads/LocalSend` and
the `INBOX` chip count rises; clicking a row opens the file. PC → Stash right-click
→ `SEND TO PHONE` still works while the receiver is running.
