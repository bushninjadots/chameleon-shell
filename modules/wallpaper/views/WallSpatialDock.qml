pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components
import qs.modules.wallpaper

// WallSpatialDock — compact floating bottom metadata & apply dock for all 7 spatial wallpaper views.
Rectangle {
    id: root
    required property int currentNumber
    required property int totalCount
    required property string titleText
    required property string dimensionsText
    required property var paletteColors
    required property bool starred
    required property bool canStar
    required property string outputTarget
    required property string fitMode
    required property bool hasSelection
    property string statusText: ""

    signal starToggled()
    signal outputChangedTo(string out)
    signal fitChangedTo(string fit)
    signal applyRequested()

    readonly property var outputModel: ["All outputs"].concat(Quickshell.screens.map(s => s.name))

    implicitHeight: dockCol.implicitHeight + 16
    height: implicitHeight
    radius: Theme.corner(8)
    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(0.84, Theme.glassFloor))
    border.width: 1
    border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)

    MouseArea { anchors.fill: parent }

    ColumnLayout {
        id: dockCol
        anchors { fill: parent; margins: 10 }
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: root.totalCount > 0 ? qsTr("%1 of %2").arg(root.currentNumber).arg(root.totalCount) : qsTr("No pictures")
                color: Theme.textSecondary
                font { family: Theme.font; pixelSize: Theme.sizeRead; features: Theme.fontFeatures }
            }
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: root.titleText || qsTr("No wallpaper selected")
                color: Theme.text
                font { family: Theme.fontDisplay; pixelSize: Theme.sizeMd; weight: Font.DemiBold }
            }
            Text {
                visible: root.statusText.length > 0
                text: root.statusText
                color: root.statusText.startsWith("[!]") ? Theme.warning : Theme.textSecondary
                font { family: Theme.font; pixelSize: Theme.sizeRead }
                elide: Text.ElideRight
                Layout.maximumWidth: 320
            }
            Text {
                text: root.dimensionsText
                color: Theme.muted
                font { family: Theme.font; pixelSize: Theme.sizeRead; features: Theme.fontFeatures }
            }

            RowLayout {
                visible: root.paletteColors.length > 0
                Layout.fillWidth: false; Layout.preferredWidth: 100; Layout.maximumWidth: 100; Layout.preferredHeight: 14; Layout.maximumHeight: 14; spacing: 2
                Repeater {
                    model: root.paletteColors
                    Rectangle { id: sw; required property var modelData; Layout.fillWidth: true; Layout.fillHeight: true; radius: Theme.corner(2); color: sw.modelData }
                }
            }

            Rectangle {
                visible: root.canStar
                width: 24; height: 24; radius: Theme.corner(4)
                color: stMa.containsMouse ? Theme.elevated : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
                border.width: 1; border.color: root.starred ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                Text { anchors.centerIn: parent; text: root.starred ? "★" : "☆"; color: root.starred ? Theme.signal : Theme.text; font { family: Theme.font; pixelSize: Theme.sizeMd } }
                MouseArea { id: stMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: root.starred ? qsTr("Remove the star") : qsTr("Star it"); onClicked: root.starToggled() }
            }

            ChameleonSelect {
                Layout.preferredWidth: 148
                model: root.outputModel.map((o, i) => i === 0 ? qsTr("All screens") : o)
                currentIndex: Math.max(0, root.outputModel.indexOf(root.outputTarget))
                Accessible.name: qsTr("Which screen to set")
                onActivated: i => root.outputChangedTo(root.outputModel[i] || "All outputs")
            }

            Row {
                spacing: 3
                Repeater {
                    model: ["Fill", "Fit"]
                    Rectangle {
                        id: fc
                        required property string modelData
                        readonly property bool on: root.fitMode === modelData
                        width: 36; height: 24; radius: Theme.corner(4)
                        color: on ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16) : (fm.containsMouse ? Theme.elevated : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72))
                        border.width: 1; border.color: on ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                        Text { anchors.centerIn: parent; text: fc.modelData; color: fc.on ? Theme.signal : Theme.text; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.DemiBold } }
                        MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: fc.modelData; onClicked: root.fitChangedTo(fc.modelData) }
                    }
                }
            }

            Rectangle {
                width: 88; height: 26; radius: Theme.corner(4)
                opacity: root.hasSelection ? 1 : 0.45
                color: Theme.signal
                border.width: 1; border.color: Theme.signal
                Text { anchors.centerIn: parent; text: qsTr("Apply ↵"); color: Theme.base; font { family: Theme.font; pixelSize: Theme.sizeSm; weight: Font.Bold } }
                MouseArea { anchors.fill: parent; enabled: root.hasSelection; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Apply"); onClicked: root.applyRequested() }
            }
        }

        WallKeyHints { Layout.fillWidth: true; spatial: true }
    }
}
