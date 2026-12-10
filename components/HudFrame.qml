import QtQuick
import QtQuick.Shapes
import qs.services
import "BorderFinish.js" as BF

// HudFrame — the universal wrapper for floating HUD cards, drawers and panels.
// Reads the unified ShellState.geometry.frame contract (linkFrameGeometry, frameChamfer, frameRadius,
// frameStrokeWidth, showFrameTab, frameTabStyle) while honoring per-panel overrides. Border, fill, size and colour follow
// the bar the panel was opened from (barId), else the first bar on screen, the same way bar popouts follow theirs.
Item {
    id: root
    readonly property var fc: (ShellState.geometry && ShellState.geometry.frame) || {}
    readonly property bool linkGeo: fc.linkFrameGeometry !== false
    property string barId: ""                          // the bar this panel was opened from, when the caller knows it
    readonly property string srcBar: barId || ["top", "bottom", "left", "right"].find(id => {
        const b = ShellState.bar(id)
        return b.enabled !== false && (b.mode || "normal") !== "off"
    }) || "top"

    property string tagText: ""
    property string frameStyle: "hairline"           // cockpit | double-bevel | stepped | hairline | frameless
    property real chamferOverride: -1
    property real radiusOverride: -1
    property real chamferAngleOverride: -1
    property real borderSizeOverride: -1
    property string borderColorName: ""

    property real chamfer: chamferOverride >= 0 ? chamferOverride
                         : linkGeo ? (ShellState.barValue(root.srcBar, "chamferSize") || 0)
                         : (fc.frameChamfer !== undefined ? Number(fc.frameChamfer) : 8)
    property real radius: radiusOverride >= 0 ? radiusOverride
                        : linkGeo ? Math.min(ShellState.barValue(root.srcBar, "cornerRadius") || 0, 12)   // pill bar (999) ≠ capsule card
                        : (fc.frameRadius !== undefined ? Number(fc.frameRadius) : 0)
    property real chamferAngle: chamferAngleOverride >= 0 ? chamferAngleOverride : (ShellState.barValue(root.srcBar, "chamferAngle") || 45)
    property real borderSize: borderSizeOverride >= 0 ? borderSizeOverride
                            : linkGeo ? (ShellState.barValue(root.srcBar, "borderSize") !== undefined ? Number(ShellState.barValue(root.srcBar, "borderSize")) : 1)
                            : (fc.frameStrokeWidth !== undefined ? Number(fc.frameStrokeWidth) : 2)
    readonly property string tabStyle: fc.frameTabStyle || "clipped"    // clipped | minimal | pill

    property bool showHeaderTag: tagText.length > 0 && frameStyle !== "frameless" && (fc.showFrameTab === true)   // opt-in: GeometryState default false, same test as WindowFocusRules
    property bool showFooter: false
    property string footerText: ""
    property bool isAlert: false
    property string accentName: ""
    property string fillOverride: ""
    property real opacityOverride: -1
    property real padding: frameStyle === "frameless" ? 0 : 8
    default property alias content: bodySlot.data

    readonly property color accent: isAlert ? Theme.warning : Theme.namedColor(accentName, Theme.decor)
    readonly property string resolvedBorderColor: isAlert ? "warning" : (borderColorName || ShellState.barValue(root.srcBar, "borderColor") || "")
    readonly property string resolvedFill: fillOverride !== "" ? fillOverride : (ShellState.barValue(root.srcBar, "fill") || "solid")
    readonly property bool isTransparentBg: frameStyle === "frameless" || resolvedFill === "none"
    readonly property real headerH: showHeaderTag ? 15 : 0
    readonly property real footerH: 0      // the coordinate footer was removed (2026-12-01); showFooter is kept for callers
    implicitWidth: bodySlot.childrenRect.width + padding * 2
    implicitHeight: headerH + bodySlot.childrenRect.height + padding * 2 + footerH

    // Adaptive scrim for transparent / frameless cards on bright wallpapers
    Rectangle {
        anchors.fill: parent
        visible: root.isTransparentBg
        color: Theme.hudScrim
    }

    // chassis
    AdaptiveContainer {
        anchors.fill: parent
        visible: root.frameStyle !== "frameless" || root.fillOverride !== ""
        useBezelFinish: root.fillOverride === "" && root.frameStyle !== "double-bevel" && root.frameStyle !== "stepped"
        radius: root.radius
        chamfer: Math.min(root.chamfer, root.width * 0.45, root.height * 0.45)
        chamferAngle: root.chamferAngle
        borderSize: root.borderSize
        accentName: root.isAlert ? "warning" : root.accentName
        borderColorName: root.resolvedBorderColor
        fillMode: root.resolvedFill
        borderMode: root.frameStyle === "double-bevel" ? "double-bevel"
                  : root.frameStyle === "stepped" ? "stepped"
                  : root.frameStyle === "hairline" || root.frameStyle === "cockpit"
                    ? ((ShellState.layout.skin === "faultline" && ShellState.barValue(root.srcBar, "border") === "none")
                        ? "none"
                        : BF.panelBorder(ShellState.barValue(root.srcBar, "border")))   // one border language with Bento / SYS.CFG (FR-12)
                  : "none"
        strokeColor: root.isAlert ? Theme.warning : (root.resolvedBorderColor ? Theme.namedColor(root.resolvedBorderColor, Theme.hairline) : Theme.hairline)
        panelOpacity: root.opacityOverride >= 0 ? root.opacityOverride : Math.max(0.98, ShellState.barValue(root.srcBar, "opacity") || 0.92)   // floating panels sit over text: keep what is behind from reading through
    }

    // header tab (clipped polygon | minimal text | pill badge)
    Item {
        id: tab
        readonly property bool clipped: root.tabStyle === "clipped" && (root.frameStyle === "cockpit" || root.frameStyle === "stepped")
        visible: root.showHeaderTag
        x: root.frameStyle === "cockpit" ? Math.max(8, root.chamfer) : 8
        y: root.tabStyle === "minimal" ? 3 : -1
        readonly property real pad: tab.clipped ? 18 : root.tabStyle === "pill" ? 12 : 0
        readonly property real maxTagW: Math.max(0, root.width - tab.x - pad - 8)
        width: tagLabel.width + pad
        height: 13

        Shape {
            anchors.fill: parent
            visible: tab.clipped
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
            radius: Theme.radiusLg
            color: root.accent
        }
        Text {
            id: tagLabel
            x: tab.clipped || root.tabStyle === "pill" ? 6 : 0
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, tab.maxTagW)
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: (root.isAlert ? "[!] " : "") + root.tagText
            color: (root.tabStyle === "pill" || tab.clipped)
                 ? Theme.base
                 : (root.isAlert ? Theme.warning : (root.isTransparentBg ? Theme.hudMuted : Theme.muted))
            font.family: Theme.font; font.features: Theme.fontFeatures
            font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 0.8
        }
    }
    HazardBar {
        visible: root.isAlert && root.frameStyle !== "frameless"
        anchors.right: parent.right; anchors.rightMargin: Theme.spaceMd; y: 4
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

}
