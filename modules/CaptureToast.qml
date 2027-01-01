pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import "stash/StashPlacement.js" as Placement
import "bar/BarKeys.js" as BarKeys

// CaptureToast — bottom-right result toast for CaptureService: screenshots (the picture, which can be dragged out, and what to do
// with it), finished recordings, Song ID results when the launcher is closed, and amber errors (no recorder, capture failed,
// lens upload failed). 6 s, paused while hovered. A screenshot streams here from where it was taken, and runs down when it leaves
// (services/InkFlight); Stash and Pin send it on the same way.
// shell.qml IPC keeps `capture(mode)`, which forwards to CaptureService.shot(mode).
Scope {
    id: root

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    readonly property bool cockpit: (ShellState.bar("top").shape || "") === "notch"

    property bool toastVisible: false
    property var origin: null                // where the screenshot was taken: { screen, rect }; null when not known
    property bool pictureIn: true            // its ink has landed
    property bool stashing: false
    readonly property alias toastWindow: win     // QA hook: the pet corner harness reads its margins
    property string kind: "shot"             // shot | rec | song | error
    property string filePath: ""
    property string title: ""
    property string detail: ""
    property int durationMs: 6000
    property real remainingMs: durationMs

    function capture(mode) { CaptureService.shot(mode || "region", 0) }
    function show(k, path, t, d, ms) {
        flyIn.stop(); stashing = false
        kind = k; filePath = path || ""; title = t; detail = d || ""
        durationMs = ms || 6000; remainingMs = durationMs; toastVisible = true
    }
    function dismiss() { toastVisible = false }
    // left alone or closed: the picture runs down
    function leave() {
        if (kind === "shot" && pictureIn && toastVisible)
            InkFlight.fly({ screen: win.screen.name, from: win.pictureRect(), face: Placement.fileFace(filePath), fall: true, ms: 620, radFrom: Theme.corner(5) })
        dismiss()
    }
    function shotTaken(path) {
        const where = CaptureService.lastWhere, full = where.startsWith("screen ") ? Quickshell.screens.find(s => s.name === where.slice(7)) : null
        origin = full ? { screen: full.name, rect: Qt.rect(0, 0, full.width, full.height) } : Placement.onScreen(where, Quickshell.screens)
        pictureIn = !(origin && InkFlight.able)
        show("shot", path, qsTr("Copied to clipboard"))
        if (!pictureIn) flyIn.restart()
    }
    Timer {     // the ink's layer has to appear after the toast to lie over it
        id: flyIn
        interval: 50
        onTriggered: InkFlight.fly({ screen: win.screen.name, from: root.origin.rect, to: win.pictureRect(), face: Placement.fileFace(root.filePath), hole: true,
                                     ms: root.origin.rect.width >= win.screen.width ? 780 : 660, radTo: Theme.corner(5), done: () => { root.pictureIn = true } })
    }
    function stash() {
        if (stashing) return
        stashing = true
        StashService.addUrls([Placement.fileFace(filePath).value], false, { screen: win.screen.name, rect: win.pictureRect(), left: flew => {
            root.stashing = false
            if (flew) { root.dismiss(); return }
            root.title = qsTr("Saved to the Stash"); root.remainingMs = 1800
        } })
    }
    function pin() {
        // back to where it was taken; a picture that fills the screen gets the usual small pin
        const o = origin, small = o && o.rect.width < win.screen.width * 0.8 && o.rect.height < win.screen.height * 0.8
        Ui.pinSnip(filePath, small && InkFlight.able ? { screen: o.screen, rect: o.rect, from: win.pictureRect() } : null)
        dismiss()
    }
    function folderOf(p) { return p.replace(/\/[^\/]*$/, "") }

    Connections {
        target: CaptureService
        function onSaved(k, path) { if (k === "shot") root.shotTaken(path); else root.show(k, path, qsTr("Recording saved")) }
        function onShooting() { root.dismiss() }
        function onFailed(message) { root.show("error", "", message, "", 4500) }
        function onSong(title, artist) { if (!Ui.launcherOpen) root.show("song", "", title, artist) }
    }
    Connections {
        target: StashService
        function onRefused(entry, origin) { if (root.stashing) root.show("error", "", StashService.status, "", 4500) }
    }
    Binding { target: CaptureService; property: "onScreen"; value: root.toastVisible }
    Connections {
        target: LensService
        function onFailed(message) { root.show("error", "", message, "", 4500) }
    }

    component Label: Text {
        textFormat: Text.PlainText
        color: Theme.text
        font.family: Theme.font; font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeRead; font.weight: Font.Bold; font.letterSpacing: 0.4
    }
    component Act: Rectangle {
        id: act
        property string text: ""
        property string hint: ""
        signal hit()
        width: actT.implicitWidth + 16; height: 24; radius: Theme.corner(5)
        color: actM.containsMouse ? Theme.signal : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
        border.width: 1; border.color: actM.containsMouse ? Theme.signal : Theme.outlineOf(Theme.text, 0.16)
        InkPointerReaction { radius: parent.radius; showRail: false }
        Label { id: actT; anchors.centerIn: parent; text: act.text; color: actM.containsMouse ? Theme.base : Theme.text; font.pixelSize: Theme.sizeRead; font.letterSpacing: 0 }
        MouseArea { id: actM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: act.hint || act.text; onClicked: act.hit() }
        ChameleonTooltip { visible: act.hint !== "" && actM.containsMouse; text: act.hint }
    }

    PanelWindow {
        id: win
        objectName: "captureWin"
        visible: root.toastVisible
        screen: Quickshell.screens.find(s => root.kind === "shot" && root.origin && s.name === root.origin.screen) || root.screenNow
        readonly property bool playerBottomRight: (ShellState.layout.inkwell || {}).enabled === true && ShellState.layout.inkwell.place === "bottom-right" && ShellState.layout.inkwell.closed !== "hidden"
        anchors { bottom: true; left: win.playerBottomRight; right: !win.playerBottomRight }
        // placed from the screen's own edges, so the ink knows where the picture is; clears the bars and the desk pet
        readonly property var rail: ShellState.bar(win.playerBottomRight ? "left" : "right")
        readonly property int side: 16 + ShellState.bezelWidth + (BarKeys.railActive(win.rail) ? (Number(win.rail.width) || 38) + (Number(win.rail.gapsOut) || 6) : 0)
        margins { bottom: Math.max(ShellState.bottomBarReservedHeight, ShellState.bezelWidth) + 18 + Ui.petLift(win.screen) - room; left: win.side - room; right: win.side - room }
        exclusionMode: ExclusionMode.Ignore
        function pictureRect() {
            const p = thumb.mapToItem(null, 0, 0)
            const box = Qt.rect((win.playerBottomRight ? win.margins.left : win.screen.width - win.margins.right - win.implicitWidth) + p.x, win.screen.height - win.margins.bottom - win.implicitHeight + p.y, thumb.width, thumb.height)
            return Placement.fit(root.origin ? root.origin.rect.width : thumb.implicitWidth, root.origin ? root.origin.rect.height : thumb.implicitHeight, box)
        }
        readonly property real room: Shadows.room      // around the panel, for its shadow
        implicitWidth: 440 + 2 * room
        implicitHeight: Math.max(64, Math.round(col.implicitHeight + 24)) + 2 * room
        mask: Region { item: card }
        color: "transparent"
        WlrLayershell.namespace: "chameleon-capture"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Timer {
            interval: 100; repeat: true
            running: win.visible && !hov.hovered && !picture.Drag.active
            onTriggered: { root.remainingMs -= 100; if (root.remainingMs <= 0) root.leave() }
        }

        PanelShadows { part: "notes" }
        AdaptiveContainer {
            id: card; casts: true
            anchors { fill: parent; margins: win.room }
            contrastZone: win.playerBottomRight ? "bl" : "br"
            fillMode: "glass"
            radius: Theme.corner(10)
            chamfer: 0
            panelOpacity: inh("opacity", 0.86)
            borderMode: root.kind === "error" ? "accent" : "hairline"

            readonly property color accentTone: root.kind === "error" ? Theme.warning : root.kind === "song" ? Theme.signal : Theme.nominal

            Rectangle {
                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 10; rightMargin: 10; topMargin: 1 }
                height: 1; visible: !ShellState.lineless; color: Theme.glassSheenTop
            }
            Rectangle {
                anchors { left: parent.left; leftMargin: 1; verticalCenter: parent.verticalCenter }
                width: 2.5; height: Math.max(24, parent.height - 16); radius: 1.5
                color: card.accentTone
            }
            InkPointerReaction { anchors.fill: parent; radius: Theme.corner(10); showRail: false }
            PointerInkLayer { anchors.fill: parent; z: 20; active: win.visible }

            Item {
                anchors { fill: parent; leftMargin: 12; rightMargin: 12; topMargin: 12; bottomMargin: 12 }
                HoverHandler { id: hov; blocking: false }

                ColumnLayout {
                    id: col
                    width: parent.width
                    spacing: 6
                    HazardBar {
                        visible: root.kind === "error"
                        variant: "warning"
                        Layout.fillWidth: true
                        Layout.preferredHeight: 6
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Rectangle {
                            id: picture
                            property var shot: null          // keeps the drag picture alive
                            visible: root.kind === "shot" && root.filePath.length > 0
                            implicitWidth: 148; implicitHeight: 96; radius: Theme.corner(6)
                            color: Theme.base; border.width: 1; border.color: Theme.outlineOf(Theme.text, 0.16)
                            Drag.dragType: Drag.Automatic
                            Drag.supportedActions: Qt.CopyAction
                            Drag.mimeData: { "text/uri-list": Placement.fileFace(root.filePath).value + "\r\n" }
                            Drag.imageSource: picture.shot ? picture.shot.url : ""
                            Drag.hotSpot: Qt.point(74, 48)
                            Drag.active: drag.active
                            Drag.onDragFinished: action => {
                                if (action !== Qt.IgnoreAction) root.dismiss()
                                drag.enabled = false         // the button's release went to the other window
                                Qt.callLater(() => { drag.enabled = true })
                            }
                            Image {
                                id: thumb
                                anchors.fill: parent; anchors.margins: 2
                                opacity: root.pictureIn ? 1 : 0
                                source: root.kind === "shot" && root.filePath ? Placement.fileFace(root.filePath).value : ""
                                sourceSize.width: 288
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true; cache: false
                            }
                            Accessible.role: Accessible.Button
                            Accessible.name: qsTr("Open image, or drag it into another window")
                            Accessible.onPressAction: picture.open()
                            function open() { AppCatalog.open(root.filePath); root.dismiss() }
                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                            PointHandler { onActiveChanged: if (active) thumb.grabToImage(result => { picture.shot = result }) }
                            DragHandler { id: drag; target: null }
                            TapHandler { onTapped: picture.open() }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3
                            RowLayout {
                                Layout.fillWidth: true
                                Label {
                                    Layout.fillWidth: true; elide: Text.ElideRight
                                    text: root.kind === "error" ? "[!] " + root.title : root.title
                                    color: card.accentTone
                                    font.pixelSize: root.kind === "song" ? Theme.sizeMd : Theme.sizeRead
                                }
                                Item {
                                    Layout.preferredWidth: 20; Layout.preferredHeight: 20
                                    Label { anchors.centerIn: parent; text: "×"; color: closeM.containsMouse ? Theme.signal : Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                                    MouseArea { id: closeM; anchors.fill: parent; anchors.margins: -2; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Dismiss"); onClicked: root.leave() }
                                }
                            }
                            Label {
                                visible: text.length > 0
                                Layout.fillWidth: true; elide: Text.ElideMiddle
                                text: root.kind === "song" ? root.detail : root.filePath.replace(/^.*\//, "")
                                color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium
                            }
                            Item { Layout.fillHeight: true }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 4
                                visible: root.kind !== "error"
                                Act { visible: root.kind === "shot"; text: qsTr("Copy")
                                      onHit: { Quickshell.execDetached([Quickshell.shellDir + "/tools/copy-image.sh", root.filePath]); root.title = qsTr("Image copied"); root.remainingMs = root.durationMs } }
                                Act { visible: root.kind === "shot"; text: qsTr("Stash"); onHit: root.stash() }
                                Act { visible: root.kind === "shot"; text: qsTr("Pin")
                                      onHit: root.pin() }
                                Act { visible: root.kind === "shot"; text: qsTr("Annotate")
                                      onHit: { Quickshell.execDetached([Quickshell.shellDir + "/tools/edit-capture.sh", root.filePath, root.filePath.replace(/\.png$/, "-edit.png")]); root.dismiss() } }
                                Act { visible: root.kind === "rec"; text: qsTr("Open"); onHit: { AppCatalog.open(root.filePath); root.dismiss() } }
                                Act { visible: root.kind !== "song"; text: qsTr("Copy path")
                                      onHit: { Quickshell.execDetached(["wl-copy", "--", root.filePath]); root.title = qsTr("Path copied"); root.remainingMs = root.durationMs } }
                                Act { visible: root.kind === "song"; text: qsTr("Copy")
                                      onHit: { Quickshell.execDetached(["wl-copy", "--", root.title + (root.detail ? " — " + root.detail : "")]); root.dismiss() } }
                                Act { visible: root.kind !== "song"; text: qsTr("Folder"); onHit: { AppCatalog.open(root.folderOf(root.filePath)); root.dismiss() } }
                                Act { visible: root.kind === "shot" && CaptureService.hasLens; text: qsTr("Lens")
                                      onHit: { root.dismiss(); Ui.launcherLensPending = true; CaptureService.lens(root.filePath) } }
                                Act { visible: root.kind === "shot"; text: qsTr("Google Lens"); hint: qsTr("Sends this picture to Google Lens")
                                      onHit: { CaptureService.webLens(root.filePath); root.dismiss() } }
                            }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 2; radius: 1
                        color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.1)
                        Rectangle {
                            width: Math.max(0, Math.round(parent.width * (root.remainingMs / root.durationMs)))
                            height: 2; radius: 1
                            color: card.accentTone
                        }
                    }
                }
            }
        }
    }
}
