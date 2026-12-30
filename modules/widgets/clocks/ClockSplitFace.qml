pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// ClockSplitFace — Twin chamfered split-flap mechanical clock tiles colored by Matugen tokens.
Item {
    id: face
    readonly property QtObject widgetInk: host && host.widgetInk ? host.widgetInk : Theme
    property var host: null
    readonly property QtObject vis: host ? host.widgetVisual : null

    readonly property color p1: face.host ? face.host.accentPrimary : Theme.prismPrimary
    readonly property color p2: face.host ? face.host.accentSecondary : Theme.prismSecondary
    readonly property bool colonLit: face.host ? (face.host.secVal % 2 === 0 || !(face.vis?.motionOn ?? !Theme.reducedMotion)) : true
    readonly property real ts: vis ? vis.typeScale : 1   // typeScale; the caps below keep scaled numerals inside the face
    readonly property int digitPx: Math.round(Math.min((Math.round(Theme.sizeXl * Math.max(1.4, Math.min(5, Math.min(width * 0.24, height * 0.5) / Math.max(12, Theme.sizeXl))))) * ts, height * 0.4))

    component FlapTile: Rectangle {
        id: tile
        property string value: "00"
        property color tint: face.widgetInk.text
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: Theme.corner(8)
        // frameless: the flap is drawn as its outline and hinge only (no plate behind the digits)
        readonly property bool bare: face.host ? face.host.isFrameless : false
        color: bare ? "transparent" : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.86)
        border.width: bare ? 0 : 1
        border.color: Theme.outlineOf(face.p1, bare ? 0.7 : 0.32, ShellState.widgetLineless)

        WidgetGlyph {
            anchors.centerIn: parent
            visualCtx: face.vis
            text: tile.value
            color: tile.tint
            pixelSize: face.digitPx; weight: Font.Bold
        }
        Rectangle {
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
            visible: !tile.bare
            height: 2      // the hinge gap between the two flaps: cut through the digits, not drawn over them
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.92)
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            FlapTile { value: face.host ? face.host.hoursStr : "00"; tint: face.widgetInk.text }

            Column {
                Layout.alignment: Qt.AlignVCenter
                spacing: 8
                opacity: face.colonLit ? 1.0 : 0.28   // steps, no fade: a fade redraws the full-screen widget layer every second
                Rectangle { width: 5; height: 5; radius: 2.5; color: face.p1 }
                Rectangle { width: 5; height: 5; radius: 2.5; color: face.p2 }
            }

            FlapTile { value: face.host ? face.host.minsStr : "00"; tint: face.p1 }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text {
                text: face.host ? face.host.dateStr : ""
                color: face.widgetInk.text
                font { family: Theme.fontMono; pixelSize: Math.round(Theme.sizeSm * face.ts); weight: Font.Bold; features: Theme.fontFeatures }
            }
            Text {
                visible: face.host && face.host.ampmStr !== ""
                text: face.host ? face.host.ampmStr : ""
                color: face.p1
                font { family: Theme.fontDisplay; pixelSize: Math.round(Theme.sizeXs * face.ts); weight: Font.Bold }
            }
            Item { Layout.fillWidth: true }
            Text {
                visible: face.width >= 170
                text: face.host ? face.host.battText : ""
                color: face.widgetInk.muted
                font { family: Theme.fontMono; pixelSize: Math.round(Theme.sizeXs * face.ts); features: Theme.fontFeatures }
            }
        }
    }
}
