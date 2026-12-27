pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Effects
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import qs.services
import qs.components
import qs.modules.bento

// BentoOrbHero — sculptural left Arrival centerpiece for BentoMonolith.
// Hosts inkform-ring C-ring, interactive radial seek arc, true circular artwork (or 12h/24h clock),
// frameless transport + subtle shuffle/repeat/source controls, and MEDIA · AUTO · CLOCK switch.
Item {
    id: root
    required property var slab
    required property var panel
    readonly property alias mediaRow: mediaMeta

    readonly property var player: MprisService.activePlayer
    readonly property bool loaded: MprisService.hasPlayer
    readonly property bool playing: MprisService.playing
    readonly property bool showingMedia: ControlCenterService.orbMode === "media"
        || (ControlCenterService.orbMode === "auto" && root.loaded)
    readonly property bool shuffleSupported: !!(player?.canControl && player?.shuffleSupported)
    readonly property bool repeatSupported: !!(player?.canControl && player?.loopSupported)
    readonly property var batt: UPower.displayDevice
    readonly property real battPct: root.batt && root.batt.isPresent
        ? (root.batt.percentage > 1 ? root.batt.percentage / 100 : root.batt.percentage) : -1
    readonly property bool charging: !!root.batt && root.batt.state === UPowerDeviceState.Charging
    readonly property bool fullBat: !!root.batt && root.batt.state === UPowerDeviceState.FullyCharged

    property date now: new Date()
    property bool scrubbing: false
    property real scrubFrac: 0
    readonly property string rawClockFmt: ShellState.layout.clockFormat || "hh:mm"
    readonly property bool use12h: rawClockFmt.indexOf("AP") >= 0 || rawClockFmt.indexOf("ap") >= 0
    readonly property date zonedNow: ChronoService.zoned(root.now)
    readonly property string heroTimeText: {
        if (!root.use12h) return Qt.formatDateTime(root.zonedNow, "HH:mm")
        const h = root.zonedNow.getHours() % 12 || 12
        return h + ":" + String(root.zonedNow.getMinutes()).padStart(2, "0")
    }

    readonly property real mediaFrac: root.loaded && MprisService.length > 0
        ? Math.max(0, Math.min(1, MprisService.position / MprisService.length)) : 0
    readonly property real clockFrac: root.battPct >= 0 ? Math.max(0, Math.min(1, root.battPct))
        : (SystemStats.cpuAvailable ? Math.max(0, Math.min(1, SystemStats.cpu)) : 0)
    readonly property real ringProgress: root.showingMedia ? (root.scrubbing ? root.scrubFrac : root.mediaFrac) : root.clockFrac

    function fmtTime(sec) {
        const t = Math.max(0, Math.floor(sec || 0))
        const m = Math.floor(t / 60), s = String(t % 60).padStart(2, "0")
        return m < 60 ? m + ":" + s : Math.floor(m / 60) + ":" + String(m % 60).padStart(2, "0") + ":" + s
    }
    function playerName(item) { return item?.identity || item?.desktopEntry || qsTr("Media") }

    component OrbGlyphBtn: Item {
        id: gbtn
        required property string iconName
        required property string actionName
        property bool active: false
        property real iconPx: 13
        signal activated()
        implicitWidth: 26; implicitHeight: 26
        scale: Theme.reducedMotion ? 1.0 : (ghit.pressed ? 0.90 : 1.0)
        Behavior on scale { NumberAnimation { duration: Theme.animMs(100); easing.type: Easing.OutCubic } }
        Rectangle {
            anchors.centerIn: parent; width: 26; height: 26; radius: 13
            color: gbtn.active ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16)
                 : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, ghit.pressed ? 0.72 : ghit.containsMouse ? 0.45 : 0.0)
            border.width: ghit.activeFocus ? 1 : 0; border.color: Theme.signal
            Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
        }
        LineIcon {
            anchors.centerIn: parent; width: gbtn.iconPx; height: gbtn.iconPx; name: gbtn.iconName
            color: !gbtn.enabled ? Theme.muted : gbtn.active ? Theme.signal : (ghit.containsMouse ? Theme.text : Theme.textSecondary)
        }
        PanelAction {
            id: ghit; anchors.fill: parent; hoverEnabled: true; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            label: gbtn.actionName; onActivated: gbtn.activated()
        }
    }

    Timer { interval: 15000; repeat: true; running: root.visible && !root.showingMedia; onTriggered: root.now = new Date() }
    onVisibleChanged: if (visible) now = new Date()

    ColumnLayout {
        anchors { fill: parent; topMargin: 2; bottomMargin: 2 }
        spacing: 6

        Item { Layout.fillHeight: true; Layout.maximumHeight: 14 }

        // Arrival C-ring + interactive radial progress arc + circular album art / clock
        Item {
            id: orbStage
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 228; Layout.preferredHeight: 228

            HoverHandler { id: orbHover; enabled: root.visible && !Theme.reducedMotion; blocking: false }
            readonly property point _slabPtr: root.slab && root.slab.ptrInk
                ? root.slab.mapToItem(orbStage, root.slab.ptrInk.pointerPos.x, root.slab.ptrInk.pointerPos.y)
                : Qt.point(-999, -999)
            readonly property real _orbMouseStr: Math.max(orbHover.hovered ? 0.85 : 0.0, root.slab && root.slab.ptrInk
                ? Math.min(1.0, root.slab.ptrInk.pointerStrength * (((ShellState.layout || {}).pointerInk || "subtle") === "lively" ? 1.25 : 1.0))
                : 0.0)

            ArrivalRing {
                coveredCenter: true; haloFloor: 0   // the panel is the backdrop: a halo cut off at this small square shows as a box
                id: ringShader; anchors.fill: parent
                visible: root.visible && root.panel.visible !== false && !Theme.reducedMotion
                Accessible.ignored: true
                readonly property vector2d res: Qt.vector2d(width, height)
                ringCenter: Qt.vector2d(width * 0.5, height * 0.5)
                ringRadius: 82.0 + (root.showingMedia && root.playing ? 2.5 : 0.0)
                sourceTime: root.slab ? root.slab.inkTime : 0
                readonly property real ringAlpha: 0.96
                readonly property real mouseStrength: orbStage._orbMouseStr
                readonly property vector2d mousePos: orbHover.hovered ? Qt.vector2d(orbHover.point.position.x, orbHover.point.position.y) : Qt.vector2d(orbStage._slabPtr.x, orbStage._slabPtr.y)
                readonly property vector2d mouseVel: root.slab && root.slab.ptrInk ? root.slab.ptrInk.pointerVel : Qt.vector2d(0, 0)
                readonly property color baseColor: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.0)
                readonly property color inkColor: Theme.text; readonly property color primaryColor: Theme.prismPrimary
                readonly property color secondaryColor: Theme.prismSecondary; readonly property color tertiaryColor: Theme.prismTertiary
                readonly property real hasBgTex: root.slab && root.slab.inkWallTex && root.slab.inkWallTex.ready ? 1.0 : 0.0
                readonly property var bgTex: root.slab ? root.slab.inkWallTex : null
            }

            Rectangle {
                visible: !ringShader.visible; anchors.centerIn: parent; width: 164; height: 164; radius: 82
                color: "transparent"; border.width: 2; border.color: Theme.prismPrimary; Accessible.ignored: true
            }

            Shape {
                anchors.fill: parent; preferredRendererType: Shape.CurveRenderer; Accessible.ignored: true
                ShapePath {
                    fillColor: "transparent"; strokeColor: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.32); strokeWidth: 1.5
                    PathAngleArc { centerX: 114; centerY: 114; radiusX: 55; radiusY: 55; startAngle: -90; sweepAngle: 360 }
                }
                ShapePath {
                    fillColor: "transparent"; strokeColor: Theme.signal; strokeWidth: root.scrubbing || arcScrub.ringHovered ? 3.0 : 2.2; capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: 114; centerY: 114; radiusX: 55; radiusY: 55; startAngle: -90
                        sweepAngle: Math.max(2, Math.min(359.5, 360 * root.ringProgress))
                        Behavior on sweepAngle { enabled: !root.scrubbing; NumberAnimation { duration: Theme.animMs(240); easing.type: Easing.OutCubic } }
                    }
                }
            }

            // Glowing tip handle when hovering or scrubbing the radial ring
            Rectangle {
                readonly property real ang: (-90 + 360 * root.ringProgress) * Math.PI / 180
                x: Math.round(114 + 55 * Math.cos(ang) - width / 2)
                y: Math.round(114 + 55 * Math.sin(ang) - height / 2)
                width: root.scrubbing ? 9 : 7; height: width; radius: width / 2
                color: Theme.text; border.width: 1.5; border.color: Theme.signal
                opacity: root.showingMedia && root.loaded && MprisService.canSeek && (arcScrub.ringHovered || root.scrubbing) ? 1.0 : 0.0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: Theme.animMs(120) } }
                Accessible.ignored: true
            }

            MouseArea {
                id: arcScrub; anchors.fill: parent; z: 1; hoverEnabled: true
                enabled: root.showingMedia && root.loaded && MprisService.canSeek && MprisService.length > 0
                property bool ringHovered: false
                cursorShape: ringHovered || root.scrubbing ? Qt.PointingHandCursor : Qt.ArrowCursor
                function fracAt(mx, my) {
                    const dx = mx - 114, dy = my - 114, r = Math.hypot(dx, dy)
                    const deg = ((Math.atan2(dy, dx) * 180 / Math.PI) + 90 + 360) % 360
                    return { inRing: r >= 44 && r <= 72, frac: deg / 360 }
                }
                onExited: ringHovered = false
                onPressed: m => {
                    const p = fracAt(m.x, m.y)
                    if (!p.inRing) { m.accepted = false; return }
                    root.scrubbing = true; root.scrubFrac = p.frac
                }
                onPositionChanged: m => {
                    const p = fracAt(m.x, m.y)
                    ringHovered = p.inRing
                    if (root.scrubbing) root.scrubFrac = p.frac
                }
                onReleased: { if (root.scrubbing) { root.scrubbing = false; MprisService.seekTo(root.scrubFrac * MprisService.length) } }
                onCanceled: root.scrubbing = false
            }

            // Media Core: true circular masked album art (z: 2 sits cleanly inside the radial ring)
            Item {
                id: artCore; anchors.centerIn: parent; z: 2; width: 86; height: 86
                visible: opacity > 0.01; opacity: root.showingMedia ? 1 : 0; scale: root.showingMedia ? 1.0 : 0.92
                Behavior on opacity { NumberAnimation { duration: Theme.animMs(200); easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }

                Item {
                    id: artSrc; anchors.fill: parent; visible: false; layer.enabled: true
                    Rectangle { anchors.fill: parent; color: Theme.surface }
                    Image {
                        id: coverImg; anchors.fill: parent; source: root.loaded ? MprisService.artUrl : ""
                        cache: true; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(320, 320)
                        opacity: status === Image.Ready ? 1.0 : 0.0
                        Behavior on opacity { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }
                    }
                    LineIcon { anchors.centerIn: parent; width: 22; height: 22; visible: coverImg.opacity < 0.99; name: "note"; color: Theme.textSecondary }
                }
                Rectangle { id: circleMask; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true; antialiasing: true }
                MultiEffect { anchors.fill: parent; source: artSrc; maskEnabled: true; maskSource: circleMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
                Rectangle { anchors.fill: parent; radius: width / 2; color: "transparent"; border.width: 1; border.color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.7) }
                PanelAction { anchors.fill: parent; label: qsTr("Open Inkform Music"); cursorShape: Qt.PointingHandCursor; onActivated: { root.panel.requestClose(); Ui.musicOpen = true } }
            }

            // Clock Core: true 12h/24h sculptural tabular clock
            ColumnLayout {
                anchors.centerIn: parent; z: 2; spacing: 1
                visible: opacity > 0.01; opacity: !root.showingMedia ? 1 : 0; scale: !root.showingMedia ? 1.0 : 0.92
                Behavior on opacity { NumberAnimation { duration: Theme.animMs(200); easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
                BentoLabel {
                    Layout.alignment: Qt.AlignHCenter; text: root.heroTimeText
                    Layout.maximumWidth: 92; horizontalAlignment: Text.AlignHCenter; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 8   // stays inside the 110 px ring
                    font.family: Theme.fontDisplay; font.pixelSize: Math.round(Theme.sizeXl * 1.48); font.weight: Font.Bold; color: Theme.text
                }
                BentoLabel {
                    Layout.alignment: Qt.AlignHCenter; Layout.maximumWidth: 88; horizontalAlignment: Text.AlignHCenter; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 8
                    text: Qt.formatDate(root.zonedNow, "ddd dd MMM").toUpperCase()
                        + (root.use12h ? " · " + Qt.formatDateTime(root.zonedNow, "AP") : "")
                    font.pixelSize: Theme.sizeXs; color: Theme.textSecondary
                }
            }
        }

        // Media metadata & frameless transport
        ColumnLayout {
            id: mediaMeta; visible: root.showingMedia; Layout.fillWidth: true; spacing: 6
            BentoLabel {
                Layout.fillWidth: true; Layout.leftMargin: 12; Layout.rightMargin: 12; horizontalAlignment: Text.AlignHCenter
                text: root.loaded ? (MprisService.title || qsTr("Untitled track")) : qsTr("Nothing playing")
                font.pixelSize: Theme.sizeLg; font.weight: Font.DemiBold; color: Theme.text; maximumLineCount: 1; elide: Text.ElideRight
            }
            BentoLabel {
                Layout.fillWidth: true; Layout.leftMargin: 12; Layout.rightMargin: 12; horizontalAlignment: Text.AlignHCenter
                text: root.loaded
                    ? ([MprisService.artist || root.playerName(root.player),
                        MprisService.length > 0 ? root.fmtTime(root.scrubbing ? root.scrubFrac * MprisService.length : MprisService.position) + " / " + root.fmtTime(MprisService.length) : ""]
                        .filter(Boolean).join(" · "))
                    : qsTr("Start playback to see live artwork")
                font.pixelSize: Theme.sizeXs; color: root.scrubbing ? Theme.signal : Theme.textSecondary; maximumLineCount: 1; elide: Text.ElideRight
            }
            RowLayout {
                Layout.alignment: Qt.AlignHCenter; spacing: 10
                OrbGlyphBtn { iconName: "prev"; actionName: qsTr("Previous track"); enabled: !!root.player?.canGoPrevious; onActivated: { root.slab.burstAt(playOrb, 22); MprisService.previous() } }
                OrbGlyphBtn { visible: MprisService.canSeek; iconName: "back"; actionName: qsTr("Back ten seconds"); onActivated: MprisService.seek(-10) }
                BentoMediaButton {
                    id: playOrb; primary: true; implicitWidth: 36; implicitHeight: 36; radius: 18
                    iconName: root.playing ? "pause" : "play"; label: root.playing ? qsTr("PAUSE") : qsTr("PLAY"); actionName: root.playing ? qsTr("Pause") : qsTr("Play")
                    enabled: !!root.player?.canTogglePlaying; onActivated: { root.slab.burstAt(playOrb, 38); MprisService.togglePlay() }
                }
                OrbGlyphBtn { visible: MprisService.canSeek; iconName: "fwd"; actionName: qsTr("Forward ten seconds"); onActivated: MprisService.seek(10) }
                OrbGlyphBtn { iconName: "next"; actionName: qsTr("Next track"); enabled: !!root.player?.canGoNext; onActivated: { root.slab.burstAt(playOrb, 22); MprisService.next() } }
            }
            RowLayout {
                visible: root.loaded && (root.shuffleSupported || root.repeatSupported || MprisService.players.length > 1)
                Layout.alignment: Qt.AlignHCenter; spacing: 8
                OrbGlyphBtn { visible: root.shuffleSupported; iconName: "shuffle"; iconPx: 11; active: MprisService.shuffle; actionName: qsTr("Toggle shuffle"); onActivated: MprisService.toggleShuffle() }
                OrbGlyphBtn {
                    visible: root.repeatSupported; iconPx: 11
                    iconName: MprisService.loopStatus === MprisLoopState.Track ? "repeatOne" : "repeat"
                    active: MprisService.loopStatus !== MprisLoopState.None
                    actionName: qsTr("Cycle repeat mode"); onActivated: MprisService.cycleLoop()
                }
                BentoLabel {
                    visible: MprisService.players.length > 1
                    text: root.playerName(root.player).slice(0, 12).toUpperCase() + " ›"
                    font.pixelSize: Theme.sizeXs; color: playerSwitchHit.containsMouse ? Theme.text : Theme.textSecondary
                    PanelAction {
                        id: playerSwitchHit; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        label: qsTr("Cycle media player source")
                        onActivated: {
                            const ps = MprisService.players; if (ps.length < 2) return
                            const i = ps.indexOf(root.player)
                            MprisService.select(ps[(i + 1) % ps.length])
                        }
                    }
                }
            }
            Loader {
                active: root.playing && root.visible && root.showingMedia; visible: active
                Layout.fillWidth: true; Layout.leftMargin: 28; Layout.rightMargin: 28; Layout.preferredHeight: active ? 16 : 0
                sourceComponent: SpectrumVis { implicitHeight: 16; wanted: root.visible && root.panel.visible && root.playing && root.showingMedia }
            }
        }

        // Clock mode quiet status + quick agenda link
        ColumnLayout {
            visible: !root.showingMedia; Layout.fillWidth: true; Layout.alignment: Qt.AlignHCenter; spacing: 4
            BentoLabel {
                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
                text: (root.battPct >= 0
                        ? qsTr("BAT %1% · %2").arg(Math.round(root.battPct * 100)).arg(root.charging ? "CHARGING" : root.fullBat ? "FULL" : BatteryWatch.discharging ? "ON BATT" : "ON AC")
                        : qsTr("AC · CPU %1% · MEM %2%").arg(SystemStats.cpuAvailable ? Math.round(SystemStats.cpu * 100) : 0).arg(SystemStats.memTotalGiB > 0 ? Math.round(SystemStats.mem * 100) : 0))
                font.pixelSize: Theme.sizeXs; color: Theme.textSecondary
            }
            BentoLabel {
                id: clockAgendaLink; visible: ControlCenterService.calendarPath.length > 0
                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: qsTr("AGENDA ›")
                font.pixelSize: Theme.sizeXs; color: clockAgendaHit.containsMouse || clockAgendaHit.activeFocus ? Theme.signal : Theme.muted
                PanelAction {
                    id: clockAgendaHit; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    label: qsTr("Open calendar agenda")
                    onActivated: root.panel.openAgenda(Ui.noteDay ? new Date(Ui.noteDay + "T12:00:00") : root.zonedNow, clockAgendaHit)
                }
            }
        }

        Item { Layout.fillHeight: true }

        // Quiet hero focus toggle: MEDIA · AUTO · CLOCK (marks active lock vs live AUTO clearly)
        RowLayout {
            Layout.alignment: Qt.AlignHCenter; spacing: 10
            readonly property string mode: ControlCenterService.orbMode
            BentoLabel {
                text: (parent.mode === "media" ? "● " : "") + qsTr("MEDIA")
                font.pixelSize: Theme.sizeXs; font.weight: root.showingMedia ? Font.Bold : Font.Medium
                color: parent.mode === "media" ? Theme.signal : root.showingMedia ? Theme.text : (mediaHit.containsMouse ? Theme.text : Theme.muted)
                PanelAction { id: mediaHit; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; label: qsTr("Focus media artwork in Arrival orb"); onActivated: { ControlCenterService.setOrbMode("media"); root.slab.burstAt(parent, 20) } }
            }
            BentoLabel {
                text: parent.mode === "auto" ? qsTr("● AUTO") : qsTr("AUTO")
                font.pixelSize: Theme.sizeXs; font.weight: parent.mode === "auto" ? Font.Bold : Font.Medium
                color: parent.mode === "auto" ? Theme.signal : (autoHit.containsMouse ? Theme.text : Theme.muted)
                PanelAction { id: autoHit; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; label: qsTr("Automatic media or clock orb focus"); onActivated: { ControlCenterService.setOrbMode("auto"); root.slab.burstAt(parent, 20) } }
            }
            BentoLabel {
                text: (parent.mode === "clock" ? "● " : "") + qsTr("CLOCK")
                font.pixelSize: Theme.sizeXs; font.weight: !root.showingMedia ? Font.Bold : Font.Medium
                color: parent.mode === "clock" ? Theme.signal : !root.showingMedia ? Theme.text : (clockHit.containsMouse ? Theme.text : Theme.muted)
                PanelAction { id: clockHit; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; label: qsTr("Focus clock in Arrival orb"); onActivated: { ControlCenterService.setOrbMode("clock"); root.slab.burstAt(parent, 20) } }
            }
        }
    }
}
