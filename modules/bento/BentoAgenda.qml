pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.components
import qs.services

ColumnLayout {
    id: agenda
    required property var panel
    readonly property string day: Qt.formatDate(panel.agendaDate, "yyyy-MM-dd")
    readonly property string path: ControlCenterService.calendarPath
    readonly property string zone: ChronoService.tzValid ? ChronoService.clockTimezone : ""
    readonly property string requestKey: JSON.stringify([path, day, zone])
    property string activeKey: ""
    property var events: []
    property string loadError: ""
    property bool loading: false

    function reload() {
        if (reader.running) return
        events = []
        loadError = ""
        loading = path.length > 0
        if (!loading) return
        activeKey = requestKey
        reader.command = ["timeout", "6", "python3", Quickshell.shellDir + "/tools/bento-agenda.py", path, day, zone]
        reader.running = true
    }

    function moveDay(delta) {
        const date = panel.agendaDate
        panel.agendaDate = new Date(date.getFullYear(), date.getMonth(), date.getDate() + delta, 12)
    }

    onRequestKeyChanged: Qt.callLater(agenda.reload)
    Component.onCompleted: Qt.callLater(agenda.reload)

    Process {
        id: reader
        stdout: StdioCollector {
            onStreamFinished: {
                if (agenda.activeKey !== agenda.requestKey) return
                try {
                    const result = JSON.parse(text)
                    agenda.events = Array.isArray(result.events) ? result.events : []
                    agenda.loadError = result.error || ""
                } catch (error) {
                    agenda.loadError = qsTr("Could not read the calendar.")
                }
            }
        }
        onExited: code => {
            agenda.loading = false
            if (agenda.activeKey !== agenda.requestKey) Qt.callLater(agenda.reload)
            else if (code !== 0) agenda.loadError = qsTr("Could not load calendar events.")
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Rectangle {
            Layout.preferredWidth: 24; Layout.preferredHeight: 22; radius: Theme.corner(5)
            color: prevDayHit.containsMouse ? Theme.elevated : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.7)
            border.width: 1; border.color: prevDayHit.activeFocus ? Theme.signal : Theme.hairline
            BentoLabel { anchors.centerIn: parent; text: "‹"; font.pixelSize: Theme.sizeMd; color: prevDayHit.containsMouse ? Theme.text : Theme.textSecondary }
            PanelAction { id: prevDayHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; label: qsTr("Previous day"); onActivated: agenda.moveDay(-1) }
        }
        BentoLabel {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: Qt.formatDate(agenda.panel.agendaDate, "ddd, dd MMM yyyy")
            font.family: Theme.fontDisplay
            font.pixelSize: Theme.sizeMd
            font.weight: Font.DemiBold
        }
        Rectangle {
            Layout.preferredWidth: 24; Layout.preferredHeight: 22; radius: Theme.corner(5)
            color: nextDayHit.containsMouse ? Theme.elevated : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.7)
            border.width: 1; border.color: nextDayHit.activeFocus ? Theme.signal : Theme.hairline
            BentoLabel { anchors.centerIn: parent; text: "›"; font.pixelSize: Theme.sizeMd; color: nextDayHit.containsMouse ? Theme.text : Theme.textSecondary }
            PanelAction { id: nextDayHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; label: qsTr("Next day"); onActivated: agenda.moveDay(1) }
        }
    }

    BentoLabel {
        visible: agenda.loading || (!agenda.loadError && agenda.events.length === 0)
        Layout.fillWidth: true
        text: !agenda.path ? qsTr("Choose an .ics calendar file.") : agenda.loading ? qsTr("Loading events…") : qsTr("No events for this day")
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeMd
    }
    BentoFault { message: ControlCenterService.calendarPickError || agenda.loadError }

    Repeater {
        model: agenda.events
        RowLayout {
            required property var modelData
            Layout.fillWidth: true
            BentoLabel {
                Layout.preferredWidth: 48
                text: parent.modelData.allDay ? qsTr("All day") : parent.modelData.time
                color: Theme.textSecondary
            }
            BentoLabel {
                Layout.fillWidth: true
                text: parent.modelData.title
                font.pixelSize: Theme.sizeMd
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        BentoPillChip {
            compact: true
            iconName: "book"
            text: agenda.path ? qsTr("CHANGE FILE") : qsTr("CHOOSE .ICS FILE")
            label: qsTr("Choose iCalendar file")
            onActivated: ControlCenterService.pickImage("calendar")
        }
        Item { Layout.fillWidth: true }
        BentoPillChip {
            visible: agenda.path.length > 0
            compact: true
            text: qsTr("REMOVE")
            label: qsTr("Remove calendar source")
            onActivated: ControlCenterService.setCalendarPath("")
        }
    }
}
