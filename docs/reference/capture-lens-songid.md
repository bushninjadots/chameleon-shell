# Screenshot, Lens and Song ID — Rebuild Reference

Everything needed to rebuild Chameleon's three capture tools in a fresh Quickshell (Qt 6 QML) project:
**Screenshot** (region / window / screen, plus screen recording), **Lens** (freeze the screen, pick a region, then copy,
annotate, read text/QR locally or search Google Lens) and **Song ID** (the music-note button: names the song playing).
Part 1 explains how it works; Part 2 is the exact source (snapshot 2026-12-04, MIT, ours), ready to copy.

> **A snapshot, not the current code.** Since then the crop goes straight to Google (`lens.google.com/v3/upload`), no longer
> through `uguu.se`, and temporary crops are removed. What each tool sends today: [DATA-FLOWS.md](../DATA-FLOWS.md).

---

## Part 1 — How it works

### 1. The pieces

| Piece | File | Job |
|---|---|---|
| Capture service | `services/CaptureService.qml` | Screenshots, recording, Lens reading (QR + OCR), Song ID; result rows for the launcher; `saved` / `failed` / `song` signals |
| Lens service | `services/LensService.qml` | Freezes the focused output, runs the overlay, crops in physical pixels, dispatches the chosen action |
| Lens overlay | `modules/lens/LensOverlay.qml` | Fullscreen layer drawing the frozen still: drag a region or click a window, then COPY / EDIT / TEXT / GOOGLE LENS |
| Result toast | `modules/CaptureToast.qml` | Bottom-right toast: thumbnail + ANNOTATE · COPY · FOLDER · LENS · GOOGLE LENS; recordings OPEN · FOLDER · COPY PATH; Song ID result; amber errors. 6 s, paused on hover |
| Bar buttons | `modules/bar/ShotModule.qml`, `RecordModule.qml` | SHOT (left = region, right = screen, middle = window); REC (live dot + MM:SS) |
| Launcher actions | `modules/launcher/LauncherSmartActions.qml` (+ `Launcher.qml`, `LauncherLensPreview.qml`) | Alt+1 screenshot, Alt+2 Lens, Alt+3 Song ID (music-note icon); Lens/Song results show as launcher rows |
| Deck cartridge | `modules/deck/DeckCaptureCap.qml` | Last-capture thumbnail + [SHOT] [REC] [LENS] |
| Demand helper | `components/UsersDemand.qml` | Holds `CaptureService.users` while a consumer is visible |
| Scripts | `tools/capture-probe.sh`, `screenshot.sh`, `record.sh`, `lens-capture.sh`, `lens.sh`, `edit-capture.sh`, `song-id.sh` | All real work; QML only passes argument arrays (never `sh -c`) |

```
SHOT button / Alt+1 / Super+S ─► CaptureService.shot(mode, delay) ─► screenshot.sh ─► file path ─► saved("shot") ─► CaptureToast
REC button / Super+R          ─► CaptureService.recordToggle()   ─► record.sh start|stop ─► recording / saved("rec")
LENS (deck, launcher Alt+2)   ─► LensService.openLens() ─► lens-capture.sh (grim the output) ─► LensOverlay (still + drag)
                                   └─ commit(region, action) ─► lens.sh copy | edit | search ;  "text" ─► lens.sh crop ─► CaptureService.lens(file)
                                                                                                      └─ lens.sh file ─► {qr, ocr, warn} ─► launcher rows
Song ID (Alt+3, music note)   ─► CaptureService.songId() ─► song-id.sh (pw-record 8 s ─► songrec) ─► {title, artist} ─► row + song() ─► toast
```

### 2. Entry points (Chameleon wiring)
- **Hyprland binds** (`~/.config/hypr/hyprland.lua`):
  - `Super+S` → `qs ipc … call chameleon capture region`
  - `Super+R` → `record screen` (press again to stop)
  - `Super+Shift+R` → `record region`
- **IPC** (`shell.qml`):
  - `capture(mode)` → `CaptureToast.capture` → `CaptureService.shot(mode, 0)`
  - `record(mode)`
  - `lens()` → `LensService.openLens()` (a second call closes it)
  - `songid()` → opens the launcher, then `CaptureService.songId()`
- **Bar:**
  - SHOT: left click = region, right = screen, middle = window, Enter/Space = region; 120 ms delay
  - REC: toggles recording
- **Launcher:**
  - Alt+1 closes the launcher, then shoots after 150 ms so it's not in the picture
  - Alt+2 opens Lens
  - Alt+3 runs Song ID, with the results as rows
  - Picking the GOOGLE row runs `webLens(lastShot)`
- **Deck:** [SHOT] [REC] [LENS]. Each closes the deck first.
- **Toast:** LENS reads the screenshot locally into the launcher; GOOGLE LENS uploads it and opens the results.

### 3. Screenshot (`screenshot.sh [region|window|screen]`)
- **Region:**
  - `slurp` styled in the theme colours, then `grim -g`.
  - `slurp` waits for stdin EOF before showing its overlay, so it always gets `</dev/null`. In QML, `stdinEnabled: false`.
- **Window:** `hyprctl activewindow -j` → `at`/`size` → `grim -g`.
- **Screen:** the focused monitor via `grim -o`.
- **Output:**
  - saves to `$CHAMELEON_SCREENSHOT_DIR` (default `~/Pictures/Screenshots/screenshot-YYYY-MM-DD_HH-MM-SS.png`);
  - copies the PNG to the clipboard (`wl-copy --type image/png`);
  - prints the path.
- **Exit codes:** 1 = selection cancelled, so stay quiet; anything else non-zero is a `failed` message.
- **Delay:** `shot(mode, delayMs)` waits so the caller's own window (launcher, deck) unmaps before the grab.
- **Annotate:** `edit-capture.sh SRC DST` opens satty, which copies on save. Without satty it sends a notification instead.

### 4. Screen recording (`record.sh start [screen|region] | stop | status`)
- **How it records:** `gpu-screen-recorder` at 60 fps with the default output audio. Region mode uses `slurp -f '%wx%h+%x+%y'`.
- **Where it saves:** `$CHAMELEON_RECORD_DIR` (default `~/Videos/Recordings/rec-….mp4`).
- **State file:** `$XDG_RUNTIME_DIR/chameleon-record` holds the start epoch, file, PID and the process start time.
  - The script is `flock`-guarded.
  - "Alive" means the PID exists **and** its start time matches, so a reused PID can't fool it.
- **Survives a shell restart:** the service runs `status` after probing and picks up a recording still running.
- **Stop:** SIGINT, then waits up to 5 s.
- **Exit codes:**
  - 1 = nothing to stop / region cancelled
  - 2 = failed
  - 3 = recorder missing
  - 4 = didn't stop
- **The REC timer:** ticks once a second **only while recording and something showing it holds `users`**.

### 5. Lens
1. `LensService.openLens()`:
   - picks the focused monitor and remembers its name, scale and origin;
   - runs `lens-capture.sh <output>` (grim of the whole output to a temp PNG).
2. **Frozen screen:** when the path arrives (on stdout close, because the exit signal can come before the collector), the overlay shows that still in a fullscreen `WlrLayer.Overlay` window.
   - The shell owns the selection (no slurp), so the overlay can never end up inside the shot.
   - It holds `Hypr.windowUsers` while open, for window hit-testing.
3. **Selecting:**
   - Drag a region, or click (under 8 px of movement) to take the window under the pointer.
   - The other four bands dim at 60 %.
   - The size readout shows in the corner of the selection.
   - The action strip sits under the selection, or above it if there's no room.
4. **Actions:**
   - keys: C copy · E edit · T text · Enter/G Google Lens · Esc cancel
   - `commit()` converts logical overlay pixels to **physical** pixels (× monitor scale) and closes the overlay.
     - `copy`: crop straight to the clipboard.
     - `edit`: crop into satty.
     - `search`: crop, upload, open Google Lens.
     - `text`: `lens.sh crop` → `CaptureService.lens(cropFile)`.
5. **Local reading:** `lens.sh file PATH`:
   - `zbarimg --raw` reads QR codes (5 s timeout);
   - `tesseract` reads English text (15 s timeout), only if `tesseract --list-langs` has `eng`, otherwise it adds a warning;
   - the output is JSON `{file, qr[], ocr[≤40 lines], warn}`.
   - The service turns it into launcher rows: QR, OCR, WARN, or "NO TEXT OR CODE FOUND", plus a GOOGLE row.
   - `LauncherLensPreview` shows the crop next to them.
6. **Privacy:**
   - Google Lens needs a public URL, so only `search` and `google` upload the crop, to `uguu.se` (temporary hosting).
   - Then they open `lens.google.com/uploadbyurl?url=…`.
   - Everything else stays on the machine.
   - `web` copies the image and opens lens.google.com for you to paste.

### 6. Song ID — the music-note button (`song-id.sh`)
1. Records 8 s of **system output** with `pw-record -P '{ stream.capture.sink = true }'` (the default sink's monitor), to a temp WAV that's removed on exit.
2. `songrec audio-file-to-recognized-song` sends Shazam an audio **fingerprint**, not the audio (20 s timeout).
3. Python pulls `track.title` and `track.subtitle` → `{"title","artist"}`.
4. **Exit codes:** 3 = songrec missing (row: `[!] SONGREC NOT INSTALLED — sudo pacman -S songrec`); 4 = no match.

While it runs:
- `listening` is true; the launcher button gets a signal border, and the clock island shows "LISTENING" (`IslandActivity.js`).
- The result row is `SONG`.
- If the launcher is closed, the toast shows the title and artist with a COPY button.

### 7. Cheap by design
- **No polling anywhere.** Every process runs once per action.
- **Probing:** `capture-probe.sh` runs when `users` goes 0→1, so a tool installed while the shell runs is picked up the next time a consumer appears. It reports `{recorder, songrec, ocr, qr, editor}`.
- **Missing tools:** an amber dot (launcher) or `[!] REC` (deck), and an explanation when pressed. Nothing silently does nothing.
- **Temp files:** the frozen still and crops go to `mktemp` in `/tmp`; the Song ID WAV is trapped and removed.

### 8. Gotchas (learned the hard way)
- `slurp` needs stdin closed: `</dev/null` in scripts, `stdinEnabled: false` on the QML `Process`.
- Read results in `StdioCollector.onStreamFinished`, not only `onExited`: the exit can arrive before the text.
- Close your own launcher or deck before grabbing (the delay argument), or it ends up in the picture.
- The overlay is in logical pixels and the PNG is physical: multiply by the monitor scale before cropping.
- Recording: start `gpu-screen-recorder` with `env --default-signal=INT setsid … &`, or it ignores the SIGINT that stops it. Background jobs in Bash inherit SIGINT as ignored.
- `LensOverlay` dims with a literal `#99000000`. When porting, make it a theme token (Chameleon allows hex only in Theme).

### 9. Dependencies (Arch package names)
- **Required:** `grim`, `slurp`, `wl-clipboard`, `jq`, `imagemagick` (crop), `python3`, `curl`.
- **Optional:**
  - `satty`: annotate / edit
  - `gpu-screen-recorder`: recording
  - `zbar`: QR
  - `tesseract` + `tesseract-data-eng`: OCR
  - `songrec` + `pipewire` (`pw-record`): Song ID
- Hyprland for `hyprctl` (window and monitor lookup). Other compositors: replace those two queries.

### 10. Porting checklist
1. Copy the `tools/*.sh` scripts and `chmod +x` them. Point `toolDir` at them.
2. Copy `CaptureService.qml` and `LensService.qml` as singletons, plus `UsersDemand.qml`.
   - `LensService` uses `Hypr.windowUsers` / `Hypr.refreshWindows()` / `Hypr.clients`. Swap in your own window list, or drop click-a-window.
3. Add `LensOverlay.qml` and `CaptureToast.qml` once in your shell root. They're `Scope`s with their own windows.
4. Theme names used:
   - `Theme.signal` (selection), `Theme.nominal` (saved), `Theme.warning` (errors);
   - `Theme.base`, `surface`, `elevated`, `hairline`, `text`, `textSecondary`, `muted`;
   - `Theme.font`, `fontFeatures`, `sizeXs/Sm/Md`.
5. Make sure some consumer holds `CaptureService.users` (bar module, launcher, deck), or the probe never runs and the REC timer never ticks.
6. Add IPC handlers and compositor binds, e.g. `capture region`, `record screen`, `lens`, `songid`.

---

## Part 2 — Source (snapshot 2026-12-04)

### services/CaptureService.qml
```qml
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// CaptureService — screenshots, screen recording, Lens (local OCR + QR) and Song ID, shared by the capture
// toast, the SHOT / REC bar modules, the deck's CAPTURE cartridge and the launcher's Alt+1/2/3 actions.
// Tools: screenshot.sh, record.sh (gpu-screen-recorder), lens.sh (tesseract + zbarimg), song-id.sh (songrec).
// Which tools exist is probed each time a consumer appears after none (users 0 → 1), so a tool installed
// while the shell runs is picked up the next time the deck, launcher or a bar module shows it; the REC timer ticks only
// while recording and shown. Nothing uploads: Web Lens copies the image and opens the page, you paste it.
Singleton {
    id: root

    readonly property string toolDir: Quickshell.shellDir + "/tools"
    property int users: 0
    property bool probed: false
    property bool hasRecorder: false
    property bool hasSongrec: false
    property bool hasLens: true
    property bool hasOcr: true
    property bool recording: false
    property double recStart: 0              // epoch seconds
    property string recFile: ""
    property int elapsed: 0                  // seconds, while recording and shown
    property bool listening: false           // Song ID in progress
    property bool reading: false             // Lens in progress
    property var rows: []                    // launcher result rows: [{ kind: "QR"|"OCR"|"SONG"|"WEB"|"INFO"|"WARN", text }]
    property string lastShot: ""

    signal saved(string kind, string path)   // kind: shot | rec
    signal failed(string message)
    signal song(string title, string artist)

    property int _lastUsers: 0
    onUsersChanged: { if (users > 0 && _lastUsers === 0) probe(); _lastUsers = users }
    function probe() { if (!probeProc.running) probeProc.running = true }
    Process {
        id: probeProc
        command: [root.toolDir + "/capture-probe.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text)
                    root.hasRecorder = j.recorder === true
                    root.hasSongrec = j.songrec === true
                    root.hasLens = j.qr === true          // QR works alone; missing OCR data shows as a [!] row
                    root.hasOcr = j.ocr === true
                } catch (e) {}
                root.probed = true
                if (root.hasRecorder) statusProc.running = true
            }
        }
    }

    // ── screenshot ───────────────────────────────────────────────────────────────────────────────
    // delayMs lets a caller's own window unmap first (the launcher), so it is not in the picture
    function shot(mode, delayMs) {
        if (shotProc.running) return
        shotProc.command = [toolDir + "/screenshot.sh", mode || "region"]
        if (delayMs > 0) { shotDelay.interval = delayMs; shotDelay.restart() } else shotProc.running = true
    }
    Timer { id: shotDelay; onTriggered: shotProc.running = true }
    Process {
        id: shotProc
        // the child tools (slurp) need /dev/null on stdin, not a pipe that never closes
        stdinEnabled: false
        property string out: ""
        property string err: ""
        stdout: StdioCollector { onStreamFinished: shotProc.out = text.trim() }
        stderr: StdioCollector { onStreamFinished: shotProc.err = text.trim() }
        onExited: code => {
            // exit 1 = selection cancelled: stay quiet
            if (code === 0 && shotProc.out) { root.lastShot = shotProc.out; root.saved("shot", shotProc.out) }
            else if (code !== 1) root.failed(shotProc.err || "CAPTURE FAILED")
            shotProc.out = ""; shotProc.err = ""
        }
    }

    // ── recording ────────────────────────────────────────────────────────────────────────────────
    function recordToggle(mode) {
        if (!probed) probe()
        if (!hasRecorder && probed) { failed("NO RECORDER — install gpu-screen-recorder"); return }
        if (recProc.running) return
        recProc.command = [toolDir + "/record.sh", recording ? "stop" : "start", mode || "screen"]
        recProc.wasRecording = recording
        recProc.running = true
    }
    Process {
        id: recProc
        stdinEnabled: false
        property bool wasRecording: false
        property string out: ""
        stdout: StdioCollector { onStreamFinished: recProc.out = text.trim() }
        onExited: code => {
            if (code === 4) root.failed("RECORDER DID NOT STOP")
            else if (recProc.wasRecording) {
                root.recording = false; root.elapsed = 0
                if (code === 0 && recProc.out) root.saved("rec", recProc.out)
                else root.failed("RECORDING WAS NOT SAVED")
            } else if (code === 0 && recProc.out) {
                root.recording = true; root.recStart = Date.now() / 1000; root.recFile = recProc.out; root.elapsed = 0
            } else if (code === 3) root.failed("NO RECORDER — install gpu-screen-recorder")
            else if (code !== 1) root.failed("RECORDER FAILED TO START")
            recProc.out = ""
        }
    }
    // a recording that outlived a shell restart is picked up again
    Process {
        id: statusProc
        command: [root.toolDir + "/record.sh", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim().split(" ")
                if (p[0] === "rec") { root.recording = true; root.recStart = Number(p[1]) || Date.now() / 1000; root.recFile = p.slice(2).join(" ") }
            }
        }
    }
    Timer {
        interval: 1000; repeat: true; triggeredOnStart: true
        running: root.recording && root.users > 0
        onTriggered: root.elapsed = Math.max(0, Math.round(Date.now() / 1000 - root.recStart))
    }
    function clock(sec) {
        const m = Math.floor(sec / 60), s = sec % 60
        return String(m).padStart(2, "0") + ":" + String(s).padStart(2, "0")
    }

    // ── Lens: read an existing still (the overlay crops first), QR + OCR into the launcher ───────
    property string lensFile: ""            // the capture the launcher previews
    signal lensCaptured(string path)        // the still exists: the launcher opens now, results follow
    function lens(path) {
        if (!path || lensProc.running) return
        if (!probed) probe()
        readLens(path)
    }
    function readLens(path) {
        lensFile = path
        lastShot = path
        rows = [{ kind: "INFO", text: "READING THE CAPTURE…" }]
        reading = true
        lensProc.command = [toolDir + "/lens.sh", "file", path]
        lensProc.running = true
        lensCaptured(path)
    }
    Process {
        id: lensProc
        stdinEnabled: false
        property string out: ""
        property string err: ""
        stdout: StdioCollector { onStreamFinished: lensProc.out = text }
        stderr: StdioCollector { onStreamFinished: lensProc.err = text.trim() }
        onExited: code => {
            root.reading = false
            let j = null
            try { j = JSON.parse(lensProc.out) } catch (e) {}
            if (code === 1) root.rows = []
            else if (!j) root.rows = [{ kind: "WARN", text: lensProc.err || "LENS FAILED" }]
            else {
                const r = (j.qr || []).map(t => ({ kind: "QR", text: t })).concat((j.ocr || []).map(t => ({ kind: "OCR", text: t })))
                    .concat(j.warn ? [{ kind: "WARN", text: "[!] " + j.warn }] : [])
                root.rows = (r.length ? r : [{ kind: "INFO", text: "NO TEXT OR CODE FOUND" }])
                    .concat([{ kind: "GOOGLE", text: "GOOGLE LENS: uploads the crop, opens the results" }])
                root.lastShot = j.file || root.lastShot
                if (j.file) root.lensFile = j.file
            }
            lensProc.out = ""; lensProc.err = ""
        }
    }
    function webLens(path) { if (path) Quickshell.execDetached([toolDir + "/lens.sh", "google", path]) }

    // ── Song ID ──────────────────────────────────────────────────────────────────────────────────
    function songId() {
        if (songProc.running) return
        if (probed && !hasSongrec) { rows = [{ kind: "WARN", text: "[!] SONGREC NOT INSTALLED — sudo pacman -S songrec" }]; return }
        lensFile = ""                                  // no stale Lens still behind the Song ID rows
        listening = true
        rows = [{ kind: "INFO", text: "LISTENING 8 S…" }]
        songProc.running = true
    }
    Process {
        id: songProc
        command: [root.toolDir + "/song-id.sh"]
        property string out: ""
        stdout: StdioCollector { onStreamFinished: songProc.out = text }
        onExited: code => {
            root.listening = false
            let j = null
            try { j = JSON.parse(songProc.out) } catch (e) {}
            if (j) {
                root.rows = [{ kind: "SONG", text: j.title + (j.artist ? " — " + j.artist : "") }]
                root.song(j.title, j.artist || "")
            } else root.rows = [{ kind: code === 3 ? "WARN" : "INFO", text: code === 3 ? "[!] SONGREC NOT INSTALLED — sudo pacman -S songrec" : "NO MATCH" }]
            songProc.out = ""
        }
    }

    function clearRows() { if (!reading && !listening) { rows = []; lensFile = "" } }
}
```

### services/LensService.qml
```qml
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// LensService — the still and the actions behind the Lens overlay (modules/lens). The shell owns the region
// selection instead of slurp: freeze the focused output, draw it in a fullscreen layer, select on it, then
// copy / edit / read locally / search with Google Lens. `search` uploads the crop to uguu.se because Lens needs
// a public URL; every other action stays on this machine.
Singleton {
    id: root
    readonly property string toolDir: Quickshell.shellDir + "/tools"

    property bool open: false                  // the overlay is up
    property string shotFile: ""               // the frozen output PNG the overlay draws
    property string output: ""                 // screen.name the still belongs to
    property real scale: 1                     // logical → physical pixels
    property int originX: 0                    // monitor origin, for window hit-testing
    property int originY: 0
    property bool holdingWindows: false        // Hypr.clients is kept fresh while the overlay is up

    signal failed(string message)

    function openLens() {
        if (open) { close(); return }          // a second trigger closes it
        if (captureProc.running) return
        const m = Hyprland.focusedMonitor
        const s = Quickshell.screens.find(x => m && x.name === m.name) || Quickshell.screens[0]
        if (!s) return
        output = s.name
        scale = (m && m.scale > 0) ? m.scale : (s.devicePixelRatio > 0 ? s.devicePixelRatio : 1)
        originX = m ? Number(m.x) || 0 : 0
        originY = m ? Number(m.y) || 0 : 0
        captureProc.command = [toolDir + "/lens-capture.sh", s.name]
        captureProc.running = true
    }

    Process {
        id: captureProc
        stdinEnabled: false
        property bool got: false
        // act when stdout closes: the exit signal can arrive before the collector delivers the path
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim()
                if (!f) return
                captureProc.got = true
                root.shotFile = f
                root.open = true
                if (!root.holdingWindows) { Hypr.windowUsers++; root.holdingWindows = true }
                Hypr.refreshWindows()
            }
        }
        onExited: code => {
            if (!captureProc.got && code !== 0) root.failed("LENS CAPTURE FAILED")
            captureProc.got = false
        }
    }

    function close() {
        open = false
        if (holdingWindows) { Hypr.windowUsers = Math.max(0, Hypr.windowUsers - 1); holdingWindows = false }
    }

    // x/y/w/h are overlay (logical) pixels; the crop file uses physical pixels
    function commit(x, y, w, h, action) {
        if (!shotFile) return
        const px = Math.round(x * scale), py = Math.round(y * scale)
        const pw = Math.max(1, Math.round(w * scale)), ph = Math.max(1, Math.round(h * scale))
        close()
        if (action === "text") {
            textProc.command = [toolDir + "/lens.sh", "crop", shotFile, String(px), String(py), String(pw), String(ph)]
            textProc.running = true
            return
        }
        actionProc.command = [toolDir + "/lens.sh", action, shotFile, String(px), String(py), String(pw), String(ph)]
        actionProc.running = true
    }

    Process {
        id: textProc
        stdinEnabled: false
        property bool got: false
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim()
                if (!f) return
                textProc.got = true
                CaptureService.lens(f)         // local QR + OCR, with the still in the launcher
            }
        }
        onExited: code => {
            if (!textProc.got) root.failed("LENS CROP FAILED")
            textProc.got = false
        }
    }

    Process {
        id: actionProc
        stdinEnabled: false
        property string err: ""
        stderr: StdioCollector { onStreamFinished: actionProc.err = text.trim() }
        onExited: code => {
            if (code === 4) root.failed("GOOGLE LENS UPLOAD FAILED")
            else if (code === 2) root.failed("LENS CROP FAILED")
            actionProc.err = ""
        }
    }
}
```

### modules/lens/LensOverlay.qml
```qml
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// LensOverlay — the selection surface behind LensService (end-4-style, but drawn in Chameleon tokens).
// The focused output is frozen to a PNG first, then this fullscreen layer draws that still and takes the drag,
// so there is no helper process to go invisible. On release the action strip picks what happens to the crop.
Scope {
    id: root

    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            visible: LensService.open && LensService.output === modelData.name
            anchors { top: true; bottom: true; left: true; right: true }
            color: "black"
            exclusiveZone: -1
            WlrLayershell.namespace: "chameleon-lens"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

            // ── state ───────────────────────────────────────────────────────────────────────────────
            property bool dragging: false
            property bool chosen: false
            property real startX: 0
            property real startY: 0
            property real curX: 0
            property real curY: 0
            property real mouseX: 0
            property real mouseY: 0

            readonly property real selX: Math.min(startX, curX)
            readonly property real selY: Math.min(startY, curY)
            readonly property real selW: Math.abs(curX - startX)
            readonly property real selH: Math.abs(curY - startY)
            readonly property bool hasRegion: chosen && selW >= 4 && selH >= 4

            readonly property var hitClient: {
                if (win.dragging || win.chosen) return null
                const ax = win.mouseX + LensService.originX, ay = win.mouseY + LensService.originY
                const ws = Hypr.activeWorkspace ? Hypr.activeWorkspace.id : -1
                return (Hypr.clients || []).find(c => {
                    if (!c || !c.at || !c.size) return false
                    const wid = c.workspace ? c.workspace.id : -1
                    return wid === ws && ax >= c.at[0] && ax <= c.at[0] + c.size[0] && ay >= c.at[1] && ay <= c.at[1] + c.size[1]
                }) || null
            }

            function pickWindow() {
                const c = win.hitClient
                if (!c) return false
                const x = c.at[0] - LensService.originX, y = c.at[1] - LensService.originY
                win.startX = x; win.startY = y
                win.curX = x + c.size[0]; win.curY = y + c.size[1]
                win.chosen = true
                return true
            }

            function act(action) {
                if (!win.hasRegion) return
                LensService.commit(win.selX, win.selY, win.selW, win.selH, action)
            }

            onVisibleChanged: if (visible) { canvas.forceActiveFocus(); dragging = false; chosen = false }

            // ── frozen output ───────────────────────────────────────────────────────────────────────
            Image {
                anchors.fill: parent
                source: LensService.shotFile ? "file://" + LensService.shotFile : ""
                fillMode: Image.Stretch
                sourceSize: Qt.size(width, height)
                asynchronous: false
                cache: false
            }

            // Dim everything except the region being picked (four bands, no shader needed)
            Rectangle { x: 0; y: 0; width: win.width; height: win.dragging || win.chosen ? win.selY : win.height; color: "#99000000" }
            Rectangle { x: 0; y: win.dragging || win.chosen ? win.selY + win.selH : 0
                        width: win.width; height: win.height - y; color: "#99000000" }
            Rectangle { visible: win.dragging || win.chosen; x: 0; y: win.selY
                        width: win.selX; height: win.selH; color: "#99000000" }
            Rectangle { visible: win.dragging || win.chosen; x: win.selX + win.selW; y: win.selY
                        width: win.width - x; height: win.selH; color: "#99000000" }

            // Window under the pointer (click it to select the whole window)
            Rectangle {
                visible: win.hitClient !== null
                x: win.hitClient ? win.hitClient.at[0] - LensService.originX : 0
                y: win.hitClient ? win.hitClient.at[1] - LensService.originY : 0
                width: win.hitClient ? win.hitClient.size[0] : 0
                height: win.hitClient ? win.hitClient.size[1] : 0
                color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.08)
                border.width: 1
                border.color: Theme.signal
            }

            // Region border
            Item {
                x: win.selX; y: win.selY
                width: win.selW; height: win.selH
                visible: (win.dragging || win.chosen) && win.selW >= 4 && win.selH >= 4
                Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: Theme.signal }
                Text {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 6
                    text: Math.round(win.selW) + " × " + Math.round(win.selH)
                    color: Theme.text
                    font.family: Theme.font
                    font.features: Theme.fontFeatures
                    font.pixelSize: Theme.sizeXs
                    font.weight: Font.Bold
                }
            }

            // Hint / tag while nothing is picked yet
            Text {
                visible: !win.chosen
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.margins: 14
                text: "LENS // DRAG A REGION OR CLICK A WINDOW   ·   ESC CANCEL"
                color: Theme.text
                font.family: Theme.font
                font.features: Theme.fontFeatures
                font.pixelSize: Theme.sizeXs
                font.weight: Font.Bold
                font.letterSpacing: 0.6
            }

            // ── action strip ────────────────────────────────────────────────────────────────────────
            Rectangle {
                id: strip
                visible: win.hasRegion
                x: Math.max(8, Math.min(win.selX + win.selW - width, win.width - width - 8))
                y: (win.selY + win.selH + 8 + height <= win.height) ? win.selY + win.selH + 8 : Math.max(8, win.selY - height - 8)
                width: acts.implicitWidth + 12
                height: 26
                color: Theme.base
                border.width: 1
                border.color: Theme.hairline
                z: 20

                Row {
                    id: acts
                    anchors.centerIn: parent
                    spacing: 4

                    component Act: Rectangle {
                        id: act
                        property string text: ""
                        property string key: ""
                        property bool primary: false
                        signal hit()
                        width: label.implicitWidth + 12; height: 18
                        color: hitArea.containsMouse || primary ? Theme.signal : "transparent"
                        border.width: 1
                        border.color: hitArea.containsMouse ? Theme.signal : Theme.hairline
                        Text {
                            id: label
                            anchors.centerIn: parent
                            text: act.text + (act.key ? "  " + act.key : "")
                            color: hitArea.containsMouse || act.primary ? Theme.base : Theme.textSecondary
                            font.family: Theme.font
                            font.features: Theme.fontFeatures
                            font.pixelSize: Theme.sizeXs
                            font.weight: Font.Bold
                            font.letterSpacing: 0.4
                        }
                        MouseArea {
                            id: hitArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            Accessible.role: Accessible.Button
                            Accessible.name: act.text
                            onClicked: act.hit()
                        }
                    }

                    Act { text: "COPY"; key: "C"; onHit: win.act("copy") }
                    Act { text: "EDIT"; key: "E"; onHit: win.act("edit") }
                    Act { text: "TEXT"; key: "T"; onHit: win.act("text") }
                    Act { text: "GOOGLE LENS"; key: "↵"; primary: true; onHit: win.act("search") }
                }
            }

            // ── pointer ─────────────────────────────────────────────────────────────────────────────
            Item {
                id: canvas
                anchors.fill: parent
                focus: true

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) { LensService.close(); event.accepted = true; return }
                    if (!win.hasRegion) return
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { win.act("search"); event.accepted = true }
                    else if (event.key === Qt.Key_C) { win.act("copy"); event.accepted = true }
                    else if (event.key === Qt.Key_E) { win.act("edit"); event.accepted = true }
                    else if (event.key === Qt.Key_T) { win.act("text"); event.accepted = true }
                    else if (event.key === Qt.Key_G) { win.act("search"); event.accepted = true }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.CrossCursor
                    acceptedButtons: Qt.LeftButton

                    onPressed: mouse => {
                        win.chosen = false
                        win.dragging = true
                        win.startX = mouse.x; win.startY = mouse.y
                        win.curX = mouse.x; win.curY = mouse.y
                    }
                    onPositionChanged: mouse => {
                        win.mouseX = mouse.x; win.mouseY = mouse.y
                        if (!win.dragging) return
                        win.curX = mouse.x; win.curY = mouse.y
                    }
                    onReleased: mouse => {
                        win.dragging = false
                        if (win.selW < 8 || win.selH < 8) { if (!win.pickWindow()) win.chosen = false }
                        else win.chosen = true
                    }
                }
            }
        }
    }
}
```

### modules/CaptureToast.qml
```qml
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// CaptureToast — bottom-right result toast for CaptureService: screenshots (thumbnail, W×H, ANNOTATE · COPY ·
// FOLDER · LENS · GOOGLE LENS), finished recordings (OPEN · FOLDER · COPY PATH), Song ID results when the launcher
// is closed, and amber errors (no recorder, capture failed, lens upload failed). 6 s, paused while hovered.
// shell.qml IPC keeps `capture(mode)`, which forwards to CaptureService.shot(mode).
Scope {
    id: root

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    readonly property bool cockpit: (ShellState.bar("top").shape || "") === "notch"

    property bool toastVisible: false
    readonly property alias toastWindow: win     // QA hook: the pet corner harness reads its margins
    property string kind: "shot"             // shot | rec | song | error
    property string filePath: ""
    property string title: ""
    property string detail: ""
    property int durationMs: 6000
    property real remainingMs: durationMs

    function capture(mode) { CaptureService.shot(mode || "region", 0) }
    function show(k, path, t, d, ms) {
        kind = k; filePath = path || ""; title = t; detail = d || ""
        durationMs = ms || 6000; remainingMs = durationMs; toastVisible = true
    }
    function dismiss() { toastVisible = false }
    function folderOf(p) { return p.replace(/\/[^\/]*$/, "") }

    Connections {
        target: CaptureService
        function onSaved(k, path) { root.show(k, path, k === "rec" ? qsTr("RECORDING SAVED") : qsTr("COPIED TO CLIPBOARD")) }
        function onFailed(message) { root.show("error", "", message, "", 4500) }
        function onSong(title, artist) { if (!Ui.launcherOpen) root.show("song", "", title, artist) }
    }
    Connections {
        target: LensService
        function onFailed(message) { root.show("error", "", message, "", 4500) }
    }

    component Label: Text {
        color: Theme.text
        font.family: Theme.font; font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeSm; font.weight: Font.Bold; font.letterSpacing: 0.4
    }
    component Act: Rectangle {
        id: act
        property string text: ""
        signal hit()
        width: actT.implicitWidth + 10; height: 18
        color: actM.containsMouse ? Theme.signal : Theme.base
        border.width: 1; border.color: actM.containsMouse ? Theme.signal : Theme.hairline
        Label { id: actT; anchors.centerIn: parent; text: act.text; color: actM.containsMouse ? Theme.base : Theme.text; font.pixelSize: Theme.sizeXs }
        MouseArea { id: actM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: act.text; onClicked: act.hit() }
    }

    PanelWindow {
        id: win
        objectName: "captureWin"
        visible: root.toastVisible
        screen: root.screenNow
        anchors { bottom: true; right: true }
        margins { bottom: ShellState.bottomBarReservedHeight + 18 + Ui.petLift(root.screenNow); right: 16 }   // clears the desk pet
        implicitWidth: 360
        implicitHeight: Math.max(60, Math.round(frame.implicitHeight))
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "chameleon-capture"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Timer {
            interval: 100; repeat: true
            running: win.visible && !hov.hovered
            onTriggered: { root.remainingMs -= 100; if (root.remainingMs <= 0) root.dismiss() }
        }

        HudFrame {
            id: frame
            width: win.implicitWidth
            tagText: root.kind === "error" ? "CAPTURE // ERROR" : root.kind === "rec" ? "CAPTURE // REC" : root.kind === "song" ? "SONG // ID" : "CAPTURE // SAVED"
            frameStyle: root.cockpit || root.kind === "error" ? "cockpit" : "hairline"
            isAlert: root.kind === "error"

            Item {
                width: frame.width - frame.padding * 2
                height: col.implicitHeight
                HoverHandler { id: hov }

                ColumnLayout {
                    id: col
                    width: parent.width
                    spacing: 6
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Rectangle {
                            visible: root.kind === "shot" && root.filePath.length > 0
                            implicitWidth: 108; implicitHeight: 68
                            color: Theme.base; border.width: 1; border.color: Theme.hairline
                            Image {
                                id: thumb
                                anchors.fill: parent; anchors.margins: 2
                                source: root.kind === "shot" && root.filePath ? "file://" + root.filePath : ""
                                sourceSize: Qt.size(216, 136)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true; cache: false
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Open image")
                                          onClicked: { Quickshell.execDetached(["xdg-open", root.filePath]); root.dismiss() } }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3
                            RowLayout {
                                Layout.fillWidth: true
                                Label {
                                    Layout.fillWidth: true; elide: Text.ElideRight
                                    text: root.kind === "error" ? "[!] " + root.title : root.title
                                    color: root.kind === "error" ? Theme.warning : root.kind === "song" ? Theme.text : Theme.nominal
                                    font.pixelSize: root.kind === "song" ? Theme.sizeMd : Theme.sizeSm
                                }
                                Label {
                                    text: "✕"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs
                                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Dismiss"); onClicked: root.dismiss() }
                                }
                            }
                            Label {
                                visible: text.length > 0
                                Layout.fillWidth: true; elide: Text.ElideMiddle
                                text: root.kind === "song" ? root.detail : root.filePath.replace(/^.*\//, "")
                                color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium
                            }
                            Item { Layout.fillHeight: true }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 4
                                visible: root.kind !== "error"
                                Act { visible: root.kind === "shot"; text: "ANNOTATE"
                                      onHit: { Quickshell.execDetached([Quickshell.shellDir + "/tools/edit-capture.sh", root.filePath, root.filePath.replace(/\.png$/, "-edit.png")]); root.dismiss() } }
                                Act { visible: root.kind === "rec"; text: "OPEN"; onHit: { Quickshell.execDetached(["xdg-open", root.filePath]); root.dismiss() } }
                                Act { visible: root.kind !== "song"; text: root.kind === "shot" ? "COPY" : "COPY PATH"
                                      onHit: { Quickshell.execDetached(["wl-copy", "--", root.filePath]); root.title = qsTr("PATH COPIED"); root.remainingMs = root.durationMs } }
                                Act { visible: root.kind === "song"; text: "COPY"
                                      onHit: { Quickshell.execDetached(["wl-copy", "--", root.title + (root.detail ? " — " + root.detail : "")]); root.dismiss() } }
                                Act { visible: root.kind !== "song"; text: "FOLDER"; onHit: { Quickshell.execDetached(["xdg-open", root.folderOf(root.filePath)]); root.dismiss() } }
                                Act { visible: root.kind === "shot" && CaptureService.hasLens; text: "LENS"
                                      onHit: { root.dismiss(); Ui.launcherLensPending = true; CaptureService.lens(root.filePath) } }
                                Act { visible: root.kind === "shot"; text: "GOOGLE LENS"
                                      onHit: { CaptureService.webLens(root.filePath); root.dismiss() } }
                            }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 1
                        color: Theme.elevated
                        Rectangle {
                            width: Math.max(0, Math.round(parent.width * (root.remainingMs / root.durationMs)))
                            height: 1
                            color: root.kind === "error" ? Theme.warning : Theme.signal
                        }
                    }
                }
            }
        }
    }
}
```

### modules/bar/ShotModule.qml
```qml
import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// ShotModule — screenshot trigger inside BarWell. Left-click / Enter / Space: drag a region; right-click: the whole focused
// screen; middle-click: the focused window. The capture toast follows (OPEN · COPY PATH · EDIT · LENS).
// Stacks into one column on the left / right rails.
Module {
    id: root
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Screenshot: click region, right-click screen, middle-click window")
    Accessible.onPressAction: root.shot("region")
    Keys.onSpacePressed: root.shot("region")
    Keys.onReturnPressed: root.shot("region")

    function shot(mode) { CaptureService.shot(mode, 120) }

    BarWell {
        id: well
        mod: root
        hovered: area.containsMouse
        pressed: area.pressed
        focused: root.activeFocus

        Grid {
            columns: root.vertical ? 1 : 2
            rowSpacing: 3
            columnSpacing: 5
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            LineIcon {
                width: 13; height: 13
                name: "camera"
                color: area.containsMouse || root.activeFocus ? Theme.text : Theme.textSecondary
            }
            BarLabel {
                visible: root.density !== "icon"
                text: "SHOT"
                baseColor: area.containsMouse || root.activeFocus ? Theme.text : Theme.textSecondary
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeSm
                strong: true
            }
        }
    }

    // plain MouseArea: PanelAction fires `activated` for every button, these split left / right / middle
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        enabled: !Ui.editMode
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => root.shot(e.button === Qt.RightButton ? "screen" : e.button === Qt.MiddleButton ? "window" : "region")
    }
}
```

### modules/bar/RecordModule.qml
```qml
import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// RecordModule — screen recording inside BarWell. Idle: muted "● REC". Recording: signal dot + MM:SS (ticks once a second,
// only while shown) and the well's active state. No recorder installed: amber "[!] NO RECORDER" with the well's fault
// border instead of failing silently. Left-click / Enter / Space: start (focused screen) / stop; right-click: a region.
// Stacks into one column on the left / right rails ("[!]" alone there).
Module {
    id: root

    readonly property bool missing: CaptureService.probed && !CaptureService.hasRecorder
    readonly property bool live: CaptureService.recording
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: root.missing ? qsTr("No screen recorder installed (gpu-screen-recorder)") : root.live ? qsTr("Stop recording") : qsTr("Record the screen; right-click for a region")
    Accessible.onPressAction: root.toggle("screen")
    Keys.onSpacePressed: root.toggle("screen")
    Keys.onReturnPressed: root.toggle("screen")

    function toggle(mode) { CaptureService.recordToggle(mode) }

    UsersDemand { service: CaptureService; active: root.visible }

    BarWell {
        id: well
        mod: root
        active: root.live
        fault: root.missing
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Grid {
            columns: root.vertical ? 1 : 2
            rowSpacing: 3
            columnSpacing: 5
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            LineIcon {
                visible: !root.missing
                name: "record"
                width: 10
                height: 10
                color: root.live ? Theme.signal : Theme.muted
            }
            BarLabel {
                text: root.missing ? (root.density === "icon" || root.vertical ? "[!] REC" : "[!] NO RECORDER")
                    : root.live ? CaptureService.clock(CaptureService.elapsed) : (root.density === "icon" ? "" : "REC")
                visible: text !== ""
                baseColor: root.missing ? Theme.warning : root.live ? Theme.text : Theme.textSecondary
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeSm
                strong: true
            }
        }
    }

    // plain MouseArea: PanelAction fires `activated` for every button, these split left / right
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !Ui.editMode
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => root.toggle(e.button === Qt.RightButton ? "region" : "screen")
    }
}
```

### modules/deck/DeckCaptureCap.qml
```qml
import QtQuick
import qs.services
import qs.components

// DeckCaptureCap — the spine's foot cartridge: last capture thumbnail + SHOT / REC / LENS.
// REC shows [!] when no recorder is installed. Each action closes the deck first so it is not in the picture.
Item {
    id: cap
    height: 72
    UsersDemand { service: CaptureService }

    component Mono: Text {
        font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeSm
        font.weight: Font.Bold; font.letterSpacing: 0.5; color: Theme.text
    }
    component Act: Mono {
        id: a
        property string hint: ""
        signal hit()
        font.pixelSize: Theme.sizeXs
        color: ma.containsMouse ? Theme.text : Theme.textSecondary
        MouseArea { id: ma; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: a.hint; onClicked: a.hit() }
    }

    ChamferBox { anchors.fill: parent; cut: 6; fill: Theme.surface; stroke: Theme.hairline }
    Mono { x: 12; y: 8; text: "CAPTURE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
    Rectangle {
        x: 12; y: 26; width: 64; height: 36
        color: Theme.elevated; border.width: 1; border.color: Theme.hairline
        Image {
            anchors.fill: parent; anchors.margins: 1
            // encode each path segment ('#', '%' in a filename), and hide the frame content if the file is gone
            source: CaptureService.lastShot ? "file://" + CaptureService.lastShot.split("/").map(encodeURIComponent).join("/") : ""
            visible: status !== Image.Error
            sourceSize: Qt.size(128, 72)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true; cache: false
        }
    }
    Mono {
        x: 86; y: 26; width: parent.width - 98; elide: Text.ElideMiddle
        text: CaptureService.recording ? "● REC " + CaptureService.clock(CaptureService.elapsed)
            : CaptureService.lastShot ? CaptureService.lastShot.replace(/^.*\//, "") : qsTr("no capture yet")
        color: CaptureService.recording ? Theme.signal : Theme.textSecondary
        font.pixelSize: Theme.sizeXs; font.weight: Font.Medium
    }
    Row {
        x: 86; y: 46; spacing: 10
        Act { text: "[SHOT]"; hint: qsTr("Screenshot a region"); onHit: { Ui.deckOpen = false; CaptureService.shot("region", 150) } }
        Act {
            readonly property bool missing: CaptureService.probed && !CaptureService.hasRecorder
            text: missing ? "[!] REC" : CaptureService.recording ? "[STOP]" : "[REC]"
            color: missing ? Theme.warning : CaptureService.recording ? Theme.signal : Theme.textSecondary
            hint: missing ? qsTr("No recorder installed") : qsTr("Start or stop recording")
            onHit: { Ui.deckOpen = false; CaptureService.recordToggle("screen") }
        }
        Act { text: "[LENS]"; hint: qsTr("Select a region, then copy, edit, read or search it"); onHit: { Ui.deckOpen = false; LensService.openLens() } }
    }
}
```

### modules/launcher/LauncherSmartActions.qml
```qml
pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// LauncherSmartActions — three icon triggers at the right end of the launcher's search bar, same baseline,
// behind a 1px hairline: SHOT (Alt+1), LENS (Alt+2, local OCR + QR), SONG ID (Alt+3). An amber dot marks an
// action whose tool is missing (songrec); it still explains itself when pressed.
Row {
    id: acts
    required property var launcher
    spacing: 2
    UsersDemand { service: CaptureService }

    Rectangle { width: 1; height: 16; anchors.verticalCenter: parent.verticalCenter; color: Theme.hairline }
    Item { width: 4; height: 1 }

    Repeater {
        model: [
            { n: 1, icon: "region", name: qsTr("Screenshot a region (Alt+1)"), missing: false },
            { n: 2, icon: "lens", name: qsTr("Lens: read text or a QR code from a region (Alt+2)"), missing: CaptureService.probed && (!CaptureService.hasLens || !CaptureService.hasOcr) },
            { n: 3, icon: "note", name: qsTr("Song ID: name what is playing (Alt+3)"), missing: CaptureService.probed && !CaptureService.hasSongrec }
        ]
        Item {
            id: btn
            required property var modelData
            readonly property bool busy: (modelData.n === 2 && CaptureService.reading) || (modelData.n === 3 && CaptureService.listening)
            width: 24; height: 20
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            Rectangle { anchors.fill: parent; color: hit.containsMouse || btn.busy ? Theme.surface : "transparent"
                        border.width: btn.busy ? 1 : 0; border.color: Theme.signal }
            LineIcon {
                anchors.centerIn: parent; anchors.horizontalCenterOffset: -3
                width: 12; height: 12
                name: btn.modelData.icon
                color: hit.containsMouse || btn.busy ? Theme.text : Theme.textSecondary
            }
            Text {
                anchors.right: parent.right; anchors.rightMargin: 2; anchors.bottom: parent.bottom
                text: btn.modelData.n
                color: Theme.muted
                font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
            }
            Rectangle { visible: btn.modelData.missing; x: parent.width - 5; y: 1; width: 4; height: 4; color: Theme.warning }
            MouseArea {
                id: hit
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button; Accessible.name: btn.modelData.name + (btn.modelData.missing ? " — " + qsTr("tool missing") : "")
                onClicked: acts.launcher.smart(btn.modelData.n)
            }
        }
    }
}
```

### modules/launcher/LauncherLensPreview.qml
```qml
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services

// LauncherLensPreview — the still Lens just captured, shown above its QR/OCR rows.
// Visible from the moment the region is lifted ("READING THE CAPTURE…") so the launcher opens with the image
// already in it; the counts replace the status when the read finishes. Clicking the still opens the PNG.
Item {
    id: root
    implicitHeight: band.implicitHeight

    readonly property var rows: CaptureService.rows
    readonly property int qrCount: rows.filter(r => r.kind === "QR").length
    readonly property int textCount: rows.filter(r => r.kind === "OCR").length
    readonly property bool ready: !CaptureService.reading

    RowLayout {
        id: band
        anchors.fill: parent
        spacing: 8

        Rectangle {
            Layout.preferredWidth: 132
            Layout.preferredHeight: 78
            color: Theme.base
            border.width: 1
            border.color: Theme.hairline

            Image {
                anchors.fill: parent
                anchors.margins: 2
                source: CaptureService.lensFile ? "file://" + CaptureService.lensFile : ""
                sourceSize: Qt.size(264, 156)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: false
                mipmap: true
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Open the Lens capture")
                onClicked: if (CaptureService.lensFile) Quickshell.execDetached(["xdg-open", CaptureService.lensFile])
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3

            LauncherLabel {
                text: "LENS // CAPTURE"
                color: Theme.signal
                font.pixelSize: Theme.sizeXs
                font.letterSpacing: 0.8
            }

            LauncherLabel {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: !root.ready ? qsTr("SCANNING QR + TEXT…")
                      : (root.qrCount + root.textCount === 0 ? qsTr("NO TEXT OR CODE FOUND")
                                                             : root.qrCount + " QR · " + root.textCount + " TEXT")
                color: root.ready && root.qrCount + root.textCount === 0 ? Theme.muted : Theme.textSecondary
                font.pixelSize: Theme.sizeSm
                font.weight: Font.Medium
            }

            LauncherLabel {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: qsTr("CLICK THE STILL TO OPEN IT")
                color: Theme.muted
                font.pixelSize: Theme.sizeXs
                font.weight: Font.Medium
            }
        }
    }
}
```

### Launcher wiring (excerpt, modules/Launcher.qml)
```qml
                const c = list[i]
                const sc = root.fuzzyScore(q, c.text)
                if (sc >= 0) matched.push(Object.assign({}, c, { score: sc }))
            }
            matched.sort((a, b) => b.score - a.score)
            return matched.slice(0, 50)
        }

        const smartRows = (!q ? CaptureService.rows : []).map(r => ({ smart: true, kind: r.kind, name: r.text, sub: r.kind, id: "", icon: "" }))
        const list = root.allEntries || []
        const scored = []
        for (let i = 0; i < list.length; i++) {
            const e = list[i]
            if (!e || e.noDisplay) continue
            const id = String(e.id || e.name || "")
            const name = String(e.name || "")
...
        root.query = ""
        root.currentIndex = 0
        if (m === "clip") root.refreshClip()
        win.searchField.forceActiveFocus()
    }

    Connections {
        target: Ui
        function onLauncherOpenChanged() {
            if (!Ui.launcherOpen) CaptureService.clearRows()
            if (Ui.launcherOpen) {
                root.query = ""
                root.currentIndex = 0
                if (Ui.launcherMode === "clip") root.refreshClip()
                win.searchField.forceActiveFocus()
            }
        }
        function onLauncherModeChanged() {
            if (Ui.launcherOpen) {
                root.query = ""
                root.currentIndex = 0
                if (Ui.launcherMode === "clip") root.refreshClip()
                win.searchField.forceActiveFocus()
            }
        }
    }

    function moveSelection(delta) {
        const len = root.results.length
        if (len <= 0) { root.currentIndex = 0; return }
        root.currentIndex = (root.currentIndex + delta + len) % len
        win.resultList.positionViewAtIndex(root.currentIndex, ListView.Contain)
    }

    // Alt+1 shot · Alt+2 Lens · Alt+3 Song ID. Shot and Lens close the launcher first so it is not in the
    // picture; Lens reopens it with the QR / OCR rows when the read finishes; Song ID listens in place.
    function smart(n) {
        if (root.clipMode) switchMode("apps")
        if (n === 1) { Ui.launcherOpen = false; CaptureService.shot("region", 150) }
        else if (n === 2) { LensService.openLens(); Ui.launcherOpen = false }
        else if (n === 3) { root.query = ""; CaptureService.songId() }
    }
    Connections {
        target: CaptureService
        // the still exists: open the launcher now so the image and the rows fill in together
        function onLensCaptured(path) { Ui.launcherMode = "apps"; Ui.launcherOpen = true }
        // the read is done (the launcher is already open from onLensCaptured; a dismissed one stays dismissed)
        function onReadingChanged() {
            if (CaptureService.reading) return
            Ui.launcherLensPending = false
            // after the rows are assigned by CaptureService, so a dismissed read leaves nothing stale
            Qt.callLater(() => { if (!Ui.launcherOpen) CaptureService.clearRows() })
        }
    }
    // ENTER on a result row: URLs open, text is copied, GOOGLE uploads the capture and opens Lens in the browser
    // A URL handed to zen-browser is an external link, which Zen opens in Little Zen
    function openWeb(url) {
        if (!url) return
        Ui.launcherOpen = false
        Quickshell.execDetached([root.toolDir + "/app-run.sh", "zen-browser", url])
    }
    // Alt+Enter: the query goes to the web whatever row is selected
    function openWebQuery() {
        const r = root.clipMode ? null : WebRow.row(root.query)
        if (r) openWeb(r.url)
    }
    function useSmart(item) {
        if (item.web) { openWeb(item.url); return }
        if (item.kind === "INFO" || item.kind === "WARN") return
        Ui.launcherOpen = false
        if (item.kind === "GOOGLE") CaptureService.webLens(CaptureService.lastShot)
        else if (/^(https?:\/\/|mailto:)/.test(item.name)) Quickshell.execDetached([root.toolDir + "/app-run.sh", "xdg-open", item.name])
        else Quickshell.execDetached(["wl-copy", "--", item.name])
    }

    function launchIndex(idx) {
```

### components/UsersDemand.qml
```qml
import QtQuick

// UsersDemand — holds one `users` count on a refcounted service while `active` (bind it to the consumer's
// visibility). Released on change and on destruction, like NetDemand. Used with UpdatesService and CaptureService.
QtObject {
    id: d
    required property var service
    property bool active: true
    property bool _held: false
    function sync() {
        if (!service || active === _held) return
        service.users += active ? 1 : -1
        _held = active
    }
    onActiveChanged: sync()
    Component.onCompleted: sync()
    Component.onDestruction: { if (_held && service) service.users -= 1; _held = false }
}
```

### IPC (excerpt, shell.qml)
```qml
function record(mode: string): void { CaptureService.recordToggle(mode === "region" ? "region" : "screen") }
function lens(): void { LensService.openLens() }
function songid(): void { Ui.launcherMode = "apps"; Ui.launcherOpen = true; CaptureService.songId() }
function capture(mode: string): void { captureToast.capture(mode) }
```

### Hyprland binds (excerpt, ~/.config/hypr/hyprland.lua)
```lua
bind(mainMod .. " + S", hl.dsp.exec_cmd("qs ipc -p ~/.config/quickshell/chameleon call chameleon capture region"), { desc = "Tools: Screenshot region (copies it)" })
bind(mainMod .. " + R",         hl.dsp.exec_cmd("qs ipc -p ~/.config/quickshell/chameleon call chameleon record screen"), { desc = "Tools: Record screen (again to stop)" })
bind(mainMod .. " + SHIFT + R", hl.dsp.exec_cmd("qs ipc -p ~/.config/quickshell/chameleon call chameleon record region"), { desc = "Tools: Record a region" })
```

### tools/capture-probe.sh
```bash
#!/usr/bin/env bash
# Chameleon · tools/capture-probe.sh — which capture tools exist, as one JSON line for CaptureService.
have() { command -v "$1" >/dev/null 2>&1 && echo true || echo false; }
# OCR needs the English data too (tesseract-data-eng), not just the binary
ocr() { tesseract --list-langs 2>/dev/null | grep -qx eng && echo true || echo false; }
printf '{"recorder":%s,"songrec":%s,"ocr":%s,"qr":%s,"editor":%s}\n' \
  "$(have gpu-screen-recorder)" "$(have songrec)" "$(ocr)" "$(have zbarimg)" "$(have satty)"
```

### tools/screenshot.sh
```bash
#!/usr/bin/env bash
# Chameleon Shell — screenshot capture helper (grim + slurp + wl-copy).
# Usage: screenshot.sh [region|window|screen]
# Saves PNG to ~/Pictures/Screenshots, copies image to Wayland clipboard, prints saved file path.
set -euo pipefail

MODE="${1:-region}"
OUT_DIR="${CHAMELEON_SCREENSHOT_DIR:-$HOME/Pictures/Screenshots}"
mkdir -p "$OUT_DIR"
FILE="$OUT_DIR/screenshot-$(date +%Y-%m-%d_%H-%M-%S).png"

case "$MODE" in
    region)
        # slurp waits for stdin EOF before mapping its overlay: never give it an open pipe
        GEOM="$(slurp -b 11121499 -c ff4d29ff -s 11121422 -w 1 </dev/null 2>/dev/null || true)"
        [[ -z "$GEOM" ]] && exit 1
        grim -g "$GEOM" "$FILE"
        ;;
    window)
        GEOM="$(hyprctl activewindow -j 2>/dev/null | jq -r 'if .at and .size and (.size[0] > 0) then "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])" else "" end')"
        [[ -z "$GEOM" ]] && exit 1
        grim -g "$GEOM" "$FILE"
        ;;
    screen|output|full)
        MON="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused == true) | .name' | head -n1)"
        if [[ -n "$MON" ]]; then
            grim -o "$MON" "$FILE"
        else
            grim "$FILE"
        fi
        ;;
    *)
        echo "Usage: $0 [region|window|screen]" >&2
        exit 2
        ;;
esac

if [[ ! -s "$FILE" ]]; then
    rm -f "$FILE"
    exit 1
fi

wl-copy --type image/png < "$FILE" 2>/dev/null || true
printf '%s\n' "$FILE"
```

### tools/edit-capture.sh
```bash
#!/usr/bin/env bash
# Chameleon · tools/edit-capture.sh SRC DST — open a capture in satty; say so when satty is missing.
set -euo pipefail
SRC="$1"
DST="$2"
if command -v satty >/dev/null 2>&1; then
  exec satty --filename "$SRC" --output-filename "$DST" --early-exit --copy-command "wl-copy --type image/png"
fi
command -v notify-send >/dev/null 2>&1 \
  && notify-send -a chameleon "Capture editor missing" "Install satty to edit captures. Saved: $SRC"
exit 1
```

### tools/record.sh
```bash
#!/usr/bin/env bash
# Chameleon · tools/record.sh start [screen|region] | stop | status — screen recording with gpu-screen-recorder.
# status prints one line: "rec <startEpoch> <file>" | "idle" | "missing". stop prints the saved file.
# State: $XDG_RUNTIME_DIR/chameleon-record (epoch, file, PID, process start time).
set -uo pipefail
STATE="${XDG_RUNTIME_DIR:-/tmp}/chameleon-record"
DIR="${CHAMELEON_RECORD_DIR:-$(xdg-user-dir VIDEOS 2>/dev/null || echo "$HOME/Videos")/Recordings}"
exec 9>"$STATE.lock" || exit 2
flock -x 9 || exit 2
have() { command -v gpu-screen-recorder >/dev/null 2>&1; }
process_start() {
  local stat fields
  IFS= read -r stat 2>/dev/null <"/proc/$1/stat" || return 1
  read -ra fields <<< "${stat##*) }"
  [[ ${fields[0]} != Z && ${fields[0]} != X ]] || return 1
  printf '%s\n' "${fields[19]}"
}
alive() { [[ $PID =~ ^[1-9][0-9]*$ && -n $START && $(process_start "$PID") == "$START" ]]; }
if [[ -f $STATE ]]; then
  IFS=$'\t' read -r EPOCH FILE PID START <"$STATE"
  # Older state files have no PID. Only adopt a recorder launched for this exact output.
  if [[ -z $PID && -n $FILE ]]; then
    for candidate in $(pgrep -x gpu-screen-reco); do
      mapfile -d '' -t args 2>/dev/null <"/proc/$candidate/cmdline" || continue
      if [[ ${#args[@]} -ge 3 && ${args[-2]} == -o && ${args[-1]} == "$FILE" ]]; then
        [[ -z $PID ]] || { PID=; break; }
        PID=$candidate
      fi
    done
    [[ -z $PID ]] || START=$(process_start "$PID")
  fi
fi
PID=${PID:-} START=${START:-}
case "${1:-status}" in
  status)
    if ! have; then echo missing
    elif alive; then printf 'rec %s %s\n' "$EPOCH" "$FILE"
    else rm -f "$STATE"; echo idle; fi ;;
  start)
    have || { echo "NO RECORDER: install gpu-screen-recorder" >&2; exit 3; }
    if alive; then printf '%s\n' "$FILE"; exit 0; fi
    rm -f "$STATE"
    mkdir -p "$DIR" || exit 2
    FILE="$DIR/rec-$(date +%Y-%m-%d_%H-%M-%S-%N).mp4"
    if [[ "${2:-screen}" == region ]]; then
      # slurp waits for stdin EOF before mapping its overlay: never give it an open pipe
      G="$(slurp -f '%wx%h+%x+%y' </dev/null 2>/dev/null)" || exit 1
      TARGET=(-w region -region "$G")
    else
      MON="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused) | .name' | head -n1)"
      TARGET=(-w "${MON:-screen}")
    fi
    # Reset the SIGINT disposition inherited by an asynchronous Bash command.
    env --default-signal=INT setsid gpu-screen-recorder "${TARGET[@]}" -f 60 -a default_output -o "$FILE" </dev/null >/dev/null 2>&1 9>&- &
    PID=$!
    START=$(process_start "$PID")
    sleep 0.5
    alive || exit 2
    if ! printf '%s\t%s\t%s\t%s\n' "$(date +%s)" "$FILE" "$PID" "$START" >"$STATE"; then
      alive && kill -INT "$PID"
      exit 2
    fi
    echo "$FILE" ;;
  stop)
    alive || { rm -f "$STATE"; exit 1; }
    kill -INT "$PID" || exit 4
    for _ in {1..50}; do alive || break; sleep 0.1; done
    alive && exit 4
    rm -f "$STATE"
    [[ -s $FILE ]] || exit 2
    echo "$FILE" ;;
  *) echo "usage: record.sh start [screen|region] | stop | status" >&2; exit 2 ;;
esac
```

### tools/lens-capture.sh
```bash
#!/usr/bin/env bash
# Chameleon · tools/lens-capture.sh [monitor] — freeze the focused output to a temp PNG and print its path.
# The Lens overlay draws this still; the crop is taken from it, so the shell's own overlay is never inside the shot.
set -euo pipefail
MON="${1:-}"
if [[ -z "$MON" ]]; then
    MON="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused) | .name' | head -n1)"
fi
F="$(mktemp -t chameleon-lens-screen.XXXXXX.png)"
if [[ -n "$MON" ]]; then grim -o "$MON" "$F"; else grim "$F"; fi
printf '%s\n' "$F"
```

### tools/lens.sh
```bash
#!/usr/bin/env bash
# Chameleon · tools/lens.sh — region stills, local reading, and the Google Lens hand-off.
#   capture                    → slurp + grim, prints a temp PNG (CLI fallback; the shell uses lens-capture.sh)
#   crop SRC X Y W H           → prints a cropped temp PNG
#   copy SRC X Y W H           → cropped straight to the Wayland clipboard
#   edit SRC X Y W H           → cropped into satty
#   search SRC X Y W H         → crop, upload, open Google Lens on the uploaded image
#   google FILE                → uploads FILE, opens Google Lens on it
#   region                     → capture + read (slurp); prints {"file","qr","ocr","warn"}; exit 1 cancelled
#   file PATH                  → the same read on an existing image (local QR + OCR); exit 3 = tools missing
#   web FILE                   → copies FILE to the clipboard and opens lens.google.com (paste it yourself)
# Google Lens needs a public URL, so `search`/`google` upload the crop to uguu.se; nothing is uploaded by
# `capture`, `crop`, `copy`, `edit`, `region`, `file` or `web`.
set -uo pipefail

crop_to() { # SRC X Y W H DST
    magick "$1" -crop "${4}x${5}+${2}+${3}" +repage "$6" 2>/dev/null
}

upload_and_open() { # FILE
    local url
    url="$(curl -sf -F "files[]=@$1" https://uguu.se/upload | jq -r '.files[0].url // empty')"
    [[ -n "$url" ]] || { echo "LENS UPLOAD FAILED" >&2; return 4; }
    setsid -f xdg-open "https://lens.google.com/uploadbyurl?url=$url" >/dev/null 2>&1
    printf '%s\n' "$url"
}

case "${1:-region}" in
  web)
    [[ -f "${2:-}" ]] || exit 2
    wl-copy --type image/png <"$2"
    exec setsid -f xdg-open "https://lens.google.com/" >/dev/null 2>&1 ;;
  google)
    [[ -f "${2:-}" ]] || exit 2
    upload_and_open "$2" ;;
  crop|copy|edit|search)
    SRC="${2:-}"; X="${3:-0}"; Y="${4:-0}"; W="${5:-0}"; H="${6:-0}"
    [[ -f "$SRC" ]] || exit 2
    [[ "$W" =~ ^[0-9]+$ && "$H" =~ ^[0-9]+$ && "$W" -gt 0 && "$H" -gt 0 ]] || exit 2
    F="$(mktemp -t chameleon-lens-crop.XXXXXX.png)"
    crop_to "$SRC" "$X" "$Y" "$W" "$H" "$F" || { rm -f "$F"; exit 2; }
    case "$1" in
      crop) printf '%s\n' "$F" ;;
      copy) wl-copy --type image/png <"$F"; rm -f "$F" ;;
      edit) exec "$(dirname "$0")/edit-capture.sh" "$F" "${F%.png}-edit.png" ;;
      search) upload_and_open "$F" ;;
    esac ;;
  capture)
    # slurp waits for stdin EOF before mapping its overlay: never give it an open pipe
    G="$(slurp -b 11121499 -c ff4d29ff -w 1 </dev/null 2>/dev/null)"; [[ -z "$G" ]] && exit 1
    F="$(mktemp -t chameleon-lens.XXXXXX.png)"
    grim -g "$G" "$F" || exit 2
    printf '%s\n' "$F" ;;
  region|file)
    command -v zbarimg >/dev/null || { echo "Lens needs zbar (QR) — sudo pacman -S zbar" >&2; exit 3; }
    if [[ "$1" == file ]]; then F="${2:-}"; [[ -f "$F" ]] || exit 2
    else
      # slurp waits for stdin EOF before mapping its overlay: never give it an open pipe
      G="$(slurp -b 11121499 -c ff4d29ff -w 1 </dev/null 2>/dev/null)"; [[ -z "$G" ]] && exit 1
      F="$(mktemp -t chameleon-lens.XXXXXX.png)"
      grim -g "$G" "$F" || exit 2
    fi
    QR="$(timeout 5 zbarimg --raw -q "$F" 2>/dev/null)"
    OCR=""; WARN=""
    if tesseract --list-langs 2>/dev/null | grep -qx eng; then OCR="$(timeout 15 tesseract "$F" - 2>/dev/null)"
    else WARN="OCR needs English data: sudo pacman -S tesseract-data-eng"; fi
    python3 -I -c 'import json,sys; f,q,o,w=sys.argv[1:5]; print(json.dumps({"file":f,"qr":[l for l in q.splitlines() if l.strip()],"ocr":[l.strip() for l in o.splitlines() if l.strip()][:40],"warn":w}))' "$F" "$QR" "$OCR" "$WARN" ;;
  *) echo "usage: lens.sh capture | crop | copy | edit | search SRC X Y W H | google FILE | region | file PATH | web FILE" >&2; exit 2 ;;
esac
```

### tools/song-id.sh
```bash
#!/usr/bin/env bash
# Chameleon · tools/song-id.sh — name the song playing now. Records 8 s of system audio (pw-record from the
# default sink's monitor) and asks songrec, which sends an audio fingerprint (not the audio) to Shazam.
# Prints {"title":…,"artist":…} ; exit 3 = songrec missing, 4 = no match.
set -uo pipefail
command -v songrec >/dev/null 2>&1 || { echo "Song ID needs songrec (sudo pacman -S songrec)" >&2; exit 3; }
F="$(mktemp -t chameleon-song.XXXXXX.wav)"; trap 'rm -f "$F"' EXIT
timeout 8 pw-record -P '{ stream.capture.sink = true }' "$F" 2>/dev/null
OUT="$(timeout 20 songrec audio-file-to-recognized-song "$F" 2>/dev/null)"
python3 -I -c '
import json, sys
try: t = json.loads(sys.argv[1]).get("track") or {}
except ValueError: t = {}
if not t: sys.exit(4)
print(json.dumps({"title": t.get("title", "?"), "artist": t.get("subtitle", "")}))' "$OUT"
```

