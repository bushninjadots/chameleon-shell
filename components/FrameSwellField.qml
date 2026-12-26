pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "FrameMusicMath.js" as FM

// FrameSwellField — the uniforms of shaders/frame-music-swell.frag, read from a FrameMusicSwell. Nothing is decided here.
ShaderEffect {
    id: fx
    required property var swell
    readonly property var _bays: FM.bayUniforms(swell.topBays, 6).concat(FM.bayUniforms(swell.bottomBays, 6), FM.bayUniforms(swell.leftBays, 2), FM.bayUniforms(swell.rightBays, 2))
    // Geometry.filleted gives a corner at most half the straight run beside it
    function room(bays) { return (bays || []).reduce((r, b) => Math.min(r, Math.max(0, b.x0 / 2), Math.max(0, (swell.opening[2] - swell.opening[0] - b.x1) / 2)), swell.cornerRadius) }
    function v4(a) { return Qt.vector4d(a[0], a[1], a[2], a[3]) }
    function rgba(c) { return Qt.vector4d(c.r, c.g, c.b, c.a) }
    function slot(src, base) { return Qt.vector4d(src[base] || 0, src[base + 1] || 0, src[base + 2] || 0, src[base + 3] || 0) }
    function has(name) { return (swell.edges || []).indexOf(name) >= 0 ? 1 : 0 }

    blending: true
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
    property vector4d motion: Qt.vector4d(swell.phase, swell.idleMotion, swell.colorSpeed, swell.flow === "counterclockwise" ? -1 : 1)
    property vector4d activity: Qt.vector4d(swell.energy, swell.pulse, swell.onset, swell.presence)
    property vector4d line: Qt.vector4d(swell.lineWidth, swell.keyline.width, swell.keyline.alpha, swell.lineGlow ? 0.18 : 0)
    property vector4d frame: Qt.vector4d(swell.framed ? 1 : 0, swell.strength, swell.mouth, swell.holdBottomReach)
    property vector4d hold: Qt.vector4d(swell.holdTop[0], swell.holdTop[1], swell.holdBottom[0], swell.holdBottom[1])
    property vector4d holdAmount: Qt.vector4d(swell.holdTopAmount, swell.holdBottomAmount, room(swell.topBays), room(swell.bottomBays))
    property vector4d cover: Qt.vector4d(swell.holdTopFrom, swell.holdBottomFrom, swell.barBeside, 0)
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
    property vector4d bandsA: slot(swell.bands, 0)
    property vector4d bandsB: slot(swell.bands, 4)
    property vector4d bandsC: slot(swell.bands, 8)
    property vector4d peaksA: slot(swell.peaks, 0)
    property vector4d peaksB: slot(swell.peaks, 4)
    property vector4d peaksC: slot(swell.peaks, 8)
    property vector4d primaryColor: rgba(Theme.prismPrimary)
    property vector4d secondaryColor: rgba(Theme.prismSecondary)
    property vector4d tertiaryColor: rgba(Theme.prismTertiary)
}
