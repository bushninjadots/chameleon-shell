pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "../games"
import "../../../services/news/PageRules.js" as Rules

// PaperStory — one headline of the Front page widget. The first is the lead, set big; when it changes its place it glides
// there from where it stood. A click has it read, and stops it again.
PanelAction {
    id: story
    required property var host             // PaperWidget
    required property var modelData
    readonly property int place: host.order.indexOf(modelData.id)
    readonly property bool lead: place === 0
    readonly property var spot: lead ? host.plan.lead : host.plan.rows[place - 1] || null
    readonly property bool speaking: NewsPage.speaking === modelData.id
    readonly property bool unheard: !NewsPage.heard[modelData.id] && host.missed.includes(modelData.id)
    readonly property int size: lead ? host.type.big : host.type.small
    readonly property int line: host.plan.line

    visible: spot !== null && spot.h > 0
    enabled: visible && !host.still
    x: spot ? spot.x : 0; y: spot ? spot.y : 0
    width: spot ? spot.w : 0; height: spot ? spot.h : 0
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    label: (speaking ? qsTr("Stop reading: %1") : NewsService.voices ? qsTr("Read out: %1") : qsTr("Open: %1")).arg(words.text)
    onActivated: host.pick(modelData)

    // the way from the old place
    property var stood: null
    property real off: 0                   // 1: still at the old place
    readonly property var now: spot ? { x: spot.x, y: spot.y, size: size } : null
    onNowChanged: {
        const was = stood; stood = now
        if (!was || !now || !host.motionOn || !host.ready || Math.abs(was.y - now.y) + Math.abs(was.x - now.x) < 12) return
        from = was; glide.restart()
    }
    property var from: ({ x: 0, y: 0, size: 1 })
    z: lead ? 1 : 0
    NumberAnimation { id: glide; target: story; property: "off"; from: 1; to: 0; duration: Theme.animMs(560); easing.type: Easing.InOutCubic; onStopped: story.off = 0 }
    transform: [
        Scale { xScale: 1 + ((story.from.size || 1) / Math.max(1, story.size) - 1) * story.off; yScale: xScale },
        Rotation { angle: (story.lead ? -2.2 : 1) * Math.sin(story.off * Math.PI) },
        Translate {
            x: (story.from.x - story.x) * story.off + (story.lead ? 5 : 0) * Math.sin(story.off * Math.PI)
            y: (story.from.y - story.y) * story.off - 6 * Math.sin(story.off * Math.PI)
        }
    ]
    opacity: lead ? 1 : 1 - off

    Rectangle { visible: !story.lead; width: parent.width; height: 1; color: story.host.words; opacity: 0.28 }
    GamesLabel {
        id: words
        host: story.host; strong: true
        y: story.lead ? 0 : 7
        width: parent.width
        height: story.lead ? Math.min(story.host.leadHeight, parent.height) : parent.height - 15 - story.line
        maximumLineCount: story.lead ? story.host.type.lines : Math.max(1, Math.floor((height + 2) / (story.size * 1.18)))
        text: Rules.headline(story.modelData)
        lineHeight: story.lead ? 0.98 : 1
        font { pixelSize: story.size; letterSpacing: -story.size * (story.lead ? 0.025 : 0.01); underline: story.containsMouse && !story.speaking }
        Accessible.ignored: true
    }
    Item {
        visible: story.host.style !== "strip" || !story.lead
        opacity: 1 - story.off
        y: story.lead ? words.height + 3 : parent.height - story.line - 8
        width: parent.width; height: story.line
        Rectangle {
            id: dot
            visible: story.unheard || story.speaking
            anchors.verticalCenter: parent.verticalCenter
            width: 6; height: 6; radius: width / 2
            color: story.host.accent
        }
        GamesLabel {
            host: story.host
            anchors.verticalCenter: parent.verticalCenter
            x: dot.visible ? 11 : 0
            width: parent.width - x - (open.visible ? open.width + 8 : 0)
            maximumLineCount: 1
            text: [Rules.ago(story.modelData.at, story.host.clock), story.modelData.source || qsTr("Your shell")].filter(t => t).join(" · ")
            opacity: 0.78
            font.pixelSize: story.host.type.meta
            Accessible.ignored: true
        }
    }
    PanelAction {
        id: open
        visible: story.lead && story.host.style !== "strip" && Boolean(story.modelData.url)
        anchors { right: parent.right; verticalCenter: parent.top; verticalCenterOffset: words.height + 3 + story.line / 2 }
        width: said.implicitWidth + 4; height: 24
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        label: qsTr("Open the story in the browser")
        onActivated: AppCatalog.open(story.modelData.url)
        GamesLabel { id: said; host: story.host; anchors { right: parent.right; verticalCenter: parent.verticalCenter } wrapMode: Text.NoWrap; text: qsTr("Open"); color: story.host.accent; font { pixelSize: story.host.type.meta; weight: Font.Bold; underline: open.containsMouse } }
    }
}
