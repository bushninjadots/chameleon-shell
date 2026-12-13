pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "./timeline/TimelineMerge.js" as Merge

// TimelineService — demand-gated unified activity aggregator across notifications, clipboard,
// screenshots/recordings, notes/to-dos, and Herdr agents. Zero idle polling when users === 0.
Singleton {
    id: root
    property int users: 0
    readonly property bool active: users > 0
    readonly property string toolDir: Quickshell.shellDir + "/tools"

    property var clipEntries: []
    property var captureEntries: []
    property bool busy: clipProc.running || capProc.running

    function refresh() {
        if (!clipProc.running) clipProc.running = true
        if (!capProc.running) capProc.running = true
    }

    onActiveChanged: if (active) refresh()

    function entriesFor(filterKind, query) {
        const agentList = Object.values(HerdrService.agents || {})
        return Merge.merge({
            notifications: NotificationService.notifications,
            clipboard: clipEntries,
            captures: captureEntries,
            notes: NotesService.items,
            agents: agentList
        }, filterKind, query, Date.now())
    }

    function ageLabel(ts) { return Merge.fmtAge(ts, Date.now()) }

    function activate(entry) {
        if (!entry) return
        if (entry.kind === "notif") {
            Ui.notificationsOpen = true
        } else if (entry.kind === "clip" && entry.payload && entry.payload.id !== undefined) {
            Quickshell.execDetached([root.toolDir + "/clip-action.sh", "copy", String(entry.payload.id)])
        } else if (entry.kind === "shot" && entry.path) {
            Quickshell.execDetached([root.toolDir + "/app-run.sh", "xdg-open", entry.path])
        } else if (entry.kind === "note" && entry.payload && entry.payload.id) {
            Ui.noteOpenId = entry.payload.id
            Ui.notesOpen = true
        } else if (entry.kind === "agent" && entry.payload && entry.payload.address) {
            HerdrService.jumpToAgent(entry.payload.address, false)
        }
    }

    Process {
        id: clipProc
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n")
                const out = []
                for (let i = 0; i < lines.length && out.length < 60; i++) {
                    const raw = lines[i]
                    const tab = raw.indexOf("\t")
                    if (tab <= 0) continue
                    const id = raw.slice(0, tab)
                    const preview = raw.slice(tab + 1)
                    const binMatch = preview.match(/^\[\[\s*binary data\s+(.*?)\s*\]\]$/i)
                    out.push({ id: id, text: binMatch ? ("IMAGE · " + binMatch[1]) : preview, isImage: !!binMatch, imgMeta: binMatch ? binMatch[1] : "" })
                }
                root.clipEntries = out
            }
        }
    }

    Process {
        id: capProc
        command: ["python3", root.toolDir + "/timeline-captures.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const arr = JSON.parse(text)
                    if (Array.isArray(arr)) root.captureEntries = arr
                } catch (e) {}
            }
        }
    }

    IpcHandler {
        target: "timeline"
        function toggle(): void { Ui.timelineOpen = !Ui.timelineOpen }
        function open(q: string): void { Ui.timelineQuery = q || ""; Ui.timelineOpen = true }
    }
}
