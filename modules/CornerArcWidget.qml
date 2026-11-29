pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import qs.services
import qs.components
import qs.modules.arc

// CornerArcWidget (CHAM-22) — True Sculpted CMF/Nothing Quarter-Circle Hardware Instrument.
//   • True quarter-circle Canvas chassis (r=128px docked, r=330px expanded + r=348px dashed vernier orbit arc)
//   • Deterministic bar clearance (ExclusionMode.Ignore + topBarReservedHeight / bottomBarReservedHeight margins)
//   • Curved radial mode pills (COMP / CHRONO / VINYL / CAL / NOTIF) arranged along the 90° outer arc
//   • 5 spacious hardware faces: Composite (68px spinning vinyl + dot-matrix clock + [DOY|WK] + weather + transport),
//     Chrono (Clock/Weather/Stopwatch/Pomodoro), Vinyl (148px rotating record), Calendar (24×20px cells), Notifs.
//   • Strictly refcounted WeatherService, RotationAnimator active only while playing, zero hardcoded hex.
PanelWindow {
    id: arcWin

    readonly property var acfg: (ShellState.geometry && ShellState.geometry.cornerArc) || ({})
    readonly property bool enabledArc: acfg.enabled === true
    readonly property string corner: acfg.corner || "bottom-right"     // bottom-right | bottom-left | top-right | top-left
    readonly property string persistMode: acfg.mode || "hover-peek"    // docked | hover-peek | pinned
    readonly property bool isBottom: corner.indexOf("bottom") === 0
    readonly property bool isRight: corner.indexOf("right") >= 0

    readonly property var faces: ["composite", "chrono", "vinyl", "calendar", "notifications"]
    readonly property var faceLabels: ({ composite: "COMP", chrono: "CHRONO", vinyl: "VINYL", calendar: "CAL", notifications: "NOTIF" })
    readonly property string cfgDefaultFace: acfg.defaultFace || "composite"
    property int faceIndex: Math.max(0, faces.indexOf(cfgDefaultFace))
    onCfgDefaultFaceChanged: { const i = faces.indexOf(cfgDefaultFace); if (i >= 0) faceIndex = i }
    readonly property string activeFace: faces[faceIndex] || "composite"

    property string chronoSub: "clock"        // clock | stopwatch | timer
    property int calMonthOffset: 0

    // Smart hover-expand + auto-pin state machine
    property bool hovered: arcHover.hovered
    property bool hoverExpanded: false
    property bool userPinned: false
    readonly property bool isExpanded: persistMode === "pinned"
                                    || (persistMode === "hover-peek" && (hoverExpanded || userPinned || ChronoService.tmFinished))

    readonly property real rDocked: 128
    readonly property real rExpanded: 330
    property real liveRadius: isExpanded ? rExpanded : rDocked
    Behavior on liveRadius { NumberAnimation { duration: Theme.animMs(240); easing.type: Easing.OutCubic } }
    readonly property real expandFrac: Math.max(0, Math.min(1, (liveRadius - rDocked) / (rExpanded - rDocked)))

    // Corner geometry angles in Canvas coords (0°=East, 90°=South, 180°=West, 270°=North)
    readonly property real cornerCx: isRight ? width : 0
    readonly property real cornerCy: isBottom ? height : 0
    readonly property real arcStart: (isBottom && isRight) ? Math.PI
                                   : (isBottom && !isRight) ? (Math.PI * 1.5)
                                   : (!isBottom && !isRight) ? 0
                                   : (Math.PI * 0.5)
    readonly property real arcEnd: arcStart + Math.PI * 0.5

    // Live clock & calendar telemetry (ticks 1Hz only while visible)
    property date nowDate: new Date()
    readonly property string hhmm: String(nowDate.getHours()).padStart(2, "0") + ":" + String(nowDate.getMinutes()).padStart(2, "0")
    readonly property string secStr: String(nowDate.getSeconds()).padStart(2, "0")
    readonly property real secFrac: nowDate.getSeconds() / 59.0
    readonly property int dayOfYear: {
        const start = new Date(nowDate.getFullYear(), 0, 0)
        return Math.floor((nowDate - start) / 86400000)
    }
    readonly property int weekNum: Math.max(1, Math.ceil((dayOfYear + new Date(nowDate.getFullYear(), 0, 1).getDay()) / 7))
    readonly property var player: {
        const ps = Mpris.players.values
        return ps.find(p => p.isPlaying) || ps[0] || null
    }
    readonly property bool mediaPlaying: player !== null && Boolean(player.isPlaying)
    readonly property real trackProg: (player && player.length > 0) ? Math.max(0, Math.min(1, player.position / player.length)) : 0
    readonly property real orbitIndicatorFrac: (ChronoService.tmRunning || ChronoService.tmRemainingMs < ChronoService.tmDurationMs)
                                             ? ChronoService.tmProgress
                                             : (activeFace === "vinyl" && trackProg > 0 ? trackProg : secFrac)

    // Strict WeatherService refcounting on visibility
    property bool _weatherHeld: false
    function _syncWeatherRef() {
        if (enabledArc && !_weatherHeld) { WeatherService.users++; _weatherHeld = true }
        else if (!enabledArc && _weatherHeld) { WeatherService.users = Math.max(0, WeatherService.users - 1); _weatherHeld = false }
    }
    Component.onCompleted: _syncWeatherRef()
    onEnabledArcChanged: _syncWeatherRef()
    Component.onDestruction: {
        if (_weatherHeld) { WeatherService.users = Math.max(0, WeatherService.users - 1); _weatherHeld = false }
    }

    Timer {
        interval: 1000; repeat: true; running: arcWin.visible
        onTriggered: { arcWin.nowDate = new Date(); arcCanvas.requestPaint() }
    }

    // Hover dwell (100ms open, 440ms linger retract)
    onHoveredChanged: {
        if (persistMode !== "hover-peek") return
        if (hovered) {
            retractTimer.stop()
            if (!hoverExpanded) dwellTimer.restart()
        } else {
            dwellTimer.stop()
            if (hoverExpanded && !userPinned) retractTimer.restart()
        }
    }
    Timer { id: dwellTimer; interval: 100; onTriggered: if (arcWin.hovered) arcWin.hoverExpanded = true }
    Timer { id: retractTimer; interval: 440; onTriggered: if (!arcWin.hovered && !arcWin.userPinned) arcWin.hoverExpanded = false }

    function markInteracted() {
        if (persistMode === "hover-peek") {
            userPinned = true
            hoverExpanded = true
        }
    }

    visible: enabledArc
    exclusionMode: ExclusionMode.Ignore
    anchors {
        bottom: isBottom
        top: !isBottom
        right: isRight
        left: !isRight
    }
    // CHAM-23: with a bezel the arc springs from the inner cutout vertex instead of floating over a rail or bar
    margins {
        // CH-A11: in TABS the bar's islands rise frameTabRestDepth from the rim, so the arc clears them too
        top: !isBottom ? (ShellState.barInFrame("top") ? ShellState.bezelRimTop + (ShellState.frameModeOf("top") === "tabs" ? ShellState.frameTabRestDepth("top") : 0) : Math.max(ShellState.topBarReservedHeight, ShellState.bezelRimTop)) : 0
        bottom: isBottom ? (ShellState.barInFrame("bottom") ? ShellState.bezelRimBottom + (ShellState.frameModeOf("bottom") === "tabs" ? ShellState.frameTabRestDepth("bottom") : 0) : Math.max(ShellState.bottomBarReservedHeight, ShellState.bezelRimBottom)) : 0
        left: !isRight ? ShellState.bezelWidth : 0
        right: isRight ? ShellState.bezelWidth : 0
    }
    implicitWidth: 374
    implicitHeight: 374
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-corner-arc"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Dynamic Wayland click-through input mask hugging only the active quarter-circle bounding box
    mask: Region {
        Region { item: hitBox }
    }

    // Repaint triggers for quarter-circle hardware Canvas
    onLiveRadiusChanged: arcCanvas.requestPaint()
    onCornerChanged: arcCanvas.requestPaint()
    onActiveFaceChanged: arcCanvas.requestPaint()
    onUserPinnedChanged: arcCanvas.requestPaint()
    Connections { target: ChronoService; enabled: arcWin.visible; function onTmRemainingMsChanged() { arcCanvas.requestPaint() } function onTmFinishedChanged() { arcCanvas.requestPaint() } }
    Connections { target: Theme; enabled: arcWin.visible; function onBaseChanged() { arcCanvas.requestPaint() } function onSignalChanged() { arcCanvas.requestPaint() } function onHairlineChanged() { arcCanvas.requestPaint() } }

    component Mono: Text {
        color: Theme.text
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeXs
        font.weight: Font.Bold
        font.letterSpacing: 0.6
    }

    component PillBtn: Rectangle {
        id: pb
        property string label: ""
        property bool active: false
        property bool accent: false
        signal tapped()
        implicitWidth: Math.max(28, pbTxt.implicitWidth + 12)
        implicitHeight: 20
        color: active ? Theme.signal : (pbMa.containsMouse ? Theme.elevated : Theme.surface)
        border.width: 1
        border.color: (active || accent) ? Theme.signal : Theme.hairline
        Mono {
            id: pbTxt
            anchors.centerIn: parent
            text: pb.label
            color: pb.active ? Theme.base : (pb.accent ? Theme.signal : Theme.text)
            font.pixelSize: Theme.sizeXs
        }
        MouseArea {
            id: pbMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: { arcWin.markInteracted(); pb.tapped() }
        }
    }

    // Active hit-test & hover region hugging the quarter-circle + outer vernier orbit
    Item {
        id: hitBox
        width: Math.min(arcWin.width, Math.round(arcWin.liveRadius) + 26)
        height: Math.min(arcWin.height, Math.round(arcWin.liveRadius) + 26)
        x: arcWin.isRight ? (arcWin.width - width) : 0
        y: arcWin.isBottom ? (arcWin.height - height) : 0

        HoverHandler { id: arcHover }

        // Unmodified mouse wheel cycles the 5 faces (or dials Pomodoro minutes when in Chrono -> Timer)
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: (e) => {
                const dir = e.angleDelta.y > 0 ? -1 : 1
                if (arcWin.isExpanded && arcWin.activeFace === "chrono" && arcWin.chronoSub === "timer" && !ChronoService.tmRunning) {
                    ChronoService.tmAdjustMinutes(-dir)
                    arcWin.markInteracted()
                    return
                }
                arcWin.faceIndex = (arcWin.faceIndex + dir + arcWin.faces.length) % arcWin.faces.length
                if (arcWin.isExpanded) arcWin.markInteracted()
            }
        }
    }

    // ── TRUE QUARTER-CIRCLE HARDWARE CHASSIS + r=348px DASHED VERNIER ORBIT ARC ────────────────
    Canvas {
        id: arcCanvas
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.clearRect(0, 0, width, height)
            if (width <= 0 || height <= 0) return

            const cx = arcWin.cornerCx
            const cy = arcWin.cornerCy
            const r = arcWin.liveRadius
            const a0 = arcWin.arcStart
            const a1 = arcWin.arcEnd
            const ex = arcWin.expandFrac

            // 1. Secondary outer dashed vernier orbit arc (r = liveRadius + 18px -> 348px when expanded)
            const rOrb = r + (10 + 8 * ex)
            ctx.save()
            ctx.setLineDash([5, 5])
            ctx.beginPath()
            ctx.arc(cx, cy, rOrb, a0 + 0.03, a1 - 0.03, false)
            ctx.strokeStyle = String(Theme.muted)
            ctx.globalAlpha = 0.42 + 0.20 * ex
            ctx.lineWidth = 1
            ctx.stroke()
            ctx.restore()

            // Radial vernier calibration tick marks along the outer orbit
            const ticks = ex > 0.35 ? 24 : 10
            ctx.strokeStyle = String(Theme.muted)
            ctx.globalAlpha = 0.55
            ctx.lineWidth = 1
            ctx.beginPath()
            for (let i = 1; i < ticks; i++) {
                const rad = a0 + (a1 - a0) * (i / ticks)
                const maj = (i % 4 === 0)
                const r0 = rOrb - (maj ? 6 : 3)
                const r1 = rOrb + (maj ? 4 : 1.5)
                ctx.moveTo(cx + Math.cos(rad) * r0, cy + Math.sin(rad) * r0)
                ctx.lineTo(cx + Math.cos(rad) * r1, cy + Math.sin(rad) * r1)
            }
            ctx.stroke()

            // Vernier numeric stamps ("0.21", "0.41", "0.61", "0.81") along outer orbit when expanded
            if (ex > 0.65) {
                ctx.globalAlpha = 0.65 * ex
                ctx.fillStyle = String(Theme.muted)
                ctx.font = "bold 9px 'JetBrains Mono'"
                ctx.textAlign = "center"
                ctx.textBaseline = "middle"
                const stamps = [{ u: 0.21, t: "0.21" }, { u: 0.41, t: "0.41" }, { u: 0.61, t: "0.61" }, { u: 0.81, t: "0.81" }]
                for (let s = 0; s < stamps.length; s++) {
                    const rad = a0 + (a1 - a0) * stamps[s].u
                    const lx = cx + Math.cos(rad) * (rOrb + 13)
                    const ly = cy + Math.sin(rad) * (rOrb + 13)
                    ctx.fillText(stamps[s].t, lx, ly)
                }
            }
            ctx.globalAlpha = 1.0

            // Live vermilion progress arc & sliding radial indicator pip along the dashed vernier orbit
            const indFrac = arcWin.orbitIndicatorFrac
            const indRad = a0 + 0.04 + (a1 - a0 - 0.08) * indFrac
            if (ChronoService.tmRunning || ChronoService.tmRemainingMs < ChronoService.tmDurationMs || (arcWin.activeFace === "vinyl" && arcWin.trackProg > 0)) {
                ctx.beginPath()
                ctx.arc(cx, cy, rOrb, a0 + 0.04, indRad, false)
                ctx.strokeStyle = String(Theme.signal)
                ctx.lineWidth = 2.5
                ctx.stroke()
            }
            const pipX = cx + Math.cos(indRad) * rOrb
            const pipY = cy + Math.sin(indRad) * rOrb
            ctx.beginPath()
            ctx.arc(pipX, pipY, ex > 0.4 ? 4.2 : 3.0, 0, Math.PI * 2)
            ctx.fillStyle = String(Theme.signal)
            ctx.fill()
            ctx.strokeStyle = String(Theme.base)
            ctx.lineWidth = 1.2
            ctx.stroke()

            // 2. Solid sculpted matte carbon quarter-circle chassis (r = 330px expanded / 128px docked)
            ctx.beginPath()
            ctx.moveTo(cx, cy)
            ctx.arc(cx, cy, r, a0, a1, false)
            ctx.closePath()
            ctx.fillStyle = String(Theme.base)
            ctx.globalAlpha = 0.94
            ctx.fill()
            ctx.globalAlpha = 1.0

            // 3. Crisp 1.5px outer quarter-disc perimeter rim
            ctx.beginPath()
            ctx.arc(cx, cy, r - 0.75, a0, a1, false)
            ctx.strokeStyle = ChronoService.tmFinished ? String(Theme.signal) : String(Theme.hairline)
            ctx.lineWidth = ChronoService.tmFinished ? 2.2 : 1.5
            ctx.stroke()

            // 4. Inner concentric mechanical track rings framing the radial mode rail & inner dial
            if (ex > 0.25) {
                // Mode-pill rail separator arc (r = 282px)
                ctx.beginPath()
                ctx.arc(cx, cy, r - 48, a0 + 0.04, a1 - 0.04, false)
                ctx.strokeStyle = String(Theme.hairline)
                ctx.globalAlpha = 0.34 * ex
                ctx.lineWidth = 1
                ctx.stroke()

                // Subtle inner recessed sector ring (r = 164px)
                ctx.beginPath()
                ctx.arc(cx, cy, r * 0.50, a0 + 0.06, a1 - 0.06, false)
                ctx.strokeStyle = String(Theme.hairline)
                ctx.globalAlpha = 0.22 * ex
                ctx.lineWidth = 1
                ctx.stroke()
                ctx.globalAlpha = 1.0
            }
        }
    }

    // ── CURVED RADIAL MODE PILLS ALONG THE 90° ARC (r = 304px — crisp & legible!) ──────────────
    Repeater {
        model: arcWin.faces
        Item {
            id: arcPill
            required property string modelData
            required property int index
            readonly property bool on: arcWin.faceIndex === index
            readonly property real u: (index + 0.5) / arcWin.faces.length
            readonly property real rad: arcWin.arcStart + 0.08 + (arcWin.arcEnd - arcWin.arcStart - 0.16) * u
            readonly property real pr: arcWin.liveRadius - 24
            readonly property real px: arcWin.cornerCx + Math.cos(rad) * pr
            readonly property real py: arcWin.cornerCy + Math.sin(rad) * pr

            visible: arcWin.expandFrac > 0.55
            opacity: Math.max(0, (arcWin.expandFrac - 0.55) / 0.45)
            width: Math.max(38, pLbl.implicitWidth + 10)
            height: 18
            x: Math.round(Math.max(4, Math.min(arcWin.width - width - 4, px - width * 0.5)))
            y: Math.round(Math.max(4, Math.min(arcWin.height - height - 4, py - height * 0.5)))

            Rectangle {
                anchors.fill: parent
                color: arcPill.on ? Theme.signal : (apMa.containsMouse ? Theme.elevated : Theme.surface)
                border.width: 1
                border.color: arcPill.on ? Theme.signal : Theme.hairline
                Mono {
                    id: pLbl
                    anchors.centerIn: parent
                    text: arcWin.faceLabels[arcPill.modelData]
                    color: arcPill.on ? Theme.base : Theme.textSecondary
                    font.pixelSize: Theme.sizeXs
                }
            }
            MouseArea {
                id: apMa; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { arcWin.markInteracted(); arcWin.faceIndex = arcPill.index }
            }
        }
    }

    // ── RESTING COMPACT DOCKED FACE (r = 128px) ────────────────────────────────────────────────
    Item {
        visible: arcWin.expandFrac < 0.35
        opacity: Math.max(0, 1 - arcWin.expandFrac * 3.0)
        width: 108; height: 102
        x: arcWin.isRight ? (arcWin.width - width - 10) : 10
        y: arcWin.isBottom ? (arcWin.height - height - 10) : 10

        Column {
            anchors.right: arcWin.isRight ? parent.right : undefined
            anchors.left: !arcWin.isRight ? parent.left : undefined
            anchors.bottom: arcWin.isBottom ? parent.bottom : undefined
            anchors.top: !arcWin.isBottom ? parent.top : undefined
            spacing: 5

            Row {
                anchors.right: arcWin.isRight ? parent.right : undefined
                spacing: 6
                // Mini spinning vinyl dot when music plays
                Rectangle {
                    visible: arcWin.mediaPlaying
                    width: 12; height: 12; radius: 6
                    color: Theme.surface; border.width: 1; border.color: Theme.signal
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle { anchors.centerIn: parent; width: 4; height: 4; radius: 2; color: Theme.signal }
                    RotationAnimator on rotation {
                        from: 0; to: 360; duration: 3000; loops: Animation.Infinite
                        running: !Theme.reducedMotion && arcWin.visible && arcWin.expandFrac < 0.35 && arcWin.mediaPlaying
                    }
                }
                Rectangle {
                    visible: !arcWin.mediaPlaying
                    width: 7; height: 7; radius: 3.5
                    color: (NotificationService.unreadCount > 0 || ChronoService.tmFinished) ? Theme.signal
                         : ChronoService.anyActive ? Theme.nominal : Theme.muted
                    anchors.verticalCenter: parent.verticalCenter
                }
                Mono {
                    text: NotificationService.unreadCount > 0
                        ? ("NTF " + String(NotificationService.unreadCount).padStart(2, "0"))
                        : ChronoService.tmRunning ? "TMR"
                        : (Math.round(WeatherService.temperature) + "°C")
                    color: NotificationService.unreadCount > 0 ? Theme.signal : Theme.textSecondary
                }
            }

            DotMatrixText {
                anchors.right: arcWin.isRight ? parent.right : undefined
                text: ChronoService.tmRunning ? ChronoService.formatCountdown(ChronoService.tmRemainingMs) : arcWin.hhmm
                dotSize: 2.6; dotGap: 1.3; charGap: 3.5
                color: ChronoService.tmFinished ? Theme.signal : Theme.text
            }

            Mono {
                anchors.right: arcWin.isRight ? parent.right : undefined
                text: "[" + arcWin.dayOfYear + " | " + String(arcWin.weekNum).padStart(2, "0") + "]"
                color: Theme.signal
            }
        }
    }

    // ── EXPANDED SPACIOUS INNER INSTRUMENT DECK (nested cleanly inside r = 282px) ──────────────
    Item {
        id: deck
        visible: arcWin.expandFrac > 0.35
        opacity: Math.max(0, (arcWin.expandFrac - 0.35) / 0.65)
        width: 224; height: 224
        x: arcWin.isRight ? (arcWin.width - width - 10) : 10
        y: arcWin.isBottom ? (arcWin.height - height - 10) : 10

        // Corner-tucked Pin Lock pip (pure x/y positioning — never stretches across corners!)
        PillBtn {
            id: pinBtn
            z: 5
            width: 48; height: 17
            x: arcWin.isRight ? (parent.width - width) : 0
            y: arcWin.isBottom ? 0 : (parent.height - height)
            label: arcWin.userPinned ? "● PIN" : "○ PIN"
            active: arcWin.userPinned
            onTapped: {
                arcWin.userPinned = !arcWin.userPinned
                if (!arcWin.userPinned && !arcWin.hovered) arcWin.hoverExpanded = false
            }
        }


        ArcCompositeFace      { arcWin: arcWin }
        ArcChronoFace         { arcWin: arcWin }
        ArcMediaCalNotifFaces { arcWin: arcWin }
    }
}
