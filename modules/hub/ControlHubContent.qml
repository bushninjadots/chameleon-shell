pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.modules.relay

// ControlHubContent — the Control Hub as a plain Item (ControlHub's window hosts it; tools/pen-hub-check.mjs mounts
// it offscreen). Sandbox grid (styles/control-hub.css): three columns 1.15 / .96 / .91 fr under a full-width top bar —
// profile banner over two columns beside quick settings, then music + notes │ calendar │ notifications. Under 1000 px
// it drops to two columns, under 625 px to one (notes then follow music, before the calendar). The blocks read this item as `host`.
// Skin: ShellState.layout.skin "faultline" = borderless, no panel fills, a light veil and soft scrims behind text
// (faultline.css); anything else = a base-tinted veil with surface cards like the rest of the shell.
FocusScope {
    id: root

    property bool open: false
    signal closeRequested()

    readonly property bool faultline: (ShellState.layout || {}).skin === "faultline"
    readonly property bool live: root.visible && root.open
    readonly property bool motion: root.live && !Theme.reducedMotion
    function a(c, alpha) { return Qt.rgba(c.r, c.g, c.b, alpha) }

    // reveal: fade + 9 px rise (sandbox hub-reveal)
    property real reveal: root.open ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: Theme.animMs(240); easing.type: Easing.OutCubic } }

    // clock data (ticks while open, reduced motion or not)
    property date now: new Date()
    readonly property date zonedNow: ChronoService.zoned(root.now)
    Timer {
        interval: 1000; repeat: true; triggeredOnStart: true
        running: root.live
        onTriggered: root.now = new Date()
    }

    // service holds, only while the hub is open
    RelayHold { target: MprisService; when: root.live }
    RelayHold { target: BrightnessService; when: root.live }
    RelayHold { target: AudioService; key: "spectrumUsers"; when: root.motion && MprisService.playing }

    onOpenChanged: if (open) { flick.contentY = 0; root.forceActiveFocus(); Qt.callLater(root.focusView) }
    Keys.onEscapePressed: root.closeRequested()

    // detail panels (Ui.controlHubView: wifi | bt | audio | music | system) over the grid; Escape / Back → plain Hub
    readonly property string panelView: root.open ? Ui.controlHubView : ""
    readonly property Item panelLayer: panels           // for tools/pen-hub-check.mjs
    readonly property Item quickBlock: quick
    onPanelViewChanged: Qt.callLater(root.focusView)
    function focusView() {
        if (root.panelView !== "") panels.focusPanel()
        else if (root.open) root.forceActiveFocus()
    }
    function back() { Ui.controlHubView = "" }

    function jump(kind) {
        root.closeRequested()
        if (kind === "apps") { Ui.launcherMode = "apps"; Ui.launcherOpen = true }
        else if (kind === "workspaces") Ui.workspaceOverviewOpen = true
        else if (kind === "wallpapers") Ui.wallpaperOpen = true
        else if (kind === "notifications") Ui.notificationsOpen = true
    }

    // ── grid ──
    readonly property int mode: width > 1000 ? 3 : width > 625 ? 2 : 1
    readonly property real frameW: Math.min(1510, width)
    readonly property real padX: mode === 1 ? 16 : Math.max(18, Math.min(70, width * 0.041))
    readonly property real gapX: mode === 3 ? Math.max(18, Math.min(46, width * 0.03)) : 24
    readonly property real gapY: mode === 3 ? 30 : mode === 2 ? 22 : 20
    readonly property real innerW: frameW - padX * 2
    readonly property real x0: (width - frameW) / 2 + padX
    readonly property var cols: {
        const fr = mode === 3 ? [1.15, 0.96, 0.91] : mode === 2 ? [1, 1] : [1]
        const sum = fr.reduce((s, f) => s + f, 0)
        const room = innerW - gapX * (fr.length - 1)
        let x = x0
        return fr.map(f => { const w = room * f / sum; const c = { x: x, w: w }; x += w + gapX; return c })
    }
    readonly property var c0: cols[0]
    readonly property var c1: cols[mode > 1 ? 1 : 0]
    readonly property var c2: cols[mode > 2 ? 2 : mode - 1]
    readonly property real topY: mode === 1 ? 16 : 27
    readonly property real row2Y: topY + top.height + gapY
    readonly property real row2H: mode === 1 ? profile.implicitHeight : Math.max(profile.implicitHeight, quick.implicitHeight)
    readonly property real row3Y: mode === 1 ? quick.y + quick.height + gapY : row2Y + row2H + gapY
    readonly property Item calendarBlock: calendar     // for tools/pen-hub-check.mjs
    readonly property Item profileBlock: profile
    readonly property real contentH: Math.max(music.y + music.height, notes.y + notes.height, calendar.y + calendar.height,
                                              events.y + events.height) + 36

    // veil (sandbox .control-hub background); faultline stays lighter than solid but dense enough that windows behind
    // don't read through the text (audit V-9)
    Rectangle {
        anchors.fill: parent
        opacity: root.reveal
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: root.a(Theme.base, root.faultline ? 0.84 : 0.95) }
            GradientStop { position: 0.57; color: root.a(Theme.base, root.faultline ? 0.72 : 0.85) }
            GradientStop { position: 1.0; color: root.a(Theme.base, root.faultline ? 0.82 : 0.93) }
        }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: Math.max(height, root.contentH)
        interactive: root.contentH > height
        boundsBehavior: Flickable.StopAtBounds
        opacity: root.reveal
        transform: Translate { y: (1 - root.reveal) * 9 }
        enabled: root.panelView === ""        // out of the tab chain and pointer while a panel is in front

        // a click on empty space closes (the blocks swallow their own clicks)
        MouseArea {
            width: flick.contentWidth; height: flick.contentHeight
            onClicked: root.closeRequested()
        }

        HubTop {
            id: top
            host: root
            x: root.x0; y: root.topY
            width: root.innerW
        }
        HubProfile {
            id: profile
            host: root
            x: root.c0.x; y: root.row2Y
            width: root.mode === 3 ? root.c1.x + root.c1.w - root.c0.x : root.c0.w
            height: root.mode === 1 ? implicitHeight : root.row2H
        }
        HubQuick {
            id: quick
            host: root
            x: root.mode === 1 ? root.c0.x : root.cols[root.cols.length - 1].x
            y: root.mode === 1 ? profile.y + profile.height + root.gapY : root.row2Y
            width: root.mode === 1 ? root.c0.w : root.cols[root.cols.length - 1].w
        }
        HubMusic {
            id: music
            host: root
            x: root.c0.x; y: root.row3Y
            width: root.c0.w
        }
        HubCalendar {
            id: calendar
            host: root
            x: root.c1.x
            y: root.mode === 1 ? notes.y + notes.height + root.gapY : root.row3Y
            width: root.c1.w
        }
        HubEvents {
            id: events
            host: root
            x: root.c2.x
            y: root.mode === 3 ? root.row3Y
             : root.mode === 2 ? notes.y + notes.height + root.gapY
             : calendar.y + calendar.height + root.gapY
            width: root.c2.w
        }
        HubNotes {
            id: notes
            host: root
            x: root.c0.x
            y: music.y + music.height + root.gapY
            width: root.c0.w
        }
    }

    HubPanelLayer {
        id: panels
        anchors.fill: parent
        host: root
        view: root.panelView
        onBackRequested: root.back()
        onCloseRequested: root.closeRequested()
    }
}
