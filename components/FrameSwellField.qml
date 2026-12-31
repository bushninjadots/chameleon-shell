pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "FrameMusicMath.js" as FM

// FrameSwellField — the uniforms of shaders/frame-music-swell.frag, read from a FrameMusicSwell. Nothing is decided here.
// What moves with every picture (the bands, their peaks, the loudness, the phase) is taken in one go when the swell has stepped; the rest is bound.
ShaderEffect {
    id: fx
    required property var swell
    readonly property var _bays: FM.bayUniforms(swell.topBays, 6).concat(FM.bayUniforms(swell.bottomBays, 6), FM.bayUniforms(swell.leftBays, 2), FM.bayUniforms(swell.rightBays, 2))
    readonly property var _panels: FM.panelUniforms(swell.panels, 8)
    // Geometry.filleted gives a corner at most half the straight run beside it
    function room(bays) { return (bays || []).reduce((r, b) => Math.min(r, b.wall === "left" ? r : Math.max(0, b.x0 / 2), b.wall === "right" ? r : Math.max(0, (swell.opening[2] - swell.opening[0] - b.x1) / 2)), swell.cornerRadius) }
    function v4(a) { return Qt.vector4d(a[0], a[1], a[2], a[3]) }
    function rgba(c) { return Qt.vector4d(c.r, c.g, c.b, c.a) }
    function take(b, p) {      // a column of the shader's matrix is a column here: bands 0-3, 4-7, 8-11, then the single numbers
        sound = Qt.matrix4x4(b[0], b[4], b[8], swell.energy, b[1], b[5], b[9], swell.pulse, b[2], b[6], b[10], swell.onset, b[3], b[7], b[11], swell.presence)
        fading = Qt.matrix4x4(p[0], p[4], p[8], swell.phase, p[1], p[5], p[9], 0, p[2], p[6], p[10], 0, p[3], p[7], p[11], 0)
    }
    function has(name) { return (swell.edges || []).indexOf(name) >= 0 ? 1 : 0 }

    readonly property var own: swell.fx
    function local(a) { return a ? Qt.vector4d(a[0] - swell.opening[0], a[1] - swell.opening[1], a[2], a[3]) : Qt.vector4d(0, 0, 0, 0) }
    function bolt(i) { const a = own.bolts[i], o = swell.opening; return a ? Qt.vector4d(a[0] - o[0], a[1] - o[1], a[2] - o[0], a[3] - o[1]) : Qt.vector4d(0, 0, 0, 0) }
    function boltPower(k) { return Qt.vector4d(own.bolts[0]?.[k] ?? 0, own.bolts[1]?.[k] ?? 0, own.bolts[2]?.[k] ?? 0, 0) }

    blending: true
    mesh: GridMesh { resolution: Qt.size(4, 1) }          // bent into a ring: the empty middle of the screen is not drawn
    vertexShader: Qt.resolvedUrl("shaders/frame-music-swell.vert.qsb")
    fragmentShader: Qt.resolvedUrl("shaders/frame-music-swell.frag.qsb")

    property vector2d resolution: Qt.vector2d(width, height)
    property vector4d opening: v4(swell.opening)
    property vector4d edges: Qt.vector4d(has("top"), has("right"), has("bottom"), has("left"))
    property vector4d geometry: Qt.vector4d(swell.depth, swell.span, swell.position, swell.taper)
    property vector4d corner: Qt.vector4d(swell.holdTopReach, swell.cornerChamfer, swell.cornerBlend, swell.join !== "separate" ? 1 : 0)
    property vector4d material: Qt.vector4d(swell.thickness, swell.detail, swell.glow, FM.indexOf(FM.MATERIALS, swell.material, 0))
    property vector4d appearance: Qt.vector4d(swell.bodyOpacity, swell.crestStrength, swell.glowSpread, swell.audioRange)
    property vector4d response: Qt.vector4d(swell.bassDrive, swell.trebleDrive, swell.transientStrength, swell.beatGlow)
    property vector4d effects: Qt.vector4d(FM.indexOf(FM.EFFECTS, swell.effect, 0), swell.effectStrength,
                                           FM.indexOf(FM.COLOR_MODES, swell.colorMode, 0), FM.indexOf(FM.SHAPES, swell.shape, 0))
    property vector4d motion: Qt.vector4d(swell.idleMotion, swell.colorSpeed, swell.flow === "counterclockwise" ? -1 : 1, 0)
    property matrix4x4 sound: Qt.matrix4x4(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
    property matrix4x4 fading: sound
    property vector4d line: Qt.vector4d(swell.lineWidth, swell.keyline.width, swell.keyline.alpha, swell.lineGlow ? 0.18 : 0)
    property vector4d frame: Qt.vector4d(own.tint, swell.strength, swell.mouth, swell.holdBottomReach)
    property vector4d hold: Qt.vector4d(swell.holdTop[0], swell.holdTop[1], swell.holdBottom[0], swell.holdBottom[1])
    property vector4d holdAmount: Qt.vector4d(swell.holdTopAmount, swell.holdBottomAmount, room(swell.topBays), room(swell.bottomBays))
    property vector4d cover: Qt.vector4d(swell.holdTopFrom, swell.holdBottomFrom, swell.barBeside, swell.lineDepth)
    property vector4d barTop: v4(FM.bayUniforms(swell.barTop ? [swell.barTop] : [], 1)[0])
    property vector4d barBottom: v4(FM.bayUniforms(swell.barBottom ? [swell.barBottom] : [], 1)[0])
    property vector4d fillet: Qt.vector4d(FM.filletOf(swell.topBays), FM.filletOf(swell.bottomBays), FM.filletOf(swell.leftBays), FM.filletOf(swell.rightBays))
    property vector4d lineColor: rgba(swell.lineColor)
    property vector4d inkColor: rgba(Theme.base)
    property vector4d plateColor: rgba(swell.plateTop)
    property vector4d plateColorEnd: rgba(swell.plateBottom)
    property vector4d top0: v4(_bays[0])
    property vector4d top1: v4(_bays[1])
    property vector4d top2: v4(_bays[2])
    property vector4d top3: v4(_bays[3])
    property vector4d top4: v4(_bays[4])
    property vector4d top5: v4(_bays[5])
    property vector4d bottom0: v4(_bays[6])
    property vector4d bottom1: v4(_bays[7])
    property vector4d bottom2: v4(_bays[8])
    property vector4d bottom3: v4(_bays[9])
    property vector4d bottom4: v4(_bays[10])
    property vector4d bottom5: v4(_bays[11])
    property vector4d left0: v4(_bays[12])
    property vector4d left1: v4(_bays[13])
    property vector4d right0: v4(_bays[14])
    property vector4d right1: v4(_bays[15])
    property vector4d primaryColor: rgba(own.inks ? own.inks[0] : Theme.prismPrimary)
    property vector4d secondaryColor: rgba(own.inks ? own.inks[1] : Theme.prismSecondary)
    property vector4d tertiaryColor: rgba(own.inks ? own.inks[2] : Theme.prismTertiary)
    property vector4d drop0: local(own.spots[0])
    property vector4d drop1: local(own.spots[1])
    property vector4d drop2: local(own.spots[2])
    property vector4d drop3: local(own.spots[3])
    property vector4d drop4: local(own.spots[4])
    property vector4d drop5: local(own.spots[5])
    property vector4d pull0: local(own.pulls[0])
    property vector4d pull1: local(own.pulls[1])
    property vector4d bolt0: bolt(0)
    property vector4d bolt1: bolt(1)
    property vector4d bolt2: bolt(2)
    property vector4d boltGlow: boltPower(4)
    property vector4d boltSeed: boltPower(5)
    property vector4d spark: own.spark
    property vector4d crest: Qt.vector4d(own.crest[0], own.crest[1], own.crest[2], own.crest[3])
    property vector4d drain: Qt.vector4d(own.shownLife, own.shownLife < 1 ? 1 : 0, own.clock, swell.panelRound)
    // sharp points on the lower edge: three and three places from the opening's corner with their reach, and their heights
    function tip(list, i, last) { const p = swell.points; return p ? Qt.vector4d(p[list][i], p[list][i + 1], p[list][i + 2], last) : Qt.vector4d(0, 0, 0, last) }
    property vector4d pointA: tip("xs", 0, swell.points ? swell.points.reach : 1)
    property vector4d pointB: tip("xs", 3, 0)
    property vector4d riseA: tip("rises", 0, 0)
    property vector4d riseB: tip("rises", 3, 0)
    property vector4d alertColor: rgba(Theme.warning)
    property vector4d panel0: v4(_panels[0])
    property vector4d panel1: v4(_panels[1])
    property vector4d panel2: v4(_panels[2])
    property vector4d panel3: v4(_panels[3])
    property vector4d panel4: v4(_panels[4])
    property vector4d panel5: v4(_panels[5])
    property vector4d panel6: v4(_panels[6])
    property vector4d panel7: v4(_panels[7])
}
