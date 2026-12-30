import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components

// FramePicture — the screen frame as ScreenBezelLayer draws it: the same outline, fill and line, from the same parts. A line thinner
// than one dot of this small screen is drawn one dot thick, so a thin border can be seen here too.
Item {
    id: root
    property string output: ""
    property real px: 1                                      // one dot of the screen, in this picture's pixels
    readonly property bool shown: ShellState.bezelWidth > 0
    readonly property var finish: Object.assign({}, paint.finish, { borderWidth: Math.max(paint.finish.borderWidth, paint.finish.borderWidth * px) })
    readonly property bool gradient: finish.fill === "gradient" && !paint.joined
    visible: shown
    BezelContour { id: contour; width: root.width; height: root.height; outputName: root.output }
    BezelPaint { id: paint; contour: contour }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillRule: ShapePath.OddEvenFill
            fillColor: root.gradient ? "transparent" : paint.plateColor
            fillGradient: root.gradient ? grad : null
            strokeColor: "transparent"
            PathSvg { path: root.shown && root.width > 0 ? "M 0 0 L " + root.width + " 0 L " + root.width + " " + root.height + " L 0 " + root.height + " Z " + contour.cut(0) : "" }
        }
    }
    BezelRim { anchors.fill: parent; finish: root.finish; rimColor: paint.rimColor; keyline: ({ width: paint.keyline.width * root.px, alpha: paint.keyline.alpha }); svg: root.shown && !paint.joined && root.finish.border !== "none" ? contour.cut(root.finish.borderWidth / 2) : "" }
    LinearGradient {
        id: grad
        x1: 0; y1: 0; x2: 0; y2: root.height
        GradientStop { position: 0; color: paint.plateTop }
        GradientStop { position: 1; color: paint.plateBottom }
    }
}
