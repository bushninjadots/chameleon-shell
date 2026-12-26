pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../components/FileUrl.js" as FileUrl

// AppCatalog — one adapter over DesktopEntries for the bar, the dashboard and any other surface that needs an
// application's name, icon or launcher. One map, one icon-path rule, one launch fallback.
Singleton {
    id: root

    readonly property var entries: {
        const map = Object.create(null)
        const apps = DesktopEntries.applications.values || []
        for (const e of apps) if (e && e.id) map[e.id] = e
        return map
    }
    // class / startup-class -> entry, so Hyprland clients can find their .desktop icon without a per-window lookup
    readonly property var byClass: {
        const map = Object.create(null)
        for (const id in root.entries) {
            const e = root.entries[id]
            const keys = [e.startupClass, e.id, String(e.id || "").replace(/\.desktop$/, "")]
            for (const raw of keys) {
                const k = String(raw || "").toLowerCase()
                if (k && !map[k]) map[k] = e
            }
        }
        return map
    }

    // Index sibling icons once per catalog change instead of scanning every app per lookup.
    readonly property var iconsByStartupClass: {
        const map = Object.create(null)
        for (const id in root.entries) {
            const e = root.entries[id]
            const key = String(e.startupClass || "").toLowerCase()
            if (key && e.icon) (map[key] || (map[key] = [])).push(e)
        }
        return map
    }

    function entryFor(id) { return root.entries[id] || null }
    function entryForClass(cls) {
        const k = String(cls || "").toLowerCase()
        if (!k) return null
        if (root.byClass[k]) return root.byClass[k]
        return DesktopEntries.heuristicLookup(cls) || null
    }
    function labelFor(id) {
        const e = root.entryFor(id)
        return e && e.name ? e.name : id
    }
    function labelForEntry(e, fallback) {
        return e && e.name ? e.name : (fallback || "")
    }
    function iconForEntry(e) {
        if (!e) return ""
        const ic = e.icon ? String(e.icon) : ""
        if (ic) {
            if (ic.charAt(0) === "/") return FileUrl.of(ic)
            const p = Quickshell.iconPath(ic, true)
            if (p) return p
        }
        const sc = e.startupClass ? String(e.startupClass).toLowerCase() : ""
        if (sc) {
            for (const sib of (root.iconsByStartupClass[sc] || [])) {
                if (!sib || sib === e || !sib.icon) continue
                const sic = String(sib.icon)
                const sp = sic.charAt(0) === "/" ? FileUrl.of(sic) : Quickshell.iconPath(sic, true)
                if (sp) return sp
            }
        }
        const cats = e.categories || []
        if (ic === "system-file-manager" || (Array.isArray(cats) && cats.indexOf("FileManager") >= 0)) {
            for (const cand of ["folder", "inode-directory", "folder-symbolic"]) {
                const fp = Quickshell.iconPath(cand, true)
                if (fp) return fp
            }
        }
        return ""
    }
    function iconFor(id) { return root.iconForEntry(root.entryFor(id)) }
    // AppImages become desktop entries (tools/appimage-sync.py writes chameleon-appimage-*.desktop), so the launcher
    // search and the pinned-apps picker list them like any installed app. Runs on demand when the
    // launcher opens, if explicitly enabled (at most every 5 minutes); DesktopEntries reloads on its own when the applications folder changes.
    property double _lastAppImageSync: 0
    property string appImageSyncStatus: ""
    readonly property bool appImageSyncBusy: appImageSync.running
    function syncAppImages() {
        if (ShellState.safeMode || ShellState.layout.appImageAutoRegister !== true) return
        if (appImageSync.running || Date.now() - root._lastAppImageSync < 300000) return
        root._lastAppImageSync = Date.now()
        root.appImageSyncStatus = qsTr("Scanning…")
        appImageSync.running = true
    }
    property Process appImageSync: Process {
        command: ["python3", "-I", Quickshell.shellDir + "/tools/appimage-sync.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text.trim())
                    const count = key => Array.isArray(r[key]) ? r[key].length : 0
                    root.appImageSyncStatus = r.error ? String(r.error).slice(0,200) :
                        qsTr("%1 registered · %2 retained · %3 skipped · %4 removed").arg(count("written")).arg(count("kept")).arg(count("skipped")).arg(count("removed")) + (r.partial ? qsTr(" · partial scan") : "")
                } catch (e) { root.appImageSyncStatus = qsTr("No valid scan report") }
            }
        }
        onExited: code => { if (code !== 0) root.appImageSyncStatus = qsTr("Registration failed (%1)").arg(code) }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) console.warn("chameleon:", text.trim()) }
    }
    property Connections _launcherWatch: Connections {
        target: Ui
        function onLauncherOpenChanged() { if (Ui.launcherOpen) root.syncAppImages() }
    }

    // Every app the shell opens goes through tools/app-run.sh: its own scope, so restarting the shell never closes it
    // (chameleon-e9o). DesktopEntry.execute() does neither that nor Terminal=true: btop or nvim started unseen.
    function start(entry) {
        const cmd = entry?.command || [], dir = String(entry?.workingDirectory || "")
        if (!cmd.length) { entry?.execute(); return }
        Quickshell.execDetached([Quickshell.shellDir + "/tools/app-run.sh"].concat(dir ? ["--dir", dir] : [], entry.runInTerminal ? ["--term"] : [], cmd))
    }
    // a file, a folder or an address, in the app that opens it
    function open(target) { if (target) Quickshell.execDetached([Quickshell.shellDir + "/tools/app-run.sh", "xdg-open", String(target)]) }
    function terminal(dir) { Quickshell.execDetached([Quickshell.shellDir + "/tools/app-run.sh"].concat(dir ? ["--dir", String(dir)] : [], ["--term"])) }

    function launch(id) {
        if (typeof id !== "string" || !id.trim() || id.startsWith("-")) return
        const e = root.entryFor(id)
        if (e) {
            try { root.start(e); return } catch (err) { console.warn("chameleon: app launch failed:", id, err) }
        }
        Quickshell.execDetached([Quickshell.shellDir + "/tools/app-run.sh", "gtk-launch", id])
    }
}
