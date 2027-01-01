pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import qs.modules.customizer
import "../customizer/SettingsNav.js" as Nav
import "ApartMath.js" as AM

// ApartStage — Settings, taken apart (layout.settingsLook "apart"): your desktop comes apart into seven layers. Pick one and
// it lies flat, with its settings in words beside it (SettingsPanel's own pages, in `chassis`). Type anywhere to search. The
// thread along the bottom holds every change. SettingsPanel makes one while Settings is open.
FocusScope {
    id: stage
    required property var panel              // SettingsPanel
    required property var host               // RuntimeCustomizer
    property string mode: "flat"             // flat: the desktop as it is | apart | one: a layer and its words
    property int hot: -1                     // the layer picked out in space
    property bool peek: false                // look at the real desktop, with only the words over it
    property bool settledApart: false        // they have come apart: picking one out moves faster
    property bool leaving: false
    property bool listing: false             // the sheet with the common settings is open (ApartCommon)
    onModeChanged: { if (mode !== "flat") standing = true; listing = false; lens.out() }
    readonly property string section: { const s = host.sectionOf(host.activeTab), all = Nav.sectionsFor(host.activeTab); return s || (all.length ? all[0].v : "") }
    readonly property int cur: AM.layerOf(host.activeTab, section)
    readonly property bool searching: Ui.settingsQuery.trim().length > 0
    readonly property real wordsW: Math.min(640, Math.max(440 * Math.max(1, Theme.textScale), width * 0.27))
    readonly property var room: AM.rooms(Math.max(1, width), Math.max(1, height), Math.max(1, width), Math.max(1, height), wordsW, labels.widest, looks.fits ? looks.implicitWidth : 0, 168 * Theme.textScale)
    readonly property var words: room.words
    readonly property alias shelfRoom: under
    readonly property ApartLens lens: ApartLens { width: stage.width; height: stage.height }
    property point closeAt: Qt.point(0.5, 0.5)       // where "Look closer" looks: the open layer names it
    onCurChanged: lens.out()
    readonly property real closerRoom: nearer.width

    function go(i) { Ui.settingsQuery = ""; Ui.settingsTab = AM.LAYERS[i].open; peek = false; mode = "one"; panel.scrollTop(); Qt.callLater(panel.focusWords) }
    function whole() { Ui.settingsTab = "home"; mode = "one"; panel.scrollTop(); Qt.callLater(panel.focusWords) }
    function back() {
        if (listing) { listing = false; stage.forceActiveFocus(); return }
        if (searching) { Ui.settingsQuery = ""; Ui.settingsIndex = 0; return }
        if (peek) { peek = false; return }
        if (mode === "one" && lens.closer) { lens.out(); return }
        if (mode === "one") { mode = "apart"; hot = -1; stage.forceActiveFocus(); return }
        together()
    }
    function leaveStep() { if (host.countdown > 0 && !peek) host.revert(); else back() }
    function together() {
        if (leaving) return
        leaving = true; hot = -1; settledApart = false; mode = "flat"
        leave.restart()
    }
    Timer { id: leave; interval: Theme.animMs(300); onTriggered: Ui.settingsOpen = false }      // as long as the sheets need to fall together (ApartSheet.glide)
    Timer { id: settle; interval: Theme.animMs(440); running: stage.mode === "apart" && !stage.settledApart; onTriggered: stage.settledApart = true }
    // it comes apart once the sheets that stand for the desktop are there (they are built between the frames); not later
    // than a third of a second
    property bool standing: false
    function _stands() { for (let i = 0; i < sheets.count; i++) { const s = sheets.itemAt(i); if (s && s.building && s.want.o > 0 && s.kind !== "widgets") return false } return true }
    Timer {
        id: start; interval: 16; repeat: true
        property int tries: 0
        onTriggered: {
            if (++tries < 3 || tries < 20 && !stage._stands()) return
            stop(); stage.standing = true
            if (stage.mode === "flat" && !stage.leaving) stage.mode = "apart"
        }
    }
    Component.onCompleted: {
        // it covers the screen: what was open closes, or it would lie over this
        for (const k of Ui.exclusiveOverlays) if (Ui[k]) Ui[k] = false
        Ui.editMode = false; Ui.musicOpen = false; WidgetLayoutService.editMode = false
        ready = true
        if (host.activeTab !== "home" || Ui.settingsJumpCard) { mode = "one"; Qt.callLater(panel.focusWords) }
        else { start.start(); stage.forceActiveFocus() }
    }
    Connections {        // a link into a page from somewhere else
        target: Ui
        function onSettingsTabChanged() { if (Ui.settingsOpen && !stage.leaving && Ui.settingsTab !== "home") stage.mode = "one" }
        function onSettingsJumpCardChanged() { if (Ui.settingsOpen && !stage.leaving && Ui.settingsJumpCard) stage.mode = "one" }
    }
    // what opens over the desktop would open behind this: make way
    readonly property bool other: Ui.exclusiveOverlays.some(k => Ui[k]) || Ui.editMode || Ui.musicOpen || WidgetLayoutService.editMode
    property bool ready: false
    // the page of a layer you point at is built while you look, so opening it does not hold anything up
    function soon(i) { ahead.at = i; if (i >= 0) ahead.restart(); else ahead.stop() }
    onHotChanged: soon(hot)
    Timer { id: ahead; property int at: -1; interval: 90; onTriggered: stage.panel.markVisited(Nav.resolve(AM.LAYERS[at].open).tab) }
    onOtherChanged: if (other && ready) Ui.settingsOpen = false

    function find() { search.take("") }
    // keys that work wherever you are here; also asked by the words (SettingsPanel). true = taken
    // field: the keyboard is in a text field, which keeps its letters and its own undo
    function typed(e, field) {
        const ctrl = e.modifiers & Qt.ControlModifier, n = AM.LAYERS.length
        if (e.key === Qt.Key_Escape) { leaveStep(); return true }
        if (ctrl && (e.key === Qt.Key_K || e.key === Qt.Key_F)) { search.take(""); return true }
        if (field && !(e.modifiers & Qt.AltModifier)) return false
        if (ctrl && e.key === Qt.Key_Z) { thread.go(thread.shown + (e.modifiers & Qt.ShiftModifier ? 1 : -1)); return true }
        if (ctrl && mode === "one" && cur >= 0) {
            if (e.key === Qt.Key_Plus || e.key === Qt.Key_Equal) { lens.by(1.5); return true }
            if (e.key === Qt.Key_Minus) { lens.by(1 / 1.5); return true }
            if (e.key === Qt.Key_0) { lens.out(); return true }
        }
        if (e.modifiers & Qt.AltModifier && e.key >= Qt.Key_1 && e.key < Qt.Key_1 + n) { go(n - 1 - (e.key - Qt.Key_1)); return true }
        if (!ctrl && !(e.modifiers & Qt.AltModifier) && AM.starts(e.text)) { search.take(e.text === "/" ? "" : e.text); return true }
        return false
    }
    Keys.onPressed: e => {
        if (typed(e)) { e.accepted = true; return }
        if (mode !== "apart") return
        const n = AM.LAYERS.length
        if (e.key === Qt.Key_Up || e.key === Qt.Key_Down) { hot = Math.max(0, Math.min(n - 1, (hot < 0 ? (e.key === Qt.Key_Up ? 2 : 4) : hot) + (e.key === Qt.Key_Up ? 1 : -1))); labels.follow(hot); e.accepted = true }
        else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) && hot >= 0) { go(hot); e.accepted = true }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.darker(Theme.base, Theme.isLight ? 1.05 : 1.25)
        opacity: stage.mode === "flat" || stage.peek ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(380); easing.type: Easing.OutCubic } }
    }
    Item {
        id: view
        anchors.fill: parent
        // until every sheet of the desktop is there you see the desktop itself
        opacity: stage.peek || !stage.standing && stage.mode === "flat" ? 0 : 1
        visible: opacity > 0.01
        Behavior on opacity { enabled: stage.mode === "one"; NumberAnimation { duration: Theme.animMs(220) } }

        // the room under the flat sheet, for its shelf (hands/Shelf.qml). Not in the sheet: Qt may stop asking a sheet's
        // children for the mouse where it is outside the sheet
        Item {
            id: under
            z: -1
            width: stage.width * stage.room.one.s
            x: stage.room.one.x - width / 2; y: stage.room.one.y + stage.height * stage.room.one.s / 2 + 14
            height: Math.max(1, stage.height - 64 - y)
        }
        Repeater {
            id: sheets
            model: AM.LAYERS.length
            ApartSheet { required index; stage: stage; z: index }
        }
        Item {
            id: chrome
            anchors.fill: parent
            z: 20
            opacity: stage.mode === "flat" ? 0 : 1
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: Theme.animMs(300) } }

            ApartLabels { id: labels; stage: stage; anchors.fill: parent }
            ApartLooks {
                id: looks
                readonly property bool fits: stage.width >= 1200
                stage: stage
                visible: fits && stage.mode === "apart"
                x: 32; y: parent.height - height - 96
            }
            ApartStack {
                stage: stage
                visible: stage.mode === "one" && stage.room.stack > 0
                anchors { left: parent.left; leftMargin: 24; verticalCenter: parent.verticalCenter }
            }
            Text {
                visible: stage.mode === "apart"
                anchors { left: parent.left; top: parent.top; leftMargin: 32; topMargin: 24 }
                text: qsTr("Settings")
                color: Theme.text
                font { family: Theme.fontDisplay; pixelSize: Theme.sizeXl; weight: Font.DemiBold }
            }
            ApartWord {
                anchors { right: parent.right; top: parent.top; rightMargin: 24; topMargin: 20 }
                visible: stage.mode === "apart"
                text: qsTr("Put it back together")
                hint: qsTr("Closes Settings (Esc)")
                framed: true
                onPicked: stage.together()
            }
            Text {
                visible: stage.mode === "apart" && !stage.searching && stage.host.countdown === 0
                anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - height - 72
                text: qsTr("Pick a layer, or type.")
                color: Theme.textSecondary
                font { family: Theme.font; pixelSize: Theme.sizeText }
            }
            ApartWord {
                id: nearer
                visible: stage.mode === "one" && stage.cur >= 0 && !stage.room.narrow && !stage.searching && !stage.peek
                x: Math.round(stage.room.one.x + stage.width * stage.room.one.s / 2 - width)
                y: Math.round(stage.room.one.y + stage.height * stage.room.one.s / 2 + 8)
                framed: true
                text: stage.lens.closer ? qsTr("See all of it") : qsTr("Look closer")
                hint: qsTr("Makes the picture larger, for thin lines and small corners. Scrolling on it does the same.")
                onPicked: stage.lens.toggle(stage.closeAt)
            }
            ApartThread {
                id: thread
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 32; rightMargin: 32; bottomMargin: 20 }
            }
            ApartSearch {
                id: search
                stage: stage
                anchors { top: parent.top; topMargin: 20 }
                width: Math.min(560, stage.width - (stage.mode === "one" ? 48 : 420 * Theme.textScale))
                x: Math.round(stage.mode === "one" && !stage.room.narrow ? Math.max(24, stage.room.one.x - width / 2) : (stage.width - width) / 2)
            }
            ApartWord {
                visible: stage.mode === "apart" && !stage.searching && !stage.listing
                anchors { horizontalCenter: search.horizontalCenter; top: search.bottom; topMargin: 10 }
                framed: true
                text: qsTr("Common settings")
                hint: qsTr("Everything people look for, on one sheet")
                onPicked: stage.listing = true
            }
            MouseArea { anchors.fill: parent; z: 1; visible: stage.listing; Accessible.ignored: true; onClicked: stage.listing = false }
            Loader {
                z: 2
                active: stage.listing
                x: Math.round((stage.width - width) / 2); y: search.y + search.height + 12
                sourceComponent: ApartCommon { stage: stage }
            }
        }
        AutoRevertStrip {
            z: 30
            visible: countdown > 0
            anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - height - 68
            countdown: stage.host.countdown
            riskText: stage.host.riskText
            onKeep: stage.host.keep()
            onRevert: stage.host.revert()
        }
    }
}
