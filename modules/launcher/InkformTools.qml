pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// InkformTools — the Inkform launcher's row of tools (apps, files, calculator, …), each with what you can type for it, and the × that clears the search.
RowLayout {
    id: tools
    required property var stage             // InkformStage
    signal cleared()
    spacing: 4
    Repeater {
        // k: what you can type instead of clicking
        model: [{ m: "apps", t: qsTr("Apps"), k: "" }, { m: "files", t: qsTr("Files"), k: "~/" }, { m: "calc", t: qsTr("Calculator"), k: "=" }, { m: "units", t: qsTr("Units"), k: "#" },
            { m: "trans", t: qsTr("Translate"), k: "tr" }, { m: "emoji", t: qsTr("Emoji"), k: ":" }, { m: "clip", t: qsTr("Clipboard"), k: "" }]
        Rectangle {
            id: modeBtn
            required property var modelData
            readonly property bool on: tools.stage.modeNow === modelData.m
            Layout.preferredWidth: mbRow.implicitWidth + 14; Layout.preferredHeight: 22; radius: Theme.corner(2)
            color: on ? tools.stage.accentTint : (mbMa.containsMouse ? (tools.stage.clear ? tools.stage.wash : Theme.elevated) : (!tools.stage.clear ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.58) : "transparent"))
            opacity: on ? 1.0 : 0.92
            border.width: on || !tools.stage.clear ? 1 : 0; border.color: on ? tools.stage.accentTint : Theme.outline
            Accessible.role: Accessible.Button; Accessible.name: qsTr("Switch launcher tool to %1").arg(modelData.t)
            Accessible.onPressAction: tools.stage.launcher.setToolMode ? tools.stage.launcher.setToolMode(modeBtn.modelData.m) : tools.stage.launcher.switchMode(modeBtn.modelData.m)
            // 22 px chip, 30 px hit area
            MouseArea { id: mbMa; anchors { fill: parent; topMargin: -4; bottomMargin: -4 } hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tools.stage.launcher.setToolMode ? tools.stage.launcher.setToolMode(modeBtn.modelData.m) : tools.stage.launcher.switchMode(modeBtn.modelData.m) }
            Row {
                id: mbRow; anchors.centerIn: parent; spacing: 6
                LauncherLabel { text: modeBtn.modelData.t; color: modeBtn.on ? tools.stage.paper : tools.stage.fgSub; font.pixelSize: Theme.sizeRead }
                LauncherLabel { visible: text !== ""; text: modeBtn.modelData.k; color: modeBtn.on ? tools.stage.paper : tools.stage.fgDim; font.pixelSize: Theme.sizeRead }
            }
        }
    }
    Rectangle {
        visible: tools.stage.launcher.query.length > 0
        Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: Theme.corner(2)
        color: clrMa.containsMouse ? (tools.stage.clear ? tools.stage.wash : Theme.elevated) : (!tools.stage.clear ? Theme.surface : "transparent")
        border.width: !tools.stage.clear ? 1 : 0; border.color: Theme.outline
        Accessible.role: Accessible.Button; Accessible.name: qsTr("Clear search")
        MouseArea { id: clrMa; anchors.fill: parent; anchors.margins: -1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tools.cleared() }
        LauncherLabel { anchors.centerIn: parent; text: "×"; color: tools.stage.fgSub; font.pixelSize: Theme.sizeRead }
    }
}
