import QtQuick
import QtQuick.Layouts

// CustomizerMore — a line inside a card that folds the finer controls away: what most people never change sits one
// click below what they do. Put the controls inside it. Ctrl+K opens the fold that holds a hit (settingsFold).
ColumnLayout {
    id: more
    property alias text: line.text
    property alias status: line.status
    property alias open: line.open
    readonly property bool settingsFold: true
    default property alias content: inner.data

    Layout.fillWidth: true
    spacing: 6

    CustomizerDisclosure { id: line }
    ColumnLayout {
        id: inner
        visible: line.open
        Layout.fillWidth: true
        Layout.leftMargin: 12
        spacing: 8
    }
}
