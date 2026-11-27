pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// CaptureToast — runs tools/screenshot.sh (region|window|screen) and displays a compact bottom-right
// preview toast with thumbnail + OPEN / COPY PATH / EDIT actions (auto-dismisses after 6s, paused on hover).
// Expose in shell.qml IPC as: `function capture(mode: string): void { captureToast.capture(mode) }`
Scope {
    id: root

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    readonly property bool cockpit: (ShellState.bar("top").shape || "") === "notch"

    property bool toastVisible: false
    property string filePath: ""
    property string statusText: "COPIED TO CLIPBOARD"
    property bool isError: false
    property int durationMs: 6000
    property real remainingMs: durationMs

    function capture(mode) {
        const m = (mode && String(mode).trim()) ? String(mode).trim() : "region"
        if (captureProc.running) return
        captureProc.command = [Quickshell.shellDir + "/tools/screenshot.sh", m]
        captureProc.running = true
    }

    function showFile(path) {
        if (!path) return
        root.filePath = path
        root.isError = false
        root.statusText = "COPIED TO CLIPBOARD"
        root.remainingMs = root.durationMs
        root.toastVisible = true
    }

    function showError(msg) {
        root.filePath = ""
        root.isError = true
        root.statusText = msg || "CAPTURE FAILED"
        root.remainingMs = 4000
        root.toastVisible = true
    }

    function dismiss() {
        root.toastVisible = false
    }

    function openImage() {
        if (!root.filePath) return
        Quickshell.execDetached(["xdg-open", root.filePath])
        dismiss()
    }

    function copyPath() {
        if (!root.filePath) return
        Quickshell.execDetached(["wl-copy", "--", root.filePath])
        root.statusText = "PATH COPIED"
        root.remainingMs = root.durationMs
    }

    function editImage() {
        if (!root.filePath) return
        const out = root.filePath.replace(/\.png$/, "-edit.png")
        Quickshell.execDetached(["sh", "-c", 'command -v satty >/dev/null && exec satty --filename "$1" --output-filename "$2" --early-exit --copy-command "wl-copy --type image/png"', "sh", root.filePath, out])
        dismiss()
    }

    Process {
        id: captureProc
        property string _out: ""
        property string _err: ""
        stdout: StdioCollector { onStreamFinished: captureProc._out = text.trim() }
        stderr: StdioCollector { onStreamFinished: captureProc._err = text.trim() }
        onExited: (code) => {
            const path = captureProc._out
            const err = captureProc._err
            captureProc._out = ""
            captureProc._err = ""
            if (code === 0 && path.length > 0) {
                root.showFile(path)
            } else if (code !== 1 && err.length > 0) {
                // Exit code 1 = user cancelled slurp; stay quiet. Show amber alert only on real errors.
                root.showError(err)
            }
        }
    }

    component Label: Text {
        color: Theme.text
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeSm
        font.weight: Font.Bold
        font.letterSpacing: 0.4
    }

    PanelWindow {
        id: win
        visible: root.toastVisible
        screen: root.screenNow
        anchors { bottom: true; right: true }
        margins { bottom: ShellState.bottomBarReservedHeight + 18; right: 16 }
        implicitWidth: 340
        implicitHeight: Math.max(60, Math.round(frame.implicitHeight))
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "chameleon-capture"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Timer {
            interval: 50
            repeat: true
            running: win.visible && !hov.hovered
            onTriggered: {
                root.remainingMs -= 50
                if (root.remainingMs <= 0) root.dismiss()
            }
        }

        HudFrame {
            id: frame
            width: win.implicitWidth
            tagText: root.isError ? "CAPTURE // ERROR" : "CAPTURE // SAVED"
            frameStyle: root.cockpit || root.isError ? "cockpit" : "hairline"
            isAlert: root.isError
            showFooter: false

            Item {
                width: frame.width - frame.padding * 2
                height: mainCol.implicitHeight

                HoverHandler { id: hov }

                ColumnLayout {
                    id: mainCol
                    width: parent.width
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        // Thumbnail preview
                        Rectangle {
                            visible: root.filePath.length > 0 && !root.isError
                            implicitWidth: 108
                            implicitHeight: 68
                            color: Theme.base
                            border.width: 1
                            border.color: Theme.hairline

                            Image {
                                id: thumb
                                anchors.fill: parent
                                anchors.margins: 2
                                source: root.filePath ? ("file://" + root.filePath) : ""
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                smooth: true
                                cache: false
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.openImage()
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            RowLayout {
                                Layout.fillWidth: true
                                Label {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: root.statusText
                                    color: root.isError ? Theme.warning : Theme.nominal
                                    font.pixelSize: Theme.sizeSm
                                }
                                Label {
                                    text: "✕"
                                    color: Theme.muted
                                    font.pixelSize: Theme.sizeXs
                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -4
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.dismiss()
                                    }
                                }
                            }

                            Label {
                                visible: root.filePath.length > 0
                                Layout.fillWidth: true
                                elide: Text.ElideMiddle
                                text: root.filePath.replace(/^.*\//, "")
                                color: Theme.textSecondary
                                font.pixelSize: Theme.sizeXs
                                font.weight: Font.Medium
                            }

                            Label {
                                visible: thumb.status === Image.Ready
                                text: "PNG  ·  " + thumb.sourceSize.width + "×" + thumb.sourceSize.height
                                color: Theme.muted
                                font.pixelSize: Theme.sizeXs
                                font.weight: Font.Medium
                            }

                            Item { Layout.fillHeight: true }

                            // Action buttons
                            Row {
                                visible: !root.isError && root.filePath.length > 0
                                spacing: 4

                                Rectangle {
                                    width: openLbl.implicitWidth + 10
                                    height: 18
                                    color: openMouse.containsMouse ? Theme.signal : Theme.base
                                    border.width: 1
                                    border.color: openMouse.containsMouse ? Theme.signal : Theme.hairline
                                    Label { id: openLbl; anchors.centerIn: parent; text: "OPEN"; color: openMouse.containsMouse ? Theme.base : Theme.text; font.pixelSize: Theme.sizeXs }
                                    MouseArea { id: openMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.openImage() }
                                }

                                Rectangle {
                                    width: copyLbl.implicitWidth + 10
                                    height: 18
                                    color: copyMouse.containsMouse ? Theme.signal : Theme.base
                                    border.width: 1
                                    border.color: copyMouse.containsMouse ? Theme.signal : Theme.hairline
                                    Label { id: copyLbl; anchors.centerIn: parent; text: "COPY PATH"; color: copyMouse.containsMouse ? Theme.base : Theme.text; font.pixelSize: Theme.sizeXs }
                                    MouseArea { id: copyMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.copyPath() }
                                }

                                Rectangle {
                                    width: editLbl.implicitWidth + 10
                                    height: 18
                                    color: editMouse.containsMouse ? Theme.signal : Theme.base
                                    border.width: 1
                                    border.color: editMouse.containsMouse ? Theme.signal : Theme.hairline
                                    Label { id: editLbl; anchors.centerIn: parent; text: "EDIT"; color: editMouse.containsMouse ? Theme.base : Theme.text; font.pixelSize: Theme.sizeXs }
                                    MouseArea { id: editMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.editImage() }
                                }
                            }
                        }
                    }

                    // 1px countdown decay bar
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 1
                        color: Theme.elevated
                        Rectangle {
                            width: Math.max(0, Math.round(parent.width * (root.remainingMs / root.durationMs)))
                            height: 1
                            color: root.isError ? Theme.warning : Theme.signal
                        }
                    }
                }
            }
        }
    }
}
