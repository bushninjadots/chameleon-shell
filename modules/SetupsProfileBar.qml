pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services

// SetupsProfileBar — compact live contextual visual override strip inside SetupsSheet (Super+U › Profile only).
Item {
    id: bar
    required property string profileId
    required property color edge

    readonly property bool customizable: profileId === "coding" || profileId === "music" || profileId === "focus"
    readonly property var ov: (ContextProfile.overrides || {})[profileId] || ({})
    readonly property var fx: customizable ? ContextProfile.fxFor(profileId) : null
    readonly property string effGlyph: fx ? (fx.inkGlyphOverride || (ShellState.layout || {}).inkGlyph || "morph") : ""
    readonly property string effFlow: fx ? (fx.inkBackdropOverride || (ShellState.layout || {}).inkBackdrop || "ribbons") : ""
    readonly property bool hasCustom: customizable && (typeof ov.inkGlyph === "string" || typeof ov.inkBackdrop === "string" || typeof ov.barQuiet === "boolean")

    implicitHeight: row.implicitHeight + 8

    function cycleKey(key, choices, current) {
        const i = choices.indexOf(current)
        const patch = {}
        patch[key] = choices[(i + 1) % choices.length]
        ContextProfile.setProfileOverride(profileId, patch)
    }

    component Pill: Rectangle {
        id: p
        property string label: ""
        property bool active: false
        property string a11y: ""
        signal hit()
        Layout.preferredWidth: lbl.implicitWidth + 14
        Layout.preferredHeight: 20
        radius: Theme.corner(4)
        color: p.active ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16)
             : ma.containsMouse ? Theme.elevated : Theme.surface
        border.width: 1
        border.color: p.active || ma.containsMouse ? Theme.signal : bar.edge
        Accessible.role: Accessible.Button
        Accessible.name: p.a11y || p.label
        Accessible.onPressAction: p.hit()
        ChamLabel {
            id: lbl
            anchors.centerIn: parent
            text: p.label
            font.pixelSize: Theme.sizeXs
            color: p.active ? Theme.signal : Theme.text
        }
        MouseArea {
            id: ma
            anchors.fill: parent
            anchors.margins: -2
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: p.hit()
        }
    }

    RowLayout {
        id: row
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
        spacing: 6

        Pill {
            active: ContextProfile.adaptVisuals
            label: qsTr("ADAPT: %1").arg(ContextProfile.adaptVisuals ? qsTr("ON") : qsTr("OFF"))
            a11y: qsTr("Toggle adaptive profile visuals")
            onHit: ShellState.set("layout", "contextAdaptVisuals", !ContextProfile.adaptVisuals)
        }
        Pill {
            visible: bar.customizable && ContextProfile.adaptVisuals
            label: qsTr("GLYPH · %1").arg(bar.effGlyph.toUpperCase())
            a11y: qsTr("Cycle %1 profile glyph").arg(bar.profileId)
            onHit: bar.cycleKey("inkGlyph", ContextProfile.inkGlyphs, bar.effGlyph)
        }
        Pill {
            visible: bar.customizable && ContextProfile.adaptVisuals
            label: qsTr("FLOW · %1").arg(bar.effFlow.toUpperCase())
            a11y: qsTr("Cycle %1 profile ink flow").arg(bar.profileId)
            onHit: bar.cycleKey("inkBackdrop", ["ribbons", "sea", "threads", "aurora", "contours", "vortex", "off"], bar.effFlow)
        }
        Item { Layout.fillWidth: true }
        Pill {
            visible: bar.hasCustom
            label: "↺"
            a11y: qsTr("Reset %1 profile visuals").arg(bar.profileId)
            onHit: ContextProfile.resetProfileOverride(bar.profileId)
        }
    }
}
