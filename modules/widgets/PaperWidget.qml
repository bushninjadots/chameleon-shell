pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.services
import qs.components
import "games"
import "paper"
import "../../services/news/PageRules.js" as Rules
import "../../services/widgets/PaperLayout.js" as PL

// PaperWidget — Front page: a small newspaper of your own sources (NewsPage). The picture is printed in dots and changes from
// story to story; a story without one gets a place. A click on a headline moves it to the top and has it read. Three layouts:
// page, column (narrow) and strip. It turns to the next story by itself unless the widget says otherwise.
Item {
    id: root
    property QtObject widgetInk: Theme
    property QtObject widgetVisual: null
    property var widgetData: ({})
    property var framePointer: null
    property color accentPrimary: Theme.prismPrimary
    property bool isFrameless: false
    property string edge: ""               // it hangs in the screen frame

    readonly property string style: ["page", "column", "strip"].includes(widgetData?.style) ? widgetData.style : "page"
    readonly property bool motionOn: widgetVisual ? widgetVisual.motionOn : !Theme.reducedMotion
    readonly property bool gpu: widgetVisual ? widgetVisual.masks : false
    readonly property bool still: WidgetLayoutService.editMode
    property bool ready: false             // the first page stands: from now on things glide

    // ── paper and ink ──
    readonly property bool printed: widgetData?.paper === "print" && edge === ""
    readonly property color pale: Theme.isLight ? Theme.base : Theme.text
    readonly property color dark: Theme.isLight ? Theme.text : Theme.base
    function mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }
    readonly property color words: printed ? dark : widgetInk.text
    readonly property color accent: !printed ? accentPrimary : widgetData?.tone === "mono" ? dark : mix(widgetData?.tone === "signal" ? Theme.signal : Theme.prismPrimary, dark, 0.45)
    readonly property bool contour: !printed && Boolean(widgetVisual?.contour)
    readonly property color contourColor: widgetVisual?.contourColor ?? Theme.base
    readonly property bool onPicture: false                          // GamesLabel: these words are on the widget

    // ── the page ──
    readonly property var stories: NewsPage.stories
    readonly property var missed: NewsService.missed.map(i => i.id)
    property var order: []                 // ids, the lead first
    readonly property var lead: stories.find(s => s.id === order[0]) || null
    readonly property bool saying: lead !== null && NewsPage.speaking === lead.id
    onStoriesChanged: take()
    function take() {
        const next = Rules.merged(order, stories), now = NewsPage.speaking || (saying ? order[0] : "")
        const o = now ? Rules.lifted(next, now) : next
        if (o.join("\n") !== order.join("\n")) order = o
    }
    Connections { target: NewsPage; function onSpeakingChanged() { if (NewsPage.speaking) root.order = Rules.lifted(root.order, NewsPage.speaking) } }
    function pick(item) {
        if (NewsPage.speaking === item.id) { NewsService.stop(); return }
        order = Rules.lifted(order, item.id)
        if (NewsService.voices) NewsPage.read([item]); else if (item.url) AppCatalog.open(item.url)
    }
    function readAll() { if (NewsVoice.talking) NewsService.stop(); else NewsPage.read(order.map(id => stories.find(s => s.id === id)).filter(s => s).slice(0, 5)) }
    Timer {
        interval: 45000; repeat: true
        running: root.visible && root.motionOn && root.widgetData?.turns !== "stay" && root.order.length > 1 && !NewsVoice.talking && !root.still && !(root.framePointer && root.framePointer.hovered)
        onTriggered: root.order = Rules.turned(root.order)
    }
    property int clock: Math.floor(Date.now() / 1000)
    Timer { interval: 60000; repeat: true; running: root.visible; triggeredOnStart: true; onTriggered: root.clock = Math.floor(Date.now() / 1000) }
    readonly property date today: new Date(clock * 1000)

    property bool _counted: false
    function _count() { if (visible === _counted) return; _counted = visible; NewsVoice.pages += visible ? 1 : -1 }
    onVisibleChanged: _count()
    Component.onCompleted: { _count(); take(); Qt.callLater(() => { root.ready = true }) }
    Component.onDestruction: if (_counted) NewsVoice.pages--

    readonly property string empty: !NewsPage.enabled ? qsTr("No paper today") : NewsService.live ? qsTr("The press is warming up") : qsTr("Nobody writes for you yet")
    readonly property string emptyMore: !NewsPage.enabled ? qsTr("Turn on the spoken news, and it is printed here.") : NewsService.live ? qsTr("Your first stories are on their way.") : qsTr("Follow a few sources, and they are printed here.")

    readonly property var type: { const t = PL.type(style, page.width, page.height, { meta: Theme.sizeLg }); t.meta = Theme.sizeLg; return t }
    readonly property int leadHeight: Math.ceil(measure.height)
    readonly property var plan: PL.plan(style, page.width, page.height, { meta: Theme.sizeLg }, leadHeight, Math.max(0, order.length - 1))
    Text {   // how tall the lead stands
        id: measure
        visible: false
        textFormat: Text.PlainText; wrapMode: Text.Wrap; elide: Text.ElideRight
        width: root.style === "strip" ? Math.max(60, page.width - root.type.pic - 14) : page.width
        maximumLineCount: root.type.lines
        lineHeight: 0.98
        text: root.lead ? Rules.headline(root.lead) : root.empty
        font { family: Theme.fontDisplay; weight: Font.ExtraBold; features: Theme.fontFeatures; pixelSize: root.type.big; letterSpacing: -root.type.big * 0.025 }
        Accessible.ignored: true
    }

    Rectangle { visible: root.printed; anchors { fill: parent; margins: -9 } radius: Theme.corner(4); color: root.mix(root.pale, root.accentPrimary, 0.05) }
    Item {
        id: page
        anchors { fill: parent; margins: root.isFrameless && !root.printed ? 0 : 6 }

        Item {
            visible: root.plan.mast !== null
            width: parent.width; height: root.plan.mast?.h ?? 0
            GamesLabel {
                id: paperName
                host: root; strong: true
                anchors.horizontalCenter: parent.horizontalCenter
                wrapMode: Text.NoWrap
                text: qsTr("The Chameleon")
                font { pixelSize: root.type.name; letterSpacing: -root.type.name * 0.02 }
                Accessible.role: Accessible.Heading; Accessible.name: text
            }
            GamesLabel { id: day; host: root; anchors.baseline: paperName.baseline; visible: paperName.x > width + 8; wrapMode: Text.NoWrap; text: Qt.formatDate(root.today, "d MMM"); opacity: 0.78; font.pixelSize: root.type.meta; Accessible.role: Accessible.StaticText; Accessible.name: text }
            GamesLabel { host: root; anchors { baseline: paperName.baseline; right: parent.right } visible: day.visible; wrapMode: Text.NoWrap; text: Qt.formatTime(root.today, Qt.locale().timeFormat(Locale.ShortFormat)); opacity: 0.78; font.pixelSize: root.type.meta; Accessible.role: Accessible.StaticText; Accessible.name: text }
            Rectangle { y: parent.height - 4; width: parent.width; height: 2; color: root.words }
            Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: root.words; opacity: 0.6 }
        }
        PressPicture {
            x: root.plan.pic.x; y: root.plan.pic.y; width: root.plan.pic.w; height: root.plan.pic.h
            visible: height >= 24
            story: root.lead
            gpu: root.gpu; motionOn: root.motionOn; here: root.visible
            saying: root.saying
            ink: root.words; accent: root.accent
        }
        PaperCaption {
            host: root
            x: root.plan.cap.x; y: root.plan.cap.y; width: root.plan.cap.w; height: root.plan.cap.h
            line: root.plan.line
            saying: root.saying
            text: root.lead ? Rules.more(root.lead) : root.emptyMore
        }
        GamesLabel {
            visible: !root.lead
            host: root; strong: true
            x: root.plan.lead.x; y: root.plan.lead.y; width: root.plan.lead.w
            maximumLineCount: root.type.lines
            text: root.empty
            font { pixelSize: root.type.big; letterSpacing: -root.type.big * 0.025 }
            Accessible.role: Accessible.StaticText; Accessible.name: text
        }
        Repeater {
            model: ScriptModel { objectProp: "id"; values: root.stories }
            PaperStory { host: root }
        }
        Item {
            visible: root.plan.foot !== null
            y: root.plan.foot?.y ?? 0; width: parent.width; height: root.plan.foot?.h ?? 0
            Rectangle { width: parent.width; height: 1; color: root.words; opacity: 0.6 }
            GamesLabel {
                host: root
                anchors.verticalCenter: act.verticalCenter
                visible: root.lead !== null && width > 60
                width: parent.width - act.width - 10
                maximumLineCount: 1
                text: NewsService.trouble ? "[!] " + NewsService.trouble : NewsPage.fresh ? (page.width < 290 ? qsTr("%1 new") : qsTr("%1 not heard yet")).arg(NewsPage.fresh) : qsTr("All heard")
                opacity: 0.78
                color: NewsService.trouble ? (root.printed ? root.dark : root.widgetInk.warning) : root.words
                font.pixelSize: root.type.meta
                Accessible.role: Accessible.StaticText; Accessible.name: text
            }
            PanelAction {
                id: act
                readonly property bool settle: !root.lead && !NewsService.live || !NewsService.voices
                visible: root.lead !== null || settle
                enabled: visible && !root.still
                anchors.right: parent.right
                y: 4; width: does.implicitWidth; height: 24
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                label: does.text
                onActivated: if (settle) NewsService._settings(); else root.readAll()
                GamesLabel {
                    id: does
                    host: root
                    anchors.verticalCenter: parent.verticalCenter
                    wrapMode: Text.NoWrap
                    text: act.settle ? qsTr("Set up the news") : NewsVoice.talking ? qsTr("Stop talking") : qsTr("Read me the page")
                    font { pixelSize: root.type.meta; weight: Font.Bold; underline: act.containsMouse }
                    Accessible.ignored: true
                }
            }
        }
    }
}
