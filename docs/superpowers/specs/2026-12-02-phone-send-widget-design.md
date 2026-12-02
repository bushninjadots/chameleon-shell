# Phone Send from Stash — design

**Date:** 2026-12-02
**Status:** approved (revised after user clarification)

## Intent

Open the Stash Box, right-click any stashed item, and choose to send that payload
(file, image, link or text) to the Android phone. No cloud, no account, no separate
drop surface. The Stash Box remains the one place things are thrown into.

## Chosen approach

Extend the existing Stash Box with a **right-click item menu → SEND TO PHONE**.
A small `PhoneSendService` owns the LocalSend target, queue and process. The Stash
drawer gains one compact target row so the phone is configured once.

Rejected: a separate `SEND` bar chip + drop drawer (duplicates the Stash drop
surface and adds a second place to manage), and extending the drop zone to
auto-send (loses the per-item "send or not" choice).

## Behaviour

**Target**
- Stored as `{ "target": "<LocalSend name or IP>" }` in
  `~/.local/state/chameleon/phone-send.json` (atomic `FileView`).
- The Stash drawer shows `PHONE` + a one-line field + `Set`. Empty target makes
  every send attempt report `Set the phone's LocalSend name first` in warning ink.
- The field accepts the phone's LocalSend display name (preferred) or LAN IP.

**Per-item send**
- Right-click a `StashItem` row → menu with `SEND TO PHONE` and `COPY`.
- `file` items (including dropped images) decode their `file://` URI to a local path.
- `link` and `text` items send their stored string as a LocalSend text message.
- Existing Open/Read, Copy and Remove buttons stay unchanged.

**Send**
- Files: `localgo send --to <target> <path>`
- Text/link: `localgo send --to <target> --stdin` with the text on stdin.
- Through `Quickshell.Process` with an argument array only, wrapped in
  `/usr/bin/timeout 45` so an unreachable phone cannot leave the queue stuck.
- One batch at a time; a second right-click while busy is queued.
- `localgo` is used instead of the official CLI so the same binary can hold the
  receive port for the phone → Stash receiver (the official CLI refuses to send
  while a receiver owns port 53317).

**Feedback**
- Drawer status line: `SENDING <name>…` → `SENT <name>` or `FAILED <name>`.
- Warning ink on failure/missing target, nominal on success.
- Status clears after 3 s on success; failures stay until the next send.

## Files

| File | Change |
|---|---|
| `services/phone/PhoneSendLogic.js` | new pure payload/argv/exit logic |
| `services/PhoneSendService.qml` | new singleton: target config, queue, process, status |
| `modules/stash/StashItem.qml` | add right-click menu (`SEND TO PHONE`, `COPY`) |
| `modules/stash/StashDrawer.qml` | add target row and send status line |
| `tools/phone-send-check.mjs` | new check for item payloads and argv |

No new bar module, no `ModuleCatalog` change, no `shell.qml` change. Ceilings and
`Theme.*` rules apply; no hard-coded hex, no `sh -c`, font sizes only from tokens.

## Setup

`localgo` 0.6.9 is installed user-locally at `~/.local/bin/localgo`, so the service
calls `localgo` from `PATH`. Phone: install **LocalSend** (Play Store / F-Droid),
same Wi-Fi, and set the phone's LocalSend name once in the Stash drawer. The
phone → Stash receiver uses the same binary via `chameleon-inbox.service`.

## Non-goals

- Receiving from phone to PC.
- Continuous sync, cloud relay, device discovery UI.
- Sending a whole folder from the Stash (Stash stores individual files).
- Multiple simultaneous phone targets.

## Success

With the Stash open, right-clicking a photo, a file, a link and a text note each
offers `SEND TO PHONE`; choosing it delivers the payload to the phone and the drawer
shows sent/failed without leaving the Stash.
