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
    property real chamferOverride: -1               // <0 = inherit from ShellState
    property real radiusOverride: -1                // <0 = inherit from ShellState
    property real chamferAngleOverride: -1          // <0 = inherit from ShellState
    property real borderSizeOverride: -1            // <0 = inherit from ShellState
    property string borderColorName: ""             // "" = inherit from ShellState
    property real chamfer: chamferOverride >= 0 ? chamferOverride
                         : (frameStyle === "cockpit" ? Math.max(6, ShellState.barValue("top", "chamferSize") || 0) : (ShellState.barValue("top", "chamferSize") || 0))
    property real radius: radiusOverride >= 0 ? radiusOverride : (ShellState.barValue("top", "cornerRadius") || 0)
    property real chamferAngle: chamferAngleOverride >= 0 ? chamferAngleOverride : (ShellState.barValue("top", "chamferAngle") || 45)
    property real borderSize: borderSizeOverride >= 0 ? borderSizeOverride : (ShellState.barValue("top", "borderSize") !== undefined ? ShellState.barValue("top", "borderSize") : 1)
    property bool showHeaderTag: tagText.length > 0 && frameStyle !== "frameless"
    property bool showFooter: false
    property string footerText: ""                  // e.g. "XP 64 / Y 140"; empty = barcode only
    property bool isAlert: false
    property string accentName: ""                  // "" = Theme.signal | "signal" | "nominal" | "warning" | "text" | "muted"
    property string fillOverride: ""                // "" = inherit | "solid" | "glass" | "tinted" | "gradient" | "none"
    property real opacityOverride: -1               // <0 = inherit | 0..1
    property real padding: frameStyle === "frameless" ? 0 : 8
    default property alias content: bodySlot.data

    readonly property color accent: isAlert ? Theme.warning : Theme.namedColor(accentName, Theme.signal)
    readonly property string resolvedBorderColor: isAlert ? "warning" : (borderColorName || ShellState.barValue("top", "borderColor") || "")
    readonly property bool isTransparentBg: frameStyle === "brackets" || frameStyle === "frameless" || fillOverride === "none"
    readonly property real headerH: showHeaderTag ? 15 : 0
    readonly property real footerH: showFooter ? 14 : 0
    implicitWidth: bodySlot.childrenRect.width + padding * 2
    implicitHeight: headerH + bodySlot.childrenRect.height + padding * 2 + footerH

    // Adaptive scrim for transparent / brackets / frameless cards on bright wallpapers
    Rectangle {
        anchors.fill: parent
        visible: (root.frameStyle === "brackets" || root.frameStyle === "frameless" || root.fillOverride === "none")
        color: Theme.hudScrim
    }

    // chassis
    AdaptiveContainer {
        anchors.fill: parent
        visible: root.frameStyle !== "frameless" || root.fillOverride !== ""
        radius: root.radius
        chamfer: Math.min(root.chamfer, root.width * 0.45, root.height * 0.45)
        chamferAngle: root.chamferAngle
        borderSize: root.borderSize
        accentName: root.isAlert ? "warning" : root.accentName
        borderColorName: root.resolvedBorderColor
        fillMode: root.fillOverride !== "" ? root.fillOverride
                : root.frameStyle === "brackets" ? "none" : (ShellState.barValue("top", "fill") || "solid")
        borderMode: root.frameStyle === "double-bevel" ? "double-bevel"
                  : root.frameStyle === "hairline" || root.frameStyle === "cockpit" ? (ShellState.barValue("top", "border") === "dashed" || ShellState.barValue("top", "border") === "glow" || ShellState.barValue("top", "border") === "accent" ? ShellState.barValue("top", "border") : "hairline")
                  : "none"
        strokeColor: root.isAlert ? Theme.warning : (root.resolvedBorderColor ? Theme.namedColor(root.resolvedBorderColor, Theme.hairline) : Theme.hairline)
        panelOpacity: root.opacityOverride >= 0 ? root.opacityOverride : Math.max(0.85, ShellState.barValue("top", "opacity") || 0.92)
    }

    // heavy corner clamps (cockpit / brackets / alert)
    CornerBrackets {
        anchors.fill: parent
        anchors.margins: root.frameStyle === "brackets" ? 0 : -2
        visible: (root.frameStyle === "cockpit" || root.frameStyle === "brackets" || root.isAlert) && root.borderSize > 0
        bracketSize: Math.min(12, root.width / 4, root.height / 4)
        strokeWidth: root.frameStyle === "cockpit" ? Math.max(1.5, root.borderSize + 0.5) : Math.max(1, root.borderSize)
        chamfer: root.chamfer > 0 ? Math.min(root.chamfer, 6) : 0
        chamferAngle: root.chamferAngle
        color: root.isAlert ? Theme.warning : (root.borderColorName ? Theme.namedColor(root.borderColorName, root.accent) : root.accent)
    }

    // clipped header tab
    Item {
        id: tab
        visible: root.showHeaderTag
        x: root.frameStyle === "cockpit" ? Math.max(8, root.chamfer) : 8
        y: root.frameStyle === "cockpit" ? -1 : 3
        width: tagLabel.implicitWidth + (root.frameStyle === "cockpit" ? 18 : 0)
        height: 13
        Shape {
            anchors.fill: parent
            visible: root.frameStyle === "cockpit"
            ShapePath {
                fillColor: root.accent; strokeColor: "transparent"
                startX: 0; startY: 0
                PathLine { x: tab.width; y: 0 }
                PathLine { x: tab.width - 7; y: 13 }
                PathLine { x: 0; y: 13 }
                PathLine { x: 0; y: 0 }
            }
        }
        Text {
            id: tagLabel
            x: root.frameStyle === "cockpit" ? 6 : 0
            anchors.verticalCenter: parent.verticalCenter
            text: (root.isAlert ? "[!] " : "") + root.tagText
            color: root.frameStyle === "cockpit" ? Theme.base : (root.isAlert ? Theme.warning : (root.isTransparentBg ? Theme.hudMuted : Theme.muted))
            font.family: Theme.font; font.features: Theme.fontFeatures
            font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 0.8
        }
    }
    HazardBar {
        visible: root.isAlert && root.frameStyle !== "frameless"
        anchors.right: parent.right; anchors.rightMargin: 8; y: 4
        width: 36; height: 6; variant: "warning"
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
        x: root.padding; anchors.bottom: parent.bottom; anchors.bottomMargin: 3
        spacing: 6
        BarcodeStamp { width: 36; height: 8; showLabel: false; barHeight: 7 }
        Text {
            text: root.footerText
            color: root.isTransparentBg ? Theme.hudMuted : Theme.muted; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
