import QtQuick
import Quickshell
import Quickshell.Io
import "./StateHelpers.js" as H
import "./StateValidator.js" as V
import "./SaveJournal.js" as J

// StateStore — the disk side of ShellState: the five state/*.json FileViews, 200ms debounced atomic writes, three
// retries per file, and reloads of external edits only once nothing is pending. Split out of ShellState.qml for its
// line ceiling. Two or more files saved together go through SaveJournal.js, so a crash halfway never leaves a mix. ShellState forwards the public names (saveErrors, pendingWrites, scheduleSave, retryFailedSaves).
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
    readonly property bool hudReady: hudFile.ready && (_recovered || host.safeMode)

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
            _landed(file)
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
        if (_batch) { if (!_journalWriting) _writeJournal(); return }        // retry the journal before any settings file is touched
        const files = _views(), batch = {}
        for (const f of Object.keys(dirty)) {
            if (!files[f] || saving[f] || (saveAttempts[f] || 0) >= 3) continue
            const d = Object.assign({}, dirty); delete d[f]; dirty = d
            const s = Object.assign({}, saving); s[f] = true; saving = s
            try { batch[f] = JSON.stringify(Object.assign({ version: host.schemaVersion }, host[f]), null, 2) + "\n" }
            catch (e) { _finishSave(f, String(e)) }
        }
        const names = Object.keys(batch)
        if (!names.length) return
        if (names.length === 1 && !Object.keys(_left).length) { _write(batch); return }
        _doc = J.add(_doc, batch, _onDisk(), _left, Qt.md5)
        _batch = batch
        _writeJournal()
    }
    function _write(batch) {
        const files = _views()
        for (const f of Object.keys(batch)) { try { files[f].write(batch[f]) } catch (e) { _finishSave(f, String(e)) } }
    }

    // ── the journal (SaveJournal.js) ──
    // Never setText() on the journal while it is still writing, nor from its own saved(): FileView then sends saved() once
    // more for the old text, and the settings would be written without a journal behind them. Hence _clearing and callLater.
    property var _doc: null         // what the journal on disk holds
    property var _left: ({})        // its files that have not reached the disk yet
    property var _batch: null       // texts waiting for the journal to be written
    property bool _journalWriting: false
    property bool _clearing: false  // the journal is being emptied: its saved() must never pass for the next change's
    property bool _recovered: false
    function _onDisk() { const v = _views(), out = {}; for (const f of V.files) out[f] = v[f].onDisk; return out }
    function _landed(file) {
        if (!_left[file]) return
        const l = Object.assign({}, _left); delete l[file]; _left = l
        if (!Object.keys(l).length && !_batch) _clearJournal()
    }
    function _clearJournal() { _doc = { id: _doc ? _doc.id : 0, files: {} }; _clearing = true; Qt.callLater(_emptyJournal) }
    function _emptyJournal() { journalFile.setText(J.retryText(journalFile.text(), "{}\n")) }
    function _writeJournal() {
        if (!_batch || _journalWriting || _clearing) return
        _journalWriting = true
        const next = JSON.stringify(_doc) + "\n"
        try { journalFile.setText(J.retryText(journalFile.text(), next)) }
        catch (e) {
            _journalWriting = false
            console.warn("chameleon: could not queue settings journal write; settings remain pending:", e)
            retryTimer.restart()
        }
    }
    // runs once, when the last of the five files is in and before the shell counts them as ready
    function _recover() {
        if (_recovered || host.safeMode || !V.files.every(f => _views()[f].ready)) return
        try { _finishCut() } finally { _recovered = true }
    }
    function _finishCut() {
        const text = journalFile.text(), plan = J.recover(text, _onDisk(), V.files, Qt.md5)
        if (!plan) { if (text.trim() && text.trim() !== "{}") _clearJournal(); return }
        const names = Object.keys(plan.left)
        console.warn("chameleon: finishing a settings change that was cut off:", names.join(", "))
        _doc = plan.doc; _left = plan.left
        const defaults = { theme: host.defaultTheme, geometry: host.defaultGeometry, layout: host.defaultLayout, hud: host.defaultHud, hypr: host.defaultHypr }
        for (const f of names) {
            host.publishLoaded(f, host.parse({ name: f, path: _views()[f].path, text: () => plan.left[f] }, defaults[f]))
            scheduleSave(f)
        }
    }
    property FileView journalFile: FileView {
        path: store.host.safeMode ? "" : store.host.dir + "/pending-save.json"
        blockLoading: true; atomicWrites: true; printErrors: false
        function proceed() {
            if (store._clearing) { store._clearing = false; Qt.callLater(store._writeJournal); return }   // a change may have waited for this
            store._journalWriting = false
            const batch = store._batch
            if (!batch) return
            store._batch = null
            const l = Object.assign({}, store._left); for (const f of Object.keys(batch)) l[f] = true; store._left = l
            store._write(batch)
        }
        onSaved: proceed()
        onSaveFailed: error => {
            if (store._clearing) {
                store._clearing = false
                console.warn("chameleon: completed settings journal could not be cleared; all settings are already saved:", error)
                Qt.callLater(store._writeJournal)
                return
            }
            store._journalWriting = false
            console.warn("chameleon: settings journal write failed; keeping the whole change pending and retrying:", error)
            store.retryTimer.restart()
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
        onLoaded: { ready = true; if (canPublish) store.host.publishLoaded("theme", store.host.parse(this, store.host.defaultTheme)); store._recover(); store.host.themeLoaded = true }
        onLoadFailed: { ready = true; store._recover(); store.host.themeLoaded = true } }
    property StateFile geometryFile: StateFile { name: "geometry"
        onLoaded: {
            ready = true
            if (canPublish) { const g = store.host.parse(this, store.host.defaultGeometry); const migrated = H.stripRetiredGeometry(g); store.host.publishLoaded("geometry", g); if (migrated) store.scheduleSave("geometry") }
            store._recover(); store.host._geometryReady = true
        }
        onLoadFailed: { ready = true; store._recover(); store.host._geometryReady = true } }
    property StateFile hudFile: StateFile { name: "hud"
        onLoaded: { ready = true; if (canPublish) store.host.publishLoaded("hud", store.host.parse(this, store.host.defaultHud)); store._recover() }
        onLoadFailed: { ready = true; store._recover() } }
    property StateFile hyprFile: StateFile { name: "hypr"
        onLoaded: { ready = true; if (canPublish) store.host.publishLoaded("hypr", store.host.parse(this, store.host.defaultHypr)); store._recover(); store.host._hyprReady = true }
        onLoadFailed: { ready = true; store._recover(); store.host._hyprReady = true } }
    property StateFile layoutFile: StateFile { name: "layout"
        onLoaded: {
            ready = true
            if (canPublish) { const next = store.host.parse(this, store.host.defaultLayout); const migrated = H.normalizeLayout(next); store.host.publishLoaded("layout", next); if (migrated) store.scheduleSave("layout") }
            store._recover(); store.host.loaded = true
        }
        onLoadFailed: { ready = true; store._recover(); store.host.loaded = true } }
}
