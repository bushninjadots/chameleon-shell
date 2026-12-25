pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bar as Bar
import "../../services/ActivityLogic.js" as AL

// ActivityPillBody — compact capsule body hosted inside BarPopoutStage for standard bars
// (islands, pill, notch, full) when layout.activityPill.enabled is true.
Item {
    id: root
    required property var popouts
    required property bool active
    required property bool cockpit

    readonly property string mode: AL.resolveState({
        expanded: false,
        events: ActivityService.events,
        transientKind: ActivityService.transientKind,
        transientUrgency: ActivityService.transientUrgency,
        isFocused: true,
        hovered: false,
        expandMedia: ContextProfile.expandMedia,
        lyricsEnabled: ActivityService.lyricsEnabled,
        hasLyric: Boolean(LyricsService.current),
        hasPlayer: MprisService.hasPlayer,
        playing: MprisService.playing,
        recording: ActivityService.recording,
        herdrWaiting: ActivityService.herdrWaiting,
        activeTransfer: Boolean(ActivityService.transferState),
        activeTimerText: ActivityService.activeTimerText
    })
    readonly property string title: ""
    readonly property string meta: ""
    readonly property real panelW: Math.min(410, mode === "notify" ? 390 : mode === "media" ? 360 : mode === "herdr" ? 370 : 320)
    implicitHeight: col.implicitHeight

    UsersDemand { service: MprisService; active: root.active && root.mode === "media" }
    UsersDemand { service: LyricsService; active: root.active && ActivityService.lyricsEnabled && MprisService.playing }

    // setHoldPause takes a delta: hold once while this island is open and pinned, release on change and on destruction
    QtObject {
        id: holdDemand
        readonly property bool want: root.active && Boolean(root.popouts && root.popouts.pinned)
        property bool _held: false
        function sync() { if (want !== _held) { _held = want; ActivityService.setHoldPause(want ? 1 : -1) } }
        onWantChanged: sync()
        Component.onCompleted: sync()
        Component.onDestruction: { if (_held) ActivityService.setHoldPause(-1); _held = false }
    }

    ColumnLayout {
        id: col
        width: parent.width
        spacing: 6

        // Notification summary
        ColumnLayout {
            Layout.fillWidth: true; spacing: 3; visible: root.mode === "notify"
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                LineIcon { width: 12; height: 12; name: "bell"; color: ActivityService.transientUrgency === "critical" ? Theme.warning : Theme.textSecondary }
                Text { textFormat: Text.PlainText; text: (ActivityService.transientUrgency === "critical" ? "[!] " : "") + ActivityService.transientApp.toUpperCase(); color: ActivityService.transientUrgency === "critical" ? Theme.warning : Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                Text { Layout.fillWidth: true; textFormat: Text.PlainText; text: ActivityService.transientTitle; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.DemiBold; elide: Text.ElideRight }
            }
            Text { Layout.fillWidth: true; visible: text !== ""; textFormat: Text.PlainText; text: ActivityService.transientBody; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeRead; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Item { Layout.fillWidth: true }
                IslandButton { text: qsTr("Open"); onActivated: { root.popouts.close(); ActivityService.activateCurrent() } }
                IslandButton { text: qsTr("Open drawer"); onActivated: { root.popouts.close(); Ui.notificationsOpen = true } }
            }
        }

        // Media playback + transport
        RowLayout {
            Layout.fillWidth: true; spacing: 8; visible: root.mode === "media"
            Bar.EqBars { Layout.preferredWidth: 14; Layout.preferredHeight: 12; playing: MprisService.playing; color: Theme.nominal }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 1
                Text { Layout.fillWidth: true; textFormat: Text.PlainText; text: (ActivityService.lyricsEnabled && LyricsService.current) ? LyricsService.current : (MprisService.title || ActivityService.transientTitle || qsTr("Media")); color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.DemiBold; elide: Text.ElideRight }
                Text { Layout.fillWidth: true; textFormat: Text.PlainText; text: MprisService.artist || ActivityService.transientBody || ""; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeSm; elide: Text.ElideRight }
            }
            IslandButton { text: MprisService.playing ? "||" : ">"; onActivated: MprisService.togglePlay() }
            IslandButton { text: ">>"; onActivated: MprisService.next() }
        }

        RowLayout {
            Layout.fillWidth: true; spacing: 8; visible: root.mode === "context"
            Rectangle { Layout.preferredWidth: 7; Layout.preferredHeight: 7; radius: 3.5; color: Theme.nominal }
            ChamLabel { text: ActivityService.transientTitle; font.pixelSize: Theme.sizeMd }
            ChamLabel {
                Layout.fillWidth: true; text: ActivityService.transientBody
                font.pixelSize: Theme.sizeRead; font.weight: Font.Normal; color: Theme.textSecondary
                horizontalAlignment: Text.AlignRight; elide: Text.ElideRight
            }
        }

        // Herdr waiting alert
        RowLayout {
            Layout.fillWidth: true; spacing: 8; visible: root.mode === "herdr"
            Rectangle { Layout.preferredWidth: 8; Layout.preferredHeight: 8; radius: 4; color: Theme.text }
            ChamLabel {
                Layout.fillWidth: true; font.pixelSize: Theme.sizeMd; font.weight: Font.Normal; elide: Text.ElideRight
                text: ActivityService.topHerdrAgent?.summary || ActivityService.transientTitle || qsTr("Herdr agent needs input")
            }
            IslandButton {
                text: qsTr("JUMP")
                visible: !!ActivityService.topHerdrAgent?.address
                label: qsTr("Jump to %1").arg(ActivityService.topHerdrAgent?.address || "")
                onActivated: {
                    const top = ActivityService.topHerdrAgent
                    if (!top?.address) return
                    HerdrService.jumpToAgent(top.address, true)
                    root.popouts.close()
                }
            }
            IslandButton { text: qsTr("Open"); onActivated: { root.popouts.close(); ActivityService.activateCurrent() } }
        }

        // Recording status
        RowLayout {
            Layout.fillWidth: true; spacing: 8; visible: root.mode === "recording"
            Rectangle { Layout.preferredWidth: 8; Layout.preferredHeight: 8; radius: 4; color: Theme.nominal }
            Text { text: qsTr("RECORDING"); color: Theme.nominal; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold }
            Text { Layout.fillWidth: true; text: AL.fmtTime(ActivityService.recordingSec); color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; font.features: Theme.fontFeatures }
            IslandButton { text: qsTr("Stop"); onActivated: CaptureService.recordToggle("screen") }
        }

        // Timer status
        RowLayout {
            Layout.fillWidth: true; spacing: 8; visible: root.mode === "timer"
            LineIcon { width: 13; height: 13; name: "clock"; color: Theme.textSecondary }
            Text { Layout.fillWidth: true; textFormat: Text.PlainText; text: ActivityService.transientTitle || qsTr("Active timer"); color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; elide: Text.ElideRight }
            Text { text: ActivityService.activeTimerText || "0:00"; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; font.weight: Font.DemiBold; font.features: Theme.fontFeatures }
        }

        // Transfer / volume / charging / workspace fallback
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            visible: root.mode === "transfer" || root.mode === "volume" || root.mode === "charging" || root.mode === "workspace" || root.mode === "idle"
            Text {
                textFormat: Text.PlainText
                text: root.mode === "volume" ? (ActivityService.transientMuted ? "MUTE" : Math.round(ActivityService.transientValue * 100) + "%")
                    : root.mode === "charging" ? ("CHG " + Math.round(ActivityService.transientValue) + "%")
                    : root.mode === "workspace" ? ("WS " + AL.toRoman(ActivityService.transientWs))
                    : root.mode === "transfer" ? (ActivityService.transferState ? ActivityService.transferState.title : ActivityService.transientTitle)
                    : qsTr("No active events")
                color: Theme.text
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; font.features: Theme.fontFeatures
                Layout.fillWidth: true; elide: Text.ElideRight
            }
        }
    }
}
