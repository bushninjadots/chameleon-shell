import QtQuick
import QtQuick.Shapes
import qs.services
import "../../../services/shadow/ShadowLook.js" as SL

// LightSheet — where the light comes from. The shadows of everything under it fall away from the lamp.
Item {
    id: root
    property var sheet: null
    clip: sheet !== null && sheet.mine
    readonly property var cfg: Shadows.cfg || ({})
    readonly property string hint: Shadows.panelsOn || Shadows.windowsOn || Shadows.parts.widgets.look !== "off" ? qsTr("Carry the lamp. The shadows fall away from it.") : qsTr("Shadows are off, so the lamp moves nothing. Turn them on under Shadows.")
    // the dials say where a shadow falls; the lamp is on the other side
    readonly property var at: ({ x: 0.5 - SL.dial("side", cfg.side) * 0.22, y: 0.62 - SL.dial("drop", cfg.drop) * 0.24 })
    function put(x, y) {
        const near = v => Math.round(v / 0.05) * 0.05
        ShellState.set("layout", "shadows", Object.assign({}, cfg, { side: SL.dial("side", near((0.5 - x) / 0.22).toFixed(2)), drop: SL.dial("drop", near((0.62 - y) / 0.24).toFixed(2)) }))
    }
    Loader { x: root.width - width - 70; y: root.height - height - 60; active: root.sheet !== null && root.sheet.mine; sourceComponent: ThemeSample {} }
    Rectangle {
        visible: NightLightService.enabled
        anchors.fill: parent; antialiasing: true
        color: Qt.rgba(1, 0.49, 0.1, Math.max(0, (6500 - NightLightService.temperature) / 14000))
    }
    Shape {
        readonly property real d: root.height * 0.62
        x: root.at.x * root.width - d / 2; y: root.at.y * root.height - d / 2; width: d; height: d
        ShapePath {
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: root.height * 0.31; centerY: centerX; focalX: centerX; focalY: centerY; centerRadius: centerX
                GradientStop { position: 0; color: Qt.alpha(Theme.signal, 0.5) }
                GradientStop { position: 0.12; color: Qt.alpha(Theme.signal, 0.2) }
                GradientStop { position: 1; color: Qt.alpha(Theme.signal, 0) }
            }
            PathAngleArc { centerX: root.height * 0.31; centerY: centerX; radiusX: centerX; radiusY: centerX; startAngle: 0; sweepAngle: 360 }
        }
    }
    Rectangle {
        id: lamp
        readonly property real px: root.sheet ? root.sheet.px : 1
        readonly property bool live: root.sheet !== null && root.sheet.mine
        x: root.at.x * root.width - width / 2; y: root.at.y * root.height - height / 2; width: 46; height: 46; radius: width / 2; antialiasing: true
        color: live && (hand.containsMouse || activeFocus) ? Theme.signal : Theme.text
        activeFocusOnTab: live || activeFocus
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("The lamp")
        Accessible.description: qsTr("Arrow keys carry it. The shadows fall away from it")
        Keys.onLeftPressed: root.put(root.at.x - 0.022, root.at.y)
        Keys.onRightPressed: root.put(root.at.x + 0.022, root.at.y)
        Keys.onUpPressed: root.put(root.at.x, root.at.y - 0.024)
        Keys.onDownPressed: root.put(root.at.x, root.at.y + 0.024)
        MouseArea {
            id: hand
            anchors.fill: parent; anchors.margins: -8
            enabled: lamp.live; hoverEnabled: enabled; preventStealing: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            Accessible.ignored: true
            onPressed: lamp.forceActiveFocus()
            onPositionChanged: e => { if (pressed) { const p = mapToItem(root, e.x, e.y); root.put(p.x / root.width, p.y / root.height) } }
        }
    }
}
