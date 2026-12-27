pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// DeckKeys — shortcuts changed in the Command Deck (modules/deck/DeckRebind.qml). tools/deck-keys.py does the work and
// keeps the list; your Hyprland files are never written, so Hyprland forgets the changes when it loads them again.
// This makes them again then, and when the shell starts.
Singleton {
    id: root
    readonly property bool busy: proc.running
    property bool reapply: false
    signal finished(bool ok, string error)

    function move(desc, from, to, swap) { start(["move", desc, from, to].concat(swap ? ["swap"] : [])) }
    function give(id, name, to, argv) { start(["give", id, name, to].concat(argv)) }      // keys for a deck row
    function take(id) { start(["take", id]) }
    function reset(desc) { start(["reset", desc]) }
    function start(args) {
        if (proc.running) { finished(false, "busy"); return }
        proc.quiet = false
        proc.launch(args)
    }
    function apply() {
        if (proc.running) { reapply = true; return }
        proc.quiet = true
        proc.launch(["apply"])
    }
    function why(error) {
        return ({
            same: qsTr("It already has those keys."),
            taken: qsTr("Those keys belong to something else."),
            unnamed: qsTr("Those keys belong to a shortcut without a name, and so does this one. Give one a name in your Hyprland settings first."),
            gone: qsTr("Hyprland's shortcuts changed meanwhile. Open the deck again."),
            submap: qsTr("These keys also do something in one of your Hyprland modes, so they can only be changed in your Hyprland settings."),
            mouse: qsTr("Mouse shortcuts can only be changed in your Hyprland settings."),
            key: qsTr("Hyprland can't use that key."),
            busy: qsTr("Still working on the last change."),
            hyprland: qsTr("Hyprland did not answer.")
        })[error] || qsTr("Hyprland did not take the new keys, so nothing was changed.")
    }

    Component.onCompleted: startDelay.start()
    Timer { id: startDelay; interval: 400; onTriggered: root.apply() }
    Connections {
        target: Hyprland
        function onRawEvent(e) { if (e.name === "configreloaded") startDelay.restart() }
    }
    Process {
        id: proc
        property bool quiet: false
        property string answer: ""
        function launch(args) { answer = ""; command = ["python3", "-I", Quickshell.shellDir + "/tools/deck-keys.py"].concat(args); running = true }
        stdout: StdioCollector { onStreamFinished: proc.answer = text }
        onExited: code => {
            let got = { ok: false, error: "hyprland" }
            try { got = JSON.parse(proc.answer) } catch (e) {}
            if (!proc.quiet) root.finished(got.ok === true, got.error || "")
            else if (got.error === "refused") Quickshell.execDetached(["notify-send", "-a", "chameleon", qsTr("A changed shortcut went back"),
                qsTr("Hyprland no longer took the keys you chose in the Command Deck, so it has its old ones again.")])
            if (root.reapply) { root.reapply = false; Qt.callLater(root.apply) }
        }
    }
}
