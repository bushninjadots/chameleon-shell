import QtQuick
import QtQuick.Shapes
import qs.services
import "ReactorGeom.js" as G

// ReactorGlyph — one transport glyph (ReactorGeom.glyphs) on the 14x14 LineIcon grid; solid glyphs are filled.
Shape {
    id: glyph
    property string name: "play"
    property color color: Theme.text
    readonly property var def: G.glyphs[glyph.name] || G.glyphs.play
    implicitWidth: 14
    implicitHeight: 14
    preferredRendererType: Shape.CurveRenderer
    Accessible.ignored: true
    ShapePath {
        strokeColor: glyph.color
        strokeWidth: glyph.def.solid ? 0.6 : 1.25
        fillColor: glyph.def.solid ? glyph.color : "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        scale: Qt.size(glyph.width / 14, glyph.height / 14)
        PathSvg { path: glyph.def.d }
    }
}
