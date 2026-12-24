import QtQuick
import qs.services

// Base for bar modules. DynamicBar sets these; a module reads them to pick its look.
Item {
    id: mod
    property string barId: "top"
    property string moduleKey: ""          // e.g. "top.right.net"
    property string density: "compact"     // icon | compact | full
    property var bar: null                 // the DynamicBar window (drawer state, screen, …)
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
    readonly property real barCr: Number(ShellState.resolve(barId, moduleKey, "cornerRadius")) || 0
    readonly property real barCh: Number(ShellState.resolve(barId, moduleKey, "chamferSize")) || 0
    readonly property real wellRadius: barCh > 0 ? 0 : barCr >= 99 ? 12 : Math.min(Math.round(barCr * 0.6), 6)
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
            const n = (b.notchList || [])[Number(mod.section.slice(5)) || 0] || {}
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
        if (b.isCorner) T = b.isBottom ? 0 : b.height
        return { kind: kind, x1: x1, x2: x2, T: T, item: hostItem, mid: p.x + mod.width / 2, bottom: b.isBottom, winW: b.width,
                 inset: b.inset,
                 radius: Number(ShellState.resolve(mod.barId, mod.moduleKey, "cornerRadius")) || 0,
                 chamfer: Number(ShellState.resolve(mod.barId, mod.moduleKey, "chamferSize")) || 0,
                 bezelChamfer: ShellState.bezelInnerChamfer }
    }
}
