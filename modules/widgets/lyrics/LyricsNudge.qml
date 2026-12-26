pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../content"

// LyricsNudge — for a song whose words run early or late: a quarter second at a time, kept for that song. The middle puts
// it back on time. Shown while the pointer is on the widget.
Row {
    id: row
    required property var host
    readonly property bool focused: early.held || home.held || late.held
    readonly property real by: LyricsService.nudge
    spacing: 4
    LyricsNudgeButton { id: early; host: row.host; text: qsTr("Earlier"); label: qsTr("Show the words earlier"); onInvoked: LyricsService.setNudge(row.by - 0.25) }
    LyricsNudgeButton { id: home; host: row.host; text: row.by ? (row.by > 0 ? "+" : "−") + Math.abs(row.by) + " s" : qsTr("On time"); lit: row.by !== 0; label: row.by ? qsTr("Put the words back on time") : qsTr("The words are on time"); onInvoked: LyricsService.setNudge(0) }
    LyricsNudgeButton { id: late; host: row.host; text: qsTr("Later"); label: qsTr("Show the words later"); onInvoked: LyricsService.setNudge(row.by + 0.25) }
}
