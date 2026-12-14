pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Effects
import qs.services
import qs.components

// MediaOrbWidget — Arrival Monolith circular album orb + radial signal progress + compact transport controls.
Item {
    id: root
    UsersDemand { service: MprisService; active: root.visible }

    readonly property bool loaded: MprisService.hasPlayer
    readonly property bool playing: MprisService.playing
    readonly property real progress: root.loaded && MprisService.length > 0
        ? Math.max(0, Math.min(1, MprisService.position / MprisService.length)) : 0
    readonly property string artSrc: root.loaded
        ? (MprisService.artUrl || CoverService.url(MprisService.artist, MprisService.album, MprisService.title)) : ""
    readonly property real orbPx: Math.max(56, Math.min(92, root.height - 24))

    component CtrlBtn: Rectangle {
        id: cbtn
        required property string iconName
        required property string label
        property bool accent: false
        signal activated()
        implicitWidth: 26; implicitHeight: 26; radius: 13
        color: cbtn.accent ? Theme.signal : (ma.containsMouse ? Theme.elevated : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72))
        border.width: ma.activeFocus ? 1 : 0; border.color: Theme.signal
        LineIcon {
            anchors.centerIn: parent; width: 12; height: 12; name: cbtn.iconName
            color: cbtn.accent ? Theme.base : (ma.containsMouse ? Theme.text : Theme.textSecondary)
        }
        MouseArea {
            id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            activeFocusOnTab: true
            Accessible.role: Accessible.Button; Accessible.name: cbtn.label; Accessible.onPressAction: cbtn.activated()
            Keys.onSpacePressed: cbtn.activated()
            Keys.onReturnPressed: cbtn.activated()
            onClicked: cbtn.activated()
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 12

        Item {
            Layout.preferredWidth: root.orbPx
            Layout.preferredHeight: root.orbPx
            Layout.alignment: Qt.AlignVCenter

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"; strokeColor: Theme.hairline; strokeWidth: 2
                    PathAngleArc {
                        centerX: root.orbPx / 2; centerY: root.orbPx / 2
                        radiusX: root.orbPx / 2 - 2; radiusY: root.orbPx / 2 - 2
                        startAngle: -90; sweepAngle: 360
                    }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: root.loaded ? Theme.signal : "transparent"
                    strokeWidth: 2.5
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: root.orbPx / 2; centerY: root.orbPx / 2
                        radiusX: root.orbPx / 2 - 2; radiusY: root.orbPx / 2 - 2
                        startAngle: -90; sweepAngle: Math.round(root.progress * 360)
                    }
                }
            }

            Item {
                id: maskHolder
                anchors.centerIn: parent
                width: root.orbPx - 10; height: root.orbPx - 10
                Rectangle {
                    id: orbMask; anchors.fill: parent; radius: width / 2; visible: false
                    layer.enabled: true
                }
                Rectangle {
                    anchors.fill: parent; radius: width / 2; color: Theme.surface
                    visible: cover.status !== Image.Ready
                    LineIcon { anchors.centerIn: parent; width: 20; height: 20; name: "note"; color: Theme.textSecondary }
                }
                Image {
                    id: cover; anchors.fill: parent; source: root.artSrc; asynchronous: true
                    sourceSize: Qt.size(160, 160); fillMode: Image.PreserveAspectCrop
                    visible: status === Image.Ready
                    layer.enabled: true
                    layer.effect: MultiEffect { maskEnabled: true; maskSource: orbMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 4
            Text {
                Layout.fillWidth: true
                text: root.loaded ? (MprisService.title || qsTr("Unknown Track")) : qsTr("No Active Player")
                color: Theme.text; font.family: Theme.fontDisplay; font.pixelSize: Theme.sizeMd; font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                text: root.loaded ? (MprisService.artist || qsTr("Unknown Artist")) : qsTr("MEDIA // IDLE")
                color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeSm
                elide: Text.ElideRight
            }
            Item { Layout.preferredHeight: 2 }
            RowLayout {
                spacing: 6
                visible: root.loaded
                CtrlBtn { iconName: "prev"; label: qsTr("Previous track"); onActivated: MprisService.previous() }
                CtrlBtn { iconName: root.playing ? "pause" : "play"; label: root.playing ? qsTr("Pause") : qsTr("Play"); accent: true; onActivated: MprisService.togglePlay() }
                CtrlBtn { iconName: "next"; label: qsTr("Next track"); onActivated: MprisService.next() }
            }
        }
    }
}
