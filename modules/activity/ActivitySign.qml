import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import qs.services
import qs.components

// ActivitySign — the picture at the start of a pop-up: a cover or a sender's picture when there is one, a battery that is
// as full as the real one, a ring that runs down with the timer, or a line icon. slim: the bare icon.
Item {
    id: sign
    required property var view
    property bool slim: false
    property color tone: Theme.text
    readonly property bool pictured: String(view.image || "") !== "" && pic.status === Image.Ready

    Rectangle { anchors.fill: parent; visible: !sign.slim && !sign.pictured && !ringShape.visible; radius: Theme.corner(8); color: Theme.surface }
    ClippingRectangle {
        anchors.fill: parent
        visible: sign.pictured
        radius: Theme.corner(sign.slim ? 3 : 8); color: "transparent"
        Image {
            id: pic
            anchors.fill: parent
            source: sign.view.image || ""
            sourceSize: Qt.size(96, 96); fillMode: Image.PreserveAspectCrop; asynchronous: true
        }
    }
    LineIcon {
        visible: !sign.pictured && sign.view.level < 0
        anchors.centerIn: parent
        width: sign.slim ? 14 : 18; height: width
        name: sign.view.icon || "bell"
        color: sign.view.dim ? Theme.textSecondary : sign.tone
    }
    Item {     // the battery
        visible: sign.view.level >= 0
        anchors.centerIn: parent
        width: sign.slim ? 14 : 24; height: sign.slim ? 8 : 13
        Rectangle { id: shell; width: parent.width - 3; height: parent.height; radius: Math.min(3, Theme.corner(3)); color: "transparent"; border.width: 1; border.color: sign.tone }
        Rectangle { x: 2; y: 2; width: Math.max(1, Math.round((shell.width - 4) * Math.max(0, sign.view.level))); height: parent.height - 4; radius: 1; color: sign.tone }
        Rectangle { anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 2; height: Math.round(parent.height * 0.4); radius: 1; color: sign.tone }
    }
    Shape {     // the time left
        id: ringShape
        visible: !sign.slim && sign.view.ring >= 0
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Theme.hairline; strokeWidth: 2.5; fillColor: "transparent"
            PathAngleArc { centerX: sign.width / 2; centerY: sign.height / 2; radiusX: sign.width / 2 - 2; radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeColor: Theme.nominal; strokeWidth: 2.5; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: sign.width / 2; centerY: sign.height / 2; radiusX: sign.width / 2 - 2; radiusY: radiusX; startAngle: -90; sweepAngle: 360 * Math.max(0, sign.view.ring) }
        }
    }
}
