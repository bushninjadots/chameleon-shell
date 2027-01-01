pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.bento
import qs.modules.bar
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
    readonly property bool lateral: Boolean(bar && (bar.vertical || bar.isCorner))
    readonly property bool morph: !host.bottom && !lateral
    readonly property bool sideways: Boolean(bar && bar.vertical && bar.edgeAt)      // it grows out of the bar at the side (bar/SideBloom.qml)
    readonly property var side: sideLoader.item
    readonly property real pageH: box.height
    readonly property Item faded: sideways || bloom ? box : contentItem
    readonly property real gap: morph || bloom || sideways ? 0 : 6
    // from a corner the piece itself grows into the panel (bar/CornerBloom.qml): this window holds the page alone, at its largest
    readonly property BloomPage page: BloomPage { bar: pop.bar; open: !pop.leaving; w: pop.panelW; h: box.height; max: pop.maxBodyH + header.height + 26 }
    readonly property var bloom: page.of
    readonly property var st: morph ? Geom.style(host.kind === "frameless" ? "pill" : host.kind, host.radius || 8, host.chamfer, host.bezelChamfer) : ({ s: 0, sh: "square", br: 0, bst: "square", hr: 0 })
    readonly property real swellSide: morph ? Math.max(0, Math.min(Ui.swellRoom, dx1 - st.s - line.bleed, host.winW - dx1 - panelW - st.s - line.bleed)) : 0   // free window for the outline to swell with the screen frame
    readonly property var swell: morph ? Ui.panelSwell(bar, (bar.screenOriginX || 0) + dx1 - margin, swellSide, Ui.swellRoom, 1) : null
    readonly property real margin: morph ? st.s + line.bleed + swellSide : 0
    readonly property real topPad: morph ? st.s + st.hr + 3 : 0
    readonly property real maxBodyH: Math.max(160, (bar.screen ? bar.screen.height : 900) * 0.72 - 60)
    readonly property real dx1: {
        const edge = (host.kind === "ruler" || host.kind === "bezel" || host.x1 <= 0) ? 0 : host.inset
        let a = Math.max(edge, Math.min(host.mid - panelW / 2, host.winW - edge - panelW))
        if (morph && Math.abs(a - host.x1) < 24) a = host.x1
        else if (morph && Math.abs(a + panelW - host.x2) < 24) a = host.x2 - panelW
        return Math.round(a)
    }
    readonly property real strokeHalf: line.on ? line.width / 2 : 0
    readonly property var outline: morph
        ? Geom.paths({ hx1: host.x1 + (host.kind === "island" ? strokeHalf : 0) - dx1 + margin, hx2: host.x2 - (host.kind === "island" ? strokeHalf : 0) - dx1 + margin,
                       dx1: margin, dx2: margin + panelW, T: topPad - strokeHalf, d: box.height + strokeHalf, s: st.s, sh: st.sh, hr: st.hr, br: st.br, bst: st.bst }) : null
    readonly property string barFill: ShellState.barValue(bar.barId, "fill") || "solid"
    // one popup fill for stage + standalone popups (Theme.popupFill; Theme.fill, which keeps the glass legibility floor, until that lands)
    readonly property var fillSpec: Theme.barPopoutFill(bar, host.T, module)
    readonly property var line: Theme.barPopoutStroke(bar, module)
    readonly property color outlineFill: {
        const mode = barFill === "none" ? "solid" : barFill
        const op = Number(ShellState.barValue(bar.barId, "opacity") ?? 0.92)
        const _legacy = typeof Theme.popupFill === "function" ? Theme.popupFill(mode, op) : Theme.fill(mode, op)
        return fillSpec ? fillSpec.start : _legacy
    }

    // the shared lists (modules/connections, modules/mixer) read these from their "drawer"
    readonly property bool cockpit: (bar.shape !== undefined ? bar.shape : (ShellState.bar(bar.barId).shape || "")) === "notch"   // effective shape (notched bottom bars, screen profiles)
    property string pwTargetSsid: ""
    signal changed()

    function close() { if (!pop.leaving) Ui.islandPopup = "" }
    // exit: IslandPopupHost calls dismiss() and unloads when it is done; reopening mid-way calls undismiss()
    property bool leaving: false
    function dismiss(done) {
        pop.heldW = pop.pageW; enter.stop(); pop.leaving = true; leaveAnim.done = done
        if (side && !Theme.reducedMotion && bar.sidePanel === side) {       // back into the bar, unless the next one takes its place
            Qt.callLater(() => { if (pop.leaving && bar.sidePanel === side) side.hide() })
            if (Ui.islandPopup === "") return
        }
        const over = Boolean((bloom && bloom.on || side) && Ui.islandPopup !== "")      // another panel comes in its place: gone at once
        leaveAnim.duration = Theme.animMs(over ? side ? 70 : 90 : 140); leaveAnim.easing.type = over ? Easing.OutCubic : Easing.InCubic
        leaveAnim.restart()
    }
    function undismiss() { leaveAnim.stop(); enter.stop(); pop.leaving = false; faded.opacity = 1; if (side) side.take() }
    // in a corner: the page is as wide as the piece makes it, and one that leaves keeps the width it had
    property real heldW: 0
    readonly property real pageW: !bloom ? panelW : leaving ? heldW : bloom.bodyW
    // it takes the place of another panel of its corner: that one goes first
    SequentialAnimation {
        id: enter
        PropertyAction { target: pop.faded; property: "opacity"; value: 0 }
        PauseAnimation { duration: Theme.animMs(pop.sideways ? 45 : 80) }
        NumberAnimation { target: pop.faded; property: "opacity"; to: 1; duration: Theme.animMs(140); easing.type: Easing.OutCubic }
    }
    NumberAnimation {
        id: leaveAnim
        property var done: null
        target: pop.faded; property: "opacity"; to: 0
        duration: Theme.animMs(140); easing.type: Easing.InCubic
        onFinished: if (leaveAnim.done) leaveAnim.done()
    }
    property bool keyboardOpened: false

    readonly property real boxW: panelW + margin * 2
    readonly property real boxH: morph ? topPad + box.height + line.bleed + Ui.swellRoom : box.height + gap
    // around it, free window for its shadow; none towards the bar it hangs from
    readonly property real room: bloom ? 0 : Shadows.room; readonly property real roomTop: bloom ? 0 : host.bottom || bar && bar.vertical ? room : 0
    implicitWidth: sideways ? panelW + room + 6 : bloom ? pageW : boxW + 2 * room
    implicitHeight: sideways ? bar.height : bloom ? page.max : boxH + roomTop + (host.bottom ? 0 : room)
    mask: Region { item: stage }
    color: "transparent"
    visible: page.ready || leaving
    grabFocus: pop.keyboardOpened
    onVisibleChanged: if (!visible && pop.keyboardOpened) pop.close()
    anchor.window: bar
    anchor.adjustment: bloom || sideways ? PopupAdjustment.None : PopupAdjustment.Slide
    anchor.rect.x: side ? (side.atRight ? bar.width - side.edge + Math.max(0, side.overlap) - width : side.edge - Math.max(0, side.overlap)) : bloom ? bloom.pageX(pageW) : -room + (bar && bar.vertical ? (bar.isRight ? Shadows.room - panelW - 6 : bar.width - Shadows.room + 6)
                 : Math.round(dx1 - margin))
    anchor.rect.y: sideways ? 0 : bloom ? bloom.pageY(page.max) : -roomTop + (bar && bar.vertical ? Math.round(Math.max(8, Math.min((bar.height || 600) - boxH - 8, host.mid - boxH / 2)))
                 : morph ? Math.round(host.T - topPad)
                 : Math.round(host.T - boxH))

    HyprlandFocusGrab {
        windows: [pop, pop.bar]
        active: pop.visible && !pop.keyboardOpened && !pop.leaving
        onCleared: pop.close()
    }

    FrameLinkReporter { bar: pop.bar; part: "popup"; value: pop.morph && pop.bar.bezelMerged ? { x0: pop.dx1 - pop.st.s, x1: pop.dx1 + pop.panelW + pop.st.s, reach: box.height, amount: 1 } : null }
    PanelShadows { part: "popups"; nearTop: pop.morph ? pop.topPad : 0 }
    Loader { id: sideLoader; anchors.fill: parent; active: pop.sideways; sourceComponent: SideBloom { pop: pop; onGone: if (pop.leaving && leaveAnim.done) leaveAnim.done() } }
    Item {
        id: stage
        x: pop.side ? pop.side.at.x : pop.bloom ? (pop.page.right ? pop.width - width : 0) : pop.room; y: pop.side ? pop.side.at.y : pop.bloom ? (pop.page.low ? pop.height - height : 0) : pop.roomTop
        width: pop.side ? pop.side.at.width : pop.bloom ? Math.min(pop.pageW, pop.bloom.shownW) : pop.boxW; height: pop.side ? pop.side.at.height : pop.bloom ? pop.bloom.shownH : pop.boxH
        clip: pop.bloom !== null || pop.sideways; opacity: pop.bloom ? pop.bloom.page : 1
        PopoutOutline {                                     // the fused island + popup outline (shared popout finish)
            visible: pop.morph
            width: pop.boxW; height: pop.boxH
            line: pop.line; fillSpec: pop.fillSpec; solidFill: pop.outlineFill; swell: pop.swell
            fillPath: pop.outline ? pop.outline.fill : ""
            strokePath: pop.outline ? pop.outline.stroke : ""
            innerX1: pop.morph ? pop.margin : NaN; innerX2: pop.margin + pop.panelW
            innerNear: pop.topPad - pop.strokeHalf; innerFar: pop.topPad + box.height
            innerCorner: pop.st.bst === "square" ? 0 : pop.st.br; innerChamfer: pop.st.bst !== "round"
            gradTop: pop.topPad - pop.strokeHalf; gradBottom: pop.topPad + box.height
        }
        PrismRim {
            readonly property bool rimOn: Boolean(pop.morph && pop.visible && pop.bar && pop.bar.prismRimOn && pop.line.on)
            visible: rimOn
            active: rimOn
            width: pop.boxW; height: pop.boxH
            path: pop.outline ? pop.outline.stroke : ""
            swell: pop.swell; swellBox: Qt.rect(pop.margin, pop.topPad - pop.strokeHalf, pop.panelW, box.height + pop.strokeHalf)
            rimWidth: Math.max(1.25, pop.line.width)
            windowOrigin: Qt.point((pop.bar.windowOrigin !== undefined ? pop.bar.windowOrigin.x : (pop.bar.screenOriginX || 0) + (pop.bar.screen ? pop.bar.screen.x : 0)) + pop.anchor.rect.x + pop.room,
                                   (pop.bar.windowOrigin !== undefined ? pop.bar.windowOrigin.y : (pop.bar.screenOriginY || 0) + (pop.bar.screen ? pop.bar.screen.y : 0)) + pop.anchor.rect.y + pop.roomTop)
        }

        AdaptiveContainer {
            id: box
            ShadowCaster { on: !pop.bloom && !pop.sideways; radius: pop.morph ? pop.st.br : box.effRadius; chamfer: pop.morph ? 0 : box.effChamfer }
            chassisProfile: "panel"
            barId: pop.bar.barId; onBar: true
            x: pop.side ? (pop.side.atRight ? 0 : stage.width - width) : pop.page.right ? stage.width - width : pop.margin
            y: (pop.morph ? pop.topPad : pop.page.low ? stage.height - height : 0) + (pop.bloom ? pop.bloom.slide : 0)
            width: pop.pageW
            height: Math.min(pop.maxBodyH, col.implicitHeight) + header.height + 26
            useBezelFinish: !pop.morph && !pop.bloom && !pop.sideways && Boolean(pop.bar && pop.bar.bezelMerged)
            fillMode: pop.morph || pop.bloom || pop.sideways ? "none" : pop.fillSpec.custom ? pop.fillSpec.mode : box._bezelOn ? ShellState.bezelFinish.fill : box.inh("fill", "solid")      // morph: the outline is the chassis
            borderMode: pop.morph || pop.bloom || pop.sideways ? "none" : pop.fillSpec.custom ? pop.fillSpec.mode : box._bezelOn ? ShellState.bezelFinish.border : box.inh("border", "hairline")
            textFloor: 0
            corners: pop.morph ? ({ tl: { radius: 0, chamfer: 0 }, tr: { radius: 0, chamfer: 0 } }) : null
            focus: true
            enabled: !pop.leaving
            Accessible.role: Accessible.Pane
            Accessible.name: pop.title
            // Escape: close; a popup opened from the bar keyboard hands the keys back to its module (3un)
            Keys.onEscapePressed: { const back = pop.keyboardOpened ? pop.module : null; pop.close(); if (back) Ui.returnKeys(pop.bar, back) }

            BentoInkBackdrop {
                anchors.fill: parent; anchors.margins: 1; z: -1; clip: true
                shown: pop.visible
                showAmbientOrb: false
                silkOpacity: 0.28
                cornerRadius: pop.morph ? pop.st.br : box.effRadius
                useExternalPointer: true
                extMousePos: Qt.vector2d(popInk.pointerPos.x - 1, popInk.pointerPos.y - 1)
                extMouseStrength: popInk.pointerStrength
            }
            PointerInkLayer { id: popInk; anchors.fill: parent; z: 55; active: pop.visible }

            RowLayout {
                id: header
                visible: pop.title.length > 0
                x: 10; y: 10; width: parent.width - 20
                height: visible ? 18 : 0
                BentoLabel { text: pop.title; font.pixelSize: Theme.sizeMd }
                Item { Layout.fillWidth: true }
                BentoLabel { text: pop.meta; color: pop.metaColor; font.pixelSize: Theme.sizeRead }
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
                    spacing: 6
                }
            }
        }

        // materialises as a dot-matrix sweep from the island edge, like the drawer it replaces
        PixelReveal { id: reveal; x: box.x; y: box.y; width: box.width; height: box.height; z: 10; cut: 8; fromTop: pop.morph }
    }
    Component.onCompleted: if (!bloom && !sideways) Qt.callLater(reveal.play); else if ((sideways ? side.last : bloom.handing) && !Theme.reducedMotion) enter.start()
}
