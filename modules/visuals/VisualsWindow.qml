import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import "Visuals.js" as V

// VisualsWindow — the visualiser screen over everything on one screen. It exists from the moment it is opened until it has
// closed again (PenSurfaces), keeps the keyboard, and keeps the screen awake while music plays.
// A real MilkDrop preset is drawn by a program of its own, in a layer that must lie under this window: layers lie in the
// order they came, so this window waits for it, or steps one layer down and up again when it comes later. (Hiding and
// showing it instead brings Quickshell 0.3.2 down.)
PanelWindow {
    id: win
    property bool started: false                 // it may be shown
    property bool up: false                      // it has been shown
    property bool hop: false                     // a layer down for a moment, to come back on top
    readonly property bool real: VisualsState.real && !view.still && view.canDraw
    screen: Quickshell.screens.find(s => s.name === VisualsState.screenName) || Quickshell.screens[0]
    visible: win.started
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: VisualsState.open ? null : letGo       // closing: clicks go to what lies under it
    Region { id: letGo }
    WlrLayershell.namespace: "chameleon-visuals"
    WlrLayershell.layer: win.hop ? WlrLayer.Top : WlrLayer.Overlay
    WlrLayershell.keyboardFocus: VisualsState.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    IdleInhibitor { window: win; enabled: VisualsState.open && MprisService.playing }
    UsersDemand { service: MprisService }
    onBackingWindowVisibleChanged: if (backingWindowVisible) win.up = true

    // ── opening ── nothing to wait for, or its picture lies there, or it took too long
    readonly property bool set: Milkdrop.settled || VisualsState.cfg.look !== "milkdrop"
    function start() { if (!win.started) { view.blank = win.real && !picture.ready; win.started = true } }
    onSetChanged: win.look()
    onRealChanged: win.look()
    Component.onCompleted: win.look()
    function look() {
        if (!win.set) return
        if (win.real) { leave.stop(); if (!picture.running) picture.running = true; else if (picture.ready && !view.outside) win.arrive() }
        else { win.start(); view.blank = false; if (view.outside) { view.outside = false; leave.restart() } else picture.running = false }
    }
    Timer { interval: 4000; running: !win.started; onTriggered: win.start() }
    Timer { id: leave; interval: 900; onTriggered: if (!win.real) picture.running = false }     // the shell's own look lies over it by then

    MilkdropPicture {
        id: picture
        output: win.screen ? win.screen.name : ""
        size: V.drawn(win.screen?.width || 1280, win.screen?.height || 720, win.screen?.devicePixelRatio || 1, InkLevel.light)
        calm: VisualsState.calm
        pointer: view.outside ? view.pointer : null
        onReadyChanged: if (ready) win.arrive()
        onFailed: { Milkdrop.spoil(Milkdrop.current); Milkdrop.next() }
        onExited: win.lost()
    }
    function arrive() {
        if (!VisualsState.open) return
        picture.tell("cut " + Milkdrop.file(Milkdrop.current))
        if (!win.started) { view.outside = true; win.start() }
        else { win.hop = true; back.restart() }
    }
    Timer { id: back; interval: 60; onTriggered: { win.hop = false; shine.restart() } }
    Timer { id: shine; interval: 60; onTriggered: if (picture.ready && win.real && VisualsState.open) { picture.tell("show"); view.outside = true; view.blank = false } }
    // a preset brought its program down: leave that one out, and go on with another
    function lost() {
        if (!win.real || !VisualsState.open) return
        view.outside = false; view.blank = true
        if (picture.drew) { Milkdrop.spoil(Milkdrop.current); Milkdrop.next() }
        VisualsState.strikes++
        Qt.callLater(win.look)                   // once it knows itself that it has stopped
    }
    Connections {
        target: Milkdrop
        function onCurrentChanged() { if (win.real && win.started) picture.tell("load " + Milkdrop.file(Milkdrop.current)) }
    }

    // ── the song's cover, for the presets that show it ── any picture the shell can read, saved small, under a new name each time
    Loader {
        active: win.real && win.up
        opacity: 0                               // not hidden: a picture in a hidden item is never drawn
        sourceComponent: MilkdropCover { onSaved: name => picture.cover = name }
    }

    VisualsScreen {
        id: view
        anchors.fill: parent
        open: VisualsState.open && win.up && win.width > 0
        output: win.screen ? win.screen.name : ""
        ratio: win.screen ? win.screen.devicePixelRatio : 1
        from: VisualsState.from
        onRevealed: opening => { if (view.outside) picture.tell([opening ? "open" : "close", Math.round(view.cx), Math.round(view.cy), Math.round(view.from ? view.from.r : 0)].join(" ")) }
        onCloseAsked: VisualsState.close()
        onGone: VisualsState.gone()
    }
    // closed before it was ever shown
    Connections { target: VisualsState; function onOpenChanged() { if (!VisualsState.open && !win.up) VisualsState.gone() } }
}
