pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import qs.services
import qs.components

// CornerArcWidget (CHAM-21) — CMF / Nothing-inspired Kinetic Corner Quarter-Arc Instrument.
//   • Seamlessly fused into ScreenBezelLayer at any corner (bottom-right default, BL, TR, TL)
//   • 3 persistence modes: docked (r=116px) | hover-peek (auto-expands to r=278px, auto-pins on interaction) | pinned
//   • 5 scroll-switchable hardware faces: COMPOSITE | CHRONO (Clock/Weather/Stopwatch/Timer) | VINYL | CALENDAR | NOTIFS
//   • Zero idle CPU/GPU: WeatherService refcounted, Vinyl RotationAnimator runs only while playing, Canvas repaints on change.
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

    readonly property real rDocked: 118
    readonly property real rExpanded: 304
    property real liveRadius: isExpanded ? rExpanded : rDocked
    Behavior on liveRadius { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }
    readonly property real expandFrac: Math.max(0, Math.min(1, (liveRadius - rDocked) / (rExpanded - rDocked)))

    // Live clock & calendar telemetry (ticks 1Hz only while visible)
    property date nowDate: new Date()
    readonly property string hhmm: String(nowDate.getHours()).padStart(2, "0") + ":" + String(nowDate.getMinutes()).padStart(2, "0")
    readonly property string secStr: String(nowDate.getSeconds()).padStart(2, "0")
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
        onTriggered: arcWin.nowDate = new Date()
    }

    // Hover dwell (100ms open, 420ms linger retract)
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
    Timer { id: retractTimer; interval: 420; onTriggered: if (!arcWin.hovered && !arcWin.userPinned) arcWin.hoverExpanded = false }

    function markInteracted() {
        if (persistMode === "hover-peek") {
            userPinned = true
            hoverExpanded = true
        }
    }

    visible: enabledArc
    anchors {
        bottom: isBottom
        top: !isBottom
        right: isRight
        left: !isRight
    }
    implicitWidth: 316
    implicitHeight: 316
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-corner-arc"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Dynamic Wayland input mask: only the active quarter-circle bounding box captures pointer events!
    mask: Region {
        Region { item: hitBox }
    }

    // Repaint triggers for quarter-arc canvas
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
        implicitWidth: Math.max(26, pbTxt.implicitWidth + 10)
        implicitHeight: 18
        color: active ? Theme.signal : (pbMa.containsMouse ? Theme.elevated : Theme.surface)
        border.width: 1
        border.color: (active || accent) ? Theme.signal : Theme.hairline
        Mono {
            id: pbTxt
            anchors.centerIn: parent
            text: pb.label
            color: pb.active ? Theme.base : (pb.accent ? Theme.signal : Theme.text)
            font.pixelSize: Theme.sizeXs - 1
        }
        MouseArea {
            id: pbMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: { arcWin.markInteracted(); pb.tapped() }
        }
    }

    // Active hit-test & hover box hugging the corner quarter-disc
    Item {
        id: hitBox
        width: Math.min(arcWin.width, Math.round(arcWin.liveRadius) + 8)
        height: Math.min(arcWin.height, Math.round(arcWin.liveRadius) + 8)
        x: arcWin.isRight ? (arcWin.width - width) : 0
        y: arcWin.isBottom ? (arcWin.height - height) : 0

        HoverHandler { id: arcHover }

        // Scroll inside the corner arc: cycles faces (or dials timer minutes when in Chrono -> Timer!)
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

    // ── QUARTER-ARC HARDWARE CANVAS (CMF/Nothing dashed vernier orbit + progress arc) ───────────
    Canvas {
        id: arcCanvas
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.clearRect(0, 0, width, height)
            if (width <= 0 || height <= 0) return

            const cx = arcWin.isRight ? width : 0
            const cy = arcWin.isBottom ? height : 0
            const r = arcWin.liveRadius
            const a0 = (arcWin.isBottom && arcWin.isRight) ? Math.PI
                     : (arcWin.isBottom && !arcWin.isRight) ? (Math.PI * 1.5)
                     : (!arcWin.isBottom && !arcWin.isRight) ? 0
                     : (Math.PI * 0.5)
            const a1 = a0 + Math.PI * 0.5

            // 1. Matte carbon quarter-disc body
            ctx.beginPath()
            ctx.moveTo(cx, cy)
            ctx.arc(cx, cy, r, a0, a1, false)
            ctx.closePath()
            ctx.fillStyle = String(Theme.base)
            ctx.globalAlpha = 0.95
            ctx.fill()
            ctx.globalAlpha = 1.0

            // 2. Crisp 1px outer perimeter arc
            ctx.beginPath()
            ctx.arc(cx, cy, r - 0.5, a0, a1, false)
            ctx.strokeStyle = ChronoService.tmFinished ? String(Theme.signal) : String(Theme.hairline)
            ctx.lineWidth = ChronoService.tmFinished ? 2 : 1
            ctx.stroke()

            // 3. Dashed vernier orbit arc (r - 11px) with calibration ticks
            const rOrb = r - 11
            ctx.save()
            ctx.setLineDash([4, 4])
            ctx.beginPath()
            ctx.arc(cx, cy, rOrb, a0 + 0.04, a1 - 0.04, false)
            ctx.strokeStyle = String(Theme.muted)
            ctx.globalAlpha = 0.45
            ctx.lineWidth = 1
            ctx.stroke()
            ctx.restore()

            // Vernier radial tick marks along the orbit
            const ticks = arcWin.expandFrac > 0.4 ? 18 : 9
            ctx.strokeStyle = String(Theme.muted)
            ctx.globalAlpha = 0.5
            ctx.lineWidth = 1
            ctx.beginPath()
            for (let i = 1; i < ticks; i++) {
                const rad = a0 + (a1 - a0) * (i / ticks)
                const maj = (i % 3 === 0)
                const r0 = rOrb - (maj ? 5 : 2.5)
                const r1 = rOrb + (maj ? 2 : 0)
                ctx.moveTo(cx + Math.cos(rad) * r0, cy + Math.sin(rad) * r0)
                ctx.lineTo(cx + Math.cos(rad) * r1, cy + Math.sin(rad) * r1)
            }
            ctx.stroke()
            ctx.globalAlpha = 1.0

            // 4. Vermilion progress arc when Countdown Timer is running/active
            if (ChronoService.tmRunning || ChronoService.tmRemainingMs < ChronoService.tmDurationMs) {
                ctx.beginPath()
                ctx.arc(cx, cy, rOrb, a0 + 0.04, a0 + 0.04 + (a1 - a0 - 0.08) * ChronoService.tmProgress, false)
                ctx.strokeStyle = String(Theme.signal)
                ctx.lineWidth = 2.5
                ctx.stroke()
            }

            // 5. Inner subtle mechanical track ring when expanded
            if (arcWin.expandFrac > 0.2) {
                ctx.beginPath()
                ctx.arc(cx, cy, r * 0.58, a0 + 0.06, a1 - 0.06, false)
                ctx.strokeStyle = String(Theme.hairline)
                ctx.globalAlpha = 0.25 * arcWin.expandFrac
                ctx.lineWidth = 1
                ctx.stroke()
                ctx.globalAlpha = 1.0
            }

            // 6. Active face indicator pips along the outer edge
            const nF = arcWin.faces.length
            for (let i = 0; i < nF; i++) {
                const rad = a0 + 0.18 + (a1 - a0 - 0.36) * (i / Math.max(1, nF - 1))
                const px = cx + Math.cos(rad) * (r - 5)
                const py = cy + Math.sin(rad) * (r - 5)
                ctx.beginPath()
                ctx.arc(px, py, i === arcWin.faceIndex ? 2.6 : 1.6, 0, Math.PI * 2)
                ctx.fillStyle = i === arcWin.faceIndex ? String(Theme.signal) : String(Theme.muted)
                ctx.fill()
            }
        }
    }

    // ── RESTING COMPACT DOCKED FACE (visible when expandFrac < 0.35) ────────────────────────────
    Item {
        visible: arcWin.expandFrac < 0.4
        opacity: Math.max(0, 1 - arcWin.expandFrac * 2.8)
        width: 96; height: 90
        x: arcWin.isRight ? (arcWin.width - width - 8) : 8
        y: arcWin.isBottom ? (arcWin.height - height - 8) : 8

        Column {
            anchors.right: arcWin.isRight ? parent.right : undefined
            anchors.left: !arcWin.isRight ? parent.left : undefined
            anchors.bottom: arcWin.isBottom ? parent.bottom : undefined
            anchors.top: !arcWin.isBottom ? parent.top : undefined
            spacing: 4

            // Top row: vermilion status pip + unread count / vinyl indicator
            Row {
                anchors.right: arcWin.isRight ? parent.right : undefined
                spacing: 5
                Rectangle {
                    width: 6; height: 6; radius: 3
                    color: (NotificationService.unreadCount > 0 || ChronoService.tmFinished) ? Theme.signal
                         : (ChronoService.anyActive || arcWin.mediaPlaying) ? Theme.nominal : Theme.muted
                    anchors.verticalCenter: parent.verticalCenter
                }
                Mono {
                    text: NotificationService.unreadCount > 0
                        ? ("NTF " + String(NotificationService.unreadCount).padStart(2, "0"))
                        : ChronoService.tmRunning ? "TMR"
                        : arcWin.mediaPlaying ? "♪ SPIN"
                        : (Math.round(WeatherService.temperature) + "°")
                    color: NotificationService.unreadCount > 0 ? Theme.signal : Theme.textSecondary
                    font.pixelSize: Theme.sizeXs - 1
                }
            }

            // Compact CMF Dot-Matrix Time (or running countdown)
            DotMatrixText {
                anchors.right: arcWin.isRight ? parent.right : undefined
                text: ChronoService.tmRunning ? ChronoService.formatCountdown(ChronoService.tmRemainingMs) : arcWin.hhmm
                dotSize: 2.3; dotGap: 1.2; charGap: 3
                color: ChronoService.tmFinished ? Theme.signal : Theme.text
            }

            Mono {
                anchors.right: arcWin.isRight ? parent.right : undefined
                text: "[" + arcWin.dayOfYear + " | " + arcWin.weekNum + "]"
                color: Theme.signal
                font.pixelSize: Theme.sizeXs - 1
            }
        }
    }

    // ── EXPANDED 5-FACE HARDWARE DECK (visible when expandFrac > 0.35) ──────────────────────────
    Item {
        id: deck
        visible: arcWin.expandFrac > 0.35
        opacity: Math.max(0, (arcWin.expandFrac - 0.35) / 0.65)
        width: 206; height: 196
        x: arcWin.isRight ? (arcWin.width - width - 10) : 10
        y: arcWin.isBottom ? (arcWin.height - height - 10) : 10

        // Top mode bar: Face chips + Pin Lock
        RowLayout {
            id: topBar
            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
            spacing: 2
            Repeater {
                model: arcWin.faces
                PillBtn {
                    required property string modelData
                    required property int index
                    label: arcWin.faceLabels[modelData]
                    active: arcWin.faceIndex === index
                    implicitWidth: 34; implicitHeight: 16
                    onTapped: arcWin.faceIndex = index
                }
            }
            Item { Layout.fillWidth: true }
            PillBtn {
                label: arcWin.userPinned ? "● PIN" : "○"
                active: arcWin.userPinned
                implicitWidth: arcWin.userPinned ? 38 : 20; implicitHeight: 16
                onTapped: {
                    arcWin.userPinned = !arcWin.userPinned
                    if (!arcWin.userPinned && !arcWin.hovered) arcWin.hoverExpanded = false
                }
            }
        }

        // ── FACE 0: COMPOSITE (All-in-One CMF/Nothing Hardware Dial) ──
        Item {
            visible: arcWin.activeFace === "composite"
            anchors { top: topBar.bottom; topMargin: 8; left: parent.left; right: parent.right; bottom: parent.bottom }

            // Left: Vermilion [DOY | WK] + Weather stamp
            Column {
                anchors.top: parent.top; anchors.left: parent.left; spacing: 3
                Rectangle {
                    width: doyTxt.implicitWidth + 10; height: 16; color: Theme.signal
                    Mono { id: doyTxt; anchors.centerIn: parent; text: "[" + arcWin.dayOfYear + " | " + String(arcWin.weekNum).padStart(2, "0") + "]"; color: Theme.base }
                }
                Mono {
                    text: WeatherService.conditionGlyph + " " + Math.round(WeatherService.temperature) + "°C // " + WeatherService.city
                    color: Theme.textSecondary; font.pixelSize: Theme.sizeXs - 1
                }
                Mono {
                    text: WeatherService.conditionText + " · W:" + Math.round(WeatherService.windKmh) + "KM/H"
                    color: Theme.muted; font.pixelSize: Theme.sizeXs - 1; font.weight: Font.Medium
                }
            }

            // Top-Right: Offset Mini Spinning Vinyl Rotor (runs ONLY while playing!)
            Rectangle {
                id: miniVinyl
                anchors.top: parent.top; anchors.right: parent.right
                width: 48; height: 48; radius: 24
                color: Theme.surface; border.width: 1; border.color: arcWin.mediaPlaying ? Theme.signal : Theme.hairline
                clip: true

                Item {
                    anchors.fill: parent
                    RotationAnimator on rotation {
                        from: 0; to: 360; duration: 4800; loops: Animation.Infinite
                        running: arcWin.visible && arcWin.expandFrac > 0.5 && arcWin.mediaPlaying
                    }
                    // Concentric vinyl groove ring
                    Rectangle { anchors.centerIn: parent; width: 38; height: 38; radius: 19; color: "transparent"; border.width: 1; border.color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.45) }
                    // Center album art label
                    Rectangle {
                        anchors.centerIn: parent; width: 22; height: 22; radius: 11; color: Theme.signal; clip: true
                        Image {
                            visible: arcWin.player !== null && Boolean(arcWin.player.trackArtUrl)
                            anchors.fill: parent
                            source: (arcWin.player && arcWin.player.trackArtUrl) ? arcWin.player.trackArtUrl : ""
                            fillMode: Image.PreserveAspectCrop; asynchronous: true
                        }
                    }
                    // Spindle dot + rotation marker pip
                    Rectangle { anchors.centerIn: parent; width: 4; height: 4; radius: 2; color: Theme.base }
                    Rectangle { x: 22; y: 3; width: 3; height: 6; color: Theme.signal }
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: { arcWin.markInteracted(); if (arcWin.player) arcWin.player.togglePlaying(); else arcWin.faceIndex = 2 }
                }
            }

            // Center Hero: Big CMF Dot-Matrix Clock / Active Timer
            Column {
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 8
                anchors.left: parent.left; anchors.right: parent.right
                spacing: 4
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 6
                    DotMatrixText {
                        text: ChronoService.tmRunning ? ChronoService.formatCountdown(ChronoService.tmRemainingMs)
                            : ChronoService.swRunning ? ChronoService.formatMs(ChronoService.swElapsedMs, false)
                            : arcWin.hhmm
                        dotSize: 3.6; dotGap: 1.6; charGap: 4
                        color: ChronoService.tmFinished ? Theme.signal : Theme.text
                        showOffDots: true
                    }
                    Column {
                        anchors.bottom: parent.bottom; spacing: 2
                        Mono { text: ChronoService.tmRunning ? "TMR" : ChronoService.swRunning ? "SW" : arcWin.secStr; color: Theme.signal; font.pixelSize: Theme.sizeSm }
                        Mono { text: NotificationService.unreadCount > 0 ? ("N:" + NotificationService.unreadCount) : "OK"; color: NotificationService.unreadCount > 0 ? Theme.warning : Theme.nominal; font.pixelSize: Theme.sizeXs - 1 }
                    }
                }
                Mono {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                    text: arcWin.player ? ((arcWin.player.trackTitle || "MEDIA").toUpperCase() + (arcWin.player.trackArtist ? " — " + arcWin.player.trackArtist.toUpperCase() : ""))
                        : Qt.formatDate(arcWin.nowDate, "ddd dd MMM yyyy").toUpperCase()
                    color: Theme.textSecondary; font.pixelSize: Theme.sizeXs - 1
                }
            }

            // Bottom Hardware Transport + Pomodoro + Scratchpad Pocket
            RowLayout {
                anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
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

        // ── FACE 1: CHRONO (Clock + Weather + Stopwatch + Pomodoro Countdown) ──
        ColumnLayout {
            visible: arcWin.activeFace === "chrono"
            anchors { top: topBar.bottom; topMargin: 8; left: parent.left; right: parent.right; bottom: parent.bottom }
            spacing: 6

            RowLayout {
                Layout.fillWidth: true; spacing: 3
                PillBtn { label: "CLOCK"; active: arcWin.chronoSub === "clock"; Layout.fillWidth: true; onTapped: arcWin.chronoSub = "clock" }
                PillBtn { label: "STOPWATCH"; active: arcWin.chronoSub === "stopwatch"; Layout.fillWidth: true; onTapped: arcWin.chronoSub = "stopwatch" }
                PillBtn { label: "TIMER"; active: arcWin.chronoSub === "timer"; Layout.fillWidth: true; onTapped: arcWin.chronoSub = "timer" }
            }

            // CLOCK + WEATHER
            ColumnLayout {
                visible: arcWin.chronoSub === "clock"
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6
                Item { Layout.fillHeight: true }
                DotMatrixText {
                    Layout.alignment: Qt.AlignHCenter
                    text: arcWin.hhmm; dotSize: 3.8; dotGap: 1.6; charGap: 4; showOffDots: true
                }
                Mono {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatDate(arcWin.nowDate, "dddd · dd MMM yyyy").toUpperCase() + "  :" + arcWin.secStr
                    color: Theme.signal; font.pixelSize: Theme.sizeXs - 1
                }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 42; color: Theme.surface; border.width: 1; border.color: Theme.hairline
                    Column {
                        anchors.centerIn: parent; spacing: 2
                        Mono {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: WeatherService.conditionGlyph + " " + Math.round(WeatherService.temperature) + "°C  " + WeatherService.conditionText + " // " + WeatherService.city
                            color: Theme.text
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

            // STOPWATCH
            ColumnLayout {
                visible: arcWin.chronoSub === "stopwatch"
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6
                DotMatrixText {
                    Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 6
                    text: ChronoService.formatMs(ChronoService.swElapsedMs, true)
                    dotSize: 3.0; dotGap: 1.4; charGap: 3.5; showOffDots: true
                    color: ChronoService.swRunning ? Theme.nominal : Theme.text
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 4
                    PillBtn { label: ChronoService.swRunning ? "PAUSE" : "START"; active: ChronoService.swRunning; Layout.fillWidth: true; onTapped: ChronoService.swStartPause() }
                    PillBtn { label: "LAP"; Layout.fillWidth: true; onTapped: ChronoService.swLap() }
                    PillBtn { label: "RESET"; onTapped: ChronoService.swReset() }
                }
                Column {
                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 2
                    Repeater {
                        model: ChronoService.swLaps.slice(0, 4)
                        Mono { required property string modelData; text: "LAP " + modelData; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs - 1 }
                    }
                    Mono { visible: ChronoService.swLaps.length === 0; text: "NO LAPS RECORDED"; color: Theme.muted; font.pixelSize: Theme.sizeXs - 1 }
                }
            }

            // COUNTDOWN / POMODORO TIMER
            ColumnLayout {
                visible: arcWin.chronoSub === "timer"
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6
                DotMatrixText {
                    Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 4
                    text: ChronoService.formatCountdown(ChronoService.tmRemainingMs)
                    dotSize: 3.8; dotGap: 1.6; charGap: 4; showOffDots: true
                    color: ChronoService.tmFinished ? Theme.signal : (ChronoService.tmRunning ? Theme.nominal : Theme.text)
                }
                Mono {
                    Layout.alignment: Qt.AlignHCenter
                    text: ChronoService.tmFinished ? "● TIMER COMPLETE" : "SCROLL WHEEL TO DIAL MINUTES"
                    color: ChronoService.tmFinished ? Theme.signal : Theme.muted; font.pixelSize: Theme.sizeXs - 1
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

        // ── FACE 2: VINYL (Spinning Vinyl MPRIS Player) ──
        ColumnLayout {
            visible: arcWin.activeFace === "vinyl"
            anchors { top: topBar.bottom; topMargin: 6; left: parent.left; right: parent.right; bottom: parent.bottom }
            spacing: 6

            Item {
                Layout.alignment: Qt.AlignHCenter
                width: 100; height: 100
                Rectangle {
                    anchors.fill: parent; radius: 50
                    color: Theme.surface; border.width: 1.5; border.color: arcWin.mediaPlaying ? Theme.signal : Theme.hairline
                    clip: true
                    Item {
                        anchors.fill: parent
                        RotationAnimator on rotation {
                            from: 0; to: 360; duration: 4200; loops: Animation.Infinite
                            running: arcWin.visible && arcWin.activeFace === "vinyl" && arcWin.expandFrac > 0.5 && arcWin.mediaPlaying
                        }
                        Rectangle { anchors.centerIn: parent; width: 84; height: 84; radius: 42; color: "transparent"; border.width: 1; border.color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.35) }
                        Rectangle { anchors.centerIn: parent; width: 68; height: 68; radius: 34; color: "transparent"; border.width: 1; border.color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.35) }
                        Rectangle {
                            anchors.centerIn: parent; width: 46; height: 46; radius: 23; color: Theme.signal; clip: true
                            Image {
                                visible: arcWin.player !== null && Boolean(arcWin.player.trackArtUrl)
                                anchors.fill: parent
                                source: (arcWin.player && arcWin.player.trackArtUrl) ? arcWin.player.trackArtUrl : ""
                                fillMode: Image.PreserveAspectCrop; asynchronous: true
                            }
                        }
                        Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: Theme.base }
                        Rectangle { x: 48; y: 4; width: 3; height: 10; color: Theme.signal }
                    }
                }
            }
            Mono {
                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                text: arcWin.player ? (arcWin.player.trackTitle || "NO TRACK").toUpperCase() : "NO ACTIVE PLAYER"
            }
            Mono {
                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                text: arcWin.player ? (arcWin.player.trackArtist || "MPRIS").toUpperCase() : "START MEDIA TO SPIN"
                color: Theme.muted; font.pixelSize: Theme.sizeXs - 1; font.weight: Font.Medium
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

        // ── FACE 3: CALENDAR (Dot-Matrix Month Grid) ──
        ColumnLayout {
            id: calFace
            visible: arcWin.activeFace === "calendar"
            anchors { top: topBar.bottom; topMargin: 8; left: parent.left; right: parent.right; bottom: parent.bottom }
            spacing: 4
            readonly property date viewDate: new Date(arcWin.nowDate.getFullYear(), arcWin.nowDate.getMonth() + arcWin.calMonthOffset, 1)
            readonly property var calCells: {
                const y = viewDate.getFullYear(), m = viewDate.getMonth()
                const firstDow = (new Date(y, m, 1).getDay() + 6) % 7 // Mon=0..Sun=6
                const daysInMon = new Date(y, m + 1, 0).getDate()
                const cells = []
                for (let i = 0; i < firstDow; i++) cells.push(0)
                for (let d = 1; d <= daysInMon; d++) cells.push(d)
                while (cells.length < 42) cells.push(0)
                return cells
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                PillBtn { label: "◀"; implicitWidth: 22; onTapped: arcWin.calMonthOffset-- }
                Mono {
                    Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
                    text: Qt.formatDate(calFace.viewDate, "MMMM yyyy").toUpperCase()
                    color: Theme.signal
                }
                PillBtn { visible: arcWin.calMonthOffset !== 0; label: "•"; implicitWidth: 18; onTapped: arcWin.calMonthOffset = 0 }
                PillBtn { label: "▶"; implicitWidth: 22; onTapped: arcWin.calMonthOffset++ }
            }
            GridLayout {
                Layout.fillWidth: true; columns: 7; rowSpacing: 2; columnSpacing: 2
                Repeater {
                    model: ["M", "T", "W", "T", "F", "S", "S"]
                    Mono { required property string modelData; text: modelData; color: Theme.muted; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; font.pixelSize: Theme.sizeXs - 1 }
                }
                Repeater {
                    model: calFace.calCells
                    Rectangle {
                        id: dayCell
                        required property int modelData
                        readonly property bool isToday: modelData > 0 && arcWin.calMonthOffset === 0 && modelData === arcWin.nowDate.getDate()
                        Layout.fillWidth: true; implicitHeight: 18
                        color: isToday ? Theme.signal : (modelData > 0 ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.5) : "transparent")
                        border.width: isToday ? 0 : (modelData > 0 ? 1 : 0)
                        border.color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.25)
                        Mono {
                            anchors.centerIn: parent
                            text: dayCell.modelData > 0 ? String(dayCell.modelData) : ""
                            color: dayCell.isToday ? Theme.base : Theme.textSecondary
                            font.pixelSize: Theme.sizeXs - 1
                        }
                    }
                }
            }
        }

        // ── FACE 4: NOTIFICATIONS (Live NotificationService Feed) ──
        ColumnLayout {
            visible: arcWin.activeFace === "notifications"
            anchors { top: topBar.bottom; topMargin: 8; left: parent.left; right: parent.right; bottom: parent.bottom }
            spacing: 5

            RowLayout {
                Layout.fillWidth: true; spacing: 4
                Mono { text: "ALERTS // " + String(NotificationService.unreadCount).padStart(2, "0"); color: NotificationService.unreadCount > 0 ? Theme.signal : Theme.muted; Layout.fillWidth: true }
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
                            Layout.fillWidth: true; implicitHeight: 34
                            color: Theme.surface; border.width: 1
                            border.color: modelData.urgency === "critical" ? Theme.signal : Theme.hairline
                            RowLayout {
                                anchors.fill: parent; anchors.margins: 5; spacing: 4
                                Column {
                                    Layout.fillWidth: true; spacing: 1
                                    Mono { width: parent.width; elide: Text.ElideRight; text: String(nCard.modelData.summary || nCard.modelData.appName || "ALERT").toUpperCase(); font.pixelSize: Theme.sizeXs - 1 }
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
                        Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 28
                        text: "ALL CLEAR // NO ALERTS"; color: Theme.muted
                    }
                }
            }
        }
    }
}
