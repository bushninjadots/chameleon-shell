pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "PrismMath.js" as PM

// PrismStrip — the centre section as a prism island (chameleon-66b, opt-in: bars.<id>.prism.enabled).
// Each face is a row of ordinary bar modules (PrismFace). It rolls on scroll (modules that use the wheel keep it),
// on a vertical drag (a fling coasts over detents), back to the home face after homeDelay s, and to the face holding
// "volume" / "notifications" when those change. Popouts are the bar's own BarPopoutStage: modules register as
// usual and Module.hostInfo() finds this island's chassis. Physics: PrismMath.js; frames run only while moving.
Item {
    id: prism
    required property var barWin
    readonly property bool isPrismIsland: true     // BarPopoutStage: modules in here open islands on click only
    readonly property var pcfg: barWin.cfg.prism || ({})
    // hand-edited state may hold anything: keep only { name, keys[] } faces (QVariantList: no Array.isArray)
    readonly property var faces: {
        const src = pcfg.faces, out = []
        for (let i = 0; src && i < src.length && out.length < 6; i++) {
            const f = src[i]
            if (!f || typeof f !== "object") continue
            const ks = []
            for (let j = 0; f.keys && typeof f.keys !== "string" && j < f.keys.length; j++) if (typeof f.keys[j] === "string") ks.push(f.keys[j])
            out.push({ name: String(f.name || "").slice(0, 10), keys: ks })
        }
        return out.length > 0 ? out : PM.DEFAULT_FACES
    }
    readonly property int n: faces.length
    readonly property var feel: PM.feel(pcfg.feel)
    readonly property int home: PM.mod(Math.round(Number(pcfg.home) || 0), Math.max(1, n))
    readonly property real homeDelay: pcfg.homeDelay !== undefined ? Math.max(0, Number(pcfg.homeDelay)) : 6
    readonly property real tiltMax: pcfg.tilt !== undefined ? Number(pcfg.tilt) : 6
    readonly property bool react: pcfg.react !== false
    readonly property real pad: Math.max(10, Number(barWin.pad) || 0)
    property real faceH: barWin.barH         // the cutout pill sits a little inside the bar (DynamicBar passes barH - 4)
    readonly property int front: PM.front(targetAngle, n)

    property real angle: 0
    property real vel: 0
    property real targetAngle: 0
    property bool free: false
    property real tilt: 0
    property real tiltTarget: 0
    property bool moving: false
    property bool armed: false            // events only after startup settles
    property int lastNotes: 0

    readonly property real contentW: {
        const ws = []
        for (let i = 0; i < faceRep.count; i++) { const it = faceRep.itemAt(i); ws.push(it ? it.contentW : 0) }
        return PM.widthAt(angle, ws)
    }
    width: Math.round(contentW + pad * 2)
    // the widest face: neighbours lay out against this, so nothing beside the prism moves while it rolls
    readonly property real layoutW: {
        let w = 0
        for (let i = 0; i < faceRep.count; i++) { const it = faceRep.itemAt(i); if (it) w = Math.max(w, it.contentW) }
        return Math.round(w + pad * 2)
    }
    height: faceH

    Accessible.role: Accessible.PageTabList
    Accessible.description: "Up and Down roll the prism"
    activeFocusOnTab: n > 1
    Keys.onUpPressed: roll(-1)
    Keys.onDownPressed: roll(1)
    Keys.onPressed: ev => { if (ev.key === Qt.Key_Home) { rollTo(home); homeTimer.stop(); ev.accepted = true } }
    Accessible.name: "Prism, face " + String((faces[front] && faces[front].name) || "") + ", " + (front + 1) + " of " + n

    function kick() {
        if (Theme.reducedMotion) { angle = targetAngle; vel = 0; free = false; moving = false; return }
        moving = true
    }
    function roll(d) {
        if (n < 2) return
        const st = PM.step(n)
        targetAngle = Math.round(targetAngle / st) * st + d * st
        free = false
        kick()
        homeTimer.restart()
    }
    function rollTo(idx, dir) {
        if (n < 2) return
        targetAngle = PM.targetFor(idx, targetAngle, n, dir || 0)
        free = false
        kick()
    }
    function rollToKey(k) {
        if (!react || !armed || n < 2 || drag.active) return
        if (barWin.popouts && barWin.popouts.open) return   // never roll an open island away from under the user
        let idx = -1
        for (let i = 0; i < n && idx < 0; i++) { const ks = faces[i].keys || []; for (let j = 0; j < ks.length; j++) if (ks[j] === k) { idx = i; break } }
        if (idx < 0) return
        if (idx !== front) rollTo(idx)
        homeTimer.restart()
    }
    // the wheel: 120 (one notch, or a touchpad's worth) per face. BarWheel hands the bar's wheel here too, because
    // the window-level handler sees the event before this island's own WheelHandler does
    property real wheelAcc: 0
    function wheelBy(dy) {
        if (Ui.editMode || n < 2 || !dy) return
        if (Math.sign(dy) !== Math.sign(wheelAcc)) wheelAcc = 0
        wheelAcc += dy
        if (Math.abs(wheelAcc) < 120) return
        roll(wheelAcc > 0 ? -1 : 1)
        wheelAcc = 0
    }
    function contains2(px, py) {   // window coordinates
        const p = prism.mapFromItem(null, px, py)
        return p.x >= 0 && p.y >= 0 && p.x <= prism.width && p.y <= prism.height
    }
    function tickPhysics(dt) {
        const st = { x: angle, v: vel, t: targetAngle, free: free }
        const more = PM.advance(st, dt, feel, n)
        angle = st.x; vel = st.v; targetAngle = st.t; free = st.free
        tilt += (tiltTarget - tilt) * Math.min(1, dt * 12)
        moving = more || Math.abs(tiltTarget - tilt) > 0.05
    }

    onFrontChanged: if (barWin.popouts && barWin.popouts.open && !barWin.popouts.pinned) barWin.popouts.close()
    onHomeChanged: rollTo(home)
    onNChanged: { targetAngle = angle = PM.targetFor(Math.min(front, Math.max(0, n - 1)), angle, Math.max(1, n), 0); kick() }
    Component.onCompleted: { angle = targetAngle = home * PM.step(n); lastNotes = NotificationService.notifications.length }

    FrameAnimation {
        running: prism.moving && prism.visible && prism.barWin.visible
        onTriggered: prism.tickPhysics(Math.min(0.05, frameTime))
    }
    Timer { interval: 2000; running: true; onTriggered: prism.armed = true }
    Timer {
        id: homeTimer
        interval: Math.max(1000, prism.homeDelay * 1000)
        onTriggered: {
            if (prism.homeDelay <= 0 || hover.hovered || drag.active || prism.front === prism.home) return
            if (prism.barWin.popouts && prism.barWin.popouts.open) { restart(); return }
            prism.rollTo(prism.home)
        }
    }
    Connections {
        target: AudioService
        enabled: prism.react
        function onVolumeChanged() { prism.rollToKey("volume") }
        function onMutedChanged() { prism.rollToKey("volume") }
    }
    Connections {
        target: NotificationService
        enabled: prism.react
        function onNotificationsChanged() {
            const c = NotificationService.notifications.length
            if (c > prism.lastNotes) prism.rollToKey("notifications")
            prism.lastNotes = c
        }
    }

    AdaptiveContainer {
        id: chassis
        anchors.fill: parent
        chassisProfile: "island"
        edge: prism.barWin.edge
        barId: prism.barWin.barId
        fillMode: prism.barWin.shape === "frameless" ? "none" : chassis.inh("fill", "solid")
        borderMode: prism.barWin.shape === "frameless" ? "none" : chassis.inh("border", "hairline")
        prismRim: prism.barWin.prismRimOn && prism.barWin.shape !== "frameless"
        prismBevel: chassis.prismRim
        prismGlint: prism.barWin.glintValue
        prismWindowOrigin: prism.barWin.windowOrigin

        Item {
            id: view
            anchors.fill: parent
            clip: true   // neighbouring faces must not spill above or below the bar
            Repeater {
                id: faceRep
                model: prism.faces
                PrismFace {
                    required property var modelData
                    required property int index
                    barWin: prism.barWin
                    spec: modelData
                    width: view.width
                    height: view.height
                    rel: PM.rel(index, prism.angle, prism.n)
                    apo: PM.apothem(view.height, prism.n)
                    tilt: prism.tilt
                    // the target face and its neighbours keep modules loaded, so a roll never lands on an empty face
                    near: Math.abs(PM.rel(index, prism.targetAngle, prism.n)) <= PM.step(prism.n) + 0.5 || Math.cos(rel * Math.PI / 180) > 0.02
                }
            }
        }
    }

    // keyboard focus ring (bar key mode): signal = focus
    Rectangle {
        anchors.fill: parent
        visible: prism.activeFocus
        color: "transparent"
        border.width: 1
        border.color: Theme.signal
        radius: 2
    }

    WheelHandler {
        id: wheel
        target: null
        enabled: !Ui.editMode && prism.n > 1
        onWheel: ev => prism.wheelBy(ev.angleDelta.y !== 0 ? ev.angleDelta.y : ev.pixelDelta.y * 3)
    }
    DragHandler {
        id: drag
        target: null
        xAxis.enabled: false
        enabled: !Ui.editMode && prism.n > 1
        property real a0: 0
        onActiveChanged: {
            if (active) { a0 = prism.angle; prism.free = false; homeTimer.stop(); return }
            const st = PM.step(prism.n)
            if (Theme.reducedMotion) prism.targetAngle = Math.round(prism.angle / st) * st
            else { prism.vel = -centroid.velocity.y * 4; prism.free = true }
            prism.kick()
            homeTimer.restart()
        }
        onTranslationChanged: {
            if (!active) return
            prism.angle = a0 - translation.y * 4
            prism.targetAngle = prism.angle
            prism.vel = 0
            prism.kick()
        }
    }
    HoverHandler {
        id: hover
        onPointChanged: if (hover.hovered && !Theme.reducedMotion) { prism.tiltTarget = -(hover.point.position.x / Math.max(1, prism.width) - 0.5) * 2 * prism.tiltMax; prism.moving = true }
        onHoveredChanged: {
            if (hover.hovered) { homeTimer.stop(); return }
            prism.tiltTarget = 0
            prism.moving = !Theme.reducedMotion
            homeTimer.restart()
        }
    }
}
