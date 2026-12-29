pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// NotifAppFilter — horizontal source chip row ("ALL", "GITHUB", "DISCORD", ...) to narrow the notification history.
Item {
    id: root
    property var sources: []          // [{ key, label, count }]
    property int totalCount: 0
    property string activeKey: ""     // "" = all sources
    signal picked(string key)

    visible: root.sources.length > 1 || root.activeKey !== ""
    implicitHeight: 22

    Flickable {
        id: strip
        anchors.fill: parent
        contentWidth: row.implicitWidth
        contentHeight: height
        clip: true
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds

        WheelHandler {
            target: null
            onWheel: event => {
                const maxX = Math.max(0, strip.contentWidth - strip.width)
                const dx = event.angleDelta.x !== 0 ? event.angleDelta.x : event.angleDelta.y
                strip.contentX = Math.max(0, Math.min(maxX, strip.contentX - dx * 0.5))
            }
        }

        Row {
            id: row
            height: strip.height
            spacing: 4

            Repeater {
                model: [{ key: "", label: qsTr("ALL"), count: root.totalCount }].concat(root.sources || [])

                Rectangle {
                    id: chip
                    required property var modelData
                    readonly property bool selected: chip.modelData.key === root.activeKey
                    anchors.verticalCenter: parent.verticalCenter
                    height: 20
                    width: lbl.implicitWidth + 12
                    radius: Theme.corner(4)
                    color: chip.selected ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.18)
                         : (chipAct.containsMouse ? Theme.elevated : Theme.surface)
                    border.width: 1
                    border.color: chip.selected ? Theme.signal : Theme.hairline

                    NotifLabel {
                        id: lbl
                        anchors.centerIn: parent
                        text: chip.modelData.label.toUpperCase() + " · " + chip.modelData.count
                        color: chip.selected ? Theme.signal : Theme.textSecondary
                        font.pixelSize: Theme.sizeXs
                    }

                    PanelAction {
                        id: chipAct
                        label: chip.modelData.key === ""
                            ? qsTr("Show all notifications")
                            : qsTr("Show %1 notifications").arg(chip.modelData.label)
                        anchors { fill: parent; topMargin: -2; bottomMargin: -2 }
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onActivated: root.picked(chip.selected && chip.modelData.key !== "" ? "" : chip.modelData.key)
                    }
                }
            }
        }
    }
}
