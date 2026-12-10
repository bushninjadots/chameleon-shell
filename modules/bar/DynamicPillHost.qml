pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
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
    readonly property bool popoutOpen: Boolean(bar && ((bar.popouts && bar.popouts.open) || (bar.bentoView || "") !== ""))
    readonly property string rawMode: AL.resolveState({
        expanded: root.expanded,
        events: ActivityService.events,
        transientKind: ActivityService.transientKind,
        transientUrgency: ActivityService.transientUrgency,
        isFocused: true,
        hovered: pillHover.hovered,
        lyricsEnabled: ActivityService.lyricsEnabled,
        hasLyric: Boolean(LyricsService.current),
        hasPlayer: MprisService.hasPlayer,
        playing: MprisService.playing
    })
    readonly property string mode: popoutOpen ? "idle" : rawMode
    readonly property var sz: AL.pillSize(mode, bar ? bar.barH : 36, Boolean(LyricsService.current), ActivityService.lyricsEnabled)
    readonly property real idleW: Math.max(sz.w, centerSec.shown > 0 ? Math.ceil(centerSec.width + 20) : 168)
    readonly property real popoutW: (bar && bar.popouts && bar.popouts.open) ? (bar.popouts.panelW || 0)
                                  : (bar && bar.bentoView && bar.bentoPanel) ? bar.bentoPanel.width : 0
    readonly property real maxW: Math.max(168, ((bar ? bar.width : 1920) || 1920) - (bar ? bar.inset : 10) * 4)
    readonly property real targetW: Math.min(maxW, popoutOpen ? Math.max(idleW, popoutW)
                                                : (mode === "idle" ? idleW : Math.max(sz.w, mode === "media" ? idleW : 0)))
    readonly property real targetH: popoutOpen ? Math.max(26, (bar ? bar.barH : 36) - 6) : sz.h

    readonly property bool allowLean: root.active && ActivityService.magneticLean && !root.expanded && !root.popoutOpen && !Theme.reducedMotion && pillHover.hovered
    property real leanX: allowLean ? AL.clamp((pillHover.point.position.x - width * 0.5) * 0.06, -6, 6) : 0
    property real leanY: allowLean ? AL.clamp((pillHover.point.position.y - height * 0.5) * 0.08 * (bar && bar.isBottom ? -1 : 1), -2, 2) : 0

    focus: root.expanded
    width: targetW
    height: targetH
    x: Math.round((((bar ? bar.width : 0) - width) / 2) + leanX)
    y: (bar && bar.isBottom)
        ? Math.round(bar.height - height - (bar.attach === "flush" ? 0 : bar.inset) - (bar.isCutout ? 3 : 4) + leanY)
        : Math.round(((bar && bar.attach === "flush") ? 0 : (bar ? bar.inset : 10)) + ((bar && bar.isCutout) ? 3 : 4) + leanY)

    Behavior on width { NumberAnimation { duration: Theme.animMs(240); easing.type: Easing.OutCubic } }
    Behavior on height { NumberAnimation { duration: Theme.animMs(240); easing.type: Easing.OutCubic } }
    Behavior on leanX { NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }
    Behavior on leanY { NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }

    Accessible.role: Accessible.Grouping
    Accessible.name: qsTr("Dynamic activity pill")

    UsersDemand { service: ActivityService; active: root.active }
    UsersDemand { service: MprisService; active: root.active && ActivityService.hasEvent("music") }
    UsersDemand { service: LyricsService; active: root.active && ActivityService.lyricsEnabled && MprisService.hasPlayer && MprisService.playing }

    onPopoutOpenChanged: if (popoutOpen && expanded) expanded = false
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
        id: pillBox
        anchors.fill: parent
        barId: root.bar ? root.bar.barId : "top"
        edge: root.bar ? root.bar.edge : "top"
        chassisProfile: "island"
        radius: Number(inh("cornerRadius", 8)) >= 99 ? 999 : 0
        chamfer: inh("chamferSize", 0) > 0 ? inh("chamferSize", 10) : (Number(inh("cornerRadius", 8)) >= 99 ? 0 : 10)
        fillMode: inh("fill", "solid")
        borderMode: (root.expanded || (root.mode === "notify" && ActivityService.transientUrgency === "critical")) ? "accent" : inh("border", "hairline")
        accentName: (root.mode === "notify" && ActivityService.transientUrgency === "critical") ? "warning" : inh("accent", "")
        textFloor: 0.85
        prismRim: root.bar ? root.bar.prismRimOn : false
        prismBevel: root.bar ? root.bar.prismRimOn : false
        prismWindowOrigin: root.bar ? root.bar.windowOrigin : Qt.point(0, 0)

        // Background tap receiver: lower z than centerSec so idle bar modules stay clickable.
        Item { anchors.fill: parent; z: 0; TapHandler { enabled: root.mode === "idle"; onTapped: root.toggleExpanded() } }

        // 1. IDLE: real center BarSection + fallback clock & workspace readout
        BarSection {
            id: centerSec; z: 2; barWin: root.bar; name: "center"; inSingleBar: true; grouped: true
            anchors.centerIn: parent; height: Math.min(parent.height, root.bar ? root.bar.barH : 36); visible: root.mode === "idle"
        }
        RowLayout {
            z: 1; anchors.centerIn: parent; spacing: Theme.spaceMd; visible: root.mode === "idle" && centerSec.shown === 0
            Text { text: root.clockNow; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; font.weight: Font.DemiBold; font.features: Theme.fontFeatures }
            Rectangle { Layout.preferredWidth: 5; Layout.preferredHeight: 5; radius: 1; rotation: 45; color: Theme.signal }
            Text { text: AL.toRoman(Hypr.activeWorkspace ? Hypr.activeWorkspace.id : 1); color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold; font.features: Theme.fontFeatures }
        }

        // Compact activity click overlay (active only on transient overlays)
        Item { anchors.fill: parent; z: 3; visible: root.mode !== "idle" && root.mode !== "expanded"; TapHandler { onTapped: root.toggleExpanded() } }

        // 2. MEDIA (compact / lyrics)
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: Theme.spaceLg; anchors.rightMargin: Theme.spaceLg; spacing: Theme.spaceMd; visible: root.mode === "media"
            EqBars { Layout.preferredWidth: 14; Layout.preferredHeight: 12; playing: MprisService.playing || root.mode === "media"; color: Theme.signal }
            Text { Layout.fillWidth: true; text: (ActivityService.lyricsEnabled && LyricsService.current) ? LyricsService.current : ((MprisService.hasPlayer && MprisService.title ? MprisService.title : ActivityService.transientTitle) || qsTr("Media")); color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeMd; elide: Text.ElideRight }
            Text { text: (MprisService.hasPlayer && MprisService.length > 0) ? AL.fmtTime(MprisService.position) : ((MprisService.hasPlayer && MprisService.artist ? MprisService.artist : ActivityService.transientBody) || ""); color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.features: Theme.fontFeatures; elide: Text.ElideRight; Layout.maximumWidth: 92 }
        }

        // 3. VOLUME
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: Theme.spaceLg; anchors.rightMargin: Theme.spaceLg; spacing: Theme.spaceMd; visible: root.mode === "volume"
            Item { Layout.preferredWidth: 13; Layout.preferredHeight: 13; LineIcon { width: 13; height: 13; name: ActivityService.transientMuted ? "volMute" : "vol"; color: ActivityService.transientMuted ? Theme.muted : Theme.signal } }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 4; radius: Theme.radiusXs; color: Theme.hairline
                Rectangle { width: Math.round(parent.width * AL.clamp(ActivityService.transientValue, 0, 1)); height: parent.height; radius: Theme.radiusXs; color: ActivityService.transientMuted ? Theme.muted : Theme.signal }
            }
            Text { text: ActivityService.transientMuted ? "MUTE" : (Math.round(ActivityService.transientValue * 100) + "%"); color: ActivityService.transientMuted ? Theme.muted : Theme.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.features: Theme.fontFeatures }
        }

        // 4. CHARGING
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: Theme.spaceLg; anchors.rightMargin: Theme.spaceLg; spacing: Theme.spaceMd; visible: root.mode === "charging"
            Item { Layout.preferredWidth: 13; Layout.preferredHeight: 13; LineIcon { width: 13; height: 13; name: "wave"; color: Theme.nominal } }
            Text { Layout.fillWidth: true; text: qsTr("CHARGING"); color: Theme.nominalInk; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold }
            Text { text: Math.round(ActivityService.transientValue) + "%"; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; font.features: Theme.fontFeatures }
        }

        // 5. WORKSPACE
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: Theme.spaceLg; anchors.rightMargin: Theme.spaceLg; spacing: Theme.spaceMd; visible: root.mode === "workspace"
            Item { Layout.preferredWidth: 13; Layout.preferredHeight: 13; LineIcon { width: 13; height: 13; name: "panels"; color: Theme.signal } }
            Text { Layout.fillWidth: true; text: qsTr("WORKSPACE %1").arg(AL.toRoman(ActivityService.transientWs)); color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold; font.features: Theme.fontFeatures }
        }

        // 6. NOTIFY
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 10; spacing: Theme.spaceXxs; visible: root.mode === "notify"
            RowLayout {
                Layout.fillWidth: true; spacing: Theme.spaceSm
                Item { Layout.preferredWidth: 12; Layout.preferredHeight: 12; LineIcon { width: 12; height: 12; name: "bell"; color: ActivityService.transientUrgency === "critical" ? Theme.warning : Theme.signal } }
                Text { text: ActivityService.transientApp.toUpperCase(); color: ActivityService.transientUrgency === "critical" ? Theme.warningInk : Theme.signalInk; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                Text { Layout.fillWidth: true; text: ActivityService.transientTitle; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.DemiBold; elide: Text.ElideRight }
            }
            Text { Layout.fillWidth: true; text: ActivityService.transientBody; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeRead; elide: Text.ElideRight; visible: text !== "" }
        }

        // 7. EXPANDED card
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 14; spacing: 10; visible: root.mode === "expanded"
            RowLayout {
                Layout.fillWidth: true; spacing: Theme.spaceLg
                Rectangle {
                    Layout.preferredWidth: 64; Layout.preferredHeight: 64; radius: Theme.radiusMd; color: Theme.surface; border.width: 1; border.color: Theme.hairline; clip: true
                    Image { id: artImg; anchors.fill: parent; anchors.margins: 1; sourceSize: Qt.size(96, 96); source: MprisService.hasPlayer ? MprisService.artUrl : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; visible: status === Image.Ready }
                    LineIcon { anchors.centerIn: parent; visible: artImg.status !== Image.Ready; width: 18; height: 18; name: "note"; color: Theme.textSecondary }
                }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 3
                    Text { Layout.fillWidth: true; text: MprisService.hasPlayer ? (MprisService.title || qsTr("Unknown track")) : (ActivityService.transientTitle || root.clockNow); color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeLg; font.weight: Font.DemiBold; elide: Text.ElideRight }
                    Text { Layout.fillWidth: true; text: MprisService.hasPlayer ? (MprisService.artist || qsTr("No artist")) : (ActivityService.transientBody || qsTr("WORKSPACE %1").arg(AL.toRoman(Hypr.activeWorkspace ? Hypr.activeWorkspace.id : 1))); color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeRead; elide: Text.ElideRight }
                    Text { Layout.fillWidth: true; visible: ActivityService.lyricsEnabled && LyricsService.current !== ""; text: LyricsService.current; color: Theme.text;   /* content, not focus: signal stays for focus/selection */ font.family: Theme.font; font.pixelSize: Theme.sizeRead; elide: Text.ElideRight }
                }
                Rectangle {
                    Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: Theme.radiusSm; color: closeHover.hovered ? Theme.elevated : Theme.surface; border.width: 1; border.color: Theme.hairline
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Close expanded pill")
                    HoverHandler { id: closeHover; blocking: false }
                    TapHandler { onTapped: root.expanded = false }
                    Text { anchors.centerIn: parent; text: "×"; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeLg }
                }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: Theme.spaceMd
                Text { text: AL.fmtTime(MprisService.position); color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.features: Theme.fontFeatures }
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 4; radius: Theme.radiusXs; color: Theme.hairline
                    Rectangle { width: MprisService.length > 0 ? Math.round(parent.width * AL.clamp(MprisService.position / MprisService.length, 0, 1)) : 0; height: parent.height; radius: Theme.radiusXs; color: Theme.signal }
                }
                Text { text: AL.fmtTime(MprisService.length); color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.features: Theme.fontFeatures }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: Theme.spaceMd
                EqBars { Layout.preferredWidth: 16; Layout.preferredHeight: 12; playing: MprisService.playing; color: Theme.signal }
                Item { Layout.fillWidth: true }
                Repeater {
                    model: [{ lbl: "<<", act: "prev" }, { lbl: MprisService.playing ? "||" : ">", act: "play" }, { lbl: ">>", act: "next" }]
                    delegate: Rectangle {
                        id: ctlBtn
                        required property var modelData
                        Layout.preferredWidth: 34; Layout.preferredHeight: 24; radius: Theme.radiusMd
                        color: ctlHover.hovered ? Theme.elevated : Theme.surface
                        border.width: 1; border.color: modelData.act === "play" ? Theme.signal : Theme.hairline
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
