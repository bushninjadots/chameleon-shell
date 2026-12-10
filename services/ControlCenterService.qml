pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../modules/bento/ControlCenterLayout.js" as LayoutMath

// ControlCenterService — owns 3-bay card layout, profile/banner preferences, scratchpad notes,
// and image-picker Process state (~/.local/state/chameleon/control-center.json & notes.json).
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string stateDir: home + "/.local/state/chameleon"
    readonly property string configPath: stateDir + "/control-center.json"
    readonly property string notesPath: stateDir + "/notes.json"
    readonly property string userName: Quickshell.env("USER") || "user"
    // HOSTNAME is rarely exported to a systemd user service: fall back to /etc/hostname (hostFile)
    readonly property string hostName: Quickshell.env("HOSTNAME") || _fileHost

    property var bays: ([["profile", "calendar"], ["media", "notes"], ["controls", "telemetry"]])
    property var hidden: []
    property string avatarPath: ""
    property string bannerPath: ""
    property bool syncBannerWithWallpaper: true
    property bool cardBorders: false                                   // a hairline box around each card
    property bool showLyrics: true                                     // synced lyrics under the media player
    property string _fileHost: ""
    property var profile: LayoutMath.normalizeProfile(null)          // { avatar: s|m|l, banner: s|m|l, span: card|wide }
    readonly property var profileMetrics: LayoutMath.profileMetrics(profile)
    readonly property bool wideProfile: profileMetrics.wide && hidden.indexOf("profile") < 0
    property var notes: []
    property string noteSaveError: ""
    property string layoutSaveError: ""      // Control Center layout/profile write failed; the edit stays pending and retries on the next change
    property var quickControls: LayoutMath.defaultQuickControls()
    property string calendarPath: ""
    property string calendarPickError: ""
    property bool faceExists: false
    property bool pickingImage: false
    property string pickError: ""
    property string _pickKind: ""
    property bool _dirReady: false
    property bool _layoutDirty: false
    property bool _notesDirty: false
    property bool _notesLoaded: false        // notes.json read (or missing): only then may a write replace it

    readonly property string effectiveAvatarUrl: toFileUrl(avatarPath) || (faceExists ? toFileUrl(home + "/.face") : "")
    readonly property string effectiveBannerUrl: toFileUrl(bannerPath)

    function toFileUrl(raw) {
        const s = String(raw || "").trim()
        if (!s) return ""
        return s.indexOf("file://") === 0 ? s : ("file://" + s)
    }

    function applyLayoutState(st) {
        bays = st.bays
        hidden = st.hidden
        _layoutDirty = true
        flushTimer.restart()
    }

    // targetIndex is a slot in the bay as shown; the wide profile sits in its stored bay but is drawn above the bays
    function moveCard(cardId, targetBay, targetIndex) {
        const skip = wideProfile && cardId !== "profile" ? "profile" : ""
        const real = LayoutMath.realIndex(bays[targetBay] || [], skip, targetIndex)
        applyLayoutState(LayoutMath.moveCard(bays, hidden, cardId, targetBay, real))
    }

    function moveCardByDelta(cardId, dBay, dSlot) {
        applyLayoutState(LayoutMath.moveCardByDelta(bays, hidden, cardId, dBay, dSlot, wideProfile ? "profile" : ""))
    }

    // the bay as the user sees it (BentoBay)
    function bayCards(index) {
        return LayoutMath.visibleCards(bays[index] || [], wideProfile ? "profile" : "")
    }

    function setShowLyrics(on) {
        showLyrics = Boolean(on)
        _layoutDirty = true
        flushTimer.restart()
    }

    function setCardBorders(on) {
        cardBorders = Boolean(on)
        _layoutDirty = true
        flushTimer.restart()
    }

    function setProfile(key, value) {
        const next = Object.assign({}, profile)
        next[key] = value
        profile = LayoutMath.normalizeProfile(next)
        _layoutDirty = true
        flushTimer.restart()
    }

    function hideCard(cardId) {
        applyLayoutState(LayoutMath.hideCard(bays, hidden, cardId))
    }

    function showCard(cardId, targetBay) {
        applyLayoutState(LayoutMath.showCard(bays, hidden, cardId, targetBay))
    }

    function resetLayout() {
        applyLayoutState(LayoutMath.normalizeLayout(LayoutMath.DEFAULT_BAYS, []))
    }

    function setSyncBanner(on) {
        root.syncBannerWithWallpaper = Boolean(on)
        _layoutDirty = true
        flushTimer.restart()
    }

    function setQuickControl(slot, key) {
        if (slot < 0 || slot >= quickControls.length || !LayoutMath.QUICK_CONTROLS.includes(key)) return
        const next = quickControls.slice()
        const other = next.indexOf(key)
        if (other >= 0) next[other] = next[slot]
        next[slot] = key
        quickControls = next
        _layoutDirty = true
        flushTimer.restart()
    }

    function setCalendarPath(path) {
        calendarPath = String(path || "")
        _layoutDirty = true
        flushTimer.restart()
    }

    function setAvatarPath(path) {
        root.avatarPath = String(path || "").trim()
        _layoutDirty = true
        flushTimer.restart()
    }

    function setBannerPath(path) {
        const clean = String(path || "").trim()
        root.bannerPath = clean
        if (clean) root.syncBannerWithWallpaper = false
        _layoutDirty = true
        flushTimer.restart()
    }

    function pickImage(kind) {
        if (pickingImage || pickerProc.running) return
        _pickKind = kind === "avatar" || kind === "calendar" ? kind : "banner"
        pickError = ""
        calendarPickError = ""
        pickingImage = true
        pickerProc.command = [Quickshell.shellDir + "/tools/pick-image.sh", _pickKind]
        pickerProc.running = true
    }

    function _commitNotes(nextList) {
        notes = LayoutMath.sortNotes(nextList).slice(0, 50)
        _notesDirty = true
        flushTimer.restart()
    }

    function addNote(text) {
        const clean = String(text || "").trim()
        if (!clean) return false
        const id = "n_" + Date.now() + "_" + Math.floor(Math.random() * 1000)
        const next = notes.slice()
        next.unshift({ id: id, text: clean, pinned: false, done: false, updatedAt: Date.now() })
        _commitNotes(next)
        return true
    }

    function updateNote(id, text) {
        const clean = String(text || "").trim()
        const note = notes.find(item => item.id === id)
        if (!clean || !note || note.text === clean) return
        _commitNotes(notes.map(n => n.id === id ? Object.assign({}, n, { text: clean, updatedAt: Date.now() }) : n))
    }

    function toggleNotePin(id) {
        _commitNotes(notes.map(n => n.id === id ? Object.assign({}, n, { pinned: !n.pinned, updatedAt: Date.now() }) : n))
    }

    function toggleNoteDone(id) {
        _commitNotes(notes.map(n => n.id === id ? Object.assign({}, n, { done: !n.done, updatedAt: Date.now() }) : n))
    }

    function deleteNote(id) {
        _commitNotes(notes.filter(n => n.id !== id))
    }

    function _writePending() {
        if (!_dirReady) {
            if (!mkdirProc.running) {
                mkdirProc.command = ["mkdir", "-p", root.stateDir]
                mkdirProc.running = true
            }
            return
        }
        if (_layoutDirty) {
            _layoutDirty = false
            layoutFile.setText(JSON.stringify({
                "version": 1,
                "bays": root.bays,
                "hidden": root.hidden,
                "avatarPath": root.avatarPath,
                "bannerPath": root.bannerPath,
                "syncBannerWithWallpaper": root.syncBannerWithWallpaper,
                "profile": root.profile,
                "cardBorders": root.cardBorders,
                "showLyrics": root.showLyrics,
                "quickControls": root.quickControls,
                "calendarPath": root.calendarPath
            }, null, 2) + "\n")
        }
        if (_notesDirty && _notesLoaded) {   // before the load, writing would wipe the notes already on disk
            _notesDirty = false
            notesFile.setText(JSON.stringify({ version: 1, notes: root.notes }, null, 2) + "\n")
        }
    }

    Timer {
        id: flushTimer
        interval: 200
        onTriggered: root._writePending()
    }

    Process {
        id: mkdirProc
        onExited: code => {
            if (code === 0) {
                root._dirReady = true
                root._writePending()
            } else if (root._notesDirty) root.noteSaveError = qsTr("Could not create the notes folder.")
        }
    }

    FileView {
        id: hostFile
        path: "/etc/hostname"
        preload: true
        printErrors: false
        onLoaded: root._fileHost = text().trim()
    }

    FileView {
        id: faceProbe
        path: root.home + "/.face"
        printErrors: false
        onLoaded: root.faceExists = true
        onLoadFailed: root.faceExists = false
    }

    FileView {
        id: layoutFile
        path: root.configPath
        printErrors: false
        atomicWrites: true
        onSaved: root.layoutSaveError = ""
        onSaveFailed: {
            root._layoutDirty = true
            root.layoutSaveError = qsTr("Control Centre layout could not be saved. Change anything to retry.")
        }
        onLoaded: {
            try {
                const j = JSON.parse(text())
                const norm = LayoutMath.normalizeLayout(j.bays, j.hidden)
                root.bays = norm.bays
                root.hidden = norm.hidden
                if (typeof j.avatarPath === "string") root.avatarPath = j.avatarPath
                if (typeof j.bannerPath === "string") root.bannerPath = j.bannerPath
                if (typeof j.syncBannerWithWallpaper === "boolean") root.syncBannerWithWallpaper = j.syncBannerWithWallpaper
                root.profile = LayoutMath.normalizeProfile(j.profile)
                if (typeof j.cardBorders === "boolean") root.cardBorders = j.cardBorders
                if (typeof j.showLyrics === "boolean") root.showLyrics = j.showLyrics
                root.quickControls = LayoutMath.normalizeQuickControls(j.quickControls)
                if (typeof j.calendarPath === "string") root.calendarPath = j.calendarPath
            } catch (e) {}
        }
    }

    FileView {
        id: notesFile
        path: root.notesPath
        preload: true
        printErrors: false
        atomicWrites: true
        onLoaded: {
            if (root._notesLoaded) return          // our own write echoing back
            try {
                const j = JSON.parse(text())
                if (Array.isArray(j.notes)) {
                    const fromFile = j.notes.filter(n => n && typeof n.id === "string" && typeof n.text === "string")
                    // notes added before the file loaded are kept beside it (they are still dirty and get written next)
                    const ids = {}
                    fromFile.forEach(n => ids[n.id] = true)
                    const early = root._notesDirty ? root.notes.filter(n => !ids[n.id]) : []
                    root.notes = LayoutMath.sortNotes(early.concat(fromFile)).slice(0, 50)
                }
            } catch (e) {}
            root._notesLoaded = true
            if (root._notesDirty) flushTimer.restart()
        }
        onLoadFailed: { root._notesLoaded = true; if (root._notesDirty) flushTimer.restart() }
        onSaved: root.noteSaveError = ""
        onSaveFailed: {
            root._notesDirty = true
            root.noteSaveError = qsTr("Notes could not be saved. Edit or add a note to retry.")
        }
    }

    Process {
        id: pickerProc
        stdout: StdioCollector {
            onStreamFinished: {
                const picked = text.trim()
                if (picked) {
                    if (root._pickKind === "avatar") root.setAvatarPath(picked)
                    else if (root._pickKind === "calendar") root.setCalendarPath(picked)
                    else root.setBannerPath(picked)
                }
            }
        }
        onExited: code => {
            if (code === 3) {
                if (root._pickKind === "calendar") root.calendarPickError = qsTr("Install Zenity or KDialog to choose a calendar.")
                else root.pickError = qsTr("Install Zenity or KDialog to choose an image.")
            }
            root.pickingImage = false
        }
    }
}
