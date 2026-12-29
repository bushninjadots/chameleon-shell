pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "Milkdrop.js" as M

// Milkdrop — the real MilkDrop presets for the visualiser screen: an extra (tools/milkdrop.sh, the installer's tick box), so
// they may not be there. It keeps the list, which one is on, what was on before, and your favourites
// ($XDG_STATE_HOME/chameleon/milkdrop.json). Nothing is read while nobody needs it (`users`).
Singleton {
    id: root
    property int users: 0
    readonly property string dir: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/chameleon/milkdrop"
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/chameleon"
    readonly property string tool: Quickshell.shellDir + "/tools/milkdrop.sh"
    property bool settled: false                 // it is known whether they are there
    property var all: []
    readonly property bool there: all.length > 0
    readonly property int pack: all.filter(p => !M.isOwn(p.path)).length
    readonly property var folders: M.folders(all)

    property var favourites: ({})
    property var bad: ({})                       // presets the engine could not draw: left out
    property string only: ""                     // "" everything, "*" the favourites, or a folder
    property bool shuffle: true
    property string current: ""
    readonly property string name: M.parse(root.current)[0]?.name ?? ""
    readonly property string covers: (Quickshell.env("XDG_RUNTIME_DIR") || root.stateDir) + "/chameleon-covers"     // the song's cover, for the program to read
    readonly property var pool: M.pool(all, only, favourites)
    property var _past: []                       // what was on, and where in it we are
    property int _at: -1

    function file(path) { return M.isOwn(path) ? Quickshell.shellDir + "/tools/milkdrop/presets/" + path.slice(M.COVER.length + 1) : root.dir + "/presets/" + path }
    function inks(colours) { return M.inks(colours) }
    function hand(p) { return M.hand(p) }
    function play(path) {
        if (!path) return
        root._past = root._past.slice(0, root._at + 1).concat([path]).slice(-300)
        root._at = root._past.length - 1
        root.current = path
        root.save()
    }
    function next() {
        if (root._at < root._past.length - 1) { root._at++; root.current = root._past[root._at]; return }
        root.play(M.following(root.pool.length ? root.pool : root.all, root.current, root.shuffle, root._past, root.bad, Math.random()))
    }
    function move(by) {
        if (by > 0) return root.next()
        if (root._at > 0) { root._at--; root.current = root._past[root._at] }
    }
    function narrow(to) {
        root.only = to
        if (to && !root.pool.some(p => p.path === root.current)) root.play(M.following(root.pool, "", root.shuffle, root._past, root.bad, Math.random()))
        root.save()
    }
    function mix(on) { root.shuffle = on; root.save() }
    function liked(path) { return root.favourites[path] === true }
    function like(path) {
        const f = Object.assign({}, root.favourites)
        if (f[path]) delete f[path]; else if (path) f[path] = true
        root.favourites = f
        root.save()
    }
    function spoil(path) { root.bad = Object.assign({}, root.bad, { [path]: true }); root.save() }
    // in a terminal: it may ask for a password
    function fetch() { Quickshell.execDetached([Quickshell.shellDir + "/tools/app-run.sh", "--term", root.tool, "setup"]) }

    // ── files ──
    property bool _read: false                   // the file with the favourites was read, or there is none
    property bool _torn: false                   // it is there, but no use: never written over
    function save() {
        if (!root._read || root._torn) return
        store.setText(M.write({ favourites: root.favourites, bad: root.bad, last: root.current, only: root.only, shuffle: root.shuffle }))
    }
    function begin() {                           // both files are in
        if (!root._read || !listFile.known) return
        if (root.there && !root.all.some(p => p.path === root.current)) root.current = ""
        if (root.there && !root.current) root.next()
        else if (root.there && root._at < 0) { root._past = [root.current]; root._at = 0 }
        root.settled = true
    }
    onUsersChanged: if (users > 0 && !root._read) Quickshell.execDetached(["mkdir", "-p", root.stateDir])
    FileView {
        id: listFile
        property bool known: false
        path: root.users > 0 ? root.dir + "/list" : ""
        printErrors: false
        watchChanges: true                       // it appears when they have been downloaded
        onFileChanged: reload()
        onLoaded: { const pack = M.parse(text()); root.all = pack.length ? M.OWN.concat(pack) : []; known = true; root.begin() }
        onLoadFailed: { if (path === "") return; root.all = []; known = true; root.begin() }
    }
    FileView {
        id: store
        path: root.users > 0 || root._read ? root.stateDir + "/milkdrop.json" : ""
        printErrors: false
        atomicWrites: true
        onLoaded: {
            if (root._read) return
            const s = M.read(text())
            if (!s) { root._torn = true; console.warn("chameleon: milkdrop.json can't be read:", path) }
            else { root.favourites = s.favourites; root.bad = s.bad; root.only = s.only; root.shuffle = s.shuffle; root.current = s.last }
            root._read = true
            root.begin()
        }
        onLoadFailed: e => {
            if (root._read || path === "") return
            root._torn = e !== FileViewError.FileNotFound
            root._read = true
            root.begin()
        }
        onSaveFailed: e => console.warn("chameleon: milkdrop.json was not saved:", FileViewError.toString(e))
    }
}
