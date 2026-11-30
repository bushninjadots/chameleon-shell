import QtQuick
import QtQuick.Shapes
import qs.services

// HudFrame — the universal wrapper for floating HUD cards, drawers and panels.
// Reads the unified ShellState.geometry.frame contract (linkFrameGeometry, frameChamfer, frameRadius,
// frameStrokeWidth, bracketLength, showFrameTab, frameTabStyle, showFrameCoords) while honoring per-widget overrides.
Item {
    id: root
    readonly property var fc: (ShellState.geometry && ShellState.geometry.frame) || {}
    readonly property bool linkGeo: fc.linkFrameGeometry !== false

    property string tagText: ""
    property string frameStyle: "cockpit"            // cockpit | double-bevel | brackets | stepped | hairline | frameless
    property real chamferOverride: -1
    property real radiusOverride: -1
    property real chamferAngleOverride: -1
    property real borderSizeOverride: -1
    property string borderColorName: ""

    property real chamfer: chamferOverride >= 0 ? chamferOverride
                         : linkGeo ? (frameStyle === "cockpit" ? Math.max(6, ShellState.barValue("top", "chamferSize") || 0) : (ShellState.barValue("top", "chamferSize") || 0))
                         : (fc.frameChamfer !== undefined ? Number(fc.frameChamfer) : 8)
    property real radius: radiusOverride >= 0 ? radiusOverride
                        : linkGeo ? Math.min(ShellState.barValue("top", "cornerRadius") || 0, 12)   // pill bar (999) ≠ capsule card
                        : (fc.frameRadius !== undefined ? Number(fc.frameRadius) : 0)
    property real chamferAngle: chamferAngleOverride >= 0 ? chamferAngleOverride : (ShellState.barValue("top", "chamferAngle") || 45)
    property real borderSize: borderSizeOverride >= 0 ? borderSizeOverride
                            : linkGeo ? (ShellState.barValue("top", "borderSize") !== undefined ? Number(ShellState.barValue("top", "borderSize")) : 1)
                            : (fc.frameStrokeWidth !== undefined ? Number(fc.frameStrokeWidth) : 2)
    readonly property real bracketLen: fc.bracketLength !== undefined ? Number(fc.bracketLength) : 12
    readonly property string tabStyle: fc.frameTabStyle || "clipped"    // clipped | minimal | pill

    property bool showHeaderTag: tagText.length > 0 && frameStyle !== "frameless" && (fc.showFrameTab !== false)
    property bool showFooter: false
    property string footerText: ""
    property bool isAlert: false
    property string accentName: ""
    property string fillOverride: ""
    property real opacityOverride: -1
    property real padding: frameStyle === "frameless" ? 0 : 8
    default property alias content: bodySlot.data

    readonly property color accent: isAlert ? Theme.warning : Theme.namedColor(accentName, Theme.signal)
    readonly property string resolvedBorderColor: isAlert ? "warning" : (borderColorName || ShellState.barValue("top", "borderColor") || "")
    readonly property bool isTransparentBg: frameStyle === "brackets" || frameStyle === "frameless" || fillOverride === "none"
    readonly property real headerH: showHeaderTag ? 15 : 0
    readonly property real footerH: (showFooter && fc.showFrameCoords !== false) ? 14 : 0
    implicitWidth: bodySlot.childrenRect.width + padding * 2
    implicitHeight: headerH + bodySlot.childrenRect.height + padding * 2 + footerH

    // Adaptive scrim for transparent / brackets / frameless cards on bright wallpapers
    Rectangle {
        anchors.fill: parent
        visible: root.isTransparentBg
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
                  : root.frameStyle === "stepped" ? "stepped"
                  : root.frameStyle === "hairline" || root.frameStyle === "cockpit"
                    ? (["dashed", "glow", "accent"].indexOf(ShellState.barValue("top", "border")) !== -1 ? ShellState.barValue("top", "border") : "hairline")
                  : "none"
        strokeColor: root.isAlert ? Theme.warning : (root.resolvedBorderColor ? Theme.namedColor(root.resolvedBorderColor, Theme.hairline) : Theme.hairline)
        panelOpacity: root.opacityOverride >= 0 ? root.opacityOverride : Math.max(0.85, ShellState.barValue("top", "opacity") || 0.92)
    }

    // heavy corner clamps (cockpit / brackets / alert)
    CornerBrackets {
        anchors.fill: parent
        anchors.margins: root.frameStyle === "brackets" ? 0 : -2
        visible: (root.frameStyle === "cockpit" || root.frameStyle === "brackets" || root.isAlert) && root.borderSize > 0
        bracketSize: Math.min(root.bracketLen, root.width / 4, root.height / 4)
        strokeWidth: root.frameStyle === "cockpit" ? Math.max(1.5, root.borderSize + 0.5) : Math.max(1, root.borderSize)
        chamfer: root.chamfer > 0 ? Math.min(root.chamfer, 6) : 0
        chamferAngle: root.chamferAngle
        color: root.isAlert ? Theme.warning : (root.borderColorName ? Theme.namedColor(root.borderColorName, root.accent) : root.accent)
    }

    // header tab (clipped polygon | minimal text | pill badge)
    Item {
        id: tab
        visible: root.showHeaderTag
        x: root.frameStyle === "cockpit" ? Math.max(8, root.chamfer) : 8
        y: root.tabStyle === "minimal" ? 3 : -1
        width: tagLabel.implicitWidth + (root.tabStyle === "clipped" && root.frameStyle === "cockpit" ? 18 : root.tabStyle === "pill" ? 12 : 0)
        height: 13

        Shape {
            anchors.fill: parent
            visible: root.tabStyle === "clipped" && (root.frameStyle === "cockpit" || root.frameStyle === "stepped")
            ShapePath {
                fillColor: root.accent; strokeColor: "transparent"
                startX: 0; startY: 0
                PathLine { x: tab.width; y: 0 }
                PathLine { x: tab.width - 7; y: 13 }
                PathLine { x: 0; y: 13 }
                PathLine { x: 0; y: 0 }
            }
        }
        Rectangle {
            anchors.fill: parent
            visible: root.tabStyle === "pill"
            radius: 6
            color: root.accent
        }
        Text {
            id: tagLabel
            x: (root.tabStyle === "clipped" && (root.frameStyle === "cockpit" || root.frameStyle === "stepped")) || root.tabStyle === "pill" ? 6 : 0
            anchors.verticalCenter: parent.verticalCenter
            text: (root.isAlert ? "[!] " : "") + root.tagText
            color: (root.tabStyle === "pill" || (root.tabStyle === "clipped" && (root.frameStyle === "cockpit" || root.frameStyle === "stepped")))
                 ? Theme.base
                 : (root.isAlert ? Theme.warning : (root.isTransparentBg ? Theme.hudMuted : Theme.muted))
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

    // footer: stamp + coordinate text
    Row {
        visible: root.showFooter && root.fc.showFrameCoords !== false
        x: root.padding; anchors.bottom: parent.bottom; anchors.bottomMargin: 3
        spacing: 6
        BarcodeStamp {
            width: 36; height: 8; showLabel: false; barHeight: 7
            stampStyle: (ShellState.decals && ShellState.decals.stampStyle === "datamatrix") ? "datamatrix" : "code128"
        }
        Text {
            text: root.footerText
            color: root.isTransparentBg ? Theme.hudMuted : Theme.muted
            font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
