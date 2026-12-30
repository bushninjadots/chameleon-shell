pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import qs.services
import qs.components

// NewsBarMount — the news pop-up on one bar (services/NewsVoice.qml). It says whether this bar shows it and how the bar opens (`way`:
// notch, panel or pill), and draws the two looks that need no opening: Eclipse, a drop under the bar, and Quiet pill, in the bar's middle.
Item {
    id: root
    required property var bar
    anchors.fill: parent
    z: 44
    readonly property bool focused: !bar.screen || !Hyprland.focusedMonitor || bar.screen.name === Hyprland.focusedMonitor.name
    // two bars on a screen: the top one tells it
    readonly property bool topTells: bar.isBottom && ShellState.bar("top").enabled !== false && ShellState.bar("top").mode !== "off"
    readonly property bool seated: NewsService.enabled && NewsVoice.chosen !== "off" && bar.activeBar && !bar.isRuler && focused && !topTells && !Ui.editMode
    property bool _counted: false
    function _count() { if (seated !== _counted) { _counted = seated; NewsVoice.seats += seated ? 1 : -1 } }
    onSeatedChanged: _count()
    readonly property bool gpu: GraphicsInfo.api !== GraphicsInfo.Software
    onGpuChanged: NewsVoice.shaders = gpu
    Component.onCompleted: { NewsVoice.shaders = gpu; _count() }
    Component.onDestruction: if (_counted) NewsVoice.seats--

    readonly property bool on: seated && NewsVoice.on
    readonly property string look: NewsVoice.look
    readonly property bool opens: on && (NewsVoice.card || !["eclipse", "pill"].includes(look))
    readonly property string way: bar.pillMode && !bar.prismPillOn ? "pill" : bar.baseNotches && bar.baseNotches.length > 0 ? "notch" : "panel"
    // the bar's modules in the middle step aside for the quiet pill
    readonly property bool pillHere: on && look === "pill" && !opens && way !== "pill"
    readonly property real dim: 1 - quiet.shown

    // the middle of the bar, where both hang. full: the size of an island of its own, which the quiet pill then covers whole
    readonly property var seat: {
        void bar.width; void bar.height
        const up = bar.isBottom, pill = bar.pillMode ? bar.centerPill : null, box = pill || (bar.single ? bar.chassis : bar.sectionItem("center"))
        if (!box) return { cx: bar.width / 2, edge: up ? bar.height - bar.barH : bar.barH, mid: up ? bar.height - bar.barH / 2 : bar.barH / 2, full: null }
        const at = pill ? pill.mapToItem(root, 0, 0) : box
        void box.x; void box.y; void box.width; void box.height; void pill?.parent?.x
        const edge = up ? at.y : at.y + box.height
        if (pill) return { cx: at.x + box.width / 2, edge: edge, mid: at.y + box.height / 2, full: Qt.size(box.width, box.height) }
        if (!bar.single) return { cx: box.x + box.width / 2, edge: edge, mid: edge + (up ? 1 : -1) * bar.barH / 2, full: Qt.size(box.width, bar.barH) }
        const sec = bar.sectionItem("center"), there = sec && sec.width > 0
        void sec?.x; void sec?.y
        return { cx: box.x + (there && way === "panel" ? sec.x + sec.width / 2 : box.width / 2), edge: edge,
            mid: (up ? box.y + bar.notchDepth : box.y) + bar.barH / 2 + (there ? sec.y : 0), full: null }
    }

    // a bar without a notch hangs its panel here, in the middle of that island (island/ActivityStageBridge); `beside` is a module of it
    property Item beside: null
    readonly property alias handle: grip
    Item {
        id: grip
        width: 40; height: root.bar.barH; x: root.seat.cx - width / 2; y: root.seat.mid - height / 2
        function hostInfo() {
            const h = root.beside && typeof root.beside.hostInfo === "function" ? root.beside.hostInfo() : null
            if (h) return h
            const s = root.seat, half = (s.full ? s.full.width : root.bar.width) / 2      // that module is gone: a prism unloads the faces it turned away
            return { T: s.edge, x1: s.full ? s.cx - half : 0, x2: s.full ? s.cx + half : root.bar.width, item: null }
        }
    }

    // ── Eclipse ──
    readonly property Item hit: drop.on ? dropHit : quiet.visible ? quiet : null
    Loader {
        id: drop
        readonly property bool on: root.on && root.look === "eclipse" && !(root.opens && root.way !== "notch")
        property real open: on ? 1 : 0
        Behavior on open { NumberAnimation { duration: Theme.animMs(drop.on ? 420 : 300); easing.type: drop.on ? Easing.OutCubic : Easing.InCubic } }
        active: open > 0.002
        width: 190; height: 104
        x: Math.round(root.seat.cx - width / 2)
        y: Math.round(root.bar.isBottom ? root.seat.edge + 10 - height : root.seat.edge - 10)
        sourceComponent: NewsGlow {
            open: drop.open; upturned: root.bar.isBottom
            more: Qt.vector4d(9.5, NewsVoice.part, 0, 0)
            fragmentShader: Qt.resolvedUrl("../../components/shaders/news-eclipse.frag.qsb")
        }
    }
    Item {
        id: dropHit
        visible: drop.on
        x: drop.x + drop.width / 2 - 24; width: 48; height: 54
        y: root.bar.isBottom ? drop.y + drop.height - 10 - height : drop.y + 10
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Spoken news") + (NewsVoice.title ? ", " + NewsVoice.title : "")
        Accessible.onPressAction: NewsVoice.card = !NewsVoice.card
        HoverHandler { id: overDrop; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: NewsVoice.card = !NewsVoice.card }
        TapHandler { acceptedButtons: Qt.RightButton; onTapped: NewsService.stop() }
        NewsHold { want: drop.on && overDrop.hovered }
    }

    // ── Quiet pill ──
    AdaptiveContainer {
        id: quiet; casts: true
        property real shown: root.pillHere ? 1 : 0
        Behavior on shown { NumberAnimation { duration: Theme.animMs(root.pillHere ? 320 : 220); easing.type: Easing.OutCubic } }
        visible: shown > 0.01
        opacity: Math.min(1, shown * 2)
        barId: root.bar.barId; edge: root.bar.edge
        chassisProfile: Number(inh("cornerRadius", 0)) >= 99 || root.bar.shape === "pill" ? "inherit" : "island"
        fillMode: inh("fill", "solid") === "none" ? "solid" : inh("fill", "solid"); borderMode: inh("border", "hairline"); panelOpacity: root.bar.prismPillOn ? 1 : inh("opacity", 0.92); textFloor: 0.85
        width: Math.max(root.seat.full ? root.seat.full.width : 0, Math.round((170 + 90 * shown) * Math.max(1, Theme.textScale))); height: root.seat.full ? root.seat.full.height : Math.max(24, root.bar.barH - 8)
        x: Math.round(root.seat.cx - width / 2); y: Math.round(root.seat.mid - height / 2)
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Spoken news") + (NewsVoice.title ? ", " + NewsVoice.title : "")
        Accessible.onPressAction: NewsVoice.card = !NewsVoice.card
        HoverHandler { id: overPill; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: NewsVoice.card = !NewsVoice.card }
        TapHandler { acceptedButtons: Qt.RightButton; onTapped: NewsService.stop() }
        NewsHold { want: root.pillHere && overPill.hovered }
        NewsQuiet { anchors { fill: parent; leftMargin: 12; rightMargin: 12 } here: root.pillHere }
    }
}
