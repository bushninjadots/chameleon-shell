import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// BentoTile — Inkform icon-led quick control tile with InkPointerReaction wash, status rail,
// expanding ink ripple, press recoil, and compact drill pill.
Item {
    id: tile
    property string label: ""
    property string sub: ""
    property string iconName: ""
    property bool on: false
    property bool drill: false
    property bool busy: false
    property bool canToggle: true
    property bool checkable: true
    readonly property alias bodyAction: body
    readonly property alias detailsAction: drillHit
    signal toggled()
    signal drilled()

    implicitHeight: 46
    scale: Theme.reducedMotion ? 1.0 : (body.pressed ? 0.965 : 1.0)
    Behavior on scale { NumberAnimation { duration: Theme.animMs(110); easing.type: Easing.OutCubic } }

    PanelPlate { id: plate; hovered: body.containsMouse; marked: tile.on || body.activeFocus; mark: body.activeFocus ? Theme.signal : Theme.nominal }
    Rectangle {
        id: cardBg
        anchors.fill: parent
        radius: plate.ball ? plate.endRadius : Theme.corner(7)
        clip: true
        color: plate.styled ? "transparent" : tile.on
             ? Qt.rgba(Theme.elevated.r, Theme.elevated.g, Theme.elevated.b, 0.84)
             : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72)
        border.width: plate.styled ? 0 : 1
        border.color: body.activeFocus ? Theme.signal
                    : tile.on ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.58)
                    : Theme.hairline
        Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }

        InkPointerReaction {
            z: 0
            radius: cardBg.radius
            showRail: !plate.styled
            selected: tile.on
            accent: tile.on ? Theme.nominal : Theme.signal
        }

        Rectangle {
            id: inkRipple
            property real rx: tile.width * 0.5
            property real ry: tile.height * 0.5
            property real p: 1
            readonly property real maxD: Math.max(tile.width, tile.height) * 2.2
            x: rx - width / 2
            y: ry - height / 2
            width: p * maxD
            height: width
            radius: width / 2
            color: tile.on ? Theme.nominal : Theme.signal
            opacity: (1 - p) * 0.34
            visible: !Theme.reducedMotion && p > 0.005 && p < 0.995
        }
        NumberAnimation {
            id: rippleAnim
            target: inkRipple
            property: "p"
            from: 0
            to: 1
            duration: Theme.animMs(380)
            easing.type: Easing.OutCubic
        }
    }

    Rectangle {
        id: iconWell
        anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: plate.ball ? 11 : 8 }
        width: 24
        height: 24
        radius: plate.ball ? 12 : Theme.corner(5)
        color: tile.on ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.22) : Theme.surface

        LineIcon {
            anchors.centerIn: parent
            name: tile.iconName || "dots"
            width: 12
            height: 12
            color: tile.on ? Theme.nominal : Theme.textSecondary
        }
    }

    Column {
        anchors {
            left: iconWell.right
            right: tile.drill ? detail.left : parent.right
            verticalCenter: parent.verticalCenter
            leftMargin: 6
            rightMargin: tile.drill ? 4 : 7
        }
        spacing: 1

        BentoLabel {
            width: parent.width
            text: tile.label
            font.pixelSize: Theme.sizeRead
            font.weight: Font.DemiBold; font.letterSpacing: 0
            fontSizeMode: Text.HorizontalFit; minimumPixelSize: Theme.sizeRead
            color: Theme.text
        }
        BentoLabel {
            width: parent.width
            text: tile.busy ? qsTr("Working") : tile.sub
            font.pixelSize: Theme.sizeRead; font.letterSpacing: 0
            fontSizeMode: Text.HorizontalFit; minimumPixelSize: Theme.sizeRead
            color: tile.on ? Theme.nominal : Theme.textSecondary
        }
    }

    PanelAction {
        id: body
        anchors {
            left: parent.left
            top: parent.top
            bottom: parent.bottom
            right: tile.drill ? detail.left : parent.right
            rightMargin: tile.drill ? 2 : 0
        }
        label: tile.label
        enabled: tile.canToggle && !tile.busy
        Accessible.role: tile.checkable ? Accessible.CheckBox : Accessible.Button
        Accessible.checked: tile.checkable && tile.on
        Accessible.description: tile.busy ? qsTr("Changing state") : tile.sub
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: e => { inkRipple.rx = e.x; inkRipple.ry = e.y }
        onActivated: {
            if (!Theme.reducedMotion) rippleAnim.restart()
            tile.toggled()
        }
    }

    Rectangle {
        id: detail
        visible: tile.drill
        anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: plate.ball ? 10 : 4 }
        width: 22
        height: 28
        radius: Theme.corner(5)
        color: drillHit.containsMouse ? Theme.elevated : "transparent"
        border.width: drillHit.activeFocus ? 1 : 0
        border.color: Theme.signal

        BentoLabel {
            anchors.centerIn: parent
            text: "›"
            font.pixelSize: Theme.sizeMd
            color: drillHit.containsMouse ? Theme.text : Theme.textSecondary
        }
        PanelAction {
            id: drillHit
            anchors.fill: parent
            label: qsTr("Open %1").arg(tile.label)
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onActivated: tile.drilled()
        }
    }
}
