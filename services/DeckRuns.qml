pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "deck/DeckRank.js" as Rank

// DeckRuns — the Command Deck's History: what you ran from it, how it ended and its last lines. tools/deck-log.py writes
// the list (~/.local/state/chameleon/deck-runs.json); it is read again when the deck opens and when it changes.
Singleton {
    id: root
    property var runs: []
    property double now: Date.now()
    readonly property var items: runs.map(r => Rank.runItem(r, now))

    function clear() { runs = []; file.setText("{\"runs\": []}\n") }
    Connections { target: Ui; function onDeckOpenChanged() { if (Ui.deckOpen) { root.now = Date.now(); file.reload() } } }
    FileView {
        id: file
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/chameleon/deck-runs.json"
        printErrors: false; atomicWrites: true; watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const j = JSON.parse(text())
                root.now = Date.now()
                root.runs = j.runs.filter(r => r && r.at && typeof r.command === "string" && r.name)
            } catch (e) {}
        }
    }
}
