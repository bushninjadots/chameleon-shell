import QtQuick
import QtQuick.Shapes
import qs.services
import "Inkwell.js" as I

// InkwellSign — the mask of a sign the ink makes: a drawing by name ("#heart", "#pause"…), or any other text as it is
// ("1:42", "64%"). Only its alpha is read (shaders/inkwell-grains.vert).
Item {
    id: sign
    property string name: ""
    readonly property var drawing: I.signs[sign.name] || null
    Text {
        anchors.centerIn: parent
        visible: !sign.drawing && sign.name !== ""
        width: parent.width * 0.78
        height: parent.height * 0.5
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        text: sign.drawing ? "" : sign.name
        color: Theme.text
        font.family: Theme.fontMono
        font.weight: Font.Bold
        fontSizeMode: Text.Fit
        minimumPixelSize: Theme.sizeXl
        font.pixelSize: Theme.sizeXl * 7
    }
    Shape {
        anchors.centerIn: parent
        width: 24; height: 24
        visible: !!sign.drawing
        scale: sign.width / 24 * (sign.drawing ? sign.drawing.k : 1)
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: sign.drawing && sign.drawing.w ? sign.drawing.w : 0
            strokeColor: strokeWidth > 0 ? Theme.text : "transparent"
            fillColor: sign.drawing && !sign.drawing.w ? Theme.text : "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: sign.drawing ? sign.drawing.d : "" }
        }
    }
}
