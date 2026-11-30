pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.pet
import "pet/PetBrain.js" as PB
import "pet/PetPhysics.js" as PP

// DeskPet — Cham, a jelly chameleon in the bottom-right corner of the desktop (spec:
// docs/superpowers/specs/2026-11-30-desk-pet-design.md). Layer Bottom: it lives behind windows and only its own
// hit box (body + 24px) takes input. Behaviour in PetBrain.js, motion in PetPhysics.js. Zero idle cost: frames run
// only while PetBrain.wantsFrames() (never asleep, settled, gated or under reduced motion); asleep, at most one
// one-shot timer waits for the next wake.
PanelWindow {
    id: root

    property bool reducedMotion: Theme.reducedMotion
    readonly property var opts: ({ reducedMotion: root.reducedMotion })
    readonly property var bounds: ({ w: 280, h: 180, r: 30 })
    property var brain: PB.initial(Date.now(), Math.random())
    property var phys: PP.create(210, 150)
    property var eyeAngles: [0, 0]
    property var pointer: null                    // zone coords while the pointer is over the hit box
    property var grab: Qt.point(0, 0)
    property var hopTarget: null
    property real hopAt: -1
    property var trail: []                         // recent drag samples for the release speed
    property real tongue: 0
    property int layer: WlrLayer.Bottom            // QA screenshots raise it; the shell keeps it behind windows
    // the window's top-left in global px (bottom/right anchored), for PrismRim's light and QA grabs
    readonly property point origin: root.screen ? Qt.point(root.screen.x + root.screen.width - root.margins.right - root.bounds.w,
                                                           root.screen.y + root.screen.height - root.margins.bottom - root.bounds.h) : Qt.point(0, 0)
    property bool blocked: (Hyprland.monitorFor(root.screen)?.activeWorkspace?.hasFullscreen ?? false) === true
    readonly property bool framesRunning: root.visible && PB.wantsFrames(root.brain, root.opts)
    readonly property bool timersIdle: !wake.running || root.brain.state === "sleep"
    readonly property alias hitItem: hit
    readonly property alias body: pet              // QA hook
    readonly property var deform: PP.deform(root.phys)
    readonly property real speed: Math.hypot(root.phys.vx, root.phys.vy)

    screen: Quickshell.screens[0]
    anchors { bottom: true; right: true }
    margins { bottom: ShellState.bottomBarReservedHeight; right: Math.max(8, ShellState.bezelWidth + 8) }
    implicitWidth: root.bounds.w
    implicitHeight: root.bounds.h
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region { item: hit }
    WlrLayershell.namespace: "chameleon-pet"
    WlrLayershell.layer: root.layer

    // ── events (the hit-box handlers and the QA harness call the same functions) ──
    function feed(type, extra) {
        const prev = root.brain
        root.brain = PB.next(prev, Object.assign({ type: type }, extra || {}), Date.now(), Math.random(), root.opts)
        if (root.brain.tongueAt >= 0 && root.brain.tongueAt !== prev.tongueAt) flick.restart()
        if (root.brain.state === "held" && prev.state !== "held") glint.trigger()
        if (root.brain.state === "wander" && !root.brain.hopping && (prev.state !== "wander" || type === "hopDone"))
            root.hopAt = Date.now() + 400 + Math.random() * 500
        root.schedule()
    }
    function pointerEntered() { root.feed("pointerEnter") }
    function pointerLeft() { root.pointer = null; root.feed("pointerLeave") }
    function pointerAt(x, y) {
        root.pointer = Qt.point(x, y)
        if (root.brain.still) root.feed("moved")
        if (root.reducedMotion) {
            const a = Math.atan2(y - (root.phys.y - 13), x - root.phys.x)
            root.eyeAngles = [a, a]
        }
    }
    function pressAt(x, y) { root.pointer = Qt.point(x, y); root.grab = Qt.point(x - root.phys.x, y - root.phys.y); root.trail = [{ x: x, y: y, t: Date.now() }]; root.feed("press") }
    function dragTo(x, y) {
        root.pointer = Qt.point(x, y)
        root.trail = root.trail.concat([{ x: x, y: y, t: Date.now() }]).slice(-5)
        if (root.reducedMotion) root.phys = PP.create(Math.max(root.bounds.r, Math.min(root.bounds.w - root.bounds.r, x - root.grab.x)), Math.max(root.bounds.r, Math.min(root.bounds.h - root.bounds.r, y - root.grab.y)))
    }
    function releaseWithSpeed(v) {
        const a = root.trail.length > 1 ? root.trail[0] : null, b = root.trail[root.trail.length - 1]
        const dx = a ? b.x - a.x : -1, dy = a ? b.y - a.y : 0, len = Math.hypot(dx, dy) || 1
        if (v > 80 && !root.reducedMotion) root.phys = Object.assign({}, root.phys, { vx: dx / len * v, vy: dy / len * v })
        root.feed("release", { speed: v })
    }
    // speed over the last 80 ms up to the release itself: a drag that stopped before letting go doesn't fling
    function release() {
        const now = Date.now(), recent = root.trail.filter(s => now - s.t <= 80)
        const a = recent[0], b = recent[recent.length - 1]
        root.releaseWithSpeed(recent.length > 1 ? Math.hypot(b.x - a.x, b.y - a.y) / Math.max(16, now - a.t) * 1000 : 0)
    }
    function cancelGrab() { root.releaseWithSpeed(0); root.pointerLeft() }   // compositor/Qt took the grab away
    function gate(on) { root.feed("gate", { blocked: on }) }
    function forceSleep() { root.pointer = null; root.brain = Object.assign(PB.initial(Date.now(), Math.random()), { paused: root.brain.paused }); root.schedule() }
    function qaGeometry() { return Math.round(root.origin.x + hit.x - 23) + "," + Math.round(root.origin.y + hit.y - 23) + " 140x140" }
    onBlockedChanged: root.gate(root.blocked)
    Component.onCompleted: if (root.blocked) root.gate(true)          // created while a fullscreen window is up
    onReducedMotionChanged: root.schedule()

    // one one-shot timer for the next decision (wake, end of watch, next hop, 30 s doze); never repeats
    function schedule() {
        const b = root.brain, now = Date.now()
        let at = -1
        if (b.paused) at = -1
        else if (b.state === "sleep") at = root.reducedMotion ? -1 : b.nextWakeAt
        else if (b.state === "curious" && !b.pointerIn) at = root.reducedMotion ? b.lastPointerAt + 30000 : b.watchUntil
        else if (b.state === "wander" && !b.hopping) at = root.reducedMotion ? b.lastPointerAt + 30000 : root.hopAt
        if (at < 0) { wake.stop(); return }
        wake.interval = Math.max(16, at - now)
        wake.restart()
    }
    Timer {
        id: wake
        repeat: false
        onTriggered: {
            const b = root.brain
            if (b.state === "wander" && !b.hopping && b.hops > 0 && !root.reducedMotion && Date.now() >= root.hopAt - 5) {
                const r = root.bounds.r, ang = Math.random() * Math.PI * 2, d = 40 + Math.random() * 60
                root.hopTarget = Qt.point(Math.max(r, Math.min(root.bounds.w - r, root.phys.x + Math.cos(ang) * d)),
                                          Math.max(r, Math.min(root.bounds.h - r, root.phys.y + Math.sin(ang) * d * 0.5)))
                root.feed("hopStart")
            } else root.feed("tick")
        }
    }

    // ── frame loop (awake states only) ──
    FrameAnimation {
        running: root.framesRunning
        onTriggered: root.frame(Math.min(0.05, frameTime))
    }
    function frame(dt) {
        const b = root.brain, p = root.pointer
        let mode = "free", target = null
        if (b.state === "held" && p) { mode = "held"; target = Qt.point(p.x - root.grab.x, p.y - root.grab.y) }
        else if (b.state === "curious" && p) {
            // follow at a small distance
            const dx = root.phys.x - p.x, dy = root.phys.y - p.y, d = Math.hypot(dx, dy) || 1
            mode = "spring"; target = Qt.point(p.x + dx / d * 36, p.y + dy / d * 36)
        } else if (b.state === "wander" && b.hopping && root.hopTarget) { mode = "spring"; target = root.hopTarget }
        root.phys = PP.step(root.phys, dt, { mode: mode, target: target, bounds: root.bounds })
        root.eyeAngles = PP.eyes(root.eyeAngles, Qt.point(root.phys.x, root.phys.y - 13), p, dt)
        if (b.state === "flung" && PP.atRest(root.phys)) root.feed("settled")
        else if (b.state === "curious" && p && PP.atRest(root.phys)) {
            // caught up and eyes locked on a parked pointer: stop frames until it moves (PetBrain "still")
            const a = Math.atan2(p.y - (root.phys.y - 13), p.x - root.phys.x)
            const off = e => Math.abs(Math.atan2(Math.sin(e - a), Math.cos(e - a)))
            if (off(root.eyeAngles[0]) < 0.01 && off(root.eyeAngles[1]) < 0.01) root.feed("still")
        }
        else if (b.state === "wander" && b.hopping && PP.atRest(root.phys) && Math.hypot(root.phys.x - root.hopTarget.x, root.phys.y - root.hopTarget.y) < 2) root.feed("hopDone")
    }

    GlintPulse { id: glint; active: root.visible }
    SequentialAnimation {
        id: flick
        NumberAnimation { target: root; property: "tongue"; to: 1; duration: Theme.animMs(110); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "tongue"; to: 0; duration: Theme.animMs(140); easing.type: Easing.OutCubic }
    }

    PetBody {
        id: pet
        x: root.phys.x - pet.cx
        y: root.phys.y - pet.cy
        stretchX: root.deform.sx; stretchY: root.deform.sy; angle: root.deform.angle
        eyeL: root.eyeAngles[0]; eyeR: root.eyeAngles[1]
        eyeMode: root.brain.state === "sleep" ? "closed" : root.brain.state === "held" ? "squint" : "open"
        tongue: root.tongue
        tongueAngle: root.pointer ? Math.atan2(root.pointer.y - root.phys.y, root.pointer.x - root.phys.x) : 0
        camo: root.brain.state === "sleep" ? 1 : 0
        alert: root.brain.state === "curious" || root.brain.state === "held" ? 1 : 0
        Behavior on alert { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
        Behavior on camo { NumberAnimation { duration: Theme.animMs(700); easing.type: Easing.OutCubic } }
        tailCurl: 1 - Math.min(1, root.speed / 700)
        toeGrip: 1 - Math.min(1, root.speed / 250)
        held: root.brain.state === "held"
        glint: glint.value
        windowOrigin: root.origin
    }

    // hit box: body + 24px, moves with the pet; the window mask follows it
    Item {
        id: hit
        x: root.phys.x - 23 - 24; y: root.phys.y - 23 - 24
        width: 94; height: 94
        Accessible.role: Accessible.Graphic
        Accessible.name: qsTr("Desk pet")
        HoverHandler {
            onHoveredChanged: hovered ? root.pointerEntered() : root.pointerLeft()
            onPointChanged: if (hovered) { const q = hit.mapToItem(null, point.position.x, point.position.y); root.pointerAt(q.x, q.y) }
        }
        MouseArea {
            anchors.fill: parent
            preventStealing: true
            onPressed: m => { const q = mapToItem(null, m.x, m.y); root.pressAt(q.x, q.y) }
            onPositionChanged: m => { if (pressed) { const q = mapToItem(null, m.x, m.y); root.dragTo(q.x, q.y) } }
            onReleased: root.release()
            onCanceled: root.cancelGrab()
        }
    }
}
