import QtQuick
import qs.services

// FocusTag — while Focus (Do Not Disturb) folds the top bar, a quiet "FOCUS 12 MIN" beside the centre island so the
// folded state reads as a mode, not a broken bar. Nominal = ON. Click it (or Enter) to end Focus. Ticks once a
// minute, only while shown.
Text {
    id: tag
    required property var barWin
    readonly property real k: tag.barWin.focusFrac || 0
    property real since: 0
    property real now: Date.now()
    readonly property int mins: tag.since > 0 ? Math.floor((tag.now - tag.since) / 60000) : 0
    Connections {
        target: tag.barWin
        function onFocusOnChanged() { if (tag.barWin.focusOn) { tag.since = Date.now(); tag.now = tag.since } }
    }
    Component.onCompleted: if (tag.barWin.focusOn) tag.since = Date.now()
    Timer { interval: 60000; repeat: true; running: tag.visible; onTriggered: tag.now = Date.now() }

    visible: k > 0.02
    opacity: k
    text: { const t = tag.mins > 0 ? qsTr("Focus %1 min").arg(tag.mins) : qsTr("Focus"); return ShellState.barValue(tag.barWin.barId, "barWords") === "capitals" ? t.toUpperCase() : t }
    color: Theme.nominal
    font.family: Theme.fontMono
    font.pixelSize: Theme.sizeXs
    font.weight: Font.DemiBold
    font.letterSpacing: 1.2
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Focus on, notifications silenced. Press to end Focus")
    Accessible.onPressAction: NotificationService.setDnd(false)
    activeFocusOnTab: tag.visible
    Keys.onReturnPressed: NotificationService.setDnd(false)
    Keys.onSpacePressed: NotificationService.setDnd(false)
    MouseArea {
        anchors.fill: parent
        anchors.margins: -6
        cursorShape: Qt.PointingHandCursor
        onClicked: NotificationService.setDnd(false)
    }
}
