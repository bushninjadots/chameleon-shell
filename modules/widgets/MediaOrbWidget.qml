pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Effects
import qs.services
import qs.components
import "../inkfx"

// MediaOrbWidget — Arrival Monolith circular album orb + morphing InkOrb halo + radial scrub + transport.
Item {
    id: root
    property QtObject widgetInk: Theme
    UsersDemand { service: MprisService; active: root.visible }

    readonly property bool loaded: MprisService.hasPlayer
    readonly property bool playing: MprisService.playing
    property bool scrubbing: false
    property real scrubFrac: 0
    readonly property real liveProgress: root.loaded && MprisService.length > 0
        ? Math.max(0, Math.min(1, MprisService.position / MprisService.length)) : 0
    readonly property real progress: root.scrubbing ? root.scrubFrac : root.liveProgress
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
            id: orbBox
            Layout.preferredWidth: root.orbPx
            Layout.preferredHeight: root.orbPx
            Layout.alignment: Qt.AlignVCenter

            HoverHandler { id: orbHover; enabled: root.visible && !Theme.reducedMotion; blocking: false }

            InkOrb {
                coveredCenter: true
                cx: root.orbPx / 2
                cy: root.orbPx / 2
                orbR: root.orbPx * 0.44
                time: 2.4
                interactive: true
                useExternalPointer: orbHover.hovered
                extMousePos: Qt.vector2d(48 + (orbHover.point.position.x - root.orbPx / 2) / Math.max(0.2, orbR / 36.0),
                                         48 + (orbHover.point.position.y - root.orbPx / 2) / Math.max(0.2, orbR / 36.0))
                extMouseStrength: orbHover.hovered ? 0.9 : 0.0
                visible: GraphicsInfo.api !== GraphicsInfo.Software
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"; strokeColor: Theme.hairline; strokeWidth: 1.5
                    PathAngleArc {
                        centerX: root.orbPx / 2; centerY: root.orbPx / 2
                        radiusX: root.orbPx / 2 - 2; radiusY: root.orbPx / 2 - 2
                        startAngle: -90; sweepAngle: 360
                    }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: root.loaded ? Theme.signal : "transparent"
                    strokeWidth: root.scrubbing || scrubMa.ringHovered ? 3.0 : 2.2
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: root.orbPx / 2; centerY: root.orbPx / 2
                        radiusX: root.orbPx / 2 - 2; radiusY: root.orbPx / 2 - 2
                        startAngle: -90; sweepAngle: Math.round(root.progress * 360)
                    }
                }
            }

            MouseArea {
                id: scrubMa
                anchors.fill: parent
                z: 4
                hoverEnabled: true
                enabled: root.loaded && MprisService.canSeek && MprisService.length > 0 && !WidgetLayoutService.editMode
                property bool ringHovered: false
                cursorShape: ringHovered || root.scrubbing ? Qt.PointingHandCursor : Qt.ArrowCursor
                Accessible.role: Accessible.Slider
                Accessible.name: qsTr("Scrub track position")
                function hitAt(mx, my) {
                    const dx = mx - root.orbPx / 2, dy = my - root.orbPx / 2, r = Math.hypot(dx, dy)
                    const deg = ((Math.atan2(dy, dx) * 180 / Math.PI) + 90 + 360) % 360
                    return { inRing: r >= root.orbPx * 0.34, frac: deg / 360 }
                }
                onExited: ringHovered = false
                onPressed: m => {
                    const p = hitAt(m.x, m.y)
                    if (!p.inRing) { m.accepted = false; return }
                    root.scrubbing = true; root.scrubFrac = p.frac
                }
                onPositionChanged: m => {
                    const p = hitAt(m.x, m.y)
                    ringHovered = p.inRing
                    if (root.scrubbing) root.scrubFrac = p.frac
                }
                onReleased: { if (root.scrubbing) { root.scrubbing = false; MprisService.seekTo(root.scrubFrac * MprisService.length) } }
                onCanceled: root.scrubbing = false
            }

            Item {
                id: maskHolder
                anchors.centerIn: parent
                width: Math.round(root.orbPx * 0.64); height: width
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
                color: root.widgetInk.text; font.family: Theme.fontDisplay; font.pixelSize: Theme.sizeMd; font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                text: root.loaded ? (MprisService.artist || qsTr("Unknown Artist")) : qsTr("MEDIA // IDLE")
                color: root.widgetInk.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeSm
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
