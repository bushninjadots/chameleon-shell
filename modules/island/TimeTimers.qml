pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.bento

// TimeTimers — several countdowns: 5 / 10 / 25 min presets or custom minutes; pause, resume, cancel. A notification
// fires at zero and the clock pill shows the nearest one (TimeService).
ColumnLayout {
    id: root
    readonly property bool full: TimeService.timers.length >= 8
    property string fault: ""
    // the timer list is rebuilt on every change (TimeService assigns a new array): keep keyboard focus on the same
    // timer's PAUSE/RESUME after a toggle, or on the next row (else the presets) after a cancel
    property string refocusId: ""
    property int refocusIndex: -1
    function refocusAfter(id, index) { refocusId = id; refocusIndex = index; Qt.callLater(root.restoreFocus) }
    function restoreFocus() {
        let target = null
        for (let i = 0; i < timerRows.count && !target; i++) { const r = timerRows.itemAt(i); if (r && r.modelData.id === root.refocusId) target = r }
        if (!target && timerRows.count > 0) target = timerRows.itemAt(Math.min(Math.max(0, root.refocusIndex), timerRows.count - 1))
        if (target) target.toggleButton.takeFocus()
        else if (presets.count > 0 && presets.itemAt(0)) presets.itemAt(0).takeFocus()
        refocusId = ""; refocusIndex = -1
    }
    spacing: 6

    RowLayout {
        spacing: 4
        Layout.fillWidth: true
        Repeater {
            id: presets
            model: [5, 10, 25]
            IslandButton {
                required property int modelData
                text: qsTr("%1 min").arg(modelData)
                label: qsTr("Start a %1 minute timer").arg(modelData)
                enabled: !root.full
                onActivated: TimeService.addTimer(modelData, qsTr("%1 min").arg(modelData))
            }
        }
        Item { Layout.fillWidth: true }
        IslandField {
            id: custom
            placeholder: qsTr("Min")
            maximumLength: 4
            validator: IntValidator { bottom: 1; top: 1440 }
            Layout.preferredWidth: 52
            onAccepted: root.startCustom()
        }
        IslandButton { text: qsTr("Start"); label: qsTr("Start custom timer"); enabled: custom.acceptable && !root.full; onActivated: root.startCustom() }
    }
    BentoLabel { visible: root.fault.length > 0; text: root.fault; color: Theme.warning; font.pixelSize: Theme.sizeRead }
    Rectangle { implicitHeight: 1; color: Theme.hairline; Layout.fillWidth: true }
    Repeater {
        id: timerRows
        model: TimeService.timers
        RowLayout {
            id: row
            required property var modelData
            required property int index
            property alias toggleButton: toggleBtn
            readonly property bool paused: row.modelData.pausedLeft !== null
            spacing: 6
            Layout.fillWidth: true
            BentoLabel {
                text: TimeService.fmtLeft(TimeService.timerLeft(row.modelData))
                font.pixelSize: Theme.sizeLg
                color: row.paused ? Theme.textSecondary : Theme.text
                Layout.preferredWidth: 72
            }
            BentoLabel { text: row.modelData.label + (row.paused ? ", " + qsTr("paused") : ""); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.fillWidth: true }
            IslandButton {
                id: toggleBtn
                text: row.paused ? qsTr("Resume") : qsTr("Pause")
                label: (row.paused ? qsTr("Resume %1 timer") : qsTr("Pause %1 timer")).arg(row.modelData.label)
                onActivated: { const kb = toggleBtn.keyFocused; TimeService.toggleTimer(row.modelData.id); if (kb) root.refocusAfter(row.modelData.id, row.index) }
            }
            IslandButton {
                id: cancelBtn
                text: "×"
                label: qsTr("Cancel %1 timer").arg(row.modelData.label)
                onActivated: { const kb = cancelBtn.keyFocused; TimeService.removeTimer(row.modelData.id); if (kb) root.refocusAfter("", row.index) }
            }
        }
    }
    BentoLabel {
        visible: TimeService.timers.length === 0
        text: qsTr("No timers running")
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeRead
    }

    function startCustom() {
        const m = Number(custom.text)
        if (root.full) { root.fault = "[!] " + qsTr("8 timers at most — cancel one first"); return }
        if (!custom.acceptable || !(m >= 1 && m <= 1440)) { root.fault = "[!] " + qsTr("Minutes must be 1 to 1440"); return }
        TimeService.addTimer(m, qsTr("%1 min").arg(m))
        custom.clear()
        root.fault = ""
    }
}
