pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// EditHistoryCard — SYSTEM › HISTORY: undo and redo of earlier settings edits.
CustomizerCard {
    title: qsTr("Edit history")
    description: qsTr("Undo or redo an earlier settings edit. Newer conflicting values are preserved. History is kept locally and is not included in portable exports.")
    visible: !ShellState.safeMode
    RowLayout {
        Layout.fillWidth: true
        CustomizerChoice { text: qsTr("UNDO (%1)").arg(ShellState.undoCount); enabled: ShellState.undoCount > 0 && !ShellState.pendingWrites; onPicked: ShellState.stepHistory(true) }
        CustomizerChoice { text: qsTr("REDO (%1)").arg(ShellState.redoCount); enabled: ShellState.redoCount > 0 && !ShellState.pendingWrites; onPicked: ShellState.stepHistory(false) }
    }
    CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.Wrap; text: ShellState.historyStatus; visible: text.length > 0; color: Theme.textSecondary }
}
