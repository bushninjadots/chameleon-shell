pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento
import "../../services/radio/RadioLogic.js" as Logic

// RadioList — the stations (named once found), or the log of what the hosts have said about this machine.
ListView {
    id: list
    property bool showLog: false
    readonly property var stations: RadioService.hello?.stations ?? []
    clip: true
    spacing: 4
    boundsBehavior: Flickable.StopAtBounds
    model: showLog ? RadioService.log : stations
    Controls.ScrollBar.vertical: ChameleonScrollBar {}

    BentoLabel {
        anchors.centerIn: parent
        visible: list.count === 0 && list.showLog
        text: qsTr("Nothing written down yet.")
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeSm
    }
    delegate: Rectangle {
        id: row
        required property var modelData
        readonly property bool here: !list.showLog && RadioService.st.station === modelData.id
        readonly property string title: list.showLog ? String(modelData.text || "").replace(/\.? ?\.\.\. ?/g, "… ") : Logic.title(modelData, RadioService.st.met)
        readonly property var home: list.showLog ? list.stations.find(s => s.id === modelData.host) : modelData
        function pick() { if (!home) return; if (!RadioService.on) RadioService.send({ do: "on" }); RadioService.tune(home.f) }
        width: list.width - (list.contentHeight > list.height ? 6 : 0)
        height: list.showLog ? words.implicitHeight + 12 : 28
        radius: Theme.corner(6)
        color: row.here ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.14) : hit.containsMouse ? Theme.elevated : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.68)
        border.width: 1
        border.color: row.here ? Theme.signal : Theme.hairline
        RowLayout {
            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
            spacing: 8
            BentoLabel { Layout.preferredWidth: 38; text: list.showLog ? row.modelData.at || "" : Logic.freq(row.modelData.f); font.pixelSize: Theme.sizeSm; color: row.here ? Theme.text : Theme.textSecondary }
            ColumnLayout {
                id: words
                Layout.fillWidth: true
                spacing: 2
                ChamLabel { Layout.fillWidth: true; text: row.title; font.pixelSize: Theme.sizeSm; font.weight: Font.Medium; elide: Text.ElideRight; wrapMode: list.showLog ? Text.Wrap : Text.NoWrap; maximumLineCount: list.showLog ? 3 : 1 }
                BentoLabel { Layout.fillWidth: true; visible: list.showLog; text: (row.home ? row.home.short + "  " : "") + (row.modelData.fact || ""); font.pixelSize: Theme.sizeXs; color: Theme.textSecondary }
            }
            BentoLabel { visible: !list.showLog && RadioService.st.met.indexOf(row.modelData.id) < 0; text: visible ? row.modelData.kind : "";   /* a hint, until you have found it */ font.pixelSize: Theme.sizeXs; font.weight: Font.Medium; color: Theme.textSecondary }
        }
        PanelAction { id: hit; anchors.fill: parent; hoverEnabled: true; enabled: Boolean(row.home); cursorShape: Qt.PointingHandCursor; label: row.title; onActivated: row.pick() }
    }
}
