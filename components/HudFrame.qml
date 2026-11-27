import QtQuick
import QtQuick.Shapes
import qs.services

// HudFrame — the universal wrapper for floating HUD cards, drawers and panels.
//   frameStyle: cockpit      chamfered fill + heavy signal brackets + clipped header tab
//               double-bevel double hairline perimeter
//               brackets     transparent interior, corner clamps only
//               hairline     1px subtle frame
//               frameless    raw content
//   isAlert: amber + HazardBar + [!] (warnings never look like focus/selection)
// Shape (radius / chamfer) inherits ShellState geometry unless set. Content goes in the default slot;
// the frame sizes to it (implicit size = content + padding + header/footer).
Item {
    id: root
    property string tagText: ""
    property string frameStyle: "cockpit"
    property real chamfer: frameStyle === "cockpit" ? Math.max(12, ShellState.barValue("top", "chamferSize") || 0) : (ShellState.barValue("top", "chamferSize") || 0)
    property real radius: ShellState.barValue("top", "cornerRadius") || 0
    property bool showHeaderTag: tagText.length > 0 && frameStyle !== "frameless"
    property bool showFooter: false
    property string footerText: ""                  // e.g. "XP 64 / Y 140"; empty = barcode only
    property bool isAlert: false
    property real padding: frameStyle === "frameless" ? 0 : 14
    default property alias content: bodySlot.data

    readonly property color accent: isAlert ? Theme.warning : Theme.signal
    readonly property real headerH: showHeaderTag ? 22 : 0
    readonly property real footerH: showFooter ? 22 : 0
    implicitWidth: bodySlot.childrenRect.width + padding * 2
    implicitHeight: headerH + bodySlot.childrenRect.height + padding * 2 + footerH

    // chassis
    AdaptiveContainer {
        anchors.fill: parent
        visible: root.frameStyle !== "frameless"
        radius: root.chamfer > 0 ? 0 : root.radius
        chamfer: Math.min(root.chamfer, root.width * 0.45, root.height * 0.45)
        fillMode: root.frameStyle === "brackets" ? "none" : ShellState.barValue("top", "fill") || "solid"
        borderMode: root.frameStyle === "double-bevel" ? "double-bevel"
                  : root.frameStyle === "hairline" || root.frameStyle === "cockpit" ? "hairline" : "none"
        strokeColor: root.isAlert ? Theme.warning : Theme.hairline
        panelOpacity: Math.max(0.85, ShellState.barValue("top", "opacity") || 0.92)
    }

    // heavy corner clamps (cockpit / brackets / alert)
    CornerBrackets {
        anchors.fill: parent
        anchors.margins: root.frameStyle === "brackets" ? 0 : -3
        visible: root.frameStyle === "cockpit" || root.frameStyle === "brackets" || root.isAlert
        bracketSize: Math.min(22, root.width / 4, root.height / 4)
        strokeWidth: root.frameStyle === "cockpit" ? 3 : 2
        chamfer: root.frameStyle === "cockpit" ? 4 : 0
        color: root.accent
    }

    // clipped header tab
    Item {
        id: tab
        visible: root.showHeaderTag
        x: root.frameStyle === "cockpit" ? Math.max(14, root.chamfer) : 12
        y: root.frameStyle === "cockpit" ? -1 : 6
        width: tagLabel.implicitWidth + (root.frameStyle === "cockpit" ? 30 : 0)
        height: 20
        Shape {
            anchors.fill: parent
            visible: root.frameStyle === "cockpit"
            ShapePath {
                fillColor: root.accent; strokeColor: "transparent"
                startX: 0; startY: 0
                PathLine { x: tab.width; y: 0 }
                PathLine { x: tab.width - 12; y: 20 }
                PathLine { x: 0; y: 20 }
                PathLine { x: 0; y: 0 }
            }
        }
        Text {
            id: tagLabel
            x: root.frameStyle === "cockpit" ? 10 : 0
            anchors.verticalCenter: parent.verticalCenter
            text: (root.isAlert ? "[!] " : "") + root.tagText
            color: root.frameStyle === "cockpit" ? Theme.base : (root.isAlert ? Theme.warning : Theme.muted)
            font.family: Theme.font; font.features: Theme.fontFeatures
            font.pixelSize: Theme.sizeXs + 1; font.weight: Font.Bold; font.letterSpacing: 1
        }
    }
    HazardBar {
        visible: root.isAlert && root.frameStyle !== "frameless"
        anchors.right: parent.right; anchors.rightMargin: 14; y: 7
        width: 56; height: 8; variant: "warning"
    }

    // content
    Item {
        id: bodySlot
        x: root.padding
        y: root.headerH + root.padding
        width: root.width - root.padding * 2
        height: root.height - root.headerH - root.footerH - root.padding * 2
    }

    // footer: barcode + coordinate text
    Row {
        visible: root.showFooter
        x: root.padding; anchors.bottom: parent.bottom; anchors.bottomMargin: 6
        spacing: 10
        BarcodeStamp { width: 52; height: 12; showLabel: false; barHeight: 10 }
        Text {
            text: root.footerText
            color: Theme.muted; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
