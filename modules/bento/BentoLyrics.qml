pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// BentoLyrics — lyrics under the media player (Bento MEDIA card and the player island's popup, both MediaCard): the sung line in full colour with two lines either side (synced), or the
// plain text when the track only has unsynced lyrics. Holds LyricsService while shown.
ColumnLayout {
    id: lv
    spacing: 3
    readonly property bool synced: LyricsService.synced.length > 0
    readonly property int at: LyricsService.index

    property bool _counted: false
    function _count(on) {
        if (on === lv._counted) return
        lv._counted = on
        LyricsService.users = Math.max(0, LyricsService.users + (on ? 1 : -1))
    }
    onVisibleChanged: lv._count(lv.visible)
    Component.onCompleted: lv._count(lv.visible)
    Component.onDestruction: lv._count(false)

    Rectangle { implicitHeight: 1; color: Theme.hairline; Layout.fillWidth: true; Layout.bottomMargin: 3 }

    Repeater {
        model: lv.synced ? [-2, -1, 0, 1, 2] : []
        BentoLabel {
            required property int modelData
            readonly property int line: lv.at + modelData
            readonly property bool now: modelData === 0
            text: line >= 0 && line < LyricsService.synced.length ? (LyricsService.synced[line].text || "♪") : (now && lv.at < 0 ? "♪" : " ")
            font.pixelSize: now ? Theme.sizeLg : Theme.sizeRead
            font.weight: now ? Font.Bold : Font.Medium
            color: now ? Theme.text : Theme.textSecondary
            opacity: Math.abs(modelData) === 2 ? 0.55 : 1
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            maximumLineCount: 2
            Layout.fillWidth: true
            Accessible.ignored: !now
        }
    }
    Flickable {
        visible: !lv.synced && LyricsService.plain.length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(150, plainText.implicitHeight)
        contentHeight: plainText.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        BentoLabel {
            id: plainText
            width: parent.width
            text: LyricsService.plain.join("\n")
            font.pixelSize: Theme.sizeRead
            font.weight: Font.Medium
            color: Theme.textSecondary
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            horizontalAlignment: Text.AlignHCenter
        }
    }
    BentoLabel {
        visible: !lv.synced && LyricsService.plain.length === 0
        text: LyricsService.loading ? qsTr("Looking for lyrics…") : MprisService.hasPlayer ? qsTr("No lyrics for this track") : qsTr("Nothing playing")
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeRead
        horizontalAlignment: Text.AlignHCenter
        Layout.fillWidth: true
    }
}
