import QtQuick

// FadeMask — alpha ramp for MultiEffect.maskSource: content fades out over the top `fadeTop` and the bottom `fadeBottom`
// fractions instead of ending at an edge (an opaque gradient overlay would not match the ink field behind it).
Item {
    id: m
    property real fadeTop: 0
    property real fadeBottom: 0.15
    visible: false
    layer.enabled: true
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, m.fadeTop > 0 ? 0 : 1) }
            GradientStop { position: Math.max(0.001, m.fadeTop); color: "white" }
            GradientStop { position: Math.min(0.999, 1 - m.fadeBottom); color: "white" }
            GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) }
        }
    }
}
