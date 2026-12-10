import QtQuick
import QtQuick.Templates as T
import qs.services

// ChameleonTooltip — Matugen-themed popup tooltip replacing stock QtQuick.Controls ToolTip (adapted from qmlcn).
T.ToolTip {
    id: control

    property real radius: Theme.radiusSm
    property color backgroundColor: Theme.elevated
    property color foregroundColor: Theme.text
    property color borderColor: Theme.hairline

    x: parent ? (parent.width - implicitWidth) / 2 : 0
    y: parent ? (parent.mapToItem(null, 0, 0).y > implicitHeight + 12 ? -implicitHeight - 6 : parent.height + 6) : 0
    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    implicitHeight: implicitContentHeight + topPadding + bottomPadding
    delay: 450
    margins: Theme.spaceXs
    leftPadding: Theme.spaceMd
    rightPadding: Theme.spaceMd
    topPadding: Theme.spaceXs
    bottomPadding: Theme.spaceXs
    closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutsideParent | T.Popup.CloseOnReleaseOutsideParent

    contentItem: Text {
        text: control.text
        textFormat: Text.PlainText
        color: control.foregroundColor
        wrapMode: Text.WordWrap
        font {
            family: Theme.font
            pixelSize: Theme.sizeSm
            features: Theme.fontFeatures
        }
    }

    background: Rectangle {
        radius: control.radius
        color: control.backgroundColor
        border.width: 1
        border.color: control.borderColor
    }

    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.animMs(120) } }
    exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Theme.animMs(120) } }
}
