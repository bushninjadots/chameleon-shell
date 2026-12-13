pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento
import "../ControlCenterLayout.js" as LayoutMath

// CalendarCard — live tabular clock + Monday-first interactive month calendar. Clicking a day points the Notes card at
// it (Ui.noteDay: notes typed there save to that day); a dot marks days that hold notes. AGENDA › opens the chosen day.
ColumnLayout {
    id: root
    required property var panel

    property date now: new Date()
    property int viewYear: root.zonedNow.getFullYear()
    property int viewMonth: root.zonedNow.getMonth()
    readonly property string clockFmt: ShellState.layout.clockFormat || "hh:mm AP"
    readonly property bool hasSeconds: root.clockFmt.indexOf("s") >= 0
    readonly property date zonedNow: ChronoService.zoned(root.now)
    readonly property string todayKey: Qt.formatDate(root.zonedNow, "yyyy-MM-dd")
    readonly property var cells: LayoutMath.monthGrid(root.viewYear, root.viewMonth, new Date(root.todayKey + "T12:00:00"))
    readonly property var noteDays: NotesService.days   // TimeService.noteDays + notes.json items with a day
    readonly property string monthLabel: Qt.formatDate(new Date(root.viewYear, root.viewMonth, 1), "MMM yyyy").toUpperCase()

    spacing: 5

    function stepMonth(delta) {
        const d = new Date(root.viewYear, root.viewMonth + delta, 1)
        root.viewYear = d.getFullYear()
        root.viewMonth = d.getMonth()
    }
    function jumpToday() {
        const z = ChronoService.zoned(new Date())
        root.now = new Date()
        root.viewYear = z.getFullYear()
        root.viewMonth = z.getMonth()
    }

    RowLayout {
        spacing: 6
        Layout.fillWidth: true
        BentoLabel {
            text: Qt.formatDateTime(root.zonedNow, root.clockFmt)
            font.family: Theme.fontDisplay
            font.pixelSize: Theme.sizeXl
            font.weight: Font.Bold
            color: Theme.text
        }
        Item { Layout.fillWidth: true }
        BentoLabel {
            text: Qt.formatDate(root.zonedNow, "ddd dd MMM").toUpperCase()
            font.pixelSize: Theme.sizeXs
            color: Theme.textSecondary
        }
        BentoPillChip {
            id: agendaAction
            visible: root.panel.editLayout || ControlCenterService.calendarPath.length > 0
            compact: true
            text: qsTr("AGENDA ›")
            label: qsTr("Open calendar agenda")
            onActivated: root.panel.openAgenda(Ui.noteDay ? new Date(Ui.noteDay + "T12:00:00") : root.zonedNow, agendaAction.action)
        }
    }

    Rectangle { implicitHeight: 1; color: Theme.hairline; opacity: 0.65; Layout.fillWidth: true }

    RowLayout {
        spacing: 4
        Layout.fillWidth: true
        BentoLabel {
            text: root.monthLabel
            font.pixelSize: Theme.sizeXs
            font.weight: Font.DemiBold
            color: Theme.textSecondary
            Layout.fillWidth: true
            PanelAction { anchors.fill: parent; label: qsTr("Jump to current month"); cursorShape: Qt.PointingHandCursor; onActivated: root.jumpToday() }
        }
        Rectangle {
            Layout.preferredWidth: 22; Layout.preferredHeight: 20; radius: 5
            color: prevBtn.containsMouse ? Theme.elevated : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.6)
            border.width: 1; border.color: prevBtn.activeFocus ? Theme.signal : Theme.hairline
            BentoLabel { anchors.centerIn: parent; text: "‹"; font.pixelSize: Theme.sizeMd; color: prevBtn.containsMouse ? Theme.text : Theme.textSecondary }
            PanelAction { id: prevBtn; anchors.fill: parent; hoverEnabled: true; label: qsTr("Previous month"); cursorShape: Qt.PointingHandCursor; onActivated: root.stepMonth(-1) }
        }
        Rectangle {
            Layout.preferredWidth: 22; Layout.preferredHeight: 20; radius: 5
            color: nextBtn.containsMouse ? Theme.elevated : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.6)
            border.width: 1; border.color: nextBtn.activeFocus ? Theme.signal : Theme.hairline
            BentoLabel { anchors.centerIn: parent; text: "›"; font.pixelSize: Theme.sizeMd; color: nextBtn.containsMouse ? Theme.text : Theme.textSecondary }
            PanelAction { id: nextBtn; anchors.fill: parent; hoverEnabled: true; label: qsTr("Next month"); cursorShape: Qt.PointingHandCursor; onActivated: root.stepMonth(1) }
        }
    }

    GridLayout {
        columns: 7
        rowSpacing: 3
        columnSpacing: 3
        Layout.fillWidth: true

        Repeater {
            model: ["M", "T", "W", "T", "F", "S", "S"]
            BentoLabel {
                required property string modelData
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                font.pixelSize: Theme.sizeXs
                color: Theme.muted
                Layout.fillWidth: true
            }
        }

        Repeater {
            model: root.cells
            Item {
                id: dayBox
                required property var modelData
                readonly property string key: TimeService.dayKey(dayBox.modelData.date)
                readonly property bool chosen: dayBox.key === Ui.noteDay
                implicitHeight: 20
                Layout.fillWidth: true

                Rectangle {
                    anchors.fill: parent
                    radius: 5
                    color: dayBox.modelData.isToday ? Theme.signal
                         : dayHit.containsMouse ? Theme.elevated : "transparent"
                }
                BentoLabel {
                    anchors.centerIn: parent
                    text: String(dayBox.modelData.day)
                    color: dayBox.modelData.isToday ? Theme.base
                        : dayBox.modelData.inMonth ? Theme.text : Theme.muted
                    font { pixelSize: Theme.sizeXs; weight: dayBox.modelData.isToday || dayBox.chosen ? Font.Bold : Font.Medium; underline: dayBox.chosen }
                }
                Rectangle {   // chosen for notes
                    anchors.fill: parent
                    visible: dayBox.chosen
                    radius: 5
                    color: "transparent"
                    border.width: 1
                    border.color: Theme.signal
                }
                Rectangle {   // has notes
                    visible: root.noteDays[dayBox.key] === true
                    anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 2
                    width: 4; height: 4; radius: 2
                    color: dayBox.modelData.isToday ? Theme.base : Theme.prismPrimary
                }
                PanelAction {
                    id: dayHit
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    label: qsTr("Write notes for %1").arg(Qt.formatDate(dayBox.modelData.date, "ddd dd MMM yyyy"))
                        + (root.noteDays[dayBox.key] === true ? qsTr(", has notes") : "")
                    onActivated: Ui.noteDay = dayBox.chosen ? "" : dayBox.key
                }
            }
        }
    }

    Timer {
        interval: root.hasSeconds ? 1000 : 15000
        repeat: true
        running: root.visible && root.panel.visible
        triggeredOnStart: false
        onTriggered: root.now = new Date()
    }
}
