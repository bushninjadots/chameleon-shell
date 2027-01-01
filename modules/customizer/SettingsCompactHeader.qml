pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../PenBar.js" as PenBar
import "../../components/PlainWords.js" as Plain

// SettingsCompactHeader — fallback top header + tab strip when SYS.CFG is resized narrower than 620 px.
ColumnLayout {
    id: compactNav
    required property var host
    required property var panel
    required property var chassis
    required property var posSave
    required property var flick

    property alias searchField: compactSearch
    signal searchAccepted()

    spacing: 6

    RowLayout {
        Layout.fillWidth: true
        spacing: 4
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: brand.implicitWidth
            spacing: 1
            CustomizerLabel { id: brand; text: "Settings"; font.pixelSize: Theme.sizeLg }
            CustomizerLabel {
                readonly property string style: ShellState.layout.barStyle || "classic"
                readonly property var pen: PenBar.resolve(ShellState.layout, style)
                text: Plain.say((style !== "classic" ? style.toUpperCase() + " · " + String(pen.edge).toUpperCase() + " " + pen.height + " px"
                                           : (compactNav.host.bar().shape || "islands").toUpperCase() + " · BOTTOM BAR " + (ShellState.bar("bottom").mode || "off").toUpperCase()))
                color: Theme.muted
                font.pixelSize: Theme.sizeText
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }
            DragHandler {
                target: null
                property real startX: 0
                property real startY: 0
                onActiveChanged: {
                    if (active) { startX = compactNav.chassis.x; startY = compactNav.chassis.y }
                    else compactNav.posSave.restart()
                }
                onTranslationChanged: if (active) compactNav.panel.moveTo(startX + translation.x, startY + translation.y)
            }
            TapHandler { onDoubleTapped: compactNav.panel.resetPos() }
            HoverHandler { cursorShape: Qt.SizeAllCursor }
        }
        CustomizerChoice { visible: compactNav.host.changedCount > 0 && ShellState.sessionChanges === 0 && compactNav.width >= 420; text: qsTr("%1 changed").arg(compactNav.host.changedCount); hint: qsTr("Opens Undo & reset"); Layout.fillWidth: false; implicitWidth: captionWidth + 12; implicitHeight: 30; onPicked: compactNav.host.jumpTo("system", "history") }
        CustomizerChoice { visible: ShellState.sessionChanges > 0; text: "Undo " + ShellState.sessionChanges; Layout.fillWidth: false; implicitWidth: captionWidth + 12; implicitHeight: 30; onPicked: compactNav.host.revertSession() }
        CustomizerChoice { text: "Advanced"; active: Ui.settingsAdvanced; Layout.fillWidth: false; implicitWidth: captionWidth + 12; implicitHeight: 30; onPicked: Ui.settingsAdvanced = !Ui.settingsAdvanced }
        CustomizerChoice { text: "Edit"; active: Ui.editMode; Layout.fillWidth: false; implicitWidth: captionWidth + 12; implicitHeight: 30; onPicked: Ui.editMode = !Ui.editMode }
        CustomizerChoice { text: "✕"; hint: "Close settings"; Layout.fillWidth: false; implicitWidth: 24; onPicked: Ui.settingsOpen = false }
    }

    GridLayout {
        id: tabGrid                          // 7 tabs: one row when there is room, two when the panel is narrow
        Layout.fillWidth: true
        columns: compactNav.width < 560 ? 4 : compactNav.panel.allTabs.length
        rowSpacing: 3; columnSpacing: 3
        Repeater {
            model: compactNav.panel.allTabs
            CustomizerChoice {
                required property var modelData
                text: modelData.t
                implicitHeight: 30
                Layout.preferredWidth: Math.floor((compactNav.width + 3) / tabGrid.columns - 3)
                active: compactNav.host.activeTab === modelData.v
                onPicked: { Ui.settingsTab = modelData.v; compactNav.flick.contentY = 0 }
            }
        }
    }

    SettingsSearchField { id: compactSearch; Layout.fillWidth: true; indexRevision: compactNav.panel.indexRev; onAccepted: compactNav.searchAccepted() }
}
