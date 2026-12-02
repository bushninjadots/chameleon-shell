# Phone Send from Stash Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a right-click `SEND TO PHONE` action to Stash items, backed by `localsend-cli`, with one phone target configured in the Stash drawer.

**Architecture:** The Stash remains the drop surface and item store. A singleton `PhoneSendService` owns the target config, a one-at-a-time queue and the CLI process. Pure payload/argv logic lives in a `.pragma library` JS file so Node can test it. `StashItem` gains a right-click menu; `StashDrawer` gains a target row and a send status line.

**Tech Stack:** Quickshell QML, `QtQuick.Controls` menu, Quickshell `Process`/`FileView`, LocalSend CLI (`/usr/bin/localsend-cli`), Node check script.

**Spec:** `docs/superpowers/specs/2026-12-02-phone-send-widget-design.md`

## Global Constraints

- Colours only from `Theme.*`; no hard-coded hex.
- No `sh -c` or shell strings; all processes use argument arrays.
- New QML files stay under 350 lines; components under 250.
- Font sizes only from `Theme.sizeXs` … `Theme.sizeXl`; animations through `Theme.animMs()`.
- CLI invoked as `localsend-cli` from `PATH` (user-local `~/.local/bin` or the `localsend` package at `/usr/bin`); timeout wrapper `/usr/bin/timeout` with 45 seconds.
- Target state: `~/.local/state/chameleon/phone-send.json`, `{ "target": string }`.
- Failure/missing target uses `Theme.warning`; success uses `Theme.nominal`.
- Stash item kinds are exactly `file` (value is a `file://` URI) and `link` / `text` (value is a string).

## Review Focus

- A stashed file whose name contains spaces or non-ASCII reaches the phone under the same name.
- A stashed image (stored as `kind: "file"`, `Dropped image.png`) sends as a file, not as text.
- A link or plain-text note sends through `--text` unchanged, including `&`, `?` and `#`.
- An empty target never spawns the CLI and shows the warning in the drawer.
- Right-clicking twice quickly queues both sends; an offline phone exits within 45 s as `FAILED`.

---

### Task 1: Pure item payload and command logic

**Files:**
- Create: `services/phone/PhoneSendLogic.js`
- Test: `tools/phone-send-check.mjs`

**Interfaces:**
- Consumes: nothing.
- Produces:
  - `filePath(uri) -> string` — `file://` URI to decoded local path.
  - `itemPayload(item) -> { kind: "files", paths: string[] } | { kind: "text", text: string }`.
  - `buildCommand(cliPath, target, payload) -> string[]` — full argv including `/usr/bin/timeout`, `45`.
  - `resultForExit(code) -> "ok" | "timeout" | "missing" | "failed"` — `0` → ok, `124` → timeout, `126`/`127` → missing, otherwise failed.

- [ ] **Step 1: Write the failing check**

Create `tools/phone-send-check.mjs` using the `vm` pattern from `tools/wheel-steps-check.mjs` and assert:

```js
ok(L.filePath("file:///tmp/a%20b.png") === "/tmp/a b.png", "file URI decodes")
ok(JSON.stringify(L.itemPayload({ kind: "file", value: "file:///tmp/a%20b.png" }))
   === JSON.stringify({ kind: "files", paths: ["/tmp/a b.png"] }), "file item -> file payload")
ok(JSON.stringify(L.itemPayload({ kind: "link", value: "https://a.b/?x=1&y=2#z" }))
   === JSON.stringify({ kind: "text", text: "https://a.b/?x=1&y=2#z" }), "link item -> text payload")
ok(L.itemPayload({ kind: "text", value: "note" }).kind === "text", "text item -> text payload")
ok(L.buildCommand("/usr/bin/localsend-cli", "Pixel 9", { kind: "files", paths: ["/tmp/a b.png"] }).join("|")
   === "/usr/bin/timeout|45|/usr/bin/localsend-cli|send|--to|Pixel 9|/tmp/a b.png", "files argv")
ok(L.buildCommand("/usr/bin/localsend-cli", "Pixel 9", { kind: "text", text: "a&b" }).join("|")
   === "/usr/bin/timeout|45|/usr/bin/localsend-cli|send|--to|Pixel 9|--text=a&b", "text argv")
ok(L.resultForExit(124) === "timeout" && L.resultForExit(0) === "ok" && L.resultForExit(1) === "failed", "exit mapping")
ok(L.resultForExit(127) === "missing", "missing CLI maps to missing")
```

- [ ] **Step 2: Run it and watch it fail**

Run: `node tools/phone-send-check.mjs`
Expected: FAIL because `services/phone/PhoneSendLogic.js` does not exist.

- [ ] **Step 3: Implement `services/phone/PhoneSendLogic.js`**

Write a `.pragma library`:
- `filePath(uri)` strips `file://`, then `decodeURIComponent`.
- `itemPayload(item)` returns `{ kind: "files", paths: [filePath(item.value)] }` when `item.kind === "file"`, otherwise `{ kind: "text", text: String(item.value ?? "") }`.
- `buildCommand` returns `["/usr/bin/timeout", "45", cliPath, "send", "--to", target]` followed by `payload.paths` or `"--text=" + payload.text`.
- `resultForExit` maps as specified, including `126`/`127` → `"missing"`.

- [ ] **Step 4: Run the check**

Run: `node tools/phone-send-check.mjs`
Expected: `phone-send-check: 8 checks passed`.

- [ ] **Step 5: Commit**

```bash
git add services/phone/PhoneSendLogic.js tools/phone-send-check.mjs
git commit -m "feat(send): add stash item payload logic and check"
```

---

### Task 2: PhoneSendService

**Files:**
- Create: `services/PhoneSendService.qml`

**Interfaces:**
- Consumes: `PhoneSendLogic.*` from Task 1.
- Produces:
  - `property string target`
  - `property bool sending`
  - `property string status`
  - `property bool statusFault`
  - `function sendItem(item)`
  - `function setTarget(value)`

- [ ] **Step 1: Write the service**

`pragma Singleton`, imports `QtQuick`, `Quickshell`, `Quickshell.Io`, `"phone/PhoneSendLogic.js" as Logic`.

State: `target`, `sending`, `status`, `statusFault`, `_queue`, `_current`.

`FileView` at `Quickshell.env("HOME") + "/.local/state/chameleon/phone-send.json"` with `atomicWrites: true`, `printErrors: false`; `onLoaded` parses `target`. `setTarget(value)` trims, assigns, writes `JSON.stringify({ target }) + "\n"`, clears status/fault.

`sendItem(item)`:
- return if `!item`
- if no `target`: `status = qsTr("Set the phone's LocalSend name first")`, `statusFault = true`, return
- push `Logic.itemPayload(item)` onto `_queue`, call `_pump()`

`_pump()`: if `sending` or queue empty, return; shift, set `_current`, `sending = true`, `status = qsTr("SENDING…")`, `statusFault = false`, `worker.command = Logic.buildCommand("localsend-cli", target, payload)`, `worker.running = true`.

`Process` `worker` with a `StdioCollector`; `onExited: code => { const result = Logic.resultForExit(code); const ok = result === "ok"; status = ok ? qsTr("SENT") : result === "timeout" ? qsTr("NO ANSWER") : qsTr("FAILED"); statusFault = !ok; sending = false; _current = null; if (ok) clearStatus.restart(); _pump() }`.

`Timer` `clearStatus` 3000 ms, `onTriggered: if (!sending && !statusFault) status = ""`.

- [ ] **Step 2: Run the logic check and commit**

Run: `node tools/phone-send-check.mjs`
Expected: 8 checks passed.

```bash
git add services/PhoneSendService.qml
git commit -m "feat(send): add phone send service with queue and timeout"
```

---

### Task 3: Stash item right-click menu

**Files:**
- Modify: `modules/stash/StashItem.qml`

**Interfaces:**
- Consumes: `PhoneSendService.sendItem(item)` from Task 2.
- Produces: a right-click menu on each stash row with `SEND TO PHONE` and `COPY`.

- [ ] **Step 1: Add the menu and right-click handler**

Add `import QtQuick.Controls as Controls` and `import qs.services` is already present.

Inside the root `RowLayout`, add:

```qml
TapHandler {
    acceptedButtons: Qt.RightButton
    onTapped: point => { menu.x = point.position.x; menu.y = point.position.y; menu.popup() }
}
Controls.Menu {
    id: menu
    palette.window: Theme.surface
    palette.text: Theme.text
    palette.highlight: Theme.elevated
    palette.highlightedText: Theme.text
    Controls.MenuItem {
        text: qsTr("SEND TO PHONE")
        font.family: Theme.font
        font.pixelSize: Theme.sizeSm
        onTriggered: PhoneSendService.sendItem(root.modelData)
    }
    Controls.MenuItem {
        text: qsTr("COPY")
        font.family: Theme.font
        font.pixelSize: Theme.sizeSm
        onTriggered: StashService.copy(root.modelData)
    }
}
```

Keep the existing Open/Read, Copy and Remove buttons and the DragHandler unchanged.

- [ ] **Step 2: Verify no obvious QML conflicts**

Run: `git diff --check && node tools/phone-send-check.mjs`
Expected: no whitespace errors; 8 checks passed.

- [ ] **Step 3: Commit**

```bash
git add modules/stash/StashItem.qml
git commit -m "feat(stash): right-click menu to send an item to the phone"
```

---

### Task 4: Stash target row and send status

**Files:**
- Modify: `modules/stash/StashDrawer.qml`

**Interfaces:**
- Consumes: `PhoneSendService.target`, `setTarget`, `status`, `statusFault`.
- Produces: the visible phone configuration and feedback in the Stash drawer.

- [ ] **Step 1: Add the target row**

After the `Stash Box` title, add:

```qml
RowLayout {
    Layout.fillWidth: true
    spacing: 6
    BentoLabel {
        text: qsTr("PHONE")
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeXs
    }
    IslandField {
        id: phoneField
        Layout.fillWidth: true
        placeholder: qsTr("LocalSend name or IP")
        text: PhoneSendService.target
        onAccepted: PhoneSendService.setTarget(text)
    }
    IslandButton {
        text: qsTr("Set")
        onActivated: PhoneSendService.setTarget(phoneField.text)
    }
}
```

- [ ] **Step 2: Add the send status line**

Below the existing `StashService.status` label, add:

```qml
BentoLabel {
    visible: PhoneSendService.status.length > 0
    text: PhoneSendService.status
    color: PhoneSendService.statusFault ? Theme.warning : Theme.nominal
    font.pixelSize: Theme.sizeSm
    wrapMode: Text.Wrap
    Layout.fillWidth: true
}
```

- [ ] **Step 3: Verify and commit**

Run: `git diff --check && node tools/phone-send-check.mjs`
Expected: no whitespace errors; 8 checks passed.

```bash
git add modules/stash/StashDrawer.qml
git commit -m "feat(stash): configure phone target and show send status"
```

---

### Task 5: End-to-end check

**Files:**
- Modify: `tools/phone-send-check.mjs` only if a missed case appears.

- [ ] **Step 1: Run all checks**

Run: `node tools/phone-send-check.mjs && git diff --check`
Expected: 8 checks passed; no output from the second command.

- [ ] **Step 2: Manual smoke on a live shell**

With LocalSend installed on the phone and this PC:
1. Open the Stash, set `PHONE` to the phone's LocalSend name.
2. Right-click a stashed image → `SEND TO PHONE`; confirm it arrives as a file.
3. Right-click a stashed link and a text note; confirm both arrive as text.
4. Clear the target field and right-click an item → warning says to set the phone first.
5. Turn off the phone's Wi-Fi and send → `NO ANSWER` appears within 45 s.

- [ ] **Step 3: Commit any fixes**

```bash
git add -A
git commit -m "test(send): cover stash send edge cases"
```
