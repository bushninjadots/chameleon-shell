pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// LensService — the still and the actions behind the Lens overlay (modules/lens). The shell owns the region
// selection instead of slurp: freeze the focused output, draw it in a fullscreen layer, select on it, then
// copy / edit / read locally / search with Google Lens. Search sends only the crop directly to Google.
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

    function removeShot(path) {
        if (path) Quickshell.execDetached([toolDir + "/lens-capture.sh", "--remove", path])
    }

    function close() {
        open = false
        removeShot(shotFile)
        shotFile = ""
        if (holdingWindows) { Hypr.windowUsers = Math.max(0, Hypr.windowUsers - 1); holdingWindows = false }
    }

    // x/y/w/h are overlay (logical) pixels; the crop file uses physical pixels
    function commit(x, y, w, h, action) {
        if (!shotFile) return
        const proc = action === "text" ? textProc : actionProc
        if (proc.running || proc.frozenSource) { root.failed("LENS ACTION ALREADY RUNNING"); return }
        const px = Math.round(x * scale), py = Math.round(y * scale)
        const pw = Math.max(1, Math.round(w * scale)), ph = Math.max(1, Math.round(h * scale))
        proc.frozenSource = shotFile
        shotFile = ""
        close()
        proc.command = [toolDir + "/lens.sh", action === "text" ? "crop" : action, proc.frozenSource,
                        String(px), String(py), String(pw), String(ph)]
        proc.running = true
    }

    Process {
        id: textProc
        stdinEnabled: false
        property string frozenSource: ""
        property bool got: false
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim()
                if (!f) return
                textProc.got = true
                CaptureService.lens(f, true)   // local QR + OCR, with the still in the launcher; it removes the crop
            }
        }
        onExited: code => {
            root.removeShot(frozenSource); frozenSource = ""
            if (code !== 0 && !textProc.got) root.failed("LENS CROP FAILED")
            textProc.got = false
        }
    }

    Process {
        id: actionProc
        stdinEnabled: false
        property string frozenSource: ""
        property string err: ""
        stderr: StdioCollector { onStreamFinished: actionProc.err = text.trim() }
        onExited: code => {
            root.removeShot(frozenSource); frozenSource = ""
            if (code === 4) root.failed("GOOGLE LENS UPLOAD FAILED")
            else if (code === 2) root.failed("LENS CROP FAILED")
            actionProc.err = ""
        }
    }
}
