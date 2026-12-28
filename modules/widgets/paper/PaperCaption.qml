pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../games"
import "../../../services/news/NewsWords.js" as Words

// PaperCaption — the words under the picture of the Front page widget: the first lines of the story, or, while it is read,
// what the voice says, each word lit as it is spoken.
Item {
    id: root
    required property var host
    property string text: ""
    property bool saying: false
    property int line: 16
    readonly property int lines: Math.max(1, Math.floor(height / line))
    readonly property int most: Math.max(12, Math.floor(width * Math.min(2, lines) / Math.max(1, meter.advanceWidth / 10) * 0.86))
    readonly property var parts: saying && NewsVoice.now ? Words.groups(NewsVoice.now.words, most) : []
    readonly property int part: Words.groupAt(parts, NewsVoice.at + 0.08)
    property var shown: []
    onPartChanged: take()
    onPartsChanged: take()
    onSayingChanged: if (!saying) shown = []
    function take() { if (parts[part]) shown = parts[part].words }
    clip: true

    TextMetrics { id: meter; text: "etaoin shr"; font.family: Theme.font; font.pixelSize: root.host.type.meta; font.weight: Font.Medium }
    TextMetrics { id: gap; text: "n n"; font: meter.font }
    TextMetrics { id: tight; text: "nn"; font: meter.font }
    GamesLabel {
        host: root.host
        visible: root.shown.length === 0
        width: parent.width; height: parent.height
        maximumLineCount: root.lines
        lineHeightMode: Text.FixedHeight; lineHeight: root.line
        text: root.saying && NewsVoice.waiting ? qsTr("Getting the voice ready…") : root.text
        opacity: 0.86
        font.pixelSize: root.host.type.meta
        Accessible.role: Accessible.StaticText
        Accessible.name: text
    }
    Flow {
        width: parent.width
        visible: root.shown.length > 0
        Repeater {
            model: root.shown
            GamesLabel {
                required property var modelData
                host: root.host
                wrapMode: Text.NoWrap
                height: root.line
                width: Math.min(implicitWidth + gap.advanceWidth - tight.advanceWidth, root.width)
                text: modelData.w
                opacity: NewsVoice.at >= modelData.t - 0.06 ? 1 : 0.5
                font.pixelSize: root.host.type.meta
                Accessible.ignored: true
            }
        }
    }
}
