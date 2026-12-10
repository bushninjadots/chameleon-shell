pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import QtQuick.Templates as T
import qs.services

// ChameleonSelect — Matugen-themed ComboBox dropdown with vector chevron, checkmark & FocusRing (adapted from qmlcn).
T.ComboBox {
    id: control

    property real radius: Theme.radiusSm
    property color backgroundColor: Theme.surface
    property color foregroundColor: Theme.text
    property color borderColor: Theme.hairline
    property color popupColor: Theme.elevated
    property color highlightColor: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16)
    property color highlightedTextColor: Theme.text

    implicitWidth: 180
    implicitHeight: 26
    leftPadding: Theme.spaceMd
    rightPadding: 24
    hoverEnabled: true
    opacity: enabled ? 1 : 0.5
    font {
        family: Theme.font
        pixelSize: Theme.sizeMd
        features: Theme.fontFeatures
    }

    contentItem: Text {
        text: control.displayText
        textFormat: Text.PlainText
        font: control.font
        color: control.foregroundColor
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    indicator: Item {
        width: 10
        height: 14
        x: control.width - width - 7
        y: Math.round((control.height - height) / 2)
        Shape {
            width: 10
            height: 14
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: Theme.muted
                strokeWidth: 1.4
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                startX: 2; startY: 5
                PathLine { x: 5; y: 2.2 }
                PathLine { x: 8; y: 5 }
                PathMove { x: 2; y: 9 }
                PathLine { x: 5; y: 11.8 }
                PathLine { x: 8; y: 9 }
            }
        }
    }

    background: Rectangle {
        radius: control.radius
        color: (control.down || control.popup.visible)
            ? Qt.rgba(control.backgroundColor.r, control.backgroundColor.g, control.backgroundColor.b, 0.92)
            : control.hovered
                ? Theme.elevated
                : control.backgroundColor
        border.width: 1
        border.color: control.popup.visible ? Theme.signal : control.borderColor

        FocusRing { shown: control.visualFocus; controlRadius: parent.radius }
    }

    delegate: T.ItemDelegate {
        id: item
        required property var model
        required property int index

        width: ListView.view ? ListView.view.width : control.width - 8
        implicitHeight: 26
        leftPadding: Theme.spaceMd
        rightPadding: 24
        hoverEnabled: true
        highlighted: control.highlightedIndex === index

        contentItem: Text {
            text: (control.textRole && item.model && item.model[control.textRole] !== undefined)
                ? String(item.model[control.textRole])
                : (item.model && item.model.modelData !== undefined ? String(item.model.modelData) : String(item.model || ""))
            textFormat: Text.PlainText
            font: control.font
            color: item.highlighted ? control.highlightedTextColor : control.foregroundColor
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        background: Rectangle {
            radius: Math.max(0, control.radius - 1)
            color: item.highlighted ? control.highlightColor : "transparent"
        }

        Shape {
            x: item.width - width - 8
            anchors.verticalCenter: parent.verticalCenter
            width: 10
            height: 10
            visible: control.currentIndex === item.index
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: Theme.signal
                strokeWidth: 1.5
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                startX: 1.5; startY: 5.5
                PathLine { x: 4; y: 8 }
                PathLine { x: 8.5; y: 2.5 }
            }
        }
    }

    popup: T.Popup {
        y: control.height + 4
        width: control.width
        implicitHeight: Math.min(contentItem.implicitHeight + padding * 2, 240)
        padding: Theme.spaceXs

        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: control.popup.visible ? control.delegateModel : null
            currentIndex: control.highlightedIndex
            boundsBehavior: Flickable.StopAtBounds
        }

        background: Rectangle {
            radius: control.radius
            color: control.popupColor
            border.width: 1
            border.color: Theme.hairline
        }

        enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.animMs(120) } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Theme.animMs(120) } }
    }
}
