pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.activity
import qs.modules.news
import "../../services/ActivityLogic.js" as AL

// DynamicPillHost — unified center floating pill inside DynamicBar.
// Hosts real center BarSection modules at rest, morphs inline for live activity,
// and widens smoothly when expanded or anchored to BarPopoutStage / Bento.
FocusScope {
    id: root
    required property var bar
    property bool active: false
    property bool expanded: false

    readonly property alias centerSection: centerSec
    readonly property alias chassis: pillBox
    readonly property bool popoutOpen: Boolean(root.active && bar && ((bar.popouts && bar.popouts.open) || (bar.bentoView || "") !== ""))
    readonly property bool onFocusedScreen: !bar || !bar.screen || !Hyprland.focusedMonitor || bar.screen.name === Hyprland.focusedMonitor.name
    ActivityPresence {
        id: presence
        on: root.active; bar: root.bar; focusedScreen: root.onFocusedScreen
        hovered: pillHover.hovered || ContextProfile.expandMedia; expanded: root.expanded
        // by the bar's list, not by what is on screen: the pop-up itself hides the clock in the pill
        clockShows: Boolean(root.bar && root.bar.cfg && (root.bar.shape === "pill-only" ? ["center"] : ["left", "center", "right"]).some(s => (root.bar.cfg[s] || []).includes("clock")))
    }
    // a timer or recording the clock already shows leaves again after its announcement: the modules come back
    readonly property string rawMode: root.expanded ? "expanded" : told ? "news" : presence.phase === "none" ? "idle" : presence.mode
    // the spoken news while a voice talks (modules/news); what has just happened goes first
    readonly property bool told: root.active && Boolean(bar && bar.news) && bar.news.on && !(presence.isNews && presence.phase !== "none") && (bar.news.look !== "eclipse" || NewsVoice.card)
    readonly property bool toldLine: NewsVoice.look === "pill" && !NewsVoice.card      // one line, as high as the bar
    readonly property string mode: popoutOpen ? "idle" : rawMode
    readonly property var sz: mode === "news" ? { w: toldLine ? 260 : news.implicitWidth + 24, h: toldLine ? Math.max(24, (bar ? bar.barH : 36) - 8) : news.implicitHeight + 6 } : AL.pillSize(mode, bar ? bar.barH : 36, Boolean(LyricsService.current), ActivityService.lyricsEnabled)
    readonly property real idleW: Math.max(sz.w, centerSec.shown > 0 ? Math.ceil(centerSec.width + 20) : 168)
    readonly property real popoutW: (bar && bar.popouts && bar.popouts.open) ? (bar.popouts.panelW || 0)
                                  : (bar && bar.bentoView && bar.bentoPanel) ? bar.bentoPanel.boxW : 0
    readonly property real maxW: Math.max(168, ((bar ? bar.width : 1920) || 1920) - (bar ? bar.inset : 10) * 4)
    readonly property real targetW: Math.min(maxW, popoutOpen ? Math.max(idleW, popoutW)
                                                : (mode === "idle" ? idleW : Math.max(sz.w, mode === "media" ? idleW : 0)))
    readonly property real targetH: popoutOpen ? Math.max(26, (bar ? bar.barH : 36) - 6) : sz.h

    readonly property bool allowLean: root.active && ActivityService.magneticLean && !root.expanded && !root.popoutOpen && !Theme.reducedMotion && pillHover.hovered
    property real leanX: allowLean ? AL.clamp((pillHover.point.position.x - width * 0.5) * 0.06, -6, 6) : 0
    property real leanY: allowLean ? AL.clamp((pillHover.point.position.y - height * 0.5) * 0.08 * (bar && bar.isBottom ? -1 : 1), -2, 2) : 0

    focus: root.expanded
    x: Math.round((((bar ? bar.width : 0) - width) / 2) + leanX)
    y: (bar && bar.isBottom)
        ? Math.round(bar.height - height - (bar.attach === "flush" ? 0 : bar.inset) - (bar.isCutout ? Math.round((bar.barH - Math.min(height, bar.barH)) / 2) : 4) + leanY)
        : Math.round(((bar && bar.attach === "flush") ? 0 : (bar ? bar.inset : 10)) + ((bar && bar.isCutout) ? Math.round((bar.barH - Math.min(height, bar.barH)) / 2) : 4) + leanY)

    // Size: animated only across a state change (mode / expand / popout: the activity morph). Content-driven size changes
    // (clock text, lyric length, a centre module resizing) snap, so the island does not relayout for 240 ms on every
    // update. Imperative so the check runs after this event's handlers (a Behavior could see the size before "morphing").
    property bool morphing: false
    function beginMorph() { root.morphing = true; morphEnd.restart() }
    function syncSize() {
        if (root.morphing && Theme.animMs(240) > 0) {
            if (root.width !== root.targetW) { wAnim.to = root.targetW; wAnim.restart() }
            if (root.height !== root.targetH) { hAnim.to = root.targetH; hAnim.restart() }
        } else { wAnim.stop(); hAnim.stop(); root.width = root.targetW; root.height = root.targetH }
    }
    onTargetWChanged: Qt.callLater(root.syncSize)
    onTargetHChanged: Qt.callLater(root.syncSize)
    onModeChanged: beginMorph()
    onExpandedChanged: beginMorph()
    Component.onCompleted: syncSize()
    Timer { id: morphEnd; interval: Theme.animMs(240) + 60; onTriggered: root.morphing = false }
    NumberAnimation { id: wAnim; target: root; property: "width"; duration: Theme.animMs(240); easing.type: Easing.OutCubic }
    NumberAnimation { id: hAnim; target: root; property: "height"; duration: Theme.animMs(240); easing.type: Easing.OutCubic }
    Behavior on leanX { NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }
    Behavior on leanY { NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }

    Accessible.role: Accessible.Grouping
    Accessible.name: qsTr("Dynamic activity pill")

    UsersDemand { service: ActivityService; active: root.active }
    UsersDemand { service: MprisService; active: root.active && ActivityService.hasEvent("music") && (root.mode === "media" || root.expanded) }
    UsersDemand { service: LyricsService; active: root.active && ActivityService.lyricsEnabled && MprisService.hasPlayer && MprisService.playing }

    onPopoutOpenChanged: { beginMorph(); if (popoutOpen && expanded) expanded = false }
    Keys.onEscapePressed: event => { if (root.expanded) { root.expanded = false; event.accepted = true } }

    function toggleExpanded() {
        const next = !root.expanded
        if (next && root.bar) {
            if (root.bar.popouts && root.bar.popouts.open) root.bar.popouts.close()
            if (root.bar.bentoView) root.bar.bentoView = ""
        }
        root.expanded = next
        if (next) root.forceActiveFocus(Qt.MouseFocusReason)
    }

    function hostInfo() {
        const b = root.bar
        if (!b || !b.contentItem) return null
        const p = root.mapToItem(b.contentItem, 0, 0)
        return {
            kind: "island", x1: p.x, x2: p.x + root.width, T: b.isBottom ? p.y : (p.y + root.height), item: pillBox,
            mid: p.x + root.width / 2, bottom: b.isBottom, winW: b.width, inset: b.inset,
            radius: pillBox.effRadius, chamfer: pillBox.effChamfer, bezelChamfer: ShellState.bezelInnerChamfer
        }
    }

    QtObject {
        id: holdPauseDemand
        readonly property bool want: root.active && (pillHover.hovered || root.expanded)
        property bool _held: false
        function sync() { if (want !== _held) { _held = want; ActivityService.setHoldPause(want ? 1 : -1) } }
        onWantChanged: sync()
        Component.onCompleted: sync()
        Component.onDestruction: { if (_held) ActivityService.setHoldPause(-1); _held = false }
    }

    QtObject {
        id: specDemand
        readonly property bool want: root.active && !Theme.reducedMotion && (root.mode === "media" || root.mode === "expanded") && MprisService.playing
        property bool _held: false
        function sync() { if (want !== _held) { _held = want; AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers + (want ? 1 : -1)) } }
        onWantChanged: sync()
        Component.onCompleted: sync()
        Component.onDestruction: { if (_held) AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers - 1); _held = false }
    }

    HoverHandler { id: pillHover; enabled: root.visible; blocking: false }

    // same format and zone as the bar clock (ClockModule + ClockCard): 12-hour by default, layout.clockTimezone honoured
    readonly property string clockFormat: ShellState.layout.clockFormat || "hh:mm AP"
    property string clockNow: Qt.formatDateTime(ChronoService.zoned(new Date()), root.clockFormat)
    Timer {
        interval: 1000; repeat: true
        running: root.visible && root.mode === "idle" && centerSec.shown === 0
        onTriggered: root.clockNow = Qt.formatDateTime(ChronoService.zoned(new Date()), root.clockFormat)
    }
    onClockFormatChanged: root.clockNow = Qt.formatDateTime(ChronoService.zoned(new Date()), root.clockFormat)

    AdaptiveContainer {
        id: pillBox; casts: true
        anchors.fill: parent
        barId: root.bar ? root.bar.barId : "top"
        edge: root.bar ? root.bar.edge : "top"; stepKey: root.bar ? root.bar.outputName + ":" + root.bar.barId : ""; stepQuiet: root.popoutOpen
        chassisProfile: "island"
        readonly property real barCh: Number(inh("chamferSize", 0)) || 0
        readonly property real barCr: Number(inh("cornerRadius", 8)) || 0
        readonly property bool trapezoidPill: barCh > 0 && Boolean(root.bar && root.bar.isCutout) && !root.expanded
        corners: trapezoidPill
            ? (root.bar.isBottom
                ? ({ tl: { chamfer: Math.min(barCh, 10), radius: 0 }, tr: { chamfer: Math.min(barCh, 10), radius: 0 }, br: { chamfer: 0, radius: 0 }, bl: { chamfer: 0, radius: 0 } })
                : ({ tl: { chamfer: 0, radius: 0 }, tr: { chamfer: 0, radius: 0 }, br: { chamfer: Math.min(barCh, 10), radius: 0 }, bl: { chamfer: Math.min(barCh, 10), radius: 0 } }))
            : null
        radius: barCh > 0 ? 0 : barCr
        chamfer: barCh > 0 ? Math.min(barCh, 10) : 0
        fillMode: inh("fill", "solid")
        // smoked-glass floor: a low bar opacity never lets a light or dark wallpaper wash out the pill's text
        panelOpacity: Math.max(Number(inh("opacity", 0.92)) || 0.92, root.mode === "idle" && !root.expanded ? 0.78 : 0.88)
        borderMode: inh("border", "hairline") === "none" ? "none"
            : (root.expanded || (root.mode === "notify" && ActivityService.transientUrgency === "critical")) ? "accent" : inh("border", "hairline")
        accentName: (root.mode === "notify" && ActivityService.transientUrgency === "critical") ? "warning" : inh("accent", "")
        textFloor: 0.85
        prismRim: root.bar ? root.bar.prismRimOn : false
        prismBevel: root.bar ? root.bar.prismRimOn : false
        refractScreen: root.bar?.screen ?? null
        prismWindowOrigin: root.bar ? root.bar.windowOrigin : Qt.point(0, 0)

        // Background tap receiver: lower z than centerSec so idle bar modules stay clickable.
        Item {
            anchors.fill: parent; z: 0
            Accessible.role: Accessible.Button; Accessible.name: qsTr("Expand the pill"); Accessible.ignored: root.mode !== "idle"
            Accessible.onPressAction: root.toggleExpanded()
            TapHandler { enabled: root.mode === "idle"; onTapped: root.toggleExpanded() }
        }

        // 1. IDLE: real center BarSection + fallback clock & workspace readout
        BarSection {
            id: centerSec; z: 2; barWin: root.bar; name: "center"; inSingleBar: true; grouped: true
            anchors.centerIn: parent; height: Math.min(parent.height, root.bar ? root.bar.barH : 36); visible: root.mode === "idle"
        }
        RowLayout {
            z: 1; anchors.centerIn: parent; spacing: 8; visible: root.mode === "idle" && centerSec.shown === 0
            Text { text: root.clockNow; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; font.weight: Font.DemiBold; font.features: Theme.fontFeatures }
        }

        // Compact activity click overlay (active only on transient overlays)
        Item {
            readonly property bool opens: root.mode === "herdr" || root.mode === "notify"
            function act() { if (opens) ActivityService.activateCurrent(); else root.toggleExpanded() }
            anchors.fill: parent; z: 3; visible: root.mode !== "idle" && root.mode !== "expanded" && root.mode !== "news"
            Accessible.role: Accessible.Button; Accessible.name: opens ? qsTr("Open what this is about") : qsTr("Expand the pill")
            Accessible.onPressAction: act()
            TapHandler { onTapped: parent.act() }
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: ActivityService.clearTransient() }
        }

        // 2. ACTIVITY: the same face as in a notch (activity/ActivityFace), one line high; an alert gets its text
        ActivityFace {
            z: 4
            readonly property bool alert: root.mode === "notify"
            anchors { left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12; verticalCenter: parent.verticalCenter }
            height: implicitHeight
            visible: root.mode !== "idle" && root.mode !== "expanded" && root.mode !== "news"
            view: presence.shown; slim: !alert; output: root.bar ? String(root.bar.outputName || "") : ""; hovered: pillHover.hovered; maxW: root.sz.w - 24
            onStopped: CaptureService.recordToggle("screen")
            onJumped: address => { HerdrService.jumpToAgent(address, true); ActivityService.clearTransient() }
            onDismissed: ActivityService.clearTransient()
        }

        NewsFace {
            id: news
            z: 4
            visible: root.mode === "news" && !root.toldLine
            anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter }
            width: Math.min(implicitWidth, parent.width - 16); height: implicitHeight
            here: visible; card: NewsVoice.card; look: NewsVoice.look; upturned: Boolean(root.bar && root.bar.isBottom)
        }
        Item {
            z: 4; anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
            visible: root.mode === "news" && root.toldLine
            Accessible.role: Accessible.Button; Accessible.name: qsTr("Spoken news")
            Accessible.onPressAction: NewsVoice.card = true
            TapHandler { onTapped: NewsVoice.card = true }
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: NewsService.stop() }
            NewsQuiet { anchors.fill: parent; here: parent.visible }
        }

        // 7. EXPANDED card
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 12; spacing: 10; visible: root.mode === "expanded"
            RowLayout {
                Layout.fillWidth: true; spacing: 12
                Rectangle {
                    Layout.preferredWidth: 64; Layout.preferredHeight: 64; radius: Theme.corner(4); color: Theme.surface; border.width: 1; border.color: Theme.outline; clip: true
                    Image { id: artImg; anchors.fill: parent; anchors.margins: 1; sourceSize: Qt.size(96, 96); source: MprisService.hasPlayer ? MprisService.artUrl : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; visible: status === Image.Ready }
                    LineIcon { anchors.centerIn: parent; visible: artImg.status !== Image.Ready; width: 18; height: 18; name: "note"; color: Theme.textSecondary }
                }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 3
                    Text { textFormat: Text.PlainText; Layout.fillWidth: true; text: MprisService.hasPlayer ? (MprisService.title || qsTr("Unknown Track")) : (ActivityService.transientTitle || root.clockNow); color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeLg; font.weight: Font.DemiBold; elide: Text.ElideRight }
                    Text { textFormat: Text.PlainText; Layout.fillWidth: true; visible: text !== ""; text: MprisService.hasPlayer ? (MprisService.artist || qsTr("No Artist")) : (ActivityService.transientBody || ""); color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeRead; elide: Text.ElideRight }
                    Text { textFormat: Text.PlainText; Layout.fillWidth: true; visible: ActivityService.lyricsEnabled && LyricsService.current !== ""; text: LyricsService.current; color: Theme.signal; font.family: Theme.font; font.pixelSize: Theme.sizeRead; elide: Text.ElideRight }
                }
                Rectangle {
                    Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: Theme.corner(3); color: closeHover.hovered ? Theme.elevated : Theme.surface; border.width: 1; border.color: Theme.outline
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Close expanded pill")
                    HoverHandler { id: closeHover; blocking: false }
                    TapHandler { margin: 1; onTapped: root.expanded = false }
                    Text { anchors.centerIn: parent; text: "×"; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeLg }
                }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 8
                Text { text: AL.fmtTime(MprisService.position); color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.features: Theme.fontFeatures }
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 4; radius: 2; color: Theme.hairline
                    Rectangle { width: MprisService.length > 0 ? Math.round(parent.width * AL.clamp(MprisService.position / MprisService.length, 0, 1)) : 0; height: parent.height; radius: 2; color: Theme.signal }
                }
                Text { text: AL.fmtTime(MprisService.length); color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.features: Theme.fontFeatures }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 8
                EqBars { Layout.preferredWidth: 16; Layout.preferredHeight: 12; playing: MprisService.playing; color: Theme.signal }
                Item { Layout.fillWidth: true }
                Repeater {
                    model: [{ lbl: "<<", act: "prev" }, { lbl: MprisService.playing ? "||" : ">", act: "play" }, { lbl: ">>", act: "next" }]
                    delegate: Rectangle {
                        id: ctlBtn
                        required property var modelData
                        Layout.preferredWidth: 34; Layout.preferredHeight: 24; radius: Theme.corner(4)
                        color: ctlHover.hovered ? Theme.elevated : Theme.surface
                        border.width: 1; border.color: modelData.act === "play" ? Theme.signal : Theme.outline
                        Accessible.role: Accessible.Button; Accessible.name: ctlBtn.modelData.act
                        HoverHandler { id: ctlHover; blocking: false }
                        TapHandler {
                            onTapped: {
                                if (ctlBtn.modelData.act === "prev") MprisService.previous()
                                else if (ctlBtn.modelData.act === "play") MprisService.togglePlay()
                                else MprisService.next()
                            }
                        }
                        Text { anchors.centerIn: parent; text: ctlBtn.modelData.lbl; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold }
                    }
                }
            }
        }
    }
}
