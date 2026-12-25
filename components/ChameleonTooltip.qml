import QtQuick
import QtQuick.Templates as T
import qs.services

// ChameleonTooltip — the hint beside a control: above it where the window has room for that, else below.
T.ToolTip {
    id: tip

    property real radius: Theme.corner(3)
    property color backgroundColor: Theme.elevated
    property color foregroundColor: Theme.text
    property color borderColor: Theme.hairline

    readonly property int gap: 6
    readonly property bool fitsAbove: parent !== null && parent.mapToItem(null, 0, 0).y > implicitHeight + 2 * gap

    delay: 450
    margins: 4
    padding: 4
    horizontalPadding: 8
    implicitWidth: leftPadding + implicitContentWidth + rightPadding
    implicitHeight: topPadding + implicitContentHeight + bottomPadding
    x: parent ? (parent.width - implicitWidth) / 2 : 0
    y: !parent ? 0 : fitsAbove ? -gap - implicitHeight : parent.height + gap
    closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutsideParent | T.Popup.CloseOnReleaseOutsideParent

    background: Rectangle {
        color: tip.backgroundColor
        radius: tip.radius
        border { width: 1; color: tip.borderColor }
    }
    contentItem: Text {
        text: tip.text
        color: tip.foregroundColor
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        font { family: Theme.font; pixelSize: Theme.sizeMd; features: Theme.fontFeatures }
    }

    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.animMs(120) } }
    exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Theme.animMs(120) } }
}
