pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import "ReactorGeom.js" as G

// ReactorPanel — the HUD plate that unrolls out of the dial toward the screen centre (sandbox .rx-panel): a chamfered,
// notched outline with a hatch, a link stub with a diamond back to the dial, the player column (ReactorMain) and the
// synced lyrics column (ReactorLyrics). The unroll is a clip edge travelling with the spring progress u (the plate
// itself keeps its shape); columns fade and slide in behind it, lyrics last. Mirrored for right-hand corners.
Item {
    id: panel
    required property var host
    property real u: 0
    readonly property bool atLeft: panel.host.atLeft
    readonly property real linkY: panel.host.cy - panel.host.py
    readonly property real linkW: Math.max(0, panel.host.rr * 0.12)

    Item {
        id: reveal
        clip: true
        y: -20
        height: panel.height + 40
        x: panel.atLeft ? -40 : panel.width * (1 - panel.u)
        width: panel.atLeft ? 40 + panel.width * panel.u : panel.width * panel.u + 40

        Item {
            id: plate
            x: -reveal.x
            y: 20
            width: panel.width
            height: panel.height

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                transform: Scale { origin.x: plate.width / 2; xScale: panel.atLeft ? 1 : -1 }
                ShapePath {
                    strokeColor: panel.host.glow ? Qt.rgba(panel.host.ink.r, panel.host.ink.g, panel.host.ink.b, 0.2) : "transparent"
                    strokeWidth: 4
                    fillColor: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, ShellState.geometry.global?.opacity ?? 0.92)
                    joinStyle: ShapePath.MiterJoin
                    PathSvg { path: G.panelPath(plate.width, plate.height) }
                }
                ShapePath {
                    strokeColor: panel.host.edge
                    strokeWidth: 1.2
                    fillColor: "transparent"
                    joinStyle: ShapePath.MiterJoin
                    PathSvg { path: G.panelPath(plate.width, plate.height) }
                }
                ShapePath {
                    strokeColor: "transparent"
                    fillColor: panel.host.neon ? Qt.rgba(panel.host.ink2.r, panel.host.ink2.g, panel.host.ink2.b, 0.8)
                        : panel.host.relay ? panel.host.ink : Theme.muted
                    PathSvg { path: G.hatchPath(plate.width) }
                }
            }

            // link back to the dial
            Rectangle {
                x: panel.atLeft ? -panel.linkW : plate.width
                y: panel.linkY - 0.75
                width: panel.linkW
                height: 1.5
                color: panel.host.ink
            }
            Rectangle {
                x: (panel.atLeft ? 0 : plate.width) - 3.5
                y: panel.linkY - 3.5
                width: 7
                height: 7
                rotation: 45
                color: panel.host.ink
                antialiasing: true
            }

            Row {
                id: body
                x: 26
                y: 22
                width: plate.width - 52
                height: plate.height - 40
                spacing: 22
                readonly property real slide: panel.atLeft ? -24 : 24

                ReactorMain {
                    host: panel.host
                    width: (body.width - body.spacing) * 1.05 / 2.05
                    height: body.height
                    opacity: Math.max(0, Math.min(1, panel.u * 1.6 - 0.6))
                    transform: Translate { x: (1 - panel.u) * body.slide }
                }
                Column {
                    id: lyrCol
                    width: (body.width - body.spacing) / 2.05
                    height: body.height
                    spacing: 8
                    opacity: Math.max(0, Math.min(1, panel.u * 2 - 1))
                    transform: Translate { x: (1 - panel.u) * body.slide }
                    Item {
                        width: lyrCol.width
                        height: lyrKey.implicitHeight
                        Text {
                            id: lyrKey
                            text: qsTr("LYRICS // SYNC")
                            color: panel.host.ink
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.sizeXs
                            font.letterSpacing: 1.4
                        }
                        Text {
                            anchors.right: parent.right
                            text: LyricsService.synced.length > 0 ? "LRC · " + LyricsService.synced.length + " LN"
                                : LyricsService.plain.length > 0 && !LyricsService.none ? qsTr("PLAIN")
                                : LyricsService.loading ? qsTr("FETCH…") : "—"
                            color: Theme.textSecondary
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.sizeXs
                            font.letterSpacing: 1.4
                        }
                    }
                    ReactorLyrics {
                        host: panel.host
                        open: panel.visible && panel.host.panelOpen
                        width: lyrCol.width
                        height: lyrCol.height - lyrKey.implicitHeight - lyrCol.spacing
                    }
                }
            }
        }
    }
}
