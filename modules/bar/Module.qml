import QtQuick
import qs.services
import "Plates.js" as Plates
import "BarGeometry.js" as BarGeometry

// Base for bar modules. DynamicBar sets these; a module reads them to pick its look.
Item {
    id: mod
    property string barId: "top"
    property string moduleKey: ""          // e.g. "top.right.net"
    property string density: "compact"     // icon | compact | full
    property var bar: null                 // the DynamicBar window (drawer state, screen, …)
    readonly property bool placed: bar !== null && bar.paper !== true      // on a real bar, not on the picture of one in Settings
    // the module's own words, as its look writes them (geometry barWords). caps: the short form for capitals, when it is not the same words.
    // Never for a song, a network or a window: those keep the name they have
    readonly property bool capitals: ShellState.barValue(barId, "barWords") === "capitals"
    function word(plain, caps) { return !capitals ? plain : caps !== undefined ? caps : String(plain).toUpperCase() }
    property string accentName: ""         // per-module accent override ("" | "signal" | "nominal" | "warning" | "text" | "muted" | hex token)
    property string textRole: ""           // per-module text override
    property string shapeOverride: "inherit" // inherit | pill | chamfer | square | parallelogram
    property bool surfaceOwned: false      // an AdaptiveContainer (split island or boxed module) owns the surface
    property bool splitIsland: false       // the slot is inside a split island (outer padding is the island's)
    property real padXOverride: -1         // -1 = keep the module's own padX
    property real notchMaxH: 0             // >0 inside a notch bay: max vertical height budget (px)
    readonly property color accentColor: Theme.namedColor(accentName, Theme.signal)
    // A notch or full bar can be made just as bare as the frameless preset.
    readonly property bool unframed: Boolean(bar && !bar.bezelMerged && (bar.shape === "frameless"
        || (ShellState.resolve(barId, moduleKey, "fill") === "none" && ShellState.resolve(barId, moduleKey, "border") === "none")))
    readonly property real barCr: bar && bar.roundEnds === true && _ov.cornerRadius === undefined ? 999 : Number(ShellState.resolve(barId, moduleKey, "cornerRadius")) || 0
    readonly property real barCh: Number(ShellState.resolve(barId, moduleKey, "chamferSize")) || 0
    // The module's plate (WellShape) follows the bar: concentric rounding (the island's radius less its 3px gap), pills in a
    // pill bar, small cuts in a cut one, a slant in a slanted one. A module's own shape or corner size wins over the bar's.
    readonly property var _ov: (ShellState.layout.moduleOverrides || {})[moduleKey] || ({})
    readonly property bool ownCorner: _ov.cornerRadius !== undefined
    readonly property real wellRadius: shapeOverride === "pill" ? 12
        : shapeOverride !== "inherit" ? 0
        : barCr >= 99 ? 12 : barCr <= 0 ? 0
        : ownCorner && !splitIsland ? Math.min(12, barCr) : Math.max(2, Math.min(14, barCr) - 3)
    readonly property real wellCut: shapeOverride === "chamfer" ? (Number(_ov.chamferSize) > 0 ? Math.min(8, Number(_ov.chamferSize)) : 5)
        : shapeOverride !== "inherit" || barCh <= 0 ? 0 : _ov.chamferSize !== undefined ? Math.min(8, barCh) : Math.max(3, Math.min(6, Math.round(barCh * 0.6)))
    readonly property real wellCutAngle: Number(ShellState.resolve(barId, moduleKey, "chamferAngle")) || 45
    readonly property real wellSkew: {
        const own = Number(ShellState.resolve(barId, moduleKey, "skewAngle")) || 0
        return shapeOverride === "parallelogram" ? (own || -16) : shapeOverride === "inherit" ? own : 0
    }
    // the button style (Plates.js); a module with a shape or corners of its own keeps those
    readonly property string plate: shapeOverride !== "inherit" || (ownCorner && _ov.buttonStyle === undefined) || !Plates.known(_plate) ? "" : _plate
    readonly property string _plate: String(ShellState.resolve(barId, moduleKey, "buttonStyle") || "")
    property bool rowFirst: true           // the ends of a row of joined buttons (BarSection)
    property bool rowLast: true
    // in a corner piece (CornerDock): { w, h } the cell it fills, round, cut + corner (a slanted plate cuts it off); "" | "hub" | "wide" its large face
    property var cell: null
    property string face: ""
    readonly property bool faced: face !== "" || bigFace !== ""      // it stands on the piece itself, without a plate
    property string bigFace: ""
    // px of height a module may fill, for a face that needs more than one line of small text
    readonly property real tall: vertical || !bar ? 0 : notchMaxH > 0 ? notchMaxH : Number(bar.barH) || 0
    // 3px clear of the island's edge; one more under the two borders that draw inside it
    readonly property bool _innerLine: ["double-bevel", "stepped"].indexOf(ShellState.barValue(barId, "border")) >= 0
    readonly property real roomH: notchMaxH > 30 || (bar && notchMaxH > bar.barH) ? notchMaxH + 6 : bar ? Number(bar.barH) || 0 : 0     // the bar, or the whole piece in a deep bay
    readonly property real wellH: vertical || !bar || !(bar.barH > 0) ? 24 : Math.max(18, Math.min(24, roomH - (_innerLine && bar.shape !== "frameless" ? 8 : 6)))
    // side bars: every plate is as wide as the bar allows, so the column has straight edges; in a notch bay, as wide as the bay
    readonly property real railW: !vertical ? 0 : cell ? cell.w : notchMaxH > 0 ? Math.max(20, notchMaxH) : bar && bar.barW > 0 ? Math.max(24, Math.min(56, bar.barW - (_innerLine ? 12 : 8))) : 26
    property real ownPad: 0                // the slot's padding around a module that has its own box (BarModuleSlot)
    readonly property bool compactPressure: bar ? Boolean(bar.compactPressure) : false
    // true only while the module can actually be seen: walk the real parent chain (the Loader may stay
    // locally visible inside a hidden slot) and require the host window to be visible too
    function shownInTree(item) {
        for (let i = item; i; i = i.parent) if (i.visible === false) return false
        return true
    }
    readonly property bool effectiveVisible: shownInTree(mod) && (!Window.window || Window.window.visible)
    property bool verticalOverride: false
    readonly property bool vertical: verticalOverride || (bar ? Boolean(bar.vertical) : false)
    implicitHeight: 20
    readonly property string section: moduleKey.split(".")[1] || ""

    // Hover hint: what this module is and what its clicks do ("" = none, e.g. when hovering already opens its panel).
    property string tip: ""
    property bool tipMuted: false          // a press hides the hint until the pointer comes back (BarWell)
    HoverHandler { id: tipHover; enabled: mod.tip !== "" && !Ui.editMode; onHoveredChanged: if (!hovered) mod.tipMuted = false }
    Loader { anchors.fill: parent; active: tipHover.hovered; sourceComponent: BarTip { owner: mod; target: mod; text: mod.tip; wanted: tipHover.hovered && !mod.tipMuted } }
    // Enter on the number pad does what Enter does
    Keys.onEnterPressed: event => mod.Keys.returnPressed(event)

    // The island this module sits in, in bar-window coordinates (top orientation: T = the island's bottom edge;
    // bottom bars: its top edge). Popups use it to grow out of the island as one outline (herdr/HerdrGeom.paths).
    function hostInfo() {
        const b = mod.bar
        if (!b || !b.contentItem) return null
        const p = mod.mapToItem(b.contentItem, 0, 0)
        const kind = b.isRuler ? "ruler"
                   : b.shape === "notch" && mod.section.indexOf("notch") === 0 ? "notch"
                   : b.frameMode === "tabs" ? "island" : b.bezelMerged ? "bezel"
                   : b.shape === "pill" ? "pill" : b.shape === "full" ? "square"
                   : b.shape === "cutout" ? "cutout"
                   : b.shape === "frameless" ? "frameless" : "island"
        const edgeGap = ((b.isRuler || b.attach === "flush") ? 0 : b.inset) + (b.floatRimY || 0)
        const edge = b.isBottom ? b.height - (edgeGap + b.barH) : edgeGap + b.barH
        let x1 = b.inset, x2 = b.width - b.inset, T = edge, hostItem = null
        if (kind === "cutout") hostItem = b.chassis || null
        if (kind === "ruler" || kind === "bezel" || (kind === "square" && b.attach === "flush")) { x1 = 0; x2 = b.width }
        if (kind === "bezel") T = b.isBottom ? b.height - Math.max(edgeGap + b.barH, ShellState.bezelRimBottom) : Math.max(edge, ShellState.bezelRimTop)
        if (kind === "notch") {
            // the notch tab's flat bottom: live depth / width / slope from the bar, centred on this module
            const n = (b.motionNotchList || b.notchList || [])[Number(mod.section.slice(5)) || 0] || {}   // at rest: a panel widens its notch, which must not move the panel
            const half = Math.max(mod.width / 2 + 8, (Number(n.width) || mod.width + 40) / 2 - (Number(n.slope) || 12))
            const mid = p.x + mod.width / 2
            x1 = mid - half; x2 = mid + half
            const d = Number(n.depth) || 12
            T = b.isBottom ? b.height - (edgeGap + b.barH + d) : edgeGap + b.barH + d
        } else if (kind === "frameless") {
            // frameless bars: nothing to grow out of, so panels hang below the whole bar and clear its text (BarPopoutStage.detached)
            x1 = p.x; x2 = p.x + mod.width
            T = b.isBottom ? Math.min(edge, p.y) : Math.max(edge, p.y + mod.height)
        } else if (kind === "island") {
            x1 = p.x - 10; x2 = p.x + mod.width + 10
            for (let c = mod.parent, j = 0; c && j < 10; c = c.parent, j++) {
                if (c.chassisProfile !== undefined && c.width > 0 && c.height > 0) {
                    hostItem = c
                    for (let d = c, k = 0; d && d !== b.contentItem && k < 8; d = d.parent, k++) { d.x; d.y; d.width; d.height }
                    const q = c.mapToItem(b.contentItem, 0, 0)
                    x1 = q.x; x2 = q.x + c.width
                    T = b.isBottom ? q.y : (q.y + c.height)
                    break
                }
            }
            if (!hostItem) {
                for (let a = mod.parent, i = 0; a && i < 8; a = a.parent, i++) {
                    if (a.width >= mod.width + 8 && Math.abs(a.height - b.barH) <= 4) {
                        for (let d = a, k = 0; d && d !== b.contentItem && k < 8; d = d.parent, k++) { d.x; d.y; d.width; d.height }
                        const q = a.mapToItem(b.contentItem, 0, 0)
                        x1 = q.x; x2 = q.x + a.width
                        for (let c = a, j = 0; c && j < 6 && !hostItem; c = c.parent, j++) if (c.chassisProfile !== undefined) hostItem = c
                        break
                    }
                }
            }
            // a notch bar's chassis is barH + its deepest notch tall (DynamicBar singleBox), so its bottom is the bar's edge
            // only under a notch's flat bottom; elsewhere the panel hung one notch depth below the bar, wallpaper between
            if (hostItem && hostItem === b.chassis && b.shape === "notch") {
                const bx = (Number(b.inset) || 0) + (Number(b.floatRim) || 0), bw = b.width - 2 * bx, mx = p.x + mod.width / 2
                let dip = 0
                for (const n of (b.notchList || [])) {
                    const w = Number(n.width) || 0, pos = Number(n.pos), s = Math.min(w / 2, Number(n.slope) || 12)
                    const cx = pos > 1 ? bx + pos : bx + (pos || 0.5) * bw
                    if (n.edge !== "left" && n.edge !== "right" && w > 0 && mx >= cx - w / 2 + s && mx <= cx + w / 2 - s) { dip = Number(n.depth) || 0; break }
                }
                const lift = Math.max(0, (Number(b.notchDepth) || 0) - dip)
                T = b.isBottom ? T + lift : T - lift
            }
            if (b.frameMode === "tabs") {
                // CHAM-27: the island is a tab the bezel draws from the rim (6px wider than the island), or a float
                // island hanging one gap below the rim; join the drawer to that bottom edge, not the rim
                const ov = (ShellState.layout.moduleOverrides || {})[mod.moduleKey] || {}
                const floats = ov.frameAttach === "float"
                const d = floats ? b.frameRim + b.rawInset + b.barH : b.frameRim + Math.max(b.tabBase, b.barH, Number(ov.tabDepth) || 0)
                T = b.isBottom ? b.height - d : d
                if (!floats) { x1 -= 6; x2 += 6 }
            }
        }
        // Corner pods are not bars: the pod IS the island, so anchor to its inner edge instead of barH.
        if (b.isCorner) T = b.isBottom ? b.plateY : b.plateY + b.podH + b.stepRoom
        const wings = !b.isCorner && b.wingBoxes !== undefined && BarGeometry.isWings(b.cfg, b.barId)
        if (wings && b.bezelMerged) T = b.frameRim + ShellState.wingDepth(b.barId)      // the frame's edge bends round the wing
        return { kind: kind, x1: x1, x2: x2, T: T, item: hostItem, wing: wings ? mod.section : "", mid: p.x + mod.width / 2, bottom: b.isBottom, winW: b.width,
                 inset: b.inset,
                 radius: mod.barCr,
                 chamfer: Number(ShellState.resolve(mod.barId, mod.moduleKey, "chamferSize")) || 0,
                 bezelChamfer: ShellState.bezelInnerChamfer }
    }
}
