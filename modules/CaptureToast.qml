pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// CaptureToast — bottom-right result toast for CaptureService: screenshots (thumbnail, W×H, ANNOTATE · COPY ·
// FOLDER · LENS · GOOGLE LENS), finished recordings (OPEN · FOLDER · COPY PATH), Song ID results when the launcher
// is closed, and amber errors (no recorder, capture failed, lens upload failed). 6 s, paused while hovered.
// shell.qml IPC keeps `capture(mode)`, which forwards to CaptureService.shot(mode).
Scope {
    id: root

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    readonly property bool cockpit: (ShellState.bar("top").shape || "") === "notch"

    property bool toastVisible: false
    readonly property alias toastWindow: win     // QA hook: the pet corner harness reads its margins
    property string kind: "shot"             // shot | rec | song | error
    property string filePath: ""
    property string title: ""
    property string detail: ""
    property int durationMs: 6000
    property real remainingMs: durationMs

    function capture(mode) { CaptureService.shot(mode || "region", 0) }
    function show(k, path, t, d, ms) {
        kind = k; filePath = path || ""; title = t; detail = d || ""
        durationMs = ms || 6000; remainingMs = durationMs; toastVisible = true
    }
    function dismiss() { toastVisible = false }
    function folderOf(p) { return p.replace(/\/[^\/]*$/, "") }

    Connections {
        target: CaptureService
        function onSaved(k, path) { root.show(k, path, k === "rec" ? qsTr("RECORDING SAVED") : qsTr("COPIED TO CLIPBOARD")) }
        function onFailed(message) { root.show("error", "", message, "", 4500) }
        function onSong(title, artist) { if (!Ui.launcherOpen) root.show("song", "", title, artist) }
    }
    Connections {
        target: LensService
        function onFailed(message) { root.show("error", "", message, "", 4500) }
    }

    component Label: Text {
        textFormat: Text.PlainText
        color: Theme.text
        font.family: Theme.font; font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeSm; font.weight: Font.Bold; font.letterSpacing: 0.4
    }
    component Act: Rectangle {
        id: act
        property string text: ""
        signal hit()
        width: actT.implicitWidth + 14; height: 22; radius: Theme.corner(5)
        color: actM.containsMouse ? Theme.signal : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
        border.width: 1; border.color: actM.containsMouse ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
        InkPointerReaction { radius: parent.radius; showRail: false }
        Label { id: actT; anchors.centerIn: parent; text: act.text; color: actM.containsMouse ? Theme.base : Theme.text; font.pixelSize: Theme.sizeXs }
        MouseArea { id: actM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: act.text; onClicked: act.hit() }
    }

    PanelWindow {
        id: win
        objectName: "captureWin"
        visible: root.toastVisible
        screen: root.screenNow
        readonly property bool reactorBottomRight: Boolean(ShellState.layout.reactor && ShellState.layout.reactor.enabled === true && (ShellState.layout.reactor.corner || "bottom-left") === "bottom-right")
        anchors { bottom: true; left: win.reactorBottomRight; right: !win.reactorBottomRight }
        margins { bottom: ShellState.bottomBarReservedHeight + 18 + Ui.petLift(root.screenNow); left: 16; right: 16 }   // clears the desk pet
        implicitWidth: 368
        implicitHeight: Math.max(64, Math.round(col.implicitHeight + 24))
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "chameleon-capture"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Timer {
            interval: 100; repeat: true
            running: win.visible && !hov.hovered
            onTriggered: { root.remainingMs -= 100; if (root.remainingMs <= 0) root.dismiss() }
        }

        AdaptiveContainer {
            id: card
            anchors.fill: parent
            contrastZone: win.reactorBottomRight ? "bl" : "br"
            fillMode: "glass"
            radius: Theme.corner(10)
            chamfer: 0
            panelOpacity: inh("opacity", 0.86)
            borderMode: root.kind === "error" ? "accent" : "hairline"

            readonly property color accentTone: root.kind === "error" ? Theme.warning : root.kind === "song" ? Theme.signal : Theme.nominal

            Rectangle {
                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 10; rightMargin: 10; topMargin: 1 }
                height: 1; color: Theme.glassSheenTop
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
                            visible: root.kind === "shot" && root.filePath.length > 0
                            implicitWidth: 108; implicitHeight: 68; radius: Theme.corner(6); clip: true
                            color: Theme.base; border.width: 1; border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                            Image {
                                id: thumb
                                anchors.fill: parent; anchors.margins: 2
                                source: root.kind === "shot" && root.filePath ? "file://" + root.filePath : ""
                                sourceSize: Qt.size(216, 136)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true; cache: false
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Open image")
                                          onClicked: { Quickshell.execDetached(["xdg-open", root.filePath]); root.dismiss() } }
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
                                    font.pixelSize: root.kind === "song" ? Theme.sizeMd : Theme.sizeSm
                                }
                                Item {
                                    Layout.preferredWidth: 20; Layout.preferredHeight: 20
                                    Label { anchors.centerIn: parent; text: "×"; color: closeM.containsMouse ? Theme.signal : Theme.textSecondary; font.pixelSize: Theme.sizeSm }
                                    MouseArea { id: closeM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Dismiss"); onClicked: root.dismiss() }
                                }
                            }
                            Label {
                                visible: text.length > 0
                                Layout.fillWidth: true; elide: Text.ElideMiddle
                                text: root.kind === "song" ? root.detail : root.filePath.replace(/^.*\//, "")
                                color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium
                            }
                            Item { Layout.fillHeight: true }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 4
                                visible: root.kind !== "error"
                                Act { visible: root.kind === "shot"; text: "PIN"
                                      onHit: { Ui.pinSnip(root.filePath); root.dismiss() } }
                                Act { visible: root.kind === "shot"; text: "ANNOTATE"
                                      onHit: { Quickshell.execDetached([Quickshell.shellDir + "/tools/edit-capture.sh", root.filePath, root.filePath.replace(/\.png$/, "-edit.png")]); root.dismiss() } }
                                Act { visible: root.kind === "rec"; text: "OPEN"; onHit: { Quickshell.execDetached(["xdg-open", root.filePath]); root.dismiss() } }
                                Act { visible: root.kind !== "song"; text: root.kind === "shot" ? "COPY" : "COPY PATH"
                                      onHit: { Quickshell.execDetached(["wl-copy", "--", root.filePath]); root.title = qsTr("PATH COPIED"); root.remainingMs = root.durationMs } }
                                Act { visible: root.kind === "song"; text: "COPY"
                                      onHit: { Quickshell.execDetached(["wl-copy", "--", root.title + (root.detail ? " — " + root.detail : "")]); root.dismiss() } }
                                Act { visible: root.kind !== "song"; text: "FOLDER"; onHit: { Quickshell.execDetached(["xdg-open", root.folderOf(root.filePath)]); root.dismiss() } }
                                Act { visible: root.kind === "shot" && CaptureService.hasLens; text: "LENS"
                                      onHit: { root.dismiss(); Ui.launcherLensPending = true; CaptureService.lens(root.filePath) } }
                                Act { visible: root.kind === "shot"; text: "GOOGLE LENS"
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
