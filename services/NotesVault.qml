pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "notes/NotesWeb.js" as W

// NotesVault — where each note belongs (Home, a project, Misc) and which ones are joined (notes/NotesWeb.js), in notes-vault.json beside
// notes.json. Its own file: notes.json keeps its form, so nothing is lost with an older shell, and a note without an entry here is
// simply in Misc. An entry of a deleted note stays, so its undo brings everything back. Same care as NotesService: nothing is written
// before the file was read, and one that can't be read is never written over (saveError says so). Every change is a small write, done
// at once, so a quit has nothing left to save.
Singleton {
    id: root
    property var vault: W.empty()
    property string saveError: ""
    readonly property var places: W.places(vault, qsTr("Home"), qsTr("Misc"))
    property var spots: ({})                     // where the graph's dots lay last (NotesForce), for this session only
    property string spotsIn: ""                  // and the size of the graph they lay in
    property bool _loaded: false
    property bool _blocked: false
    property string _written: ""                 // our last write: its echo is not an outside edit

    function placeOf(id) { return W.placeOf(vault, id) }
    function nameOf(place) { return (places.find(p => p.id === place) ?? places[places.length - 1]).name }

    // each -> true when it was kept
    function commit(next) {
        if (!next || !_loaded || _blocked) return false
        if (next === vault) return true
        vault = next
        _written = JSON.stringify(next, null, 1) + "\n"
        file.setText(_written)
        return saveError === ""
    }
    function move(id, place) { return places.some(p => p.id === place) && commit(W.move(vault, id, place)) }
    function join(a, b) { return a !== b && commit(W.join(vault, a, b)) }
    function cut(a, b) { return commit(W.cut(vault, a, b)) }
    function addPlace(name) { const r = W.addPlace(vault, name, "p_" + Date.now() + "_" + Math.floor(Math.random() * 1000)); return r.id !== "" && commit(r.vault) ? r.id : "" }        // -> its id, "" when refused
    function renamePlace(id, name) { return commit(W.renamePlace(vault, id, name)) }
    function dropPlace(id) { return commit(W.dropPlace(vault, id)) }

    function _take(raw) {
        let v = null
        try { v = raw.trim() === "" ? W.empty() : W.clean(JSON.parse(raw)) } catch (e) {}
        _blocked = v === null
        saveError = v ? "" : qsTr("PLACES AND CONNECTIONS UNREADABLE · NOT SAVING")
        if (v) vault = v
        _loaded = true
    }
    FileView {
        id: file
        path: NotesService.stateDir + "/notes-vault.json"
        blockLoading: true
        blockWrites: true
        atomicWrites: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { const raw = text(); if (!root._loaded || raw !== root._written) root._take(raw) }
        onLoadFailed: error => {                 // no file yet: an empty vault
            if (error !== FileViewError.FileNotFound) { root._blocked = true; root.saveError = qsTr("PLACES AND CONNECTIONS UNREADABLE · NOT SAVING") }
            root._loaded = true
        }
        onSaved: root.saveError = ""
        onSaveFailed: root.saveError = qsTr("PLACES AND CONNECTIONS NOT SAVED")
    }
}
