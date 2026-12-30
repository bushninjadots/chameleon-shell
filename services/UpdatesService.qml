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
    property string helper: ""             // yay | paru | "" (pacman alone)
    property bool ok: true
    property string error: ""
    property bool checking: false
    property bool checked: false          // at least one result since the shell started
    property double lastMs: 0 // last successful result
    property double attemptMs: 0
    readonly property bool stale: checked && !ok
    readonly property int retryMs: Math.round(120000 * Math.max(1, ContextProfile.pollScale))
    property bool refreshPending: false
    property bool upgradePending: false
    property bool forcedPending: false

    readonly property int intervalMs: Math.round(30 * 60 * 1000 * Math.max(1, ContextProfile.pollScale))

    function refresh(force) {
        if (proc.running) { refreshPending = true; forcedPending = forcedPending || force === true; checking = true; return }
        checking = true
        proc.payload = ""
        attemptMs = Date.now()
        proc.running = true
    }
    // first user: check now unless a result is fresher than the interval
    onUsersChanged: {
        if (users > 0 && (lastMs === 0 || Date.now() - lastMs > intervalMs || !ok) && (attemptMs === 0 || Date.now() - attemptMs >= retryMs)) refresh()
        else if (users <= 0 && !forcedPending) refreshPending = false
    }

    Timer {
        interval: root.ok ? root.intervalMs : root.retryMs
        repeat: true
        running: root.users > 0
        onTriggered: root.refresh()
    }

    // The upgrade terminal runs outside the shell; its wrapper sends an IPC refresh when it ends.
    // Keep a 5-minute visible-user fallback in case the terminal cannot reach the shell IPC socket.
    function upgrade() {
        upgradePending = true
        Quickshell.execDetached([Quickshell.shellDir + "/tools/deck-run.sh", "tui", Quickshell.shellDir + "/tools/upgrade-system.sh"])
        lastMs = 0
        recheck.restart()
    }
    function upgradeFinished() {
        upgradePending = false
        recheck.stop()
        lastMs = 0; attemptMs = 0
        // Explicit upgrade completion is a one-shot invalidation, even when no panel is visible.
        refresh(true)
    }
    Timer { id: recheck; interval: 5 * 60 * 1000; onTriggered: if (root.upgradePending && root.users > 0) root.refresh() }

    IpcHandler {
        target: "chameleon-updates"
        function upgradeFinished(): void { root.upgradeFinished() }
    }

    Process {
        id: proc
        command: [Quickshell.shellDir + "/tools/check-updates.sh"]
        property string payload: ""
        stdout: StdioCollector { onStreamFinished: proc.payload = text }
        function publish(code) {
                let j = null
                try { j = JSON.parse(payload) } catch (e) {}
                root.checked = true      // a failed check is a result too: say so instead of "checking" for ever
                if (code !== 0) { root.ok = false; root.error = (j && j.error) || qsTr("Update check failed (%1)").arg(code); return }
                if (!j) { root.ok = false; root.error = qsTr("The update check gave no readable answer"); return }
                root.ok = j.ok === true
                root.error = j.error || ""
                if (!root.ok) return // retain last successful results on a failed check
                root.repo = Math.max(0, Number(j.repo) || 0)
                root.aur = Math.max(0, Number(j.aur) || 0)
                root.list = Array.isArray(j.list) ? j.list : []
                root.helper = String(j.helper || "")
                root.lastMs = Date.now()
        }
        onExited: code => {
            publish(code)
            const force = root.forcedPending
            const again = root.refreshPending && (root.users > 0 || force)
            root.refreshPending = false; root.forcedPending = false
            root.checking = again
            if (again) Qt.callLater(() => { if (root.users > 0 || force) root.refresh(force); else root.checking = false })
        }
    }
}
