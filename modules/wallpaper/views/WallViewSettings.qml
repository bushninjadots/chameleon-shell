pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.components
import "WallViewSchema.js" as WVS

// WallViewSettings — context-sensitive smoked-glass tuning drawer showing only the active layout's controls.
Rectangle {
    id: root
    required property string viewMode
    required property var viewCfg
    property bool open: false
    property string importNote: ""

    signal settingChanged(string viewKey, string propKey, var value)
    signal resetRequested(string viewKey)
    signal premadeSelected(var premade)
    signal importedSkwd(var nextCfg, string activeMode)
    signal closeRequested()

    readonly property var controls: WVS.CONTROLS[viewMode] || []
    readonly property var curValues: (viewCfg && viewCfg[viewMode]) || WVS.DEFAULTS[viewMode] || ({})
    readonly property var meta: WVS.MODE_META[viewMode] || ({ label: viewMode.toUpperCase(), hint: "" })

    width: 272
    implicitHeight: Math.min(540, innerCol.implicitHeight + 24)
    height: implicitHeight
    radius: Theme.corner(8)
    visible: open && viewMode !== "darkroom"
    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(0.84, Theme.glassFloor))
    border.width: 1
    border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)

    MouseArea { anchors.fill: parent }

    FileView {
        id: skwdFile
        path: Quickshell.env("HOME") + "/.config/skwd-wall-v2/config.json"
        printErrors: false
    }

    function importSkwd() {
        skwdFile.reload()
        try {
            const raw = JSON.parse(skwdFile.text() || "{}")
            const parsed = WVS.importSkwdConfig(raw)
            root.importedSkwd(parsed.cfg, parsed.activeMode)
            root.importNote = qsTr("Imported skwd-wall-v2 settings")
        } catch (e) {
            root.importNote = qsTr("[!] Could not read skwd config")
        }
    }

    Flickable {
        anchors { fill: parent; margins: 12 }
        contentHeight: innerCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: innerCol
            width: parent.width
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    Layout.fillWidth: true
                    text: root.meta.label + " // TUNE"
                    color: Theme.signal
                    font { family: Theme.font; pixelSize: Theme.sizeSm; weight: Font.Bold }
                }
                Rectangle {
                    width: 22; height: 22; radius: Theme.corner(4)
                    color: closeMa.containsMouse ? Theme.elevated : "transparent"
                    border.width: 1; border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                    Text { anchors.centerIn: parent; text: "✕"; color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeXs } }
                    MouseArea { id: closeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Close view settings"); onClicked: root.closeRequested() }
                }
            }

            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: root.meta.hint
                color: Theme.textSecondary
                font { family: Theme.font; pixelSize: Theme.sizeXs }
            }

            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12) }

            Text { text: qsTr("PREMADES"); color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeXs; weight: Font.Bold } }
            Flow {
                Layout.fillWidth: true; spacing: 4
                Repeater {
                    model: WVS.PREMADES
                    Rectangle {
                        id: prChip
                        required property var modelData
                        implicitWidth: prLbl.implicitWidth + 10; implicitHeight: 20; radius: Theme.corner(3)
                        color: root.viewMode === modelData.mode ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.14) : (prMa.containsMouse ? Theme.elevated : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72))
                        border.width: 1; border.color: root.viewMode === modelData.mode ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
                        Text { id: prLbl; anchors.centerIn: parent; text: prChip.modelData.label; color: root.viewMode === prChip.modelData.mode ? Theme.signal : Theme.text; font { family: Theme.font; pixelSize: Theme.sizeXs; weight: Font.Medium } }
                        MouseArea { id: prMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: prChip.modelData.label; onClicked: root.premadeSelected(prChip.modelData) }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12) }

            Repeater {
                model: root.controls

                ColumnLayout {
                    id: ctrlRow
                    required property var modelData
                    readonly property var val: root.curValues[modelData.key]
                    Layout.fillWidth: true
                    spacing: 4

                    ParametricSlider {
                        visible: ctrlRow.modelData.kind === "slider"
                        Layout.fillWidth: true
                        settingsRow: true
                        label: ctrlRow.modelData.label
                        from: Number(ctrlRow.modelData.min ?? 0)
                        to: Number(ctrlRow.modelData.max ?? 1)
                        step: Number(ctrlRow.modelData.step ?? 0.05)
                        unit: ctrlRow.modelData.unit || ""
                        displayScale: 1
                        value: Number(ctrlRow.val ?? from)
                        onMoved: v => root.settingChanged(root.viewMode, ctrlRow.modelData.key, Math.round(v * 1000) / 1000)
                    }

                    RowLayout {
                        visible: ctrlRow.modelData.kind === "pick"
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            Layout.fillWidth: true
                            text: ctrlRow.modelData.label
                            color: Theme.textSecondary
                            font { family: Theme.font; pixelSize: Theme.sizeXs; weight: Font.Medium }
                        }
                        Repeater {
                            model: ctrlRow.modelData.options || []
                            Rectangle {
                                id: pickChip
                                required property var modelData
                                readonly property bool on: ctrlRow.val === modelData.v
                                implicitWidth: pt.implicitWidth + 12; implicitHeight: 22; radius: Theme.corner(4)
                                color: on ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.18)
                                     : (pm.containsMouse ? Theme.elevated : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72))
                                border.width: 1; border.color: on ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                                Text { id: pt; anchors.centerIn: parent; text: pickChip.modelData.t; color: pickChip.on ? Theme.signal : Theme.text; font { family: Theme.font; pixelSize: Theme.sizeXs; weight: Font.DemiBold } }
                                MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: pickChip.modelData.t; onClicked: root.settingChanged(root.viewMode, ctrlRow.modelData.key, pickChip.modelData.v) }
                            }
                        }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12) }

            Text { text: qsTr("PREMADES"); color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeXs; weight: Font.Bold } }
            Flow {
                Layout.fillWidth: true; spacing: 4
                Repeater {
                    model: WVS.PREMADES
                    Rectangle {
                        id: prChip
                        required property var modelData
                        implicitWidth: prLbl.implicitWidth + 10; implicitHeight: 20; radius: Theme.corner(3)
                        color: root.viewMode === modelData.mode ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.14) : (prMa.containsMouse ? Theme.elevated : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72))
                        border.width: 1; border.color: root.viewMode === modelData.mode ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
                        Text { id: prLbl; anchors.centerIn: parent; text: prChip.modelData.label; color: root.viewMode === prChip.modelData.mode ? Theme.signal : Theme.text; font { family: Theme.font; pixelSize: Theme.sizeXs; weight: Font.Medium } }
                        MouseArea { id: prMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: prChip.modelData.label; onClicked: root.premadeSelected(prChip.modelData) }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12) }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 24; radius: Theme.corner(4)
                    color: impMa.containsMouse ? Theme.elevated : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
                    border.width: 1; border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                    Text { anchors.centerIn: parent; text: qsTr("IMPORT SKWD"); color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeXs; weight: Font.DemiBold } }
                    MouseArea { id: impMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Import skwd views"); onClicked: root.importSkwd() }
                }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 24; radius: Theme.corner(4)
                    color: rstMa.containsMouse ? Theme.elevated : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
                    border.width: 1; border.color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.45)
                    Text { anchors.centerIn: parent; text: qsTr("RESET VIEW"); color: Theme.signal; font { family: Theme.font; pixelSize: Theme.sizeXs; weight: Font.DemiBold } }
                    MouseArea { id: rstMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Reset view"); onClicked: root.resetRequested(root.viewMode) }
                }
            }

            Text {
                visible: root.importNote.length > 0
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: root.importNote
                color: Theme.nominal
                font { family: Theme.font; pixelSize: Theme.sizeXs }
            }
        }
    }
}
