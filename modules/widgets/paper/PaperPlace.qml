import QtQuick
import qs.modules.news

// PaperPlace — the picture of a story that has none: a planet, a landscape or a city, its own for every story (PageRules.place).
// news-place.frag draws it for the dots of news-press.frag; without a graphics card one of six stills in places/ stands there.
Item {
    id: root
    property var place: ({ kind: 0, seed: 0 })
    property bool dots: true               // it goes through news-press.frag
    Loader {
        anchors.fill: parent
        sourceComponent: root.dots ? drawn : still
    }
    Component {
        id: drawn
        NewsGlow {
            mood: Qt.vector4d(0, 0, 1, 0)                       // it stands still: the voice moves the dots, not the place
            more: Qt.vector4d(root.place.kind, root.place.seed, 0, 0)
            bandsA: Qt.vector4d(0, 0, 0, 0); bandsB: bandsA
            visible: width > 0 && height > 0
            fragmentShader: Qt.resolvedUrl("../../../components/shaders/news-place.frag.qsb")
        }
    }
    Component {
        id: still
        Image {
            source: Qt.resolvedUrl("places/" + root.place.kind + ".png")
            fillMode: Image.PreserveAspectCrop
            mirror: root.place.seed % 2 === 1
            Accessible.ignored: true
        }
    }
}
