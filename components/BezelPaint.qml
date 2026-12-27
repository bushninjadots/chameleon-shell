import QtQuick
import qs.services
import "Geometry.js" as G

// BezelPaint — the screen frame's fill and line, resolved once for the two that draw them: ScreenBezelLayer (at rest)
// and FrameMusicSwell (while the frame moves with music). FR-01: a fused bar's finish, unless the bezel block sets its own.
QtObject {
    id: paint
    required property BezelContour contour
    readonly property bool joined: !contour.bare && WindowMatch.joined(contour.outputName)     // it goes on where the window ends: its colour, nothing see-through
    readonly property bool plain: joined || contour.bare
    readonly property var finish: !ShellState.bezelMerged && (contour.topTabs.length > 0 || contour.bottomTabs.length > 0)
        ? ShellState.resolveBezelFinish(true) : ShellState.bezelFinish
    readonly property color accentInk: Theme.namedColor(finish.accent, Theme.decor)
    readonly property color rimColor: finish.border === "none" ? "transparent"
        : finish.borderColor ? Theme.namedColor(finish.borderColor, Theme.rimLine)
        : (finish.border === "accent" || finish.border === "glow") ? accentInk : Theme.rimLine
    readonly property var keyline: G.keyline(finish.border, finish.borderWidth, false)
    // how deep the line lies in the plate, whole px. While FrameMusicSwell draws the line, ScreenBezelLayer leaves this strip of the
    // plate to it as well: either window may be the upper one, and the plate would cover the line
    readonly property real lineDepth: finish.border === "none" ? 0 : Math.ceil(finish.borderWidth + (finish.border === "glow" ? 3 : 0) + Math.max(0, (keyline.width - finish.borderWidth) / 2))
    readonly property color fillInk: Theme.namedColor(finish.fillColor, Theme.base)
    readonly property color plateColor: plain ? Theme.base : finish.fill === "none" ? "transparent"
        : finish.fill === "tinted" ? Qt.rgba(fillInk.r * 0.86 + accentInk.r * 0.14, fillInk.g * 0.86 + accentInk.g * 0.14, fillInk.b * 0.86 + accentInk.b * 0.14, finish.opacity)
        : Qt.rgba(fillInk.r, fillInk.g, fillInk.b, Theme.fill(finish.fill, finish.opacity).a)
    // the two ends of the plate, top and bottom of the screen: the same colour unless the fill is a gradient
    readonly property color plateTop: !plain && finish.fill === "gradient" ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, finish.opacity) : plateColor
    readonly property color plateBottom: !plain && finish.fill === "gradient" ? Qt.rgba(fillInk.r, fillInk.g, fillInk.b, finish.opacity) : plateColor
}
