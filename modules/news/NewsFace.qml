import QtQuick
import qs.services

// NewsFace — what stands in the news pop-up where a bar opens for it: the words that are said, in the look that was chosen
// (NewsVoice.look), or the story once it was tapped. The notch (bar/NotchNews), the panel under a bar without one
// (island/ActivityPillBody) and the pill bars (bar/DynamicPillHost) hold it. Eclipse and Quiet pill are drawn by NewsBarMount.
Item {
    id: root
    property bool here: true               // it is seen: listen and move
    property bool upturned: false            // of a bottom bar: the light is at the top
    property bool floor: false             // its edge is the edge of the bar's glass, and NewsEdge shakes that one
    property real maxW: 400
    property bool card: false              // kept by the host while it closes
    property string look: "edge"
    readonly property bool split: !card && look === "split"
    readonly property real foot: split ? 22 : !card && look === "edge" && !floor && !NewsVoice.plain ? 15 : 0
    readonly property real wide: Math.round((card ? 330 : look === "words" ? 250 : 270) * Math.max(1, Theme.textScale))
    implicitWidth: Math.min(maxW, wide)
    implicitHeight: card ? Math.ceil(story.implicitHeight) + 16 : line + foot
    readonly property real line: look === "words" ? Math.ceil(Theme.sizeXl * 1.5) + 12 : Math.ceil(Theme.sizeLg * 1.5) + (split ? 6 : 14)

    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Spoken news") + (NewsVoice.title ? ", " + NewsVoice.title : "")
    Accessible.onPressAction: NewsVoice.card = !NewsVoice.card
    HoverHandler { id: over; blocking: false }
    TapHandler { onTapped: NewsVoice.card = !NewsVoice.card }
    TapHandler { acceptedButtons: Qt.RightButton; onTapped: NewsService.stop() }
    NewsHold { want: root.here && over.hovered }

    Item {
        id: words
        visible: opacity > 0
        opacity: root.card ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(140) } }
        width: parent.width; height: root.line
        y: root.upturned ? root.foot : 0
        Text {
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width); elide: Text.ElideRight
            visible: root.look === "split"
            textFormat: Text.PlainText
            text: NewsVoice.waiting ? qsTr("Getting the voice ready…") : NewsVoice.title || NewsVoice.source
            color: NewsVoice.waiting ? Theme.textSecondary : Theme.text
            font { family: Theme.font; pixelSize: Theme.sizeLg; weight: Font.Medium }
        }
        Loader {
            anchors.fill: parent
            active: root.look !== "split"
            sourceComponent: root.look === "words" ? ink : caption
        }
        Component { id: caption; NewsCaption { here: root.here && !root.card } }
        Component { id: ink; NewsInk { here: root.here && !root.card; upturned: root.upturned } }
    }
    Loader {
        active: root.foot > 0
        width: parent.width; height: root.foot
        y: root.upturned ? 0 : root.height - height
        sourceComponent: root.split ? crack : thread
    }
    Component {
        id: crack
        NewsGlow {
            upturned: root.upturned
            more: Qt.vector4d(width / 2 - 4, 0, 0, 0)
            fragmentShader: Qt.resolvedUrl("../../components/shaders/news-split.frag.qsb")
        }
    }
    Component { id: thread; NewsEdge { upturned: root.upturned; edge: 2; high: 4.6; to: width / 2 } }
    NewsStory {
        id: story
        visible: opacity > 0
        opacity: root.card ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(180) } }
        x: 8; y: 8; width: parent.width - 16
    }
}
