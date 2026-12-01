pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell.Hyprland
import qs.services
import qs.components
import "../../components/Geometry.js" as G

// Bottom vernier ruler. Floating: its own scrim + baseline + L-brackets.
// Fused (bottom frame mode "fused"): the strip lies inside the bezel's bottom span, whose rim stroke is the baseline,
// so it draws no fill, no baseline and no brackets — only ticks hanging from the rim, kept clear of the
// rails, the corner reach and every text/pill footprint.
Item {
    id: rulerBar
    required property var barWin
    visible: rulerBar.barWin.isRuler
    width: parent.width
    height: barWin.barH
    readonly property bool concept: barWin.cfg.conceptStyle === "instrument-ruler"
    readonly property bool limitedLink: NetworkService.state === "limited"
    ConceptRuler { anchors.fill: parent; bar: rulerBar.barWin; visible: rulerBar.concept; fused: rulerBar.fused; edgeInset: rulerBar.textInset; z: 1 }
    readonly property var mon: rulerBar.barWin.screen ? Hyprland.monitorFor(rulerBar.barWin.screen) : null

    readonly property bool fused: barWin.frameMode === "fused"
    readonly property real bw: fused ? ShellState.bezelWidth : 0
    readonly property real screenH: rulerBar.barWin.screen ? rulerBar.barWin.screen.height : 1080
    readonly property real reach: !fused ? 0
        : G.bezelCorner({ innerChamfer: ShellState.bezelInnerChamfer, innerRadius: ShellState.bezelInnerRadius },
                        width - 2 * bw, screenH - ShellState.bezelRimTop - ShellState.bezelRimBottom).reach
    readonly property real tickL: bw + reach + 4
    readonly property real tickR: width - bw - reach - 4
    readonly property real textInset: fused ? bw + Math.max(8, Math.round(reach * 0.6)) : 16

    readonly property string fusedSvg: {
        if (!fused || width <= 0) return ""
        const pad = 6
        const span = it => [it.x - pad, it.x + it.width + pad]
        return G.stripTicks(tickL, tickR, 1, 24, 4, 2, 4, [span(leftRow), span(centerPill), span(rightRow)])
    }
    readonly property string floatingSvg: {
        const w = Math.round(width), h = Math.round(height)
        if (fused || w <= 0 || h <= 0) return ""
        const parts = ["M0,0.5H" + w]
        for (let x = 0; x <= w; x += 16) parts.push("M" + (x + 0.5) + ",0.5V" + ((x % 64 === 0) ? 6 : 3))
        parts.push("M4.5," + (h - 9) + "V" + (h - 2.5) + "H13")
        parts.push("M" + (w - 13) + "," + (h - 2.5) + "H" + (w - 4.5) + "V" + (h - 9))
        return parts.join("")
    }

    Rectangle { visible: !rulerBar.fused && !rulerBar.concept; anchors.fill: parent; color: Theme.hudScrim }

    Shape {
        visible: !rulerBar.concept
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"
            strokeColor: rulerBar.fused ? Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.4) : Theme.hudHairline
            strokeWidth: 1
            capStyle: ShapePath.FlatCap
            PathSvg { path: rulerBar.fused ? rulerBar.fusedSvg : rulerBar.floatingSvg }
        }
    }

    // Left: HORIZON // 1PX
    Row {
        id: leftRow
        visible: !rulerBar.concept
        anchors.left: parent.left; anchors.leftMargin: rulerBar.textInset
        anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 2
        spacing: 10
        Text { text: "HORIZON // 1PX"; color: Theme.signal; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 0.7 }
        Text { text: (rulerBar.barWin.screen ? rulerBar.barWin.screen.name : "OUT") + " // " + Math.round(rulerBar.barWin.width) + "×" + Math.round(rulerBar.screenH); color: Theme.hudMuted; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs }
    }

    // Center: compact plate inheriting the top bar's chamfer / radius (engraved, unfilled when fused)
    AdaptiveContainer {
        id: centerPill
        visible: !rulerBar.concept
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
        barId: "top"
        edge: "bottom"
        width: rulerCtr.implicitWidth + 18
        height: 16
        radius: Math.min(centerPill.inh("cornerRadius", 4), 8)
        chamfer: Math.min(centerPill.inh("chamferSize", 0), 5)
        fillMode: rulerBar.fused ? "none" : centerPill.inh("fill", "solid")
        panelOpacity: 0.78
        Row {
            id: rulerCtr
            anchors.centerIn: parent
            spacing: 8
            Text { text: (ShellState.bar("top").shape || "islands").toUpperCase(); color: Theme.textSecondary; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
            Text { text: "//"; color: Theme.signal; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
            Text { text: "WS " + (rulerBar.mon && rulerBar.mon.activeWorkspace ? rulerBar.mon.activeWorkspace.id : 1); color: Theme.text; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
        }
    }

    // Right: SYS.DIAGNOSTIC + live XP / Y coordinates
    Row {
        id: rightRow
        visible: !rulerBar.concept
        anchors.right: parent.right; anchors.rightMargin: rulerBar.textInset
        anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 2
        spacing: 10
        Text {
            text: !NetworkService.connected ? "[!] NET // OFFLINE"
                  : rulerBar.limitedLink ? "[!] NET // LIMITED" : "SYS.DIAGNOSTIC"
            color: !NetworkService.connected || rulerBar.limitedLink ? Theme.warning : Theme.nominal
            font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 0.7
        }
        Text {
            text: "XP " + (rulerBar.mon ? Math.round(rulerBar.mon.x) : 0) + " / Y " + Math.round(rulerBar.barWin.height)
            color: Theme.hudMuted; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs
        }
    }
}
