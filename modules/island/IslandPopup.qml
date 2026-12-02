pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.bento
import "../herdr/HerdrGeom.js" as Geom

// IslandPopup — the small popup that belongs to one bar island (Volume, Wi-Fi, Clock, Player…). On top bars it grows
// out of the island as ONE outline (Module.hostInfo + HerdrGeom.paths, the same join as Bento and the Herdr drawer);
// bottom bars get a bounded panel above the island. Content goes in as children (a column); IslandPopupHost owns
// open/close. Closes on outside click (focus grab), Esc, or a second click on the island.
PopupWindow {
    id: pop
    required property var module
    property real panelW: 360
    property string title: ""
    property string meta: ""
    property color metaColor: Theme.textSecondary
    default property alias content: col.data

    readonly property var bar: module.bar
    readonly property var host: module.hostInfo() || ({ kind: "island", x1: 0, x2: 200, T: 36, mid: 100, bottom: false, winW: 400, inset: 0, radius: 8, chamfer: 0, bezelChamfer: 17 })
    readonly property bool morph: !host.bottom
    readonly property real gap: morph ? 0 : 6
    readonly property var st: morph ? Geom.style(host.kind === "frameless" ? "pill" : host.kind, host.radius || 8, host.chamfer, host.bezelChamfer) : ({ s: 0, sh: "square", br: 0, bst: "square", hr: 0 })
    readonly property real margin: morph ? st.s + 2 : 0
    readonly property real topPad: morph ? st.s + st.hr + 3 : 0
    readonly property real maxBodyH: Math.max(160, (bar.screen ? bar.screen.height : 900) * 0.72 - 60)
    readonly property real dx1: {
        const edge = (host.kind === "ruler" || host.kind === "bezel" || host.x1 <= 0) ? 0 : host.inset
        let a = Math.max(edge, Math.min(host.mid - panelW / 2, host.winW - edge - panelW))
        if (morph && Math.abs(a - host.x1) < 24) a = host.x1
        else if (morph && Math.abs(a + panelW - host.x2) < 24) a = host.x2 - panelW
        return Math.round(a)
    }
    readonly property var outline: morph
        ? Geom.paths({ hx1: host.x1 - dx1 + margin, hx2: host.x2 - dx1 + margin, dx1: margin, dx2: margin + panelW, T: topPad,
                       d: box.height, s: st.s, sh: st.sh, hr: st.hr, br: st.br, bst: st.bst }) : null
    readonly property string barFill: ShellState.barValue(bar.barId, "fill") || "solid"
    readonly property color outlineFill: barFill === "glass"
        ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(Math.min(Number(ShellState.barValue(bar.barId, "opacity") ?? 0.92), 0.55), Theme.glassFloor))   // WS3: same legibility floor as the bar on bright wallpapers
        : Theme.fill(barFill === "none" ? "solid" : barFill, Number(ShellState.barValue(bar.barId, "opacity") ?? 0.92))

    // the shared lists (modules/connections, modules/mixer) read these from their "drawer"
    readonly property bool cockpit: (ShellState.bar(bar.barId).shape || "") === "notch"
    property string pwTargetSsid: ""
    signal changed()

    function close() { Ui.islandPopup = "" }
    property bool keyboardOpened: false

    implicitWidth: panelW + margin * 2
    implicitHeight: morph ? topPad + box.height + 2 : box.height + gap
    color: "transparent"
    visible: true
    grabFocus: pop.keyboardOpened
    onVisibleChanged: if (!visible && pop.keyboardOpened) pop.close()
    anchor.window: bar
    anchor.rect.x: Math.round(dx1 - margin)
    anchor.rect.y: morph ? Math.round(host.T - topPad) : Math.round(host.T - implicitHeight)

    HyprlandFocusGrab {
        windows: [pop, pop.bar]
        active: pop.visible && !pop.keyboardOpened
        onCleared: pop.close()
    }

    Shape {                                             // the fused island + popup outline
        visible: pop.morph
        width: pop.implicitWidth; height: pop.implicitHeight
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: pop.outlineFill
            strokeColor: "transparent"
            PathSvg { path: pop.outline ? pop.outline.fill : "" }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: (ShellState.barValue(pop.bar.barId, "border") || "hairline") !== "none" ? Theme.hairline : "transparent"
            strokeWidth: Number(ShellState.barValue(pop.bar.barId, "borderSize") ?? 1)
            PathSvg { path: pop.outline ? pop.outline.stroke : "" }
        }
    }

    AdaptiveContainer {
        id: box
        chassisProfile: "panel"
        barId: pop.bar.barId
        x: pop.margin
        y: pop.morph ? pop.topPad : 0
        width: pop.panelW
        height: Math.min(pop.maxBodyH, col.implicitHeight) + header.height + 26
        fillMode: pop.morph ? "none" : box.inh("fill", "solid")      // morph: the outline is the chassis
        borderMode: pop.morph ? "none" : box.inh("border", "hairline")
        textFloor: 0
        corners: pop.morph ? ({ tl: { radius: 0, chamfer: 0 }, tr: { radius: 0, chamfer: 0 } }) : null
        focus: true
        // Escape: close; a popup opened from the bar keyboard hands the keys back to its module (3un)
        Keys.onEscapePressed: { const back = pop.keyboardOpened ? pop.module : null; pop.close(); if (back) Ui.returnKeys(pop.bar, back) }

        RowLayout {
            id: header
            visible: pop.title.length > 0
            x: 10; y: 10; width: parent.width - 20
            height: visible ? 18 : 0
            BentoLabel { text: pop.title; font.pixelSize: Theme.sizeMd }
            Item { Layout.fillWidth: true }
            BentoLabel { text: pop.meta; color: pop.metaColor; font.pixelSize: Theme.sizeXs }
        }
        Rectangle { visible: header.visible; x: 10; y: header.y + header.height + 5; width: parent.width - 20; height: 1; color: Theme.hairline }

        Flickable {
            id: flick
            x: 10
            y: header.visible ? header.y + header.height + 12 : 10
            width: parent.width - 20
            height: Math.min(pop.maxBodyH, col.implicitHeight)
            contentHeight: col.implicitHeight
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            clip: interactive

            ColumnLayout {
                id: col
                width: flick.width
                spacing: 7
            }
        }
    }

    // materialises as a dot-matrix sweep from the island edge, like the drawer it replaces
    PixelReveal { id: reveal; x: box.x; y: box.y; width: box.width; height: box.height; z: 10; cut: 8; fromTop: pop.morph }
    Component.onCompleted: Qt.callLater(reveal.play)
}
