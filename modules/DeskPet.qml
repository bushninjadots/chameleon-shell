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
import "pet/PetFloor.js" as PF

// DeskPet — Cham, a jelly chameleon living on a full-width floor strip above the bottom bar of the main screen (specs:
// docs/superpowers/specs/2026-11-30-desk-pet-design.md, 2026-12-01-desk-pet-v2-design.md). Layer Bottom: behind windows;
// only his hit box (body + 24px) takes input. Behaviour in PetBrain.js, motion in PetPhysics.js (gravity, hops), floor
// rules in PetFloor.js, sensing (colour, snacks, windows) in pet/PetSenses.qml, peeking in pet/PetPeek.qml. Zero idle
// cost: frames run only while PetBrain.wantsFrames(); asleep, at most one one-shot timer waits for the next wake.
PanelWindow {
    id: root

    readonly property real floorH: 120
    property bool reducedMotion: Theme.reducedMotion || ContextProfile.lowMotion
    property var mood: PB.mood(new Date().getHours())
    readonly property var opts: ({ reducedMotion: root.reducedMotion, mood: root.mood })
    readonly property var bounds: ({ w: Math.max(120, root.width), h: root.floorH, r: 30 })
    property var brain: PB.initial(Date.now(), Math.random(), root.mood)
    property var phys: Object.assign(PP.create(-1, PP.groundY({ w: 0, h: 120, r: 30 })), { grounded: true })
    property var eyeAngles: [0, 0]
    property var pointer: null                    // window coords while the pointer is over the hit box
    property real pointerSpeed: 0
    property var lastPointer: null
    property var grab: Qt.point(0, 0)
    property point _pressOrigin: Qt.point(0, 0)
    property double _lastTapAt: 0
    property bool _wasCheshireOnPress: false
    property real hopTo: -1
    property real hopAt: -1
    property var trail: []                         // recent drag samples for the release speed
    property real tongue: 0
    property real snackAngle: -Math.PI / 4
    property color skinColor: Theme.prismTertiary
    property int layer: WlrLayer.Bottom            // QA screenshots raise it; the shell keeps it behind windows
    readonly property point origin: root.screen ? Qt.point(root.screen.x + root.margins.left,
                                                           root.screen.y + root.screen.height - root.margins.bottom - root.floorH) : Qt.point(0, 0)
    visible: Ui.petPreview || !ContextProfile.suspendOverlays
    property bool blocked: !root.visible || (Hyprland.monitorFor(root.screen)?.activeWorkspace?.hasFullscreen ?? false) === true
    readonly property bool readyToEat: StashService.feedMode || food.containsDrag || gulp.running
    readonly property bool framesRunning: root.visible && PB.wantsFrames(root.brain, root.opts)
    readonly property bool timersIdle: !wake.running || root.brain.state === "sleep"
    readonly property alias hitItem: hit
    readonly property alias body: pet              // QA hook
    readonly property alias senses: senses
    // shape follows the smoothed velocity (svx/svy) so pointer-event jitter never flickers his stretch
    readonly property var deform: PP.deform({ vx: root.phys.svx ?? root.phys.vx, vy: root.phys.svy ?? root.phys.vy, squash: root.phys.squash })
    property real followSide: 1                   // which side of a fast pointer he trails on (hysteresis, no 70px flips)
    readonly property real speed: Math.hypot(root.phys.vx, root.phys.vy)

    screen: Quickshell.screens[0]
    anchors { bottom: true; left: true; right: true }
    margins { bottom: ShellState.bottomBarReservedHeight; left: Math.max(0, ShellState.bezelWidth); right: Math.max(0, ShellState.bezelWidth) }
    implicitHeight: root.floorH
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region { item: hit }
    WlrLayershell.namespace: "chameleon-pet"
    WlrLayershell.layer: StashService.feedMode ? WlrLayer.Overlay : root.layer

    // first size: start at home; later (bezel/resolution change): pull him and his hop target back onto the floor
    function fitToWidth() {
        if (root.width <= 0) return
        if (root.phys.x < 0) {
            root.phys = Object.assign(PP.create(PF.hopTarget(0, root.width, 30, [], 0, true), PP.groundY(root.bounds)), { grounded: true })
            senses.settledAt(root.phys.x)
            return
        }
        const lo = root.bounds.r, hi = root.width - root.bounds.r
        if (root.phys.x > hi || root.phys.x < lo) root.phys = Object.assign({}, root.phys, { x: Math.max(lo, Math.min(hi, root.phys.x)), vx: 0 })
        if (root.hopTo > hi) root.hopTo = hi
    }
    onWidthChanged: root.fitToWidth()

    // ── events (the hit-box handlers, the senses and the QA harness call the same functions) ──
    function feed(type, extra) {
        const prev = root.brain
        root.brain = PB.next(prev, Object.assign({ type: type }, extra || {}), Date.now(), Math.random(), root.opts)
        if (root.brain.tongueAt >= 0 && root.brain.tongueAt !== prev.tongueAt) flick.restart()
        if (root.brain.state === "held" && prev.state !== "held") glint.trigger()
        if (root.brain.state === "petted" && prev.state !== "petted" && !root.reducedMotion)
            root.phys = Object.assign({}, root.phys, { squashV: root.phys.squashV + 2.2 })      // a happy wobble
        if (root.brain.state === "wander" && !root.brain.hopping && (prev.state !== "wander" || type === "hopDone"))
            root.hopAt = Date.now() + 400 + Math.random() * 500
        if (prev.state === "sleep" && root.brain.state !== "sleep") senses.settledAt(root.phys.x)   // woke: look at the floor
        root.schedule()
    }
    function snack(angle) { root.snackAngle = angle; root.feed("snack") }
    function lick(angle) { if (angle !== undefined) root.snackAngle = angle; flick.restart() }   // PetTongue (with chew)
    function chew() { gulp.restart() }
    property QtObject quirks: null                                 // PetQuirks sets itself (PetSenses calls shed())
    function pointerEntered() { if (leaveGrace.running) { leaveGrace.stop(); return } root.lastPointer = null; root.pointerSpeed = 0; root.feed("pointerEnter") }
    function pointerLeft() { root.pointer = null; root.feed("pointerLeave") }
    // his hit box moves with him, so it can slip from under a still pointer for a frame: leave only after a short grace
    Timer { id: leaveGrace; interval: 220; onTriggered: root.pointerLeft() }
    function pointerAt(x, y) {
        const now = Date.now(), lp = root.lastPointer
        // smoothed: one fast event no longer flips him between "follow at a distance" and "come under the pointer"
        if (lp && now > lp.t) root.pointerSpeed += (Math.hypot(x - lp.x, y - lp.y) / Math.max(8, now - lp.t) * 1000 - root.pointerSpeed) * 0.35
        root.lastPointer = { x: x, y: y, t: now }
        root.pointer = Qt.point(x, y)
        if (root.brain.still) root.feed("moved")
        // petting: slow over the top half of his body
        const overHead = Math.abs(x - root.phys.x) < 24 && y < root.phys.y && y > root.phys.y - 30
        if (overHead && root.pointerSpeed < 120) root.feed("slowOver")
        else if (root.brain.slowSince >= 0 || root.brain.state === "petted") root.feed("fastOrAway")
        if (root.reducedMotion) {
            const a = Math.atan2(y - (root.phys.y - 13), x - root.phys.x)
            root.eyeAngles = [a, a]
        }
    }
    function pressAt(x, y) { root._wasCheshireOnPress = root.brain.state === "cheshire"; root._pressOrigin = Qt.point(x, y); root.pointer = Qt.point(x, y); root.grab = Qt.point(x - root.phys.x, y - root.phys.y); root.trail = [{ x: x, y: y, t: Date.now() }]; root.feed("press") }
    function dragTo(x, y) {
        root.pointer = Qt.point(x, y)
        root.trail = root.trail.concat([{ x: x, y: y, t: Date.now() }]).slice(-5)
        if (root.reducedMotion) root.phys = PP.create(Math.max(30, Math.min(root.bounds.w - 30, x - root.grab.x)), Math.max(30, Math.min(root.floorH - 30, y - root.grab.y)))
    }
    function releaseWithSpeed(v) {
        const a = root.trail.length > 1 ? root.trail[0] : null, b = root.trail[root.trail.length - 1]
        const dx = a ? b.x - a.x : -1, dy = a ? b.y - a.y : 0, len = Math.hypot(dx, dy) || 1
        const moved = root.pointer ? Math.hypot(root.pointer.x - root._pressOrigin.x, root.pointer.y - root._pressOrigin.y) : 99
        if (v > 80 && !root.reducedMotion) root.phys = Object.assign({}, root.phys, { vx: dx / len * v, vy: dy / len * v, grounded: false })
        else root.phys = Object.assign({}, root.phys, { grounded: false })      // let go: he drops to the floor
        if (root.reducedMotion) root.phys = Object.assign(PP.create(root.phys.x, PP.groundY(root.bounds)), { grounded: true })
        root.feed("release", { speed: v })
        if (v <= 40 && moved < 8 && !root.reducedMotion) {
            const now = Date.now()
            if (now - root._lastTapAt <= 380) {
                root._lastTapAt = 0
                if (!root._wasCheshireOnPress) root.feed("cheshireStart", { force: true })
            } else {
                root._lastTapAt = now
            }
        }
    }
    // speed over the last 80 ms up to the release itself: a drag that stopped before letting go doesn't fling
    function release() {
        const now = Date.now(), recent = root.trail.filter(s => now - s.t <= 80)
        const a = recent[0], b = recent[recent.length - 1]
        root.releaseWithSpeed(recent.length > 1 ? Math.hypot(b.x - a.x, b.y - a.y) / Math.max(16, now - a.t) * 1000 : 0)
    }
    function cancelGrab() { if (root.brain.state === "held") root.releaseWithSpeed(0); root.pointerLeft() }   // compositor/Qt took the grab away
    function gate(on) { root.feed("gate", { blocked: on || vitals.dnd }) }
    // back from the prism (PetPerch): lands under it with a squash, then wanders on
    function landFromPerch(sx) {
        const lx = sx - (root.origin.x - (root.screen ? root.screen.x : 0))
        root.phys = Object.assign(PP.create(Math.max(30, Math.min(root.bounds.w - 30, lx)), PP.groundY(root.bounds)), { grounded: true, squashV: root.reducedMotion ? 0 : 3 })
        root.feed("perchDone")
    }
    function forceSleep() { root.pointer = null; root.brain = Object.assign(PB.initial(Date.now(), Math.random(), root.mood), { paused: root.brain.paused }); root.schedule() }
    function qaGeometry() { return Math.round(root.origin.x + root.phys.x - 70) + "," + Math.round(root.origin.y + root.phys.y - 70) + " 140x140" }
    onBlockedChanged: {
        if (root.blocked && root.brain.state === "peek") root.feed("peekDone")
        if (root.blocked && root.brain.state === "perch") root.feed("perchDone")
        if (root.blocked && root.brain.state === "cheshire") root.feed("cheshireDone")
        root.gate(root.blocked)
    }
    Component.onCompleted: if (root.blocked) root.gate(true)          // created while a fullscreen window is up
    onReducedMotionChanged: root.schedule()
    onReadyToEatChanged: root.schedule()

    Connections {
        target: StashService
        function onGulp() { gulp.restart() }
    }
    Timer {
        id: gulp
        interval: 520
        onTriggered: StashService.feedMode = false
    }

    // one one-shot timer for the next decision (wake, end of watch, next hop, 30 s doze); never repeats
    function schedule() {
        root.mood = vitals.tune(PB.mood(new Date().getHours()))
        const b = root.brain, now = Date.now()
        let at = -1
        if (b.paused || root.readyToEat) at = -1
        else if (b.state === "sleep") at = root.reducedMotion ? -1 : b.nextWakeAt
        else if (b.state === "cheshire") at = b.cheshireUntil
        else if (b.state === "curious" && !b.pointerIn) at = root.reducedMotion ? b.lastPointerAt + 30000 : b.watchUntil
        else if (b.state === "wander" && !b.hopping) at = root.reducedMotion ? b.lastPointerAt + 30000 : root.hopAt
        if (at < 0) { wake.stop(); return }
        wake.interval = Math.max(16, at - now)
        wake.restart()
    }
    function startHop() {
        const b = root.brain
        root.hopTo = PF.hopTarget(root.phys.x, root.bounds.w, root.bounds.r, senses.keepOuts(), Math.random(), b.homeward)
        if (!b.homeward && perch.tryClimb()) return                    // sometimes: up to hang under the prism instead
        const cov = b.homeward ? null : senses.coveredAt(root.hopTo)
        if (cov) { root.feed("peekStart", { covered: cov }); if (root.brain.state === "peek") return }
        else if (!b.homeward) { root.feed("cheshireStart"); if (root.brain.state === "cheshire") return }
        quirks.rock(() => { if (root.brain.state === "wander" && !root.brain.hopping) { root.phys = PP.hop(root.phys, root.hopTo, 24, 1400); root.feed("hopStart") } })
    }
    Timer {
        id: wake
        repeat: false
        onTriggered: {
            const b = root.brain
            if (b.state === "wander" && !b.hopping && b.hops > 0 && !root.reducedMotion && Date.now() >= root.hopAt - 5) root.startHop()
            else root.feed("tick")
        }
    }

    // ── frame loop (awake states only) ── stepped at <= 60 Hz: the panel runs 120 Hz, and each step re-runs every phys binding
    property real _frameAcc: 0
    FrameAnimation {
        running: root.framesRunning
        onTriggered: { root._frameAcc += frameTime; if (root._frameAcc < 0.0155) return; root.frame(Math.min(0.05, root._frameAcc)); root._frameAcc = 0 }
    }
    function frame(dt) {
        const b = root.brain, p = root.pointer, airborne = !root.phys.grounded
        let mode = airborne ? "air" : "ground", target = null
        if (b.state === "held" && p) { mode = "held"; target = Qt.point(p.x - root.grab.x, p.y - root.grab.y) }
        else if (b.state === "curious" && p && !airborne) {
            // follow along the floor at a small distance; a slow pointer may rest over his head
            // trail side changes only once the pointer is clearly past him; the gap grows smoothly with pointer speed
            if (root.phys.x > p.x + 14) root.followSide = 1
            else if (root.phys.x < p.x - 14) root.followSide = -1
            const gap = 36 * Math.max(0, Math.min(1, (root.pointerSpeed - 80) / 160))
            // kept inside the walls, or the wall bounce never lets him come to rest
            target = Qt.point(Math.max(root.bounds.r, Math.min(root.bounds.w - root.bounds.r, p.x + root.followSide * gap)), 0)
        } else if (b.state === "wander" && b.hopping && !airborne) target = Qt.point(root.hopTo, 0)
        root.phys = PP.step(root.phys, dt, { mode: mode, target: target, bounds: root.bounds })
        if (b.state === "cheshire" && !p) {
            const t = Date.now() * 0.001
            root.eyeAngles = [
                root.eyeAngles[0] + dt * (1.7 + 0.9 * Math.sin(t * 1.9)),
                root.eyeAngles[1] - dt * (1.4 + 1.1 * Math.cos(t * 2.3))
            ]
        } else {
            root.eyeAngles = PP.eyes(root.eyeAngles, Qt.point(root.phys.x, root.phys.y - 13), p, dt, quirks.scan(p ? Math.atan2(p.y - root.phys.y + 13, p.x - root.phys.x) : null))
        }
        const rest = PP.atRest(root.phys, { onFloor: true })
        if (b.state === "flung" && rest) { root.feed("settled"); senses.settledAt(root.phys.x) }
        else if (b.state === "petted" && Date.now() - b.since >= 1000) root.feed("petDone")
        else if (b.state === "curious" && p && rest) {
            // caught up and eyes locked on a parked pointer: stop frames until it moves (PetBrain "still")
            const a = Math.atan2(p.y - (root.phys.y - 13), p.x - root.phys.x)
            const off = e => Math.abs(Math.atan2(Math.sin(e - a), Math.cos(e - a)))
            if (off(root.eyeAngles[0]) < 0.01 && off(root.eyeAngles[1]) < 0.01) root.feed("still")
        }
        else if (b.state === "wander" && b.hopping && rest && Math.abs(root.phys.x - root.hopTo) < 3) { root.feed("hopDone"); senses.settledAt(root.phys.x) }
    }

    GlintPulse { id: glint; active: root.visible }
    SequentialAnimation {
        id: flick
        NumberAnimation { target: root; property: "tongue"; to: 1; duration: Theme.animMs(110); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "tongue"; to: 0; duration: Theme.animMs(140); easing.type: Easing.OutCubic }
    }
    Behavior on skinColor { ColorAnimation { duration: Theme.animMs(900); easing.type: Easing.OutCubic } }

    PetSenses { id: senses; pet: root }
    PetVitalsHost { id: vitals; pet: root }
    PetPerchHost { id: perch; pet: root }
    PetCamoFail { id: camoFail; pet: root }
    PetTongue { pet: root }
    PetQuirks { id: quirks; pet: root; visible: pet.visible }
    PetBadges { x: root.phys.x; y: root.phys.y; visible: pet.visible; zz: vitals.cond.zz; sweat: vitals.panting; waiting: vitals.waiting; moving: !root.reducedMotion }
    // the covering window closed/moved or fullscreen started mid-peek: duck at once
    Connections {
        target: Hypr
        enabled: root.brain.state === "peek"
        function onWindowsUpdated() { if (!senses.coveredAt(root.hopTo)) root.feed("peekDone") }
    }

    PetBody {
        id: pet
        visible: root.readyToEat || (root.brain.state !== "peek" && root.brain.state !== "perch")
        x: root.phys.x - pet.cx + quirks.sway
        y: root.phys.y - pet.cy
        rotation: quirks.lean
        stretchX: root.deform.sx; stretchY: root.deform.sy; angle: root.deform.angle
        eyeL: root.framesRunning || root.brain.state === "cheshire" ? root.eyeAngles[0] : quirks.l
        eyeR: root.framesRunning || root.brain.state === "cheshire" ? root.eyeAngles[1] : quirks.r
        eyeMode: camoFail.sheepish ? "squint" : gulp.running ? "happy" : (root.readyToEat || root.brain.state === "cheshire") ? "open" : root.brain.state === "sleep" ? "closed" : root.brain.state === "petted" ? "happy" : root.brain.state === "held" ? "squint" : vitals.droopy ? "squint" : "open"
        mouth: food.containsDrag ? 1 : gulp.running ? 0.3 : vitals.panting ? 0.35 : 0
        moodTint: vitals.tint
        moodAmount: vitals.tintAmount
        transformOrigin: Item.Bottom
        Behavior on moodAmount { NumberAnimation { duration: Theme.animMs(500); easing.type: Easing.OutCubic } }
        tongue: root.readyToEat ? 0 : root.tongue
        tongueAngle: root.pointer ? Math.atan2(root.pointer.y - root.phys.y, root.pointer.x - root.phys.x) : root.snackAngle
        camo: Math.max(root.brain.state === "sleep" ? 1 : 0, camoFail.camo)
        pattern: camoFail.pattern; patternMix: camoFail.mix
        cheshire: (!root.readyToEat && root.brain.state === "cheshire") ? 1 : 0
        camoMix: root.mood.camoMix; camoOpacity: root.mood.camoOpacity
        skinColor: root.skinColor
        alert: root.brain.state === "curious" || root.brain.state === "held" ? 1 : 0
        Behavior on alert { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
        Behavior on camo { NumberAnimation { duration: Theme.animMs(700); easing.type: Easing.OutCubic } }
        Behavior on cheshire { NumberAnimation { duration: Theme.animMs(620); easing.type: Easing.InOutCubic } }
        tailCurl: 1 - Math.min(1, root.speed / 700)
        toeGrip: root.phys.grounded ? 1 - Math.min(1, Math.abs(root.phys.vx) / 250) : 0
        held: root.brain.state === "held"
        glint: glint.value
        windowOrigin: root.origin
    }

    // peeking: a head-only, click-through window over the covering window's bottom edge (created only while peeking)
    LazyLoader {
        active: !root.readyToEat && root.brain.state === "peek" && root.brain.peek !== null
        PetPeek {
            screen: root.screen
            px: root.origin.x - (root.screen ? root.screen.x : 0) + root.hopTo
            edgeY: root.brain.peek ? root.brain.peek.bottom - (root.screen ? root.screen.y : 0) : 0
            skinColor: root.skinColor
            onFinished: Qt.callLater(() => root.feed("peekDone"))   // not from inside its own animation
        }
    }

    // hit box: body + 24px, moves with the pet; the window mask follows it. Held: the whole strip, so a fast drag can
    // never leave it. Curious: a little wider, so following the pointer doesn't slide the box out from under it.
    Item {
        id: hit
        readonly property bool heldNow: root.brain.state === "held"
        readonly property real box: root.brain.state === "curious" || root.brain.state === "petted" ? 130 : 94
        x: heldNow ? 0 : root.phys.x - box / 2; y: heldNow ? 0 : root.phys.y - box / 2
        width: heldNow ? root.width : box; height: heldNow ? root.floorH : box
        visible: root.readyToEat || (root.brain.state !== "peek" && root.brain.state !== "perch")
        Accessible.role: Accessible.Graphic
        Accessible.name: StashService.feedMode ? qsTr("Drop items onto Cham") : qsTr("Desk pet")
        DropArea {
            id: food
            anchors.fill: parent
            onEntered: event => { event.accepted = StashService.accepts(event) }
            onDropped: event => StashService.drop(event, true)
        }
        HoverHandler {
            onHoveredChanged: hovered ? root.pointerEntered() : leaveGrace.restart()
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
