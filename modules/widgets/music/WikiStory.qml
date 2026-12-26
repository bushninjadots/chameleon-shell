pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../games"

// WikiStory — the article of the Artist wiki widget, to scroll through: its sections in the order Wikipedia has them.
Flickable {
    id: view
    required property var host                   // WikiWidget
    readonly property int px: Math.round(host.plan.meta * 1.08)
    contentWidth: width; contentHeight: column.height + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: !host.still
    Connections { target: view.host; function onArtistChanged() { view.contentY = 0 } }
    Column {
        id: column
        width: Math.min(view.width - 12, view.px * 0.62 * 72)        // about 72 letters wide
        spacing: Math.round(view.px * 0.9)
        Repeater {
            model: view.host.story
            Column {
                id: part
                required property var modelData
                width: column.width
                spacing: 4
                GamesLabel { visible: text !== ""; host: view.host; width: parent.width; text: part.modelData[0]; font { pixelSize: Math.round(view.px * 1.08); weight: Font.Bold } Accessible.role: Accessible.Heading; Accessible.name: text }
                GamesLabel { host: view.host; width: parent.width; elide: Text.ElideNone; lineHeight: 1.22; text: part.modelData[1]; font.pixelSize: view.px; Accessible.role: Accessible.Paragraph; Accessible.name: text }
            }
        }
    }
    WikiThumb { view: view }
}
