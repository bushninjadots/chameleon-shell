import QtQuick
import Quickshell
import qs.services
import "../bento/BentoLogic.js" as BentoLogic

// BarBentoHost — the Bento Control Center loader of a bar or a corner piece: open / toggle / close-animation hand-off and the
// one-beat delayed load after the bar's keyboard grab lets go. The panel is built once, hidden, soon after the bar
// starts and then kept (BentoPark: parked = hidden and idle), so opening it never waits for a build. The view state
// (bentoView, bentoKeyboardOpened) stays on the bar so modules, IPC and QA read it there.
Item {
    id: host
    required property var bar
    readonly property var panel: bentoLoader.item
    visible: false

    function open(view) {
        if (panel && panel.closing) panel.cancelClose()
        if (!bar.bentoView) bar.syncBentoHost?.()
        bar.bentoView = BentoLogic.normalizeView(view) || "home"
    }
    function toggle(view) {
        if (panel && panel.closing) {      // pressed again mid-close: reopen (on the asked view, if any)
            panel.cancelClose()
            const want = BentoLogic.normalizeView(view)
            if (want) bar.bentoView = want
            return
        }
        const next = BentoLogic.toggleView(bar.bentoView, view)
        if (!bar.bentoView && next !== "") bar.syncBentoHost?.()
        if (next === "" && panel && !Theme.reducedMotion) panel.requestClose()
        else bar.bentoView = next
    }
    // its button is in a section, in a notch or on a face of the prism; a corner piece says so itself
    property bool wanted: {
        const c = bar.cfg || {}, lists = [c.left, c.center, c.right].concat((c.notches || []).map(n => n.modules), c.prism?.enabled ? (c.prism.faces || []).map(f => f.keys) : [])
        return lists.some(l => l && Array.from(l).indexOf("bento") >= 0)
    }
    property bool shut: true                       // the last view was "": this open is a fresh one
    function build(keys) { bentoLoader.setSource("../BentoControlCenter.qml", { bar: host.bar, keyboardOpened: keys }) }
    Timer { interval: 4000; running: host.wanted && host.bar.visible && !Ui.editMode && !bentoLoader.item; onTriggered: host.build(false) }
    function load() { if (bar.bentoView && !bentoLoader.item) host.build(host.bar.bentoKeyboardOpened) }

    // Wait one short beat after releasing the bar keyboard grab so Hyprland doesn't clear Bento's new focus grab
    Timer { id: popupSwap; interval: 80; onTriggered: host.load() }
    Loader { id: bentoLoader; onStatusChanged: if (status === Loader.Error) { console.warn("chameleon: bento panel failed to load"); host.bar.bentoView = "" } }
    Connections {
        target: host.bar
        function onBentoViewChanged() {
            const b = host.bar, hadKeys = Boolean(b.keyMode)
            const fresh = host.shut
            host.shut = b.bentoView === ""
            if (b.bentoView && fresh && hadKeys) bentoLoader.source = ""      // the keyboard needs a new focus grab: rebuild
            if (b.bentoView && (fresh || !bentoLoader.item)) b.bentoKeyboardOpened = hadKeys
            if (b.bentoView) { Ui.islandPopup = ""; Ui.barKeys = ""; b.popouts?.close() }   // one popup per bar; the popup takes the keys
            // load a turn later: tearing down bar keyboard grab in this same tick can clear Bento's new grab on Hyprland
            if (b.bentoView && !bentoLoader.item) { if (hadKeys) popupSwap.restart(); else Qt.callLater(host.load) }
            else if (!b.bentoView) popupSwap.stop()
        }
    }
}
