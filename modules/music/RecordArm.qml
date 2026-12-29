import QtQuick
import QtQuick.Shapes

// RecordArm — the arm of LookRecord, in the design's units round the middle of the record: a tube from the pivot to the
// needle, with its shadow. `at`: where the needle is (InkMath.arm).
Item {
    id: arm
    required property var at
    property color tip: "white"
    function grey(v) { return Qt.rgba(v, v, v * 1.02, 1) }

    Item {
        x: arm.at.x + 10; y: arm.at.y + 20
        rotation: arm.at.angle
        opacity: 0.55
        Rectangle { y: -6; width: 700; height: 12; color: "black"; antialiasing: true }
        Rectangle { x: -14; y: -13; width: 86; height: 28; color: "black"; antialiasing: true }
    }
    Item {
        x: arm.at.x; y: arm.at.y
        rotation: arm.at.angle
        Rectangle {
            x: 60; y: -4.5; width: 640; height: 9
            antialiasing: true
            gradient: Gradient { GradientStop { position: 0; color: arm.grey(0.60) } GradientStop { position: 0.3; color: arm.grey(0.23) } GradientStop { position: 1; color: arm.grey(0.05) } }
        }
        Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath { fillColor: arm.grey(0.09); strokeColor: arm.grey(0.34); strokeWidth: 1; PathSvg { path: "M-14-12H60l16 7V5L60 12H-14Z" } }
            ShapePath { fillColor: "transparent"; strokeColor: arm.grey(0.73); strokeWidth: 1; PathSvg { path: "M-14-12H60" } }
        }
        Rectangle { x: -3.5; y: -3.5; width: 7; height: 7; radius: width / 2; color: arm.tip; antialiasing: true }
    }
    Repeater {
        model: [[116, 0.05, 0.23], [80, 0.09, 0.36], [18, 0.17, 0.55]]
        Rectangle {
            required property var modelData
            x: 820 - width / 2; y: -494 - height / 2
            width: modelData[0]; height: width; radius: width / 2
            color: arm.grey(modelData[1]); border.width: 1; border.color: arm.grey(modelData[2])
            antialiasing: true
        }
    }
}
