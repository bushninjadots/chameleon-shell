pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import qs.services
import qs.components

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
    Behavior on liveRadius { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }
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
    margins {
        top: !isBottom ? ShellState.topBarReservedHeight : 0
        bottom: isBottom ? ShellState.bottomBarReservedHeight : 0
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
                        running: arcWin.visible && arcWin.expandFrac < 0.35 && arcWin.mediaPlaying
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

        // ── FACE 0: COMPOSITE (True CMF/Nothing Hardware Dial) ──
        Item {
            visible: arcWin.activeFace === "composite"
            anchors.fill: parent

            // Upper-Inner Offset Spinning Vinyl Rotor (68×68px)
            Rectangle {
                id: compVinyl
                width: 68; height: 68; radius: 34
                x: arcWin.isRight ? (parent.width - width - 4) : 4
                y: arcWin.isBottom ? 24 : (parent.height - height - 24)
                color: Theme.surface
                border.width: 1.5
                border.color: arcWin.mediaPlaying ? Theme.signal : Theme.hairline
                clip: true

                Item {
                    anchors.fill: parent
                    RotationAnimator on rotation {
                        from: 0; to: 360; duration: 4600; loops: Animation.Infinite
                        running: arcWin.visible && arcWin.activeFace === "composite" && arcWin.expandFrac > 0.5 && arcWin.mediaPlaying
                    }
                    Rectangle { anchors.centerIn: parent; width: 56; height: 56; radius: 28; color: "transparent"; border.width: 1; border.color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.42) }
                    Rectangle { anchors.centerIn: parent; width: 44; height: 44; radius: 22; color: "transparent"; border.width: 1; border.color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.35) }
                    Rectangle {
                        anchors.centerIn: parent; width: 30; height: 30; radius: 15; color: Theme.signal; clip: true
                        Image {
                            visible: arcWin.player !== null && Boolean(arcWin.player.trackArtUrl)
                            anchors.fill: parent
                            source: (arcWin.player && arcWin.player.trackArtUrl) ? arcWin.player.trackArtUrl : ""
                            fillMode: Image.PreserveAspectCrop; asynchronous: true
                        }
                    }
                    Rectangle { anchors.centerIn: parent; width: 6; height: 6; radius: 3; color: Theme.base }
                    Rectangle { x: 32; y: 3; width: 3; height: 8; color: Theme.signal }
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: { arcWin.markInteracted(); if (arcWin.player) arcWin.player.togglePlaying(); else arcWin.faceIndex = 2 }
                }
            }

            // Side Status Block: Vermilion [DOY | WK] + Live Weather + Dot-Matrix Signal Bar
            Column {
                x: arcWin.isRight ? 0 : 78
                y: arcWin.isBottom ? 24 : (parent.height - 86)
                width: 142
                spacing: 4
                Rectangle {
                    width: doyLbl.implicitWidth + 12; height: 18; color: Theme.signal
                    Mono { id: doyLbl; anchors.centerIn: parent; text: "[" + arcWin.dayOfYear + " | " + String(arcWin.weekNum).padStart(2, "0") + "]"; color: Theme.base; font.pixelSize: Theme.sizeSm }
                }
                Mono {
                    text: WeatherService.conditionGlyph + " " + Math.round(WeatherService.temperature) + "°C // " + WeatherService.conditionText
                    color: Theme.text; font.pixelSize: Theme.sizeXs
                }
                Mono {
                    text: WeatherService.city + " · W:" + Math.round(WeatherService.windKmh) + "KM/H"
                    color: Theme.muted; font.pixelSize: Theme.sizeXs - 1; font.weight: Font.Medium
                }
                // Dot-matrix signal pips
                Row {
                    spacing: 3
                    Repeater {
                        model: 8
                        Rectangle {
                            required property int index
                            width: 5; height: 5; radius: 2.5
                            color: index < (arcWin.mediaPlaying ? 7 : 4) ? (index >= 5 ? Theme.signal : Theme.nominal) : Theme.elevated
                        }
                    }
                }
            }

            // Center Focal Readout: Huge CMF Dot-Matrix Clock / Active Timer
            Column {
                anchors.left: parent.left; anchors.right: parent.right
                y: arcWin.isBottom ? 104 : 36
                spacing: 4
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8
                    DotMatrixText {
                        text: ChronoService.tmRunning ? ChronoService.formatCountdown(ChronoService.tmRemainingMs)
                            : ChronoService.swRunning ? ChronoService.formatMs(ChronoService.swElapsedMs, false)
                            : arcWin.hhmm
                        dotSize: 4.4; dotGap: 1.8; charGap: 4.5
                        color: ChronoService.tmFinished ? Theme.signal : Theme.text
                        showOffDots: true
                    }
                    Column {
                        anchors.bottom: parent.bottom; spacing: 3
                        Mono { text: ChronoService.tmRunning ? "TMR" : ChronoService.swRunning ? "SW" : (":" + arcWin.secStr); color: Theme.signal; font.pixelSize: Theme.sizeMd }
                        Mono { text: NotificationService.unreadCount > 0 ? ("N:" + NotificationService.unreadCount) : "NOM"; color: NotificationService.unreadCount > 0 ? Theme.warning : Theme.nominal; font.pixelSize: Theme.sizeXs - 1 }
                    }
                }
                Mono {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                    text: arcWin.player ? ((arcWin.player.trackTitle || "MEDIA").toUpperCase() + (arcWin.player.trackArtist ? " — " + arcWin.player.trackArtist.toUpperCase() : ""))
                        : Qt.formatDate(arcWin.nowDate, "dddd · dd MMM yyyy").toUpperCase()
                    color: Theme.textSecondary; font.pixelSize: Theme.sizeXs
                }
            }

            // Bottom Hardware Transport + Pomodoro + Scratchpad Rail
            RowLayout {
                anchors.left: parent.left; anchors.right: parent.right
                y: arcWin.isBottom ? (parent.height - height) : 0
                spacing: 3
                PillBtn { label: "⏮"; onTapped: if (arcWin.player) arcWin.player.previous() }
                PillBtn { label: arcWin.mediaPlaying ? "⏸" : "▶"; active: arcWin.mediaPlaying; onTapped: if (arcWin.player) arcWin.player.togglePlaying() }
                PillBtn { label: "⏭"; onTapped: if (arcWin.player) arcWin.player.next() }
                PillBtn {
                    label: ChronoService.tmRunning ? "■ TMR" : "⏱ 25M"
                    active: ChronoService.tmRunning; Layout.fillWidth: true
                    onTapped: ChronoService.tmStartPause()
                }
                PillBtn {
                    label: "SCR"
                    onTapped: Quickshell.execDetached(["hyprctl", "dispatch", "togglespecialworkspace", "magic"])
                }
            }
        }

        // ── FACE 1: CHRONO (Clock + Weather + Stopwatch + Pomodoro Timer) ──
        ColumnLayout {
            visible: arcWin.activeFace === "chrono"
            anchors.fill: parent
            anchors.topMargin: arcWin.isBottom ? 24 : 2
            anchors.bottomMargin: arcWin.isBottom ? 2 : 24
            spacing: 7

            RowLayout {
                Layout.fillWidth: true; spacing: 3
                PillBtn { label: "CLOCK"; active: arcWin.chronoSub === "clock"; Layout.fillWidth: true; onTapped: arcWin.chronoSub = "clock" }
                PillBtn { label: "STOPW"; active: arcWin.chronoSub === "stopwatch"; Layout.fillWidth: true; onTapped: arcWin.chronoSub = "stopwatch" }
                PillBtn { label: "TIMER"; active: arcWin.chronoSub === "timer"; Layout.fillWidth: true; onTapped: arcWin.chronoSub = "timer" }
            }

            ColumnLayout {
                visible: arcWin.chronoSub === "clock"
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6
                Item { Layout.fillHeight: true }
                DotMatrixText {
                    Layout.alignment: Qt.AlignHCenter
                    text: arcWin.hhmm; dotSize: 4.5; dotGap: 1.8; charGap: 4.5; showOffDots: true
                }
                Mono {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatDate(arcWin.nowDate, "ddd dd MMM yyyy").toUpperCase() + "  :" + arcWin.secStr
                    color: Theme.signal; font.pixelSize: Theme.sizeXs
                }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 46; color: Theme.surface; border.width: 1; border.color: Theme.hairline
                    Column {
                        anchors.centerIn: parent; spacing: 3
                        Mono {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: WeatherService.conditionGlyph + " " + Math.round(WeatherService.temperature) + "°C " + WeatherService.conditionText + " // " + WeatherService.city
                        }
                        Mono {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "HI " + Math.round(WeatherService.tempHigh) + "° · LO " + Math.round(WeatherService.tempLow) + "° · WIND " + Math.round(WeatherService.windKmh) + " KM/H"
                            color: Theme.muted; font.pixelSize: Theme.sizeXs - 1; font.weight: Font.Medium
                        }
                    }
                }
                Item { Layout.fillHeight: true }
            }

            ColumnLayout {
                visible: arcWin.chronoSub === "stopwatch"
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6
                DotMatrixText {
                    Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 4
                    text: ChronoService.formatMs(ChronoService.swElapsedMs, true)
                    dotSize: 3.3; dotGap: 1.5; charGap: 3.5; showOffDots: true
                    color: ChronoService.swRunning ? Theme.nominal : Theme.text
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 4
                    PillBtn { label: ChronoService.swRunning ? "PAUSE" : "START"; active: ChronoService.swRunning; Layout.fillWidth: true; onTapped: ChronoService.swStartPause() }
                    PillBtn { label: "LAP"; Layout.fillWidth: true; onTapped: ChronoService.swLap() }
                    PillBtn { label: "RST"; onTapped: ChronoService.swReset() }
                }
                Column {
                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 3
                    Repeater {
                        model: ChronoService.swLaps.slice(0, 4)
                        Mono { required property string modelData; text: "LAP " + modelData; color: Theme.textSecondary }
                    }
                    Mono { visible: ChronoService.swLaps.length === 0; text: "NO LAPS RECORDED"; color: Theme.muted }
                }
            }

            ColumnLayout {
                visible: arcWin.chronoSub === "timer"
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6
                DotMatrixText {
                    Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 2
                    text: ChronoService.formatCountdown(ChronoService.tmRemainingMs)
                    dotSize: 4.4; dotGap: 1.8; charGap: 4.5; showOffDots: true
                    color: ChronoService.tmFinished ? Theme.signal : (ChronoService.tmRunning ? Theme.nominal : Theme.text)
                }
                Mono {
                    Layout.alignment: Qt.AlignHCenter
                    text: ChronoService.tmFinished ? "● TIMER COMPLETE" : "WHEEL DIALS MINUTES"
                    color: ChronoService.tmFinished ? Theme.signal : Theme.muted
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 3
                    PillBtn { label: "5M"; Layout.fillWidth: true; onTapped: ChronoService.tmSetMinutes(5) }
                    PillBtn { label: "10M"; Layout.fillWidth: true; onTapped: ChronoService.tmSetMinutes(10) }
                    PillBtn { label: "25M"; Layout.fillWidth: true; onTapped: ChronoService.tmSetMinutes(25) }
                    PillBtn { label: "45M"; Layout.fillWidth: true; onTapped: ChronoService.tmSetMinutes(45) }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 4
                    PillBtn { label: "−1M"; onTapped: ChronoService.tmAdjustMinutes(-1) }
                    PillBtn { label: ChronoService.tmRunning ? "PAUSE" : "START"; active: ChronoService.tmRunning; Layout.fillWidth: true; onTapped: ChronoService.tmStartPause() }
                    PillBtn { label: "+1M"; onTapped: ChronoService.tmAdjustMinutes(1) }
                    PillBtn { label: "RST"; onTapped: ChronoService.tmReset() }
                }
            }
        }

        // ── FACE 2: VINYL (136×136px Rotating Record MPRIS Player) ──
        ColumnLayout {
            visible: arcWin.activeFace === "vinyl"
            anchors.fill: parent
            anchors.topMargin: arcWin.isBottom ? 20 : 2
            anchors.bottomMargin: arcWin.isBottom ? 2 : 20
            spacing: 4

            Item {
                Layout.alignment: Qt.AlignHCenter
                width: 136; height: 136
                Rectangle {
                    anchors.fill: parent; radius: 68
                    color: Theme.surface; border.width: 1.5; border.color: arcWin.mediaPlaying ? Theme.signal : Theme.hairline
                    clip: true
                    Item {
                        anchors.fill: parent
                        RotationAnimator on rotation {
                            from: 0; to: 360; duration: 4200; loops: Animation.Infinite
                            running: arcWin.visible && arcWin.activeFace === "vinyl" && arcWin.expandFrac > 0.5 && arcWin.mediaPlaying
                        }
                        Rectangle { anchors.centerIn: parent; width: 120; height: 120; radius: 60; color: "transparent"; border.width: 1; border.color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.35) }
                        Rectangle { anchors.centerIn: parent; width: 102; height: 102; radius: 51; color: "transparent"; border.width: 1; border.color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.30) }
                        Rectangle { anchors.centerIn: parent; width: 84; height: 84; radius: 42; color: "transparent"; border.width: 1; border.color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.30) }
                        Rectangle {
                            anchors.centerIn: parent; width: 60; height: 60; radius: 30; color: Theme.signal; clip: true
                            Image {
                                visible: arcWin.player !== null && Boolean(arcWin.player.trackArtUrl)
                                anchors.fill: parent
                                source: (arcWin.player && arcWin.player.trackArtUrl) ? arcWin.player.trackArtUrl : ""
                                fillMode: Image.PreserveAspectCrop; asynchronous: true
                            }
                        }
                        Rectangle { anchors.centerIn: parent; width: 10; height: 10; radius: 5; color: Theme.base }
                        Rectangle { x: 66; y: 4; width: 3.5; height: 12; color: Theme.signal }
                    }
                }
            }
            Mono {
                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                font.pixelSize: Theme.sizeSm
                text: arcWin.player ? (arcWin.player.trackTitle || "NO TRACK").toUpperCase() : "NO ACTIVE PLAYER"
            }
            Mono {
                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                text: arcWin.player ? (arcWin.player.trackArtist || "MPRIS").toUpperCase() : "START MPD / MEDIA TO SPIN"
                color: Theme.muted; font.weight: Font.Medium
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                PillBtn { label: "⏮"; Layout.fillWidth: true; onTapped: if (arcWin.player) arcWin.player.previous() }
                PillBtn { label: arcWin.mediaPlaying ? "PAUSE" : "PLAY"; active: arcWin.mediaPlaying; Layout.fillWidth: true; onTapped: if (arcWin.player) arcWin.player.togglePlaying() }
                PillBtn { label: "⏭"; Layout.fillWidth: true; onTapped: if (arcWin.player) arcWin.player.next() }
                PillBtn { label: "−"; onTapped: AudioService.setVolume(Math.max(0, AudioService.volume - 0.05)) }
                PillBtn { label: "+"; onTapped: AudioService.setVolume(Math.min(1, AudioService.volume + 0.05)) }
            }
        }

        // ── FACE 3: CALENDAR (Spacious 24×20px Day Cells) ──
        ColumnLayout {
            id: calFace
            visible: arcWin.activeFace === "calendar"
            anchors.fill: parent
            anchors.topMargin: arcWin.isBottom ? 22 : 2
            anchors.bottomMargin: arcWin.isBottom ? 2 : 22
            spacing: 5
            readonly property date viewDate: new Date(arcWin.nowDate.getFullYear(), arcWin.nowDate.getMonth() + arcWin.calMonthOffset, 1)
            readonly property var calCells: {
                const y = viewDate.getFullYear(), m = viewDate.getMonth()
                const firstDow = (new Date(y, m, 1).getDay() + 6) % 7
                const daysInMon = new Date(y, m + 1, 0).getDate()
                const cells = []
                for (let i = 0; i < firstDow; i++) cells.push(0)
                for (let d = 1; d <= daysInMon; d++) cells.push(d)
                while (cells.length < 42) cells.push(0)
                return cells
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                PillBtn { label: "◀"; implicitWidth: 24; onTapped: arcWin.calMonthOffset-- }
                Mono {
                    Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; font.pixelSize: Theme.sizeSm
                    text: Qt.formatDate(calFace.viewDate, "MMMM yyyy").toUpperCase()
                    color: Theme.signal
                }
                PillBtn { visible: arcWin.calMonthOffset !== 0; label: "•"; implicitWidth: 20; onTapped: arcWin.calMonthOffset = 0 }
                PillBtn { label: "▶"; implicitWidth: 24; onTapped: arcWin.calMonthOffset++ }
            }
            GridLayout {
                Layout.fillWidth: true; columns: 7; rowSpacing: 3; columnSpacing: 3
                Repeater {
                    model: ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]
                    Mono { required property string modelData; text: modelData; color: Theme.muted; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; font.pixelSize: Theme.sizeXs - 1 }
                }
                Repeater {
                    model: calFace.calCells
                    Rectangle {
                        id: dayCell
                        required property int modelData
                        readonly property bool isToday: modelData > 0 && arcWin.calMonthOffset === 0 && modelData === arcWin.nowDate.getDate()
                        Layout.fillWidth: true; implicitWidth: 24; implicitHeight: 20
                        color: isToday ? Theme.signal : (modelData > 0 ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.55) : "transparent")
                        border.width: isToday ? 0 : (modelData > 0 ? 1 : 0)
                        border.color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.30)
                        Mono {
                            anchors.centerIn: parent
                            text: dayCell.modelData > 0 ? String(dayCell.modelData) : ""
                            color: dayCell.isToday ? Theme.base : Theme.text
                            font.pixelSize: Theme.sizeXs
                        }
                    }
                }
            }
        }

        // ── FACE 4: NOTIFICATIONS (Live NotificationService Feed) ──
        ColumnLayout {
            visible: arcWin.activeFace === "notifications"
            anchors.fill: parent
            anchors.topMargin: arcWin.isBottom ? 24 : 2
            anchors.bottomMargin: arcWin.isBottom ? 2 : 24
            spacing: 6

            RowLayout {
                Layout.fillWidth: true; spacing: 4
                Mono { text: "ALERTS // " + String(NotificationService.unreadCount).padStart(2, "0"); color: NotificationService.unreadCount > 0 ? Theme.signal : Theme.muted; font.pixelSize: Theme.sizeSm; Layout.fillWidth: true }
                PillBtn { label: NotificationService.dnd ? "DND ON" : "DND"; active: NotificationService.dnd; onTapped: NotificationService.setDnd(!NotificationService.dnd) }
                PillBtn { visible: NotificationService.unreadCount > 0; label: "CLR"; onTapped: NotificationService.dismissAll() }
            }

            Flickable {
                Layout.fillWidth: true; Layout.fillHeight: true
                contentHeight: nCol.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                ColumnLayout {
                    id: nCol; width: parent.width; spacing: 4
                    Repeater {
                        model: NotificationService.activeNotifications.slice(0, 6)
                        Rectangle {
                            id: nCard; required property var modelData
                            Layout.fillWidth: true; implicitHeight: 38
                            color: Theme.surface; border.width: 1
                            border.color: modelData.urgency === "critical" ? Theme.signal : Theme.hairline
                            RowLayout {
                                anchors.fill: parent; anchors.margins: 6; spacing: 4
                                Column {
                                    Layout.fillWidth: true; spacing: 2
                                    Mono { width: parent.width; elide: Text.ElideRight; text: String(nCard.modelData.summary || nCard.modelData.appName || "ALERT").toUpperCase() }
                                    Mono { width: parent.width; elide: Text.ElideRight; text: String(nCard.modelData.body || ""); color: Theme.muted; font.pixelSize: Theme.sizeXs - 1; font.weight: Font.Medium }
                                }
                                Mono {
                                    text: "✕"; color: Theme.muted
                                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: NotificationService.dismiss(nCard.modelData.id) }
                                }
                            }
                        }
                    }
                    Mono {
                        visible: NotificationService.unreadCount === 0
                        Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 42
                        text: "ALL CLEAR // NO ALERTS"; color: Theme.muted; font.pixelSize: Theme.sizeSm
                    }
                }
            }
        }
    }
}
