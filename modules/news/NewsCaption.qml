pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../../services/news/NewsWords.js" as Words

// NewsCaption — what the voice says, a few words at a time, each lit as it is spoken. One line, never cut inside a word.
Item {
    id: root
    property int size: Theme.sizeLg
    property bool here: true               // off: nothing moves
    readonly property int most: Math.max(8, Math.floor(width / Math.max(1, meter.advanceWidth / 10)))
    readonly property var parts: here && NewsVoice.now ? Words.groups(NewsVoice.now.words, most) : []
    readonly property int part: Words.groupAt(parts, NewsVoice.at + 0.08)
    property var shown: ({ t: 0, words: [], text: "" })      // the last ones stay while the next sentence is awaited, and while it closes
    onPartChanged: take()
    onPartsChanged: take()
    function take() { if (parts[part] && parts[part] !== shown) shown = parts[part] }
    implicitHeight: Math.ceil(meter.height)

    TextMetrics { id: meter; text: "0123456789"; font.family: Theme.fontMono; font.pixelSize: root.size; font.weight: Font.Medium }
    Text {
        anchors.centerIn: parent
        width: Math.min(implicitWidth, root.width); elide: Text.ElideRight
        visible: NewsVoice.waiting || root.shown.words.length === 0 && NewsVoice.on
        textFormat: Text.PlainText
        text: NewsVoice.waiting ? qsTr("Getting the voice ready…") : ""
        color: Theme.textSecondary
        font { family: Theme.fontMono; pixelSize: root.size }
    }
    Row {
        id: line
        anchors.horizontalCenter: parent.horizontalCenter
        visible: !NewsVoice.waiting
        readonly property real come: NewsVoice.still ? 1 : Words.smooth(0, 0.16, NewsVoice.at + 0.08 - root.shown.t)
        y: Math.round((root.height - height) / 2 + (1 - come) * 5)
        opacity: come
        spacing: meter.advanceWidth / 10
        Repeater {
            model: root.shown.words
            Text {
                required property var modelData
                textFormat: Text.PlainText
                text: modelData.w
                width: Math.min(implicitWidth, root.width); elide: Text.ElideRight
                color: Theme.text
                opacity: !NewsVoice.now ? 1 : NewsVoice.still ? (NewsVoice.at >= modelData.t ? 1 : 0.6) : 0.4 + 0.6 * Words.smooth(-0.06, 0.08, NewsVoice.at - modelData.t)
                font { family: Theme.fontMono; pixelSize: root.size; weight: Font.Medium; features: ({ calt: 0, liga: 0 }) }
            }
        }
    }
}
