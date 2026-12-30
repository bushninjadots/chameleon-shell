pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// CaptureService — screenshots, screen recording, Lens (local OCR + QR) and Song ID, shared by the capture
// toast, the SHOT / REC bar modules, the deck's CAPTURE cartridge and the launcher's Alt+1/2/3 actions.
// Tools: screenshot.sh, record.sh (gpu-screen-recorder), lens.sh (tesseract + zbarimg), song-id.sh (songrec).
// Which tools exist is probed each time a consumer appears after none (users 0 → 1), so a tool installed
// while the shell runs is picked up the next time the deck, launcher or a bar module shows it; the REC timer ticks only
// while recording and shown. What leaves the machine, and only when its button is pressed: Google Lens uploads the picture to
// Google, Song ID sends a sound fingerprint to Shazam. Reading text and codes stays here (docs/DATA-FLOWS.md).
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
    property string lastWhere: ""            // where lastShot was taken: "x,y wxh" in the layout, or "screen NAME"
    property bool onScreen: false            // CaptureToast shows a preview (it must not be in the next picture)

    signal saved(string kind, string path)   // kind: shot | rec
    signal failed(string message)
    signal shooting()                        // a screenshot is about to be taken: previews and moving ink clear the screen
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
        const wait = Math.max(delayMs || 0, root.onScreen || InkFlight.flights.length ? 80 : 0)   // two frames to unmap
        root.shooting()
        InkFlight.clear()
        shotProc.command = [toolDir + "/screenshot.sh", mode || "region", "where"]
        if (wait > 0) { shotDelay.interval = wait; shotDelay.restart() } else shotProc.running = true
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
            const lines = shotProc.out.split("\n")
            if (code === 0 && lines[0]) { root.lastWhere = lines[1] || ""; root.lastShot = lines[0]; root.saved("shot", lines[0]) }
            else if (code !== 1) root.failed(shotProc.err || "CAPTURE FAILED")
            shotProc.out = ""; shotProc.err = ""
        }
    }

    // ── recording ────────────────────────────────────────────────────────────────────────────────
    // what a recording holds, remembered (layout.recording): the REC module's menu and SYSTEM › Screen recording
    readonly property var recordChoices: {
        const r = (ShellState.layout || {}).recording || {}
        return { sound: r.sound !== false, mic: r.mic === true, cursor: r.cursor !== false, fps: Math.round(Number(r.fps)) || 60 }
    }
    readonly property bool micSilent: recordChoices.mic && (!AudioService.source || AudioService.micMuted)
    function setRecordChoice(key, value) { const err = ShellState.set("layout", "recording." + key, value); if (err) console.warn("chameleon:", err) }
    function recordArgs() {
        const c = recordChoices, out = ["--fps", String(c.fps)]
        if (!c.sound) out.push("--no-sound")
        if (c.mic) out.push("--mic")
        if (!c.cursor) out.push("--no-cursor")
        return out
    }
    // delayMs lets the menu that started it leave the screen first
    function recordStart(mode, delayMs) { if (recording || recDelay.running) return; recDelay.mode = mode; recDelay.interval = Math.max(1, delayMs || 0); recDelay.restart() }
    Timer { id: recDelay; property string mode: "screen"; onTriggered: if (!root.recording) root.recordToggle(mode) }
    function recordToggle(mode) {
        if (!probed) probe()
        if (!hasRecorder && probed) { failed("NO RECORDER — install gpu-screen-recorder"); return }
        if (recProc.running) return
        recProc.command = [toolDir + "/record.sh"].concat(recording ? ["stop"] : ["start", mode || "screen"].concat(recordArgs()))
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
    property string _crop: ""               // lensFile when it is a temp crop made for this read: ours to remove
    signal lensCaptured(string path)        // the still exists: the launcher opens now, results follow
    property int _lensSeq: 0                // per-request token: a stopped run must not publish its rows
    property int _songSeq: 0
    // temporary: path is a crop from lens.sh, removed once the read, its preview and any upload are done with it.
    // Any other path (a screenshot) is only read, never removed.
    function lens(path, temporary) {
        if (!path) return
        if (lensProc.running) { if (temporary) _lensTool(["remove", path]); return }
        if (!probed) probe()
        readLens(path, temporary === true)
    }
    function _lensTool(args) { Quickshell.execDetached([toolDir + "/lens.sh"].concat(args)) }
    function _dropCrop() { if (_crop) _lensTool(["remove", _crop]); _crop = "" }
    // a crop opened in a picture viewer stays while the viewer may need it; the hourly sweep takes it
    function openLensFile() { if (!lensFile) return; if (_crop) { _crop = ""; cropSweep.restart() } AppCatalog.open(lensFile) }
    Timer { id: cropSweep; interval: 3660000; running: true; triggeredOnStart: true; onTriggered: root._lensTool(["sweep"]) }
    function readLens(path, temporary) {
        if (songProc.running) { songProc.running = false; root._songSeq++; root.listening = false; songProc.out = "" }
        if (_crop !== path) _dropCrop()
        lensFile = path
        if (temporary) _crop = path; else lastShot = path
        rows = [{ kind: "INFO", text: qsTr("Reading the picture…") }]
        reading = true
        lensProc.command = [toolDir + "/lens.sh", "file", path]
        lensProc.token = ++root._lensSeq
        lensProc.running = true
        lensCaptured(path)
    }
    Process {
        id: lensProc
        stdinEnabled: false
        property int token: 0
        property string out: ""
        property string err: ""
        stdout: StdioCollector { onStreamFinished: lensProc.out = text }
        stderr: StdioCollector { onStreamFinished: lensProc.err = text.trim() }
        onExited: code => {
            if (token !== root._lensSeq) { lensProc.out = ""; lensProc.err = ""; return }
            root.reading = false
            let j = null
            try { j = JSON.parse(lensProc.out) } catch (e) {}
            if (code === 1) root.rows = []
            else if (!j) root.rows = [{ kind: "WARN", text: lensProc.err || "[!] " + qsTr("The picture could not be read") }]
            else {
                const r = (j.qr || []).map(t => ({ kind: "QR", text: t })).concat((j.ocr || []).map(t => ({ kind: "OCR", text: t })))
                    .concat(j.warn ? [{ kind: "WARN", text: "[!] " + j.warn }] : [])
                root.rows = (r.length ? r : [{ kind: "INFO", text: "NO TEXT OR CODE FOUND" }])
                    .concat([{ kind: "GOOGLE", text: "GOOGLE LENS: uploads the crop, opens the results" }])
            }
            lensProc.out = ""; lensProc.err = ""
        }
    }
    // the only upload to Google from here; a temp crop is handed over, and the script removes it after the upload
    function webLens(path) {
        if (!path) return
        const mine = path === _crop
        if (mine) _crop = ""
        _lensTool([mine ? "google-own" : "google", path])
    }

    // ── Song ID ──────────────────────────────────────────────────────────────────────────────────
    readonly property var _songMissing: ({ kind: "WARN", text: "[!] " + qsTr("This needs songrec: sudo pacman -S songrec") })
    readonly property var _songEnds: ({ 4: qsTr("Shazam does not know this one. Try again at another part of the song."),
                                        5: qsTr("Nothing is playing. Start the song, then ask again."), 6: "[!] " + qsTr("Shazam can't be reached") })
    function songId() {
        if (songProc.running) return
        if (lensProc.running) { lensProc.running = false; root._lensSeq++; root.reading = false; lensProc.out = ""; lensProc.err = "" }
        if (probed && !hasSongrec) { rows = [_songMissing]; return }
        _dropCrop(); lensFile = ""                     // no stale Lens still behind the Song ID rows
        listening = true
        rows = [{ kind: "INFO", text: qsTr("Listening for 8 seconds, then asking Shazam…") }]
        songProc.token = ++root._songSeq
        songProc.running = true
    }
    Process {
        id: songProc
        command: [root.toolDir + "/song-id.sh"]
        property int token: 0
        property string out: ""
        stdout: StdioCollector { onStreamFinished: songProc.out = text }
        onExited: code => {
            if (token !== root._songSeq) { songProc.out = ""; return }
            root.listening = false
            let j = null
            try { j = JSON.parse(songProc.out) } catch (e) {}
            if (j) {
                root.rows = [{ kind: "SONG", text: j.title + (j.artist ? " — " + j.artist : "") }]
                root.song(j.title, j.artist || "")
            } else root.rows = [code === 3 ? root._songMissing : { kind: code === 6 ? "WARN" : "INFO", text: root._songEnds[code] ?? root._songEnds[4] }]
            songProc.out = ""
        }
    }

    function clearRows() { if (!reading && !listening) { rows = []; lensFile = ""; _dropCrop() } }
}
