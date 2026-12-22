import QtQuick
import qs.services

// EditorHistoryChips — UNDO and REDO for the live editors' docks (services/EditHistory.qml).
Row {
    spacing: 4
    EditorChip { width: captionWidth + 18; text: qsTr("UNDO"); hint: qsTr("Ctrl+Z"); enabled: EditHistory.canUndo; onPicked: EditHistory.undo() }
    EditorChip { width: captionWidth + 18; text: qsTr("REDO"); hint: qsTr("Ctrl+Shift+Z"); enabled: EditHistory.canRedo; onPicked: EditHistory.redo() }
}
