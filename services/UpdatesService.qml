pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// UpdatesService — pending pacman + AUR updates from tools/check-updates.sh.
// Refcounted: checks run only while users > 0 (a visible UPD bar module or the deck's UPD cartridge),
// once on the first user and then every 30 min; refresh() forces one. Zero work while nobody shows it.
Singleton {
    id: root

    property int users: 0
    property int repo: 0
    property int aur: 0
    readonly property int total: repo + aur
    property var list: []
    property bool ok: true
    property string error: ""
    property bool checking: false
    property bool checked: false          // at least one result since the shell started
    property double lastMs: 0

    readonly property int intervalMs: 30 * 60 * 1000

    function refresh() {
        if (proc.running) return
        checking = true
        proc.running = true
    }
    // first user: check now unless a result is fresher than the interval
    onUsersChanged: if (users > 0 && (lastMs === 0 || Date.now() - lastMs > intervalMs)) refresh()

    Timer {
        interval: root.intervalMs
        repeat: true
        running: root.users > 0
        onTriggered: root.refresh()
    }

    // UPGRADE runs yay in a terminal; the count is checked again 5 min later (if still shown), and on the
    // next first-user otherwise, since the terminal's lifetime is not visible from here
    function upgrade() {
        Quickshell.execDetached([Quickshell.shellDir + "/tools/deck-run.sh", "tui", "yay -Syu"])
        lastMs = 0
        recheck.restart()
    }
    Timer { id: recheck; interval: 5 * 60 * 1000; onTriggered: if (root.users > 0) root.refresh() }

    Process {
        id: proc
        command: [Quickshell.shellDir + "/tools/check-updates.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.checking = false
                root.lastMs = Date.now()
                let j = null
                try { j = JSON.parse(text) } catch (e) {}
                if (!j) { root.ok = false; root.error = "unreadable result"; return }
                root.ok = j.ok === true
                root.error = j.error || ""
                root.repo = Number(j.repo) || 0
                root.aur = Number(j.aur) || 0
                root.list = Array.isArray(j.list) ? j.list : []
                root.checked = true
            }
        }
        onExited: code => { if (code !== 0) { root.checking = false; root.ok = false; root.error = "check exit " + code } }
    }
}
