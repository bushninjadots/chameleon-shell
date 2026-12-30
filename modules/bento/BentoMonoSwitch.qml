import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// BentoMonoSwitch — frameless typographic + LineIcon quick-control row for BentoMonolith.
// Zero opaque box stacking: uses an ethereal horizontal ink-bleed gradient behind the left
// luminous accent rail, whisper hover wash, click ink ripple, press recoil, and drill chevrons.
Item {
    id: sw
    property string label: ""
    property string sub: ""
    property string iconName: "dots"
    property bool on: false
    property bool busy: false
    property bool canToggle: true
    property bool checkable: true
    property bool drill: false
    property bool navOnly: false
    readonly property alias bodyAction: body
    readonly property alias detailsAction: drillHit
    signal toggled()
    signal drilled()

    implicitHeight: 50
    scale: Theme.reducedMotion ? 1.0 : (body.pressed ? 0.975 : 1.0)
    Behavior on scale { NumberAnimation { duration: Theme.animMs(110); easing.type: Easing.OutCubic } }

    Item {
        anchors.fill: parent

        // Ethereal left-to-right ink bleed when active
        Rectangle {
            anchors.fill: parent
            radius: Theme.corner(6)
            opacity: sw.on ? (body.containsMouse || drillHit.containsMouse ? 1.0 : 0.86) : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.14) }
                GradientStop { position: 0.34; color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.30) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // Whisper hover wash when inactive
        Rectangle {
            anchors.fill: parent
            radius: Theme.corner(6)
            color: Qt.rgba(Theme.elevated.r, Theme.elevated.g, Theme.elevated.b, 0.24)
            opacity: !sw.on && (body.containsMouse || drillHit.containsMouse) ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: Theme.animMs(130); easing.type: Easing.OutCubic } }
        }

        // Expanding ink ripple on toggle
        Item {
            anchors.fill: parent
            clip: true
            Rectangle {
                id: inkRipple
                property real rx: sw.width * 0.4; property real ry: sw.height * 0.5; property real p: 1
                readonly property real maxD: Math.max(sw.width, sw.height) * 2.1
                x: rx - width / 2; y: ry - height / 2
                width: p * maxD; height: width; radius: width / 2
                color: sw.on ? Theme.nominal : Theme.signal
                opacity: (1 - p) * 0.28
                visible: !Theme.reducedMotion && p > 0.005 && p < 0.995
            }
            NumberAnimation { id: rippleAnim; target: inkRipple; property: "p"; from: 0; to: 1; duration: Theme.animMs(360); easing.type: Easing.OutCubic }
        }

        // Keyboard focus ring only
        Rectangle {
            anchors.fill: parent; radius: Theme.corner(6); color: "transparent"
            visible: body.activeFocus || drillHit.activeFocus
            border.width: 1; border.color: Theme.signal
        }
    }

    // 2.5 px vertical luminous rail when active
    Rectangle {
        anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 2 }
        width: 2.5
        height: Math.max(20, parent.height - 16)
        radius: 1.5
        color: Theme.signal
        opacity: sw.on ? 1.0 : (body.containsMouse ? 0.32 : 0.0)
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
    }

    RowLayout {
        anchors { fill: parent; leftMargin: 12; rightMargin: 8 }
        spacing: 10

        Item {
            Layout.preferredWidth: 16; Layout.preferredHeight: 16
            LineIcon {
                anchors.centerIn: parent; width: 15; height: 15
                name: sw.iconName
                color: !sw.canToggle ? Theme.muted : sw.on ? Theme.text : (body.containsMouse ? Theme.text : Theme.textSecondary)
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            BentoLabel {
                Layout.fillWidth: true
                text: sw.label
                font.pixelSize: Theme.sizeText; font.weight: sw.on ? Font.Bold : Font.Medium
                color: !sw.canToggle ? Theme.muted : sw.on ? Theme.text : (body.containsMouse ? Theme.text : Theme.textSecondary)
            }
            BentoLabel {
                Layout.fillWidth: true
                text: sw.busy ? qsTr("Working…") : (sw.sub || (sw.on ? qsTr("On") : qsTr("Off")))
                font.pixelSize: Theme.sizeRead; font.weight: Font.Medium
                color: sw.busy ? Theme.signal
                     : sw.sub.indexOf("[!]") === 0 ? Theme.warning
                     : sw.on ? Theme.nominal : Theme.muted
            }
        }

        BentoLabel {
            visible: sw.drill || sw.navOnly
            text: "›"
            font.pixelSize: Theme.sizeLg
            color: drillHit.containsMouse || drillHit.activeFocus || (sw.navOnly && body.containsMouse) ? Theme.signal : Theme.muted
            Layout.preferredWidth: 14
            horizontalAlignment: Text.AlignRight
        }
    }

    PanelAction {
        id: body
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; right: sw.drill ? drillZone.left : parent.right }
        enabled: sw.canToggle && !sw.busy
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        Accessible.role: sw.checkable ? Accessible.CheckBox : Accessible.Button
        Accessible.checked: sw.checkable && sw.on
        label: sw.label + (sw.sub ? " · " + sw.sub : "") + (sw.checkable ? (sw.on ? ", on" : ", off") : "")
        onPressed: e => { inkRipple.rx = e.x; inkRipple.ry = e.y }
        onActivated: {
            if (!Theme.reducedMotion) rippleAnim.restart()
            sw.toggled()
        }
    }

    Item {
        id: drillZone
        visible: sw.drill
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
        width: sw.drill ? 28 : 0
        PanelAction {
            id: drillHit
            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            label: qsTr("%1 options").arg(sw.label)
            onActivated: sw.drilled()
        }
    }
}
