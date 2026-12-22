import QtQuick
import Quickshell
import Quickshell.Io
import "./StateHelpers.js" as H
import "./StateValidator.js" as V

// StateStore — the disk side of ShellState: the five state/*.json FileViews, 200ms debounced atomic writes, three
// retries per file, and reloads of external edits only once nothing is pending. Split out of ShellState.qml for its
// line ceiling; ShellState forwards the public names (saveErrors, pendingWrites, scheduleSave, retryFailedSaves).
QtObject {
    id: store
    required property var host
    readonly property int saveDebounceMs: 200

    property var dirty: ({})
    property var saving: ({})
    property var saveErrors: ({})
    property var saveAttempts: ({})
    readonly property bool pendingWrites: Object.keys(dirty).length > 0 || Object.keys(saving).length > 0
    readonly property bool writing: Object.keys(saving).length > 0
    readonly property bool hudReady: hudFile.ready

    function scheduleSave(file) {
        if (V.files.indexOf(file) < 0) return
        host.editGeneration++
        if (host.safeMode) return
        const d = Object.assign({}, dirty); d[file] = true; dirty = d
        const a = Object.assign({}, saveAttempts); delete a[file]; saveAttempts = a
        saveTimer.restart()
    }
    function retryFailedSaves() {
        saveAttempts = ({})
        saveTimer.restart()
    }
    function _finishSave(file, error) {
        const s = Object.assign({}, saving); delete s[file]; saving = s
        const errors = Object.assign({}, saveErrors), attempts = Object.assign({}, saveAttempts)
        if (error) {
            errors[file] = String(error)
            attempts[file] = (attempts[file] || 0) + 1
            const d = Object.assign({}, dirty); d[file] = true; dirty = d
            if (attempts[file] < 3) retryTimer.restart()
        } else {
            delete errors[file]; delete attempts[file]
            if (dirty[file]) saveTimer.restart()
        }
        saveErrors = errors; saveAttempts = attempts
        if (!error && !dirty[file]) Qt.callLater(() => { if (!store.dirty[file] && !store.saving[file]) store._reloadDomain(file) })
    }
    function _views() { return { theme: themeFile, geometry: geometryFile, layout: layoutFile, hud: hudFile, hypr: hyprFile } }
    function _reloadDomain(file) {
        const view = _views()[file]
        if (view && !dirty[file] && !saving[file] && view.externalPending) { view.externalPending = false; view.reload() }
    }
    function _flushPending() {
        const files = _views()
        for (const f of Object.keys(dirty)) {
            if (!files[f] || saving[f] || (saveAttempts[f] || 0) >= 3) continue
            const d = Object.assign({}, dirty); delete d[f]; dirty = d
            const s = Object.assign({}, saving); s[f] = true; saving = s
            try {
                files[f].write(JSON.stringify(Object.assign({ version: host.schemaVersion }, host[f]), null, 2) + "\n")
            } catch (e) { _finishSave(f, String(e)) }
        }
    }
    property Timer saveTimer: Timer { interval: store.saveDebounceMs; onTriggered: store._flushPending() }
    property Timer retryTimer: Timer { interval: 1500; onTriggered: store._flushPending() }

    component StateFile: FileView {
        required property string name
        property bool ready: false
        property bool externalPending: false
        property string onDisk: ""   // the text last loaded or saved
        // setText() with the text FileView already holds emits neither saved() nor saveFailed(), so `saving` would stick.
        // Already on disk: done. Held after a failed write: one more newline makes the retry a real write.
        function write(out) {
            if (out === onDisk) { store._finishSave(name, ""); return }
            setText(out === text() ? out + "\n" : out)
        }
        onLoaded: onDisk = text()
        onLoadFailed: onDisk = ""
        readonly property bool canPublish: !store.host.safeMode && !store.dirty[name] && !store.saving[name]
        path: store.host.safeMode ? "" : store.host.dir + "/" + name + ".json"
        watchChanges: !store.host.safeMode; printErrors: false; atomicWrites: true
        // Never replace live unsaved changes with a stale disk copy.
        onFileChanged: {
            if (canPublish) reload()
            else externalPending = true
        }
        onSaved: { onDisk = text(); store._finishSave(name, "") }
        onSaveFailed: (error) => {
            console.warn("chameleon: failed to save", path, "error", error)
            store._finishSave(name, String(error) || "unknown write error")
        }
    }
    property StateFile themeFile: StateFile { name: "theme"
        onLoaded: { ready = true; if (canPublish) store.host.publishLoaded("theme", store.host.parse(this, store.host.defaultTheme)); store.host.themeLoaded = true }
        onLoadFailed: { ready = true; store.host.themeLoaded = true } }
    property StateFile geometryFile: StateFile { name: "geometry"
        onLoaded: {
            ready = true
            if (canPublish) { const g = store.host.parse(this, store.host.defaultGeometry); const migrated = H.stripRetiredGeometry(g); store.host.publishLoaded("geometry", g); if (migrated) store.scheduleSave("geometry") }
            store.host._geometryReady = true
        }
        onLoadFailed: { ready = true; store.host._geometryReady = true } }
    property StateFile hudFile: StateFile { name: "hud"
        onLoaded: { ready = true; if (canPublish) store.host.publishLoaded("hud", store.host.parse(this, store.host.defaultHud)) }
        onLoadFailed: ready = true }
    property StateFile hyprFile: StateFile { name: "hypr"
        onLoaded: { ready = true; if (canPublish) store.host.publishLoaded("hypr", store.host.parse(this, store.host.defaultHypr)); store.host._hyprReady = true }
        onLoadFailed: { ready = true; store.host._hyprReady = true } }
    property StateFile layoutFile: StateFile { name: "layout"
        onLoaded: {
            ready = true
            if (canPublish) { const next = store.host.parse(this, store.host.defaultLayout); const migrated = H.normalizeLayout(next); store.host.publishLoaded("layout", next); if (migrated) store.scheduleSave("layout") }
            store.host.loaded = true
        }
        onLoadFailed: { ready = true; store.host.loaded = true } }
}
