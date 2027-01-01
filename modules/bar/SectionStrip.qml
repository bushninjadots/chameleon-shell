pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "./BarGeometry.js" as BarGeometry
import "./ModuleCatalog.js" as Catalog

// SectionStrip — one bar section (left / center / right) as islands: split modules get their own island, the rest
// share one. Extracted from DynamicBar (the host window is `barWin`).
//   CH-A12: in FLOATING frame mode islands keep their gap from the frame rim (barWin.floatRim), not the screen edge.
//   CH-A13: an island whose modules all fold to zero width (idle visualiser) is hidden instead of drawing a stub.
Item {
    id: strip
    required property var barWin
    required property string name
    property var clusters: []
    readonly property string _clusterJson: {
        const out = BarGeometry.clusters(strip.barWin.cfg[name], k => strip.barWin.isModSplit(name, k))
        if (out.length === 0 && !strip.barWin.isBottom && Ui.editMode) out.push({ split: false, key: "", keys: [] })
        return JSON.stringify(out)
    }
    on_ClusterJsonChanged: clusters = JSON.parse(_clusterJson)
    Component.onCompleted: { clusters = JSON.parse(_clusterJson); if (!strip.barWin.isBottom && strip.barWin.barId === "top") Ui.registerIsland(strip, true) }
    Component.onDestruction: Ui.registerIsland(strip, false)

    readonly property bool pinned: strip.barWin.isSectionPinned(name)
    // chameleon-66b: the centre section can be a prism island instead of clusters (bars.<id>.prism.enabled)
    readonly property Item prism: prismLoader.item     // BarWheel hands the wheel to it
    readonly property var prismCfg: strip.barWin.cfg.prism || ({})
    // the centre is the prism; in layout "wings" the left and right sections are small prisms too
    readonly property bool prismOn: !strip.barWin.isBottom && prismCfg.enabled === true
                                    && (name === "center" || (prismCfg.layout === "wings" && (name === "left" || name === "right")))
    // SideFit: the width this side wants with every module shown (one shared island), and the room it gets
    property int islandsRev: 0      // as BarSection.slotsRev
    function recount() { islandsRev++ }
    readonly property real need: strip.prismOn ? (prismLoader.item ? prismLoader.item.needW : 0) : islandsRev >= 0 && clRep.count === 1 && clRep.itemAt(0) && !clRep.itemAt(0).isSplit ? clRep.itemAt(0).need : clusterRow.implicitWidth
    readonly property real sideBudget: strip.barWin.sideFit ? (strip.barWin.sideFit[name] ?? -1) : -1
    readonly property real revealSlideDx: {
        const w = strip.barWin
        if (pinned || w.revealMode === "all") return 0
        const inv = 1.0 - w.revealFrac
        if (w.revealOrigin === "center") return name === "left" ? 28 * inv : name === "right" ? -28 * inv : 0
        if (w.revealOrigin === "edge") return name === "left" ? -36 * inv : name === "right" ? 36 * inv : 0
        return 0
    }
    readonly property real revealSlideDy: (!pinned && strip.barWin.revealMode !== "all" && strip.barWin.revealOrigin === "slide-y")
        ? (strip.barWin.isBottom ? 24 : -24) * (1.0 - strip.barWin.revealFrac) : 0

    visible: focusK < 0.99 && !strip.barWin.isRuler && !strip.barWin.single && !strip.barWin.isPillOnly && (pinned || strip.barWin.revealFrac > 0.01)
             && (strip.prismOn || (strip.barWin.cfg[name] || []).length > 0 || (!strip.barWin.isBottom && Ui.editMode))
             && !(name !== "center" && strip.barWin.prismCenter === true && (strip.barWin.cfg.prism.layout || "") === "solo")
    // Focus: the sides slide toward the centre and fade out (barWin.focusFrac); the centre island stays
    readonly property real focusK: name === "center" ? 0 : (strip.barWin.focusFrac || 0)
    opacity: (pinned ? 1.0 : strip.barWin.revealFrac) * (1 - focusK)
    transform: Translate { x: strip.revealSlideDx + (strip.name === "left" ? 1 : -1) * 60 * strip.focusK; y: strip.revealSlideDy }
    y: strip.barWin.isBottom ? (strip.barWin.height - height) : 0
    height: Math.max(strip.barWin.floatRimY + strip.barWin.barH + strip.barWin.rawInset
                     + ((strip.barWin.centerFlush && name === "center" && strip.barWin.nmBehavior !== "static") ? strip.barWin.nmExtDepth : 0),
                     strip.barWin.frameReach > 0 ? strip.barWin.frameRim + strip.barWin.frameReach : 0)
    width: strip.prismOn ? (prismLoader.item ? prismLoader.item.layoutW : 0) : Math.max((clusters.length <= 1 ? (strip.barWin.minW[name] || 0) : 0), clusterRow.implicitWidth, (!strip.barWin.isBottom && Ui.editMode ? 72 : 0))

    HoverHandler {
        enabled: strip.barWin.revealMode !== "all" && (strip.pinned ? strip.barWin.revealTrigger === "pinned" : strip.barWin.revealFrac > 0.05)
        onHoveredChanged: strip.barWin.setRevealZoneHover("strip:" + strip.name, hovered)
    }
    Accessible.role: Accessible.Pane
    Accessible.name: strip.barWin.barId + " bar " + strip.name + " section"
    TapHandler {
        enabled: strip.barWin.revealMode !== "all" && strip.barWin.revealClickPin && strip.pinned && !Ui.editMode
        acceptedButtons: Qt.MiddleButton
        onTapped: strip.barWin.revealPinned = !strip.barWin.revealPinned
    }

    // the edge that faces the desktop, island by island: { x0, x1, y } in the bar's px (Inkline)
    function edgeSpans() {
        const out = [], b = strip.barWin.isBottom
        const add = (x, y, w, h, r) => { if (w > 2 * r + 2) out.push({ x0: strip.x + x + r, x1: strip.x + x + w - r, y: strip.y + y + (b ? 0 : h) }) }
        if (strip.prismOn) { const p = prismLoader.item; if (p) add(prismLoader.x, prismLoader.y, p.width, p.height, Math.min(p.height / 2, 12)); return out }
        for (let i = 0; i < clRep.count; i++) {
            const c = clRep.itemAt(i)
            if (c && c.visible) add(clusterRow.x + c.x, c.y, c.width, c.height, strip.barWin.shape === "frameless" ? 0 : Math.min(c.height / 2, Math.max(c.effRadius || 0, c.effChamfer || 0)))
        }
        return out
    }
    readonly property Item focusTag: focusTagLoader.item     // DynamicBar adds it to the input mask while Focus is on
    Loader {   // Focus: "FOCUS 12 MIN" just left of the centre island while the sides are folded away; click ends Focus
        id: focusTagLoader
        active: strip.name === "center" && strip.barWin.focusOn !== undefined && strip.barWin.barId === "top"
        x: -(item ? item.implicitWidth : 0) - 12
        y: Math.round((strip.barWin.attach === "flush" ? 0 : strip.barWin.rawInset) + strip.barWin.floatRimY + (strip.barWin.barH - (item ? item.implicitHeight : 0)) / 2)
        sourceComponent: Component { FocusTag { barWin: strip.barWin } }
    }
    Loader {
        id: prismLoader
        // only where this strip can show it: a one-piece bar (notch, full, pill) hides its strips, and a cutout bar
        // seats the centre prism in PrismPillHost instead. A hidden prism still loaded its modules and took Ui.prismItem.
        active: strip.prismOn && !strip.barWin.isRuler && !strip.barWin.single && !strip.barWin.isPillOnly
        // no explicit size: a sized Loader forces its item to that size (it pinned the prism narrower than its face)
        x: strip.name === "left" ? 0
         : strip.name === "right" ? Math.round(strip.width - (item ? item.width : 0))
         : Math.round((strip.width - (item ? item.width : 0)) / 2)   // wings hug their screen edge; centre stays centred inside its widest face
        y: strip.barWin.isBottom
           ? strip.height - strip.barWin.barH - (strip.barWin.attach === "flush" ? 0 : strip.barWin.rawInset) - strip.barWin.floatRimY
           : (strip.barWin.attach === "flush" ? 0 : strip.barWin.rawInset) + strip.barWin.floatRimY
        sourceComponent: Component { PrismStrip { barWin: strip.barWin; wing: strip.name === "center" ? "" : strip.name; budget: strip.sideBudget } }
    }

    Row {
        id: clusterRow
        visible: !strip.prismOn
        spacing: strip.barWin.islandGap
        height: parent.height
        x: strip.name === "center" ? Math.round((strip.width - implicitWidth) / 2) : 0

        Repeater {
            id: clRep
            model: strip.clusters
            onItemAdded: Qt.callLater(strip.recount)
            onItemRemoved: Qt.callLater(strip.recount)
            AdaptiveContainer {
                id: cl; casts: true; onBar: true
                // radius 999 = pill intent (glass-pills, GLASS chip): islands become capsules; smaller radii keep the 4px island bound
                readonly property bool pillShape: Number(cl.inh("cornerRadius", 0)) >= 99 || (cl.win.shape === "pill" && !cl.isSplit)
                chassisProfile: cl.pillShape ? "inherit" : "island"
                required property var modelData
                readonly property var win: strip.barWin
                readonly property real need: clSec.fullW + modPad * 2
                readonly property bool isSplit: Boolean(modelData && modelData.split)
                readonly property string splitKey: isSplit ? String(modelData.key || "") : ""
                readonly property string splitMk: isSplit ? Catalog.keyOf(win.barId, strip.name, splitKey) : ""
                readonly property var ov: isSplit ? ((ShellState.layout.moduleOverrides || {})[splitMk] || {}) : ({})
                readonly property string effAttach: {
                    if (isSplit && ov.attach && ov.attach !== "inherit") return ov.attach
                    if (win.centerFlush && strip.name === "center") return "notch"
                    if (win.attach === "flush") return "flush"
                    return "floating"
                }
                // CHAM-27: tab = drawn by the bezel from the rim; float = own chassis (one gap below the rim in TABS)
                readonly property var placement: BarGeometry.resolveAttach(win.cfg, win.barId, win.frameMode, ov, ShellState.bezelCfg, ShellState.screenProfile(win.outputName))
                readonly property bool isTab: win.shape !== "frameless" && placement.effective === "tab"
                readonly property bool hangsBelowRim: placement.effective === "float" && win.frameMode === "tabs"
                readonly property real tabRest: placement.depth
                readonly property real frameY: isTab ? win.frameRim + Math.max(0, (tabRest - win.barH) / 2)
                                              : hangsBelowRim ? win.frameRim + win.rawInset : -1
                readonly property bool dockedEdge: (effAttach === "flush" || effAttach === "notch") && !hangsBelowRim
                readonly property bool isNotch: effAttach === "notch"
                readonly property real liveNotchExtra: {
                    if (!isNotch) return 0
                    if (win.nmBehavior === "static") return win.rawInset
                    if (win.nmBehavior === "fold-in") return (win.rawInset + win.nmExtDepth * 0.6) * win.notchProgress
                    if (win.nmBehavior === "fold-away") return win.rawInset * (1.0 - win.notchProgress)
                    if (win.nmBehavior === "extend") return win.rawInset + win.nmExtDepth * 0.75 * win.notchProgress
                    return win.rawInset
                }
                readonly property bool showNotchExtraMods: isNotch && !isSplit && strip.name === "center" && win.nmModules.length > 0 && win.nmBehavior !== "static" && liveNotchExtra >= 12
                readonly property real modPad: Math.max((isSplit && ov.padX !== undefined) ? Number(ov.padX)
                                                      : (isSplit && ov.shapeOverride === "parallelogram" ? 14 : isSplit && Number(ShellState.resolve(win.barId, splitMk, "chamferSize")) > 0 ? Math.max(12, win.pad) : win.pad),
                                                      pillShape ? Math.max(8, Math.round((win.barH - 24) / 2) + 4) : 0)   // concentric padding around 24px pills
                // CH-A12: frame-relative edge offset (0 unless FLOATING frame mode); CH-A13: no stub for an all-folded island
                readonly property real edgeY: (dockedEdge ? bareSeat : win.rawInset) + win.floatRimY
                // a frameless bar draws no notch body: its centre keeps the sides' line instead of hugging the screen edge
                readonly property real bareSeat: win.shape === "frameless" && isNotch && win.attach !== "flush" ? win.rawInset : 0

                // fullW, not shown: shown follows the live widths, and those change with this very visibility (binding loop)
                visible: clSec.fullW > 0.5 || showNotchExtraMods || Ui.editMode
                edge: win.edge
                barId: win.barId
                moduleKey: isSplit ? splitMk : Catalog.keyOf(win.barId, strip.name, "*")   // no module of its own: the section's style, then the bar's
                height: isNotch ? (win.barH + Math.max(0, liveNotchExtra - bareSeat)) : win.barH
                y: frameY >= 0 ? (win.isBottom ? strip.height - height - frameY : frameY)
                    : win.isBottom ? (strip.height - height - edgeY) : edgeY
                width: Math.max(
                    (!isSplit && strip.clusters.length === 1) ? (win.minW[strip.name] || 0) : 0,
                    clSec.contentW + Math.max(0, clSec.shown - 1) * clSec.gap + modPad * 2,
                    showNotchExtraMods ? (clNotchExtra.implicitWidth + modPad * 2) : 0,
                    (clSec.keys.length === 0 && !win.isBottom && Ui.editMode) ? 72 : 0
                )
                corners: dockedEdge ? win.flatEdgeCorners : null; stepKey: win.outputName + ":" + win.barId; stepQuiet: win.popouts ? win.popouts.open : false
                chamfer: (isNotch && ((isSplit && ov.chamferSize === undefined && ov.cornerRadius === undefined) || (!isSplit && win.shape === "notch")))
                       ? Math.max(10, inh("chamferSize", 0))
                       : inh("chamferSize", 0)
                readonly property bool chassisless: win.shape === "frameless" || isTab || (win.bezelMerged && placement.effective !== "float")
                fillMode: chassisless ? "none" : (!isSplit && win.cfg.islandFills?.[strip.name]) || inh("fill", "solid")
                textFloor: 0
                borderMode: chassisless ? "none" : inh("border", "hairline")
                prismRim: win.prismRimOn && !chassisless
                prismBevel: win.prismRimOn && !chassisless
                glassRefract: win.prismRimOn && !chassisless && cl.fillMode === "glass"
                refractScreen: cl.win.screen
                prismGlint: win.glintValue
                prismWindowOrigin: win.windowOrigin
                surfaceEffect: win.dotListening && cl.visible && strip.visible ? islandDots : null
                // fill-less (frameless bar or fill "none"), not a frame tab or the bezel: labels sit on the wallpaper
                readonly property bool bareInk: cl.fillMode === "none" && !cl.isTab && !(win.bezelMerged && placement.effective !== "float")
                surfaceUnder: win.dayRibbonOn && !cl.chassisless ? islandRibbon : cl.bareInk ? islandVeil : null
                Component { id: islandRibbon; DayRibbon { bar: cl.win; chassis: cl } }
                Component {
                    id: islandVeil
                    BarInkVeil { bar: cl.win; chassis: cl; sceneX: strip.x + clusterRow.x + cl.x; sceneY: strip.y + cl.y }
                }
                Component {
                    id: islandDots
                    BarDotVisualizer {
                        bar: cl.win; chassis: cl; onBezel: cl.chassisless && cl.win.shape !== "frameless"
                        sceneX: strip.x + clusterRow.x + cl.x + strip.revealSlideDx
                        sceneY: strip.y + cl.y + strip.revealSlideDy
                    }
                }

                FrameTabReporter {
                    barKey: cl.win.outputName + ":" + cl.win.barId; ov: cl.ov; eventPeek: cl.win.notchEventPeek
                    partId: strip.name + ":" + (cl.isSplit ? cl.splitKey : (cl.modelData ? cl.modelData.keys.join(",") : ""))
                    active: cl.isTab && strip.visible && cl.visible; restDepth: cl.tabRest
                    // pad ≤ (islandGap − 4) / 2 so neighbouring tabs keep a gap (FR-08; Geometry also separates overlaps)
                    readonly property real pad: Math.min(6, Math.max(0, (cl.win.islandGap - 4) / 2))
                    x0: strip.x + clusterRow.x + cl.x - pad; x1: strip.x + clusterRow.x + cl.x + cl.width + pad
                }

                HoverHandler {
                    enabled: cl.isNotch && cl.win.nmBehavior !== "static"
                    onHoveredChanged: cl.win.notchHovered = hovered
                }
                TapHandler {
                    enabled: cl.isNotch && cl.win.nmBehavior !== "static" && (cl.win.nmTrigger === "click" || cl.win.nmTrigger === "hover+click") && !Ui.editMode
                    acceptedButtons: Qt.MiddleButton
                    onTapped: cl.win.notchPinned = !cl.win.notchPinned
                }

                BarSection {
                    id: clSec
                    barWin: cl.win
                    name: strip.name
                    customKeys: cl.modelData ? cl.modelData.keys : []
                    insideSplitIsland: cl.isSplit
                    budget: strip.sideBudget >= 0 && !cl.isSplit && strip.clusters.length === 1 ? Math.max(0, strip.sideBudget - cl.modPad * 2) : -1
                    x: (strip.name === "center" && !cl.isSplit && strip.clusters.length === 1)
                       ? Math.round((cl.width - width) / 2)
                       : cl.modPad
                    y: cl.isNotch ? (cl.win.isBottom ? Math.round(cl.height - cl.win.barH) : Math.round(Math.min(cl.liveNotchExtra, cl.win.rawInset) / 2)) : 0
                    height: cl.win.barH
                    opacity: strip.name === "center" && cl.win.ink ? cl.win.ink.dim : 1   // Inkline's news takes the middle
                    targetWidth: (!cl.isSplit && strip.clusters.length === 1 && strip.name === "right") ? cl.width - cl.modPad * 2 : 0
                }

                // Extra revealed modules inside an extended center-flush notch
                Row {
                    id: clNotchExtra
                    visible: cl.showNotchExtraMods
                    opacity: cl.showNotchExtraMods ? Math.min(1, (cl.liveNotchExtra - 10) / 10) : 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: cl.win.isBottom ? 4 : (cl.win.barH + 2)
                    height: Math.min(20, Math.max(0, cl.liveNotchExtra - 2))
                    spacing: 10
                    Repeater {
                        model: cl.showNotchExtraMods ? cl.win.nmModules : []
                        BarModuleSlot { required property string modelData; barWin: cl.win; key: modelData; section: "notch0"
                                        anchors.verticalCenter: parent ? parent.verticalCenter : undefined }
                    }
                }
            }
        }
    }
}
