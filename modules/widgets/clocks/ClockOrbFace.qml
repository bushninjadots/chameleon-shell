pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../../inkfx"

// ClockOrbFace — Arrival Monolith C-ring clock wired to live Matugen wallpaper pigment.
Item {
    id: face
    readonly property QtObject widgetInk: host && host.widgetInk ? host.widgetInk : Theme
    property var host: null
    readonly property QtObject vis: host ? host.widgetVisual : null
    readonly property real orbSize: Math.max(24, Math.min(68, width * 0.26, height - 16))

    readonly property bool reactive: visible && !!host && host.active && (vis?.motionOn ?? !Theme.reducedMotion) && Theme.motionSpeed > 0
    property vector2d cursor: Qt.vector2d(48, 48)
    property vector2d velocity: Qt.vector2d(0, 0)
    property real strength: 0

    // The ink overlay can take hover delivery from a sibling. The frame
    // remains an ancestor of both layers and tracks the entire padded area.
    readonly property HoverHandler pointer: host ? host.framePointer : null
    readonly property bool tracking: reactive && !!pointer && pointer.hovered

    // Follow the pointer in the shader's 96px coordinate space. Beyond the rim,
    // compress distance so the time and date still pull on the nearest arc.
    readonly property vector2d targetPos: {
        if (!face.tracking) return Qt.vector2d(48, 48)
        const pos = pointer.point.position
        const p = face.mapFromItem(pointer.parent, pos.x, pos.y)
        const dx = (p.x - dial.x - dial.width / 2) / ring.scale
        const dy = (p.y - dial.y - dial.height / 2) / ring.scale
        const r = Math.hypot(dx, dy)
        const k = r > 36 ? (36 + 16 * (1 - 36 / r)) / r : 1
        return Qt.vector2d(48 + dx * k, 48 + dy * k)
    }
    readonly property real targetStrength: face.tracking
        ? 1 - 0.62 * Math.max(0, (Math.hypot(targetPos.x - 48, targetPos.y - 48) - 36) / 16) : 0
    onReactiveChanged: if (!reactive) {
        strength = 0
        velocity = Qt.vector2d(0, 0)
        cursor = Qt.vector2d(48, 48)
    }

    FrameAnimation {
        running: face.reactive && (Math.abs(face.targetStrength - face.strength) > 0.001
            || face.cursor.minus(face.targetPos).length() > 0.05 || face.velocity.length() > 0.05)
        onTriggered: {
            const dt = Math.min(0.05, Math.max(0.001, frameTime))
            const step = 1 - Math.exp(-dt * (face.tracking ? 28 : 18) / Theme.motionSpeed)
            const delta = face.targetPos.minus(face.cursor)
            const move = delta.length() < 0.1 ? delta : delta.times(step)
            face.cursor = face.cursor.plus(move)
            face.velocity = move.times(Math.min(1 / (60 * dt), 12 / Math.max(0.01, move.length())))
            const diff = face.targetStrength - face.strength
            face.strength = Math.abs(diff) < 0.002 ? face.targetStrength : face.strength + diff * step
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: Math.max(8, Math.round(face.width * 0.04))

        Item {
            id: dial
            Layout.preferredWidth: face.orbSize
            Layout.preferredHeight: face.orbSize
            Layout.alignment: Qt.AlignVCenter
            transform: Translate {
                x: (face.cursor.x - 48) * face.strength * 0.16
                y: (face.cursor.y - 48) * face.strength * 0.16
            }
            InkOrb {
                id: ring
                haloFloor: 0                       // desktop widget: no halo square behind the ring (zero backing)
                wheelPreview: true
                cx: face.orbSize / 2
                cy: face.orbSize / 2
                orbR: face.orbSize * 0.38
                time: 2.0 + face.strength * 0.45
                wallTex: face.host ? face.host.wallTex : null
                useExternalPointer: true
                extMousePos: face.cursor
                extMouseVel: face.velocity.times(face.strength)
                extMouseStrength: face.strength
                visible: GraphicsInfo.api !== GraphicsInfo.Software
            }
            Rectangle {
                anchors.centerIn: parent
                width: Math.round(face.orbSize * 0.72)
                height: width
                radius: width / 2
                scale: 1 + face.strength * 0.08
                color: "transparent"
                border.width: 2
                border.color: face.host ? face.host.accentPrimary : Theme.prismPrimary
                visible: GraphicsInfo.api === GraphicsInfo.Software
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 2
            WidgetGlyph {
                Layout.alignment: Qt.AlignLeft
                Layout.maximumWidth: parent.width
                visualCtx: face.vis
                text: face.host ? face.host.timeStr : ""
                color: face.widgetInk.text
                pixelSize: Math.min(Math.round(Theme.sizeXl * (face.vis ? face.vis.typeScale : 1)), Math.max(Theme.sizeXs, Math.floor((face.width - face.orbSize - 10) / Math.max(1, text.length * 0.66)))); weight: Font.DemiBold
            }
            Text {
                Layout.fillWidth: true
                text: face.host ? face.host.dateStr : ""
                color: face.host ? face.host.accentPrimary : face.widgetInk.textSecondary
                font { family: Theme.fontMono; pixelSize: Theme.sizeSm; features: Theme.fontFeatures; weight: Font.Bold }
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                visible: face.height >= 92
                text: face.host ? face.host.battText : ""
                color: face.widgetInk.muted
                font { family: Theme.fontMono; pixelSize: Theme.sizeXs; features: Theme.fontFeatures }
                elide: Text.ElideRight
            }
        }
    }
}
