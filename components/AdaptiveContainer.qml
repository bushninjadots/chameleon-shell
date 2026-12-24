import QtQuick
import QtQuick.Shapes
import qs.services
import "Geometry.js" as G

// AdaptiveContainer — every bar, island, drawer, window frame and HUD card is drawn by this one parametric shape.
//
// Set the shape directly (radius, chamfer, corners, notches, skewAngle, shapeOverride, edge) or let it inherit
// from ShellState by setting barId (+ moduleKey for a per-module override).
Item {
    id: root

    // ── inheritance hook ──
    property string barId: ""
    property string moduleKey: ""
    function inh(key, fallback) {
        if (!barId) return fallback
        const v = moduleKey ? ShellState.resolve(barId, moduleKey, key) : ShellState.barValue(barId, key)
        return v === undefined ? fallback : v
    }

    // ── shape ──
    // Panels use a bounded chassis. Closed islands still support an explicit pill override.
    property string chassisProfile: "inherit"          // inherit | island | panel
    property string edge: "top"                          // "top" | "bottom" (inverts notches upward on bottom)
    property string shapeOverride: inh("shapeOverride", "inherit")  // inherit | pill | chamfer | square | parallelogram
    property real radius: inh("cornerRadius", 8)
    property real chamfer: inh("chamferSize", 0)
    property real chamferAngle: inh("chamferAngle", 45)
    property real skewAngle: inh("skewAngle", 0)
    property var corners: null                           // { tl:{radius,chamfer}, … } per-corner overrides
    property var notches: []                             // see Geometry.js
    property string dockedSide: ""                      // the side that lies on the screen edge: no step there
    property var cutout: null                            // { cx, w, h, gap, depthFrac, slant } inner cutout for floating center pill
    property real bodyWidth: width - leftDepth - rightDepth
    property real bodyHeight: height - topDepth - bottomDepth

    readonly property real boundedRadius: chassisProfile === "inherit" ? radius : chassisProfile === "island" ? Math.min(14, radius) : Math.min(8, radius)
    readonly property real boundedChamfer: chassisProfile === "inherit" ? chamfer : Math.min(8, chamfer)
    readonly property string effectiveShape: chassisProfile === "panel" ? "inherit" : shapeOverride
    readonly property real effRadius: effectiveShape === "pill" ? 999
                                    : (effectiveShape === "square" || effectiveShape === "chamfer" || effectiveShape === "parallelogram") ? 0
                                    : boundedRadius
    readonly property real effChamfer: effectiveShape === "chamfer" ? Math.max(8, boundedChamfer)
                                     : (effectiveShape === "pill" || effectiveShape === "square" || effectiveShape === "parallelogram") ? 0
                                     : boundedChamfer
    readonly property real effSkew: effectiveShape === "parallelogram" ? (skewAngle !== 0 ? skewAngle : -16)
                                  : (effectiveShape === "inherit" && chassisProfile !== "panel" ? skewAngle : 0)

    // ── surface ──
    // fill:   solid | glass | gradient | tinted | none
    // border: hairline | double-bevel | stepped | accent | glow | dashed | none  (a saved "brackets" is migrated to hairline on load: StateRepair.retired)
    property bool useBezelFinish: false
    readonly property bool _bezelOn: useBezelFinish && ShellState.bezelMerged
    property string fillMode: _bezelOn ? ShellState.bezelFinish.fill : inh("fill", "solid")
    property string borderMode: _bezelOn ? ShellState.bezelFinish.border : inh("border", "hairline")
    property string accentName: _bezelOn ? ShellState.bezelFinish.accent : inh("accent", "")
    property string borderColorName: _bezelOn ? ShellState.bezelFinish.borderColor : inh("borderColor", "")
    readonly property color resolvedAccent: Theme.namedColor(accentName, Theme.rim)   // unset: the wallpaper prism
    readonly property color _fillBase: _bezelOn ? Theme.namedColor(ShellState.bezelFinish.fillColor, Theme.base) : Theme.base
    property real panelOpacity: _bezelOn ? ShellState.bezelFinish.opacity : inh("opacity", 0.92)
    property real borderSize: _bezelOn ? ShellState.bezelFinish.borderWidth : inh("borderSize", 1)
    // Legibility floor: a container that carries text and has fill "none" (wireframe looks) still lays this much
    // base under its body, so labels never sit straight on a bright wallpaper. 0 = truly empty (frames, tabs).
    property real textFloor: 0
    property string contrastZone: ""
    readonly property real _glassFloor: Theme.zoneGlassFloor(contrastZone || edge || "center")
    // double-bevel inner line inset: 3.5px past the border, 1.5px in bodies under 32px tall (22-30px bar islands)
    readonly property real bevelInset: Math.max(1, borderSize) + (bodyHeight < 32 ? 1.5 : 3.5)
    property color fillColor: surfaceColor
    readonly property color surfaceColor: fillMode === "none" && textFloor > 0 ? Qt.rgba(_fillBase.r, _fillBase.g, _fillBase.b, Math.max(textFloor, _glassFloor))
        : fillMode === "tinted"
        ? Qt.rgba(_fillBase.r * 0.86 + resolvedAccent.r * 0.14, _fillBase.g * 0.86 + resolvedAccent.g * 0.14, _fillBase.b * 0.86 + resolvedAccent.b * 0.14, panelOpacity)
        : fillMode === "glass" ? Qt.rgba(_fillBase.r, _fillBase.g, _fillBase.b, panelOpacity)
        : Theme.fill(fillMode, panelOpacity, _fillBase)
    property color strokeColor: borderColorName ? Theme.namedColor(borderColorName, Theme.rimLine) : Theme.rimLine
    property bool selected: false
    // Prismatic rim (design/master-spec.md §2.2): off unless the host turns it on and gives the window's global origin.
    property bool prismRim: false
    property string optics: ShellState.theme.glassOptics || "refract"
    readonly property bool liquid: optics === "liquid" && (fillMode === "glass" || fillMode === "tinted")
    readonly property bool edged: lineBorder && borderSize > 0
    readonly property bool hasSheen: liquid || fillMode === "glass"
    property string finishStyle: Theme.colorStyle
    property color sheenA: Theme.prismPrimary
    property color sheenB: Theme.prismSecondary
    property color sheenC: Theme.prismTertiary
    readonly property bool spectral: hasSheen && ["aurora", "prismatic", "holographic"].includes(finishStyle)
    readonly property real shine: spectral && finishStyle === "holographic" ? 0.19 : 0.11
    function wash(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    HoverHandler {
        id: sheenHover
        enabled: root.visible && root.spectral && root.finishStyle === "holographic" && !Theme.reducedMotion
        blocking: false
    }
    property point prismWindowOrigin: Qt.point(0, 0)
    // Droplet-lens bevel (§2.3) under the content, and opt-in backdrop refraction (chameleon-vzd)
    property bool prismBevel: false
    property real prismGlint: 0
    property bool glassRefract: false
    property var refractScreen: null
    readonly property var effectiveScreen: refractScreen || (Window.window && Window.window.screen ? Window.window.screen : null)
    property real refractStrength: 0.72
    property Component surfaceEffect
    property Component surfaceUnder           // a quiet layer under surfaceEffect (the bar's day ribbon)
    readonly property bool lineBorder: ["hairline", "double-bevel", "stepped", "accent", "glow", "dashed", "brackets"].indexOf(borderMode) !== -1
    readonly property color lineColor: selected ? Theme.signal
        : borderColorName ? Theme.namedColor(borderColorName, resolvedAccent)
        : (borderMode === "accent" || borderMode === "glow" ? resolvedAccent : strokeColor)

    readonly property bool invertNotches: edge === "bottom"
    readonly property real topDepth: G.maxDepth(width, notches, "top", invertNotches)
    readonly property real bottomDepth: G.maxDepth(width, notches, "bottom", invertNotches)
    readonly property real leftDepth: G.maxDepth(height, notches, "left", false)
    readonly property real rightDepth: G.maxDepth(height, notches, "right", false)
    readonly property alias body: bodyItem
    default property alias content: bodyItem.data

    readonly property var shapeOpts: ({
        radius: effRadius, chamfer: effChamfer, chamferAngle: chamferAngle,
        skewAngle: effSkew, corners: corners, notches: notches, cutout: cutout,
        edge: edge, invertNotches: invertNotches, stepped: borderMode === "stepped", docked: dockedSide
    })
    readonly property string edgePath: pathFor(edged || selected ? borderSize / 2 : 0)      // shared by every ChassisShape piece, built once per change
    readonly property string sheenPath: hasSheen ? pathFor(edged ? borderSize + 0.5 : 0) : ""
    readonly property string bevelPath: borderMode === "double-bevel" ? pathFor(bevelInset) : ""
    function pathFor(inset) { return G.path(bodyWidth, bodyHeight, Object.assign({ inset: inset }, shapeOpts)) }

    // the drawn surface, with an optional opening cut out of it for a popout's mouth (top-edge bars). cut (container
    // coordinates): { x1, x2, fillTop, edgeTop, ix1, ix2, lineTop }: no fill across [x1, x2] below fillTop, no lines
    // across [ix1, ix2] below lineTop (the double-bevel inner line) or across [x1, x2] below edgeTop (the edge line)
    property var cut: null
    function cutRegions(bands) {
        const P = 24, W = width, H = height
        if (!bands.length) return [{ x: -P, y: -P, w: W + 2 * P, h: H + 2 * P }]
        const out = [{ x: -P, y: -P, w: W + 2 * P, h: Math.max(0, bands[0].y + P) }]
        for (let i = 0; i < bands.length; i++) {
            const y0 = bands[i].y, y1 = i + 1 < bands.length ? bands[i + 1].y : H + P
            out.push({ x: -P, y: y0, w: Math.max(0, bands[i].x1 + P), h: Math.max(0, y1 - y0) })
            out.push({ x: bands[i].x2, y: y0, w: Math.max(0, W + P - bands[i].x2), h: Math.max(0, y1 - y0) })
        }
        return out
    }
    readonly property var noRegion: ({ x: 0, y: 0, w: 0, h: 0 })
    readonly property var fillRegions: cutRegions(cut ? [{ y: cut.fillTop, x1: cut.x1, x2: cut.x2 }] : [])
    readonly property var lineRegions: cutRegions(cut ? [{ y: cut.lineTop, x1: cut.ix1, x2: cut.ix2 }, { y: cut.edgeTop, x1: cut.x1, x2: cut.x2 }] : [])
    property alias fillGrad: grad
    property color gradTop: Theme.surface
    property color gradEnd: Theme.base
    property alias sheenGrad: sheen
    Repeater {
        model: root.fillRegions.length      // a count: an opening that moves updates the pieces, it does not rebuild them
        Item {
            required property int index
            readonly property var modelData: root.fillRegions[index] || root.noRegion
            x: modelData.x; y: modelData.y; width: modelData.w; height: modelData.h; clip: root.cut !== null
            ChassisShape { box: root; part: "fill"; x: -parent.x; y: -parent.y; width: root.width; height: root.height }
        }
    }
    Loader {
        x: root.leftDepth; y: root.topDepth; width: root.bodyWidth; height: root.bodyHeight
        // theme.glassOptics "bevel": the specular bevel alone, no backdrop sampling (Settings → Glass & blur)
        active: (root.glassRefract || root.liquid || root.optics === "refract") && root.hasSheen && root.optics !== "bevel"
            && root.bodyWidth > 0 && root.bodyHeight > 0 && root.effectiveScreen !== null
            && !root.cut && !root.cutout && !root.effSkew && !root.notches.length
            && root.GraphicsInfo.api !== GraphicsInfo.Software
        sourceComponent: GlassRefraction {
            target: root; screen: root.effectiveScreen; liquid: root.liquid
            windowOrigin: root.prismWindowOrigin; radius: root.effRadius; chamfer: root.effChamfer; strength: root.liquid ? 0.96 : root.refractStrength
            follow: Qt.point(root.x + (root.parent ? root.parent.x : 0), root.y + (root.parent ? root.parent.y : 0))
        }
    }
    Repeater {
        model: root.lineRegions.length
        Item {
            required property int index
            readonly property var modelData: root.lineRegions[index] || root.noRegion
            x: modelData.x; y: modelData.y; width: modelData.w; height: modelData.h; clip: root.cut !== null
            ChassisShape { box: root; part: "line"; x: -parent.x; y: -parent.y; width: root.width; height: root.height }
        }
    }

    LensRim { host: root }

    // Stepped: a lit line in the recess that faces the desktop, a hair clear of the body. It can show something (StepGauge)
    readonly property var step: edged && borderMode === "stepped" && effSkew === 0 ? G.stepSpec(bodyWidth, bodyHeight) : null
    property string stepShow: inh("stepShow", "line") || "line"
    readonly property bool stepPanel: Math.min(bodyWidth, bodyHeight) >= 100     // a panel or a window: the plain line, along its top
    readonly property string stepSide: step === null ? "" : step.vertical ? (edge === "right" ? "left" : "right") : barId && !stepPanel && edge !== "bottom" ? "bottom" : "top"
    Loader {
        active: root.step !== null && root.step.width >= 34
            && (root.cut === null || root.cut.x2 < (root.width - root.step.width) / 2 || root.cut.x1 > (root.width + root.step.width) / 2)   // an open panel's mouth too
            && ({ top: root.topDepth, bottom: root.bottomDepth, left: root.leftDepth, right: root.rightDepth })[root.stepSide] <= 0   // a notch takes the step's place
        readonly property real span: root.step ? Math.round(root.step.width - root.step.depth * 2 - 6) : 0
        readonly property real off: root.step && root.step.depth < 3 ? -1 : 0     // a 2px recess: the line rides 1px proud of it
        x: root.step === null ? 0 : !root.step.vertical ? Math.round((root.width - span) / 2) : root.stepSide === "right" ? root.leftDepth + root.bodyWidth - 2 - off : root.leftDepth + off
        y: root.step === null ? 0 : root.step.vertical ? Math.round(root.topDepth + (root.bodyHeight - span) / 2) : root.stepSide === "bottom" ? root.topDepth + root.bodyHeight - 2 - off : root.topDepth + off
        width: root.step && root.step.vertical ? 2 : span
        height: root.step && root.step.vertical ? span : 2
        sourceComponent: StepGauge { show: root.stepPanel ? "line" : root.stepShow; vertical: root.step !== null && root.step.vertical; screen: root.effectiveScreen; lineColor: root.lineColor }
    }

    LinearGradient {
        id: grad
        x1: 0; y1: root.topDepth; x2: 0; y2: root.topDepth + root.bodyHeight
        GradientStop { position: 0; color: Qt.rgba(root.gradTop.r, root.gradTop.g, root.gradTop.b, root.panelOpacity) }
        GradientStop { position: 1; color: Qt.rgba(root.gradEnd.r, root.gradEnd.g, root.gradEnd.b, root.panelOpacity) }
    }
    LinearGradient {
        id: sheen
        readonly property real shift: sheenHover.enabled && sheenHover.hovered ? (sheenHover.point.position.x - root.width / 2) * 0.55 : 0
        x1: sheen.shift; y1: root.topDepth; x2: sheen.shift + (root.spectral ? root.width : 0)
        y2: root.topDepth + (root.spectral || root.liquid ? root.bodyHeight : Math.min(root.bodyHeight, 60))
        GradientStop { position: 0; color: root.spectral ? root.wash(root.sheenA, root.shine) : Theme.glassSheenPeak }
        GradientStop { position: root.spectral ? 0.32 : root.liquid ? 0.22 : 0.08; color: root.spectral ? root.wash(root.sheenB, root.shine * 0.55) : Theme.glassSheenTop }
        GradientStop { position: root.spectral ? 0.72 : 0.48; color: root.spectral ? root.wash(root.sheenC, root.shine) : Theme.glassSheenMid }
        GradientStop { position: 1; color: root.spectral ? root.wash(root.sheenA, root.shine * 0.6) : root.liquid ? Theme.glassSheenTop : Theme.glassSheenEdge }
    }

    Loader { anchors.fill: parent; sourceComponent: root.surfaceUnder }
    Loader { sourceComponent: root.surfaceEffect }

    Item {
        id: bodyItem
        z: 1   // content above anything laid on the surface at z < 1 (the bar popout seam sits at 0.5)
        x: root.leftDepth; y: root.topDepth
        width: root.bodyWidth; height: root.bodyHeight
    }

    Repeater {
        model: root.prismRim && root.edged && root.width > 0 && root.bodyHeight > 0
            ? (root.cut !== null ? root.lineRegions.length : 1) : 0
        Item {
            required property int index
            readonly property var modelData: root.cut === null ? ({ x: 0, y: 0, w: root.width, h: root.height }) : root.lineRegions[index] || root.noRegion
            z: 2; x: modelData.x; y: modelData.y; width: modelData.w; height: modelData.h
            clip: root.cut !== null
            PrismRim {
                id: rim
                x: -parent.x; y: -parent.y; width: root.width; height: root.height
                windowOrigin: root.prismWindowOrigin
                path: root.pathFor(rim.rimWidth / 2)
            }
        }
    }

    Behavior on radius { NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
    Behavior on chamfer { NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
    Behavior on chamferAngle { NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
}
