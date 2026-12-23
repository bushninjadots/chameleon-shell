import QtQuick
import QtQuick.Shapes
import qs.services

// InkwellNoCover — what the well shows for a song without a cover: ink in the theme's own colours with a note in it.
Rectangle {
    id: art
    property bool note: true                    // off while nothing plays: plain ink
    width: 512; height: 512
    gradient: Gradient {
        GradientStop { position: 0.0; color: Qt.tint(Theme.surface, Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.62)) }
        GradientStop { position: 1.0; color: Qt.tint(Theme.base, Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.26)) }
    }
    Shape {
        visible: art.note
        anchors.centerIn: parent
        width: 14; height: 14
        scale: 19
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: Theme.text
            PathSvg { path: "M 4.6 2.6 L 11.6 1.2 L 11.6 9.9 C 11.6 11.2 10.6 12 9.5 12 C 8.5 12 7.8 11.4 7.8 10.5 C 7.8 9.5 8.8 8.8 9.9 8.8 L 10.3 8.85 L 10.3 4.1 L 5.9 5 L 5.9 11 C 5.9 12.3 4.9 13.1 3.8 13.1 C 2.8 13.1 2.1 12.5 2.1 11.6 C 2.1 10.6 3.1 9.9 4.2 9.9 L 4.6 9.95 Z" }
        }
    }
}
