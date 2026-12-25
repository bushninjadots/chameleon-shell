pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento
import "../../services/radio/RadioLogic.js" as Logic

// RadioList — the stations (named once found), or the log of what the hosts have said about this machine. Plain rows with a
// hairline between them; the station you are on has the mark.
ListView {
    id: list
    property bool showLog: false
    readonly property var stations: RadioService.hello?.stations ?? []
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    model: showLog ? RadioService.log : stations
    Controls.ScrollBar.vertical: ChameleonScrollBar {}

    BentoLabel {
        anchors.centerIn: parent
        visible: list.count === 0 && list.showLog
        text: qsTr("Nothing written down yet.")
        color: Theme.textSecondary
    }
    delegate: Rectangle {
        id: row
        required property var modelData
        required property int index
        readonly property bool here: !list.showLog && RadioService.on && RadioService.st.station === modelData.id
        readonly property bool found: list.showLog || RadioService.st.met.indexOf(modelData.id) >= 0
        readonly property string title: list.showLog ? String(modelData.text || "").replace(/\.? ?\.\.\. ?/g, "… ") : Logic.title(modelData, RadioService.st.met)
        readonly property var home: list.showLog ? list.stations.find(s => s.id === modelData.host) : modelData
        function pick() { if (!home) return; if (!RadioService.on) RadioService.send({ do: "on" }); RadioService.tune(home.f) }
        width: list.width - (list.contentHeight > list.height ? 6 : 0)
        height: words.implicitHeight + (list.showLog ? 16 : 14)
        radius: Theme.corner(4)
        color: hit.containsMouse ? Theme.elevated : "transparent"
        Rectangle { visible: row.index > 0; width: parent.width; height: 1; color: Theme.hairline; opacity: 0.6 }
        Rectangle { visible: row.here; anchors.verticalCenter: parent.verticalCenter; width: 2; height: parent.height - 12; radius: 1; color: Theme.signal }
        RowLayout {
            anchors { fill: parent; leftMargin: 10; rightMargin: 8 }
            spacing: 8
            BentoLabel {
                Layout.preferredWidth: Math.max(42, Math.ceil(Theme.sizeMd * 3.6))
                Layout.alignment: list.showLog ? Qt.AlignTop : Qt.AlignVCenter
                Layout.topMargin: list.showLog ? 8 : 0
                text: list.showLog ? row.modelData.at || "" : Logic.freq(row.modelData.f)
                font.pixelSize: Theme.sizeMd
                font.weight: row.here ? Font.Bold : Font.Medium
                color: row.here ? Theme.text : Theme.textSecondary
            }
            ColumnLayout {
                id: words
                Layout.fillWidth: true
                spacing: 3
                ChamLabel {
                    Layout.fillWidth: true
                    text: row.title
                    color: row.found ? Theme.text : Theme.textSecondary
                    font.pixelSize: Theme.sizeMd
                    font.weight: row.here ? Font.Bold : Font.Medium
                    elide: Text.ElideRight
                    wrapMode: list.showLog ? Text.Wrap : Text.NoWrap
                    maximumLineCount: list.showLog ? 4 : 1
                }
                BentoLabel { Layout.fillWidth: true; visible: list.showLog; text: [row.home?.short, row.modelData.fact].filter(t => t).join("  "); font.weight: Font.Medium; color: Theme.textSecondary }
            }
            BentoLabel { visible: !row.found; text: visible ? row.modelData.kind || "" : "";   /* a hint, until you have found it */ font.weight: Font.Medium; color: Theme.textSecondary }
        }
        PanelAction { id: hit; anchors.fill: parent; hoverEnabled: true; enabled: Boolean(row.home); cursorShape: Qt.PointingHandCursor; label: row.title; onActivated: row.pick() }
    }
}
