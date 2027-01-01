pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "PrismMath.js" as PM
import "BarGeometry.js" as BarGeometry

// PrismStrip — the centre section as a prism island (chameleon-66b, opt-in: bars.<id>.prism.enabled).
// Each face is a row of ordinary bar modules (PrismFace). It rolls on scroll (modules that use the wheel keep it),
// on a vertical drag (a fling coasts over detents) and back to the home face after homeDelay s. For
// whatever just happened it flips its front over to show that module for a moment (PrismReact, PrismFlash).
// Popouts are the bar's own BarPopoutStage: modules register as
// usual and Module.hostInfo() finds this island's chassis. Physics: PrismMath.js; frames run only while moving.
Item {
    id: prism
    required property var barWin
    readonly property bool isPrismIsland: true     // BarPopoutStage: modules in here open islands on click only
    // "" = the centre prism; "left" / "right" = a wing (layout "wings"), with faces of its own under prism.wings.<side>
    property string wing: ""
    property real budget: -1               // a wing beside a wide centre: the room it gets (SideFit); -1 = no limit
    readonly property var pcfg: barWin.cfg.prism || ({})
    readonly property var own: wing ? ((pcfg.wings && pcfg.wings[wing]) || ({})) : pcfg
    // hand-edited state may hold anything: PrismMath keeps only { name, keys[] } faces (QVariantList-safe)
    readonly property var faces: wing ? PM.wingsFor(pcfg, barWin.cfg.left || [], barWin.cfg.right || [], PM.cornerKeys(ShellState.layout.corners))[wing] : PM.centerFaces(pcfg)
    readonly property int n: faces.length
    readonly property var feel: PM.feel(pcfg.feel)
    readonly property int home: PM.mod(Math.round(Number(own.home) || 0), Math.max(1, n))
    readonly property real homeDelay: pcfg.homeDelay !== undefined ? Math.max(0, Number(pcfg.homeDelay)) : 6
    readonly property real tiltMax: pcfg.tilt !== undefined ? Number(pcfg.tilt) : 6
    // Focus quiets the island too: no event pop-ins, and it goes back to its home face
    readonly property bool react: pcfg.react !== false && barWin.focusOn !== true
    readonly property bool focusOn: barWin.focusOn === true
    onFocusOnChanged: if (focusOn && !wing && n > 1 && front !== home) rollTo(home)
    readonly property real pad: pcfg.pad !== undefined ? Math.max(8, Math.min(28, Number(pcfg.pad))) : Math.max(16, Number(barWin.pad) || 0)
    readonly property real sidePipPad: showPips && pipPos === "side" && n > 1 ? 8 : 0
    readonly property bool isHovered: hover.hovered
    readonly property bool awayFromHome: n > 1 && (front !== home || facePinned)
    readonly property bool showTag: pcfg.showTag !== false
    readonly property bool showPips: pcfg.showPips !== false
    readonly property string pipStyle: pcfg.pipStyle || "bars"
    readonly property string pipPos: pcfg.pipPos || "bottom"
    readonly property bool sheen: pcfg.sheen !== false
    // on the screen's edge the top is straight; prism.slant (px) cuts the free corners long, so the sides read as wings
    readonly property bool docked: barWin.attach === "flush"; readonly property real slant: docked ? Math.max(0, Number(pcfg.slant) || 0) : 0
    readonly property string eventAction: pcfg.eventAction === "roll" ? "roll" : "flash"
    property bool facePinned: false            // middle-click pins the current face (pauses homeTimer)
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

    readonly property real contentW: {
        const ws = []
        for (let i = 0; i < faceRep.count; i++) { const it = faceRep.itemAt(i); ws.push(it ? it.contentW : 0) }
        return PM.widthAt(angle, ws)
    }
    // the button beside a slant ends where the slant does; the outer end of a wing needs less
    readonly property real padIn: slant > 0 ? Math.max(pad, slant * 0.85 + 6) : pad
    readonly property real padL: wing === "left" && slant > 0 ? Math.min(pad, 14) + (framed ? ShellState.bezelLeft : 0) : padIn
    readonly property real padR: wing === "right" && slant > 0 ? Math.min(pad, 14) + (framed ? ShellState.bezelRight : 0) : padIn
    // part of the screen frame: the frame draws the wing (its edge bends round it), this one has no plate, line or shadow
    readonly property bool framed: barWin.bezelMerged === true && docked
    readonly property real restW: Math.round(contentW + padL + padR + sidePipPad)
    width: restW + reach.extra      // a panel hangs from it: the wing widens to hold it
    WingReach { id: reach; prism: prism }
    // the widest face: neighbours lay out against this, so nothing beside the prism moves while it rolls
    readonly property real layoutW: {
        let w = 0
        for (let i = 0; i < faceRep.count; i++) { const it = faceRep.itemAt(i); if (it) w = Math.max(w, it.contentW) }
        return Math.round(w + padL + padR + sidePipPad)
    }
    property int facesRev: 0; function recount() { facesRev++ }      // as BarSection.slotsRev
    readonly property real needW: { let w = 0; for (let i = 0; facesRev >= 0 && i < faceRep.count; i++) w = Math.max(w, faceRep.itemAt(i)?.fullW ?? 0); return Math.round(w + padL + padR + sidePipPad) }   // with every module shown (SideFit)
    height: faceH

    Accessible.role: Accessible.PageTabList
    Accessible.description: "Up and Down roll the prism"
    activeFocusOnTab: n > 1
    Keys.onUpPressed: roll(-1)
    Keys.onDownPressed: roll(1)
    Keys.onPressed: ev => { if (ev.key === Qt.Key_Home) { rollTo(home); homeTimer.stop(); ev.accepted = true } }
    Accessible.name: (wing ? wing.charAt(0).toUpperCase() + wing.slice(1) + " wing" : "Prism") + ", face " + String((faces[front] && faces[front].name) || "") + ", " + (front + 1) + " of " + n

    function kick() {
        if (Theme.reducedMotion) { angle = targetAngle; vel = 0; free = false; tilt = tiltTarget = 0; moving = false; return }
        moving = true
    }
    function pickFace(idx) {
        if (idx === front) return
        facePinned = false
        rollTo(idx)
        homeTimer.restart()
    }
    property int _waveDir: 0
    Timer { id: waveTimer; interval: 45; repeat: false; onTriggered: prism.roll(prism._waveDir) }
    function rollWave(d, delayMs) {
        if (n < 2) return
        if (!delayMs || Theme.reducedMotion) { roll(d); return }
        _waveDir = d
        waveTimer.interval = delayMs
        waveTimer.restart()
    }
    function roll(d) {
        if (n < 2) return
        facePinned = false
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
    // k: a module key or a list of them; rolls to the first face holding one (PrismReact calls this)
    function rollToKey(k) {
        if (!react || !armed || n < 1 || drag.active || hover.hovered) return   // never flip a tile under the pointer; one face flashes too
        if (barWin.popouts && barWin.popouts.open) return   // never roll an open island away from under the user
        if (barWin.bentoView !== "" || barWin.herdrPinned === true) return
        let idx = -1
        const want = typeof k === "string" ? [k] : k
        for (let w = 0; w < want.length && idx < 0; w++)
            for (let i = 0; i < n && idx < 0; i++) { const ks = faces[i].keys || []; for (let j = 0; j < ks.length; j++) if (ks[j] === want[w]) { idx = i; break } }
        if (idx < 0) return
        if (eventAction === "roll" && n > 1 && !facePinned) {
            if (idx !== front) { rollTo(idx); homeTimer.restart() }
            return
        }
        flash.show(want)                   // one tile on the front face turns over to show that module, then back (PrismFlash); no roll
    }
    // the wheel: 120 (one notch, or a touchpad's worth) per face. BarWheel hands the bar's wheel here too, because
    // the window-level handler sees the event before this island's own WheelHandler does
    property real wheelAcc: 0
    function wheelBy(dy) {
        if (n < 2 || !dy) return   // rolls in Edit Mode too, to reach each face's modules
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

    function ownsItem(it) {
        for (let p = it; p; p = p.parent) if (p === prism) return true
        return false
    }
    onFrontChanged: {
        if (!wing) Ui.prismRolls++
        if (barWin.popouts && barWin.popouts.open && ownsItem(barWin.popouts.currentItem)) barWin.popouts.close()
        if (barWin.bentoView !== "" && ownsItem(barWin.bentoOpener) && !(barWin.bentoPanel && barWin.bentoPanel.closing)) barWin.toggleBento(barWin.bentoView)
    }
    onHomeChanged: rollTo(home)
    onNChanged: { if (n < 1) return; targetAngle = angle = PM.targetFor(Math.min(front, n - 1), angle, n, 0); kick() }
    Component.onCompleted: { angle = targetAngle = home * PM.step(n); if (!wing) Ui.prismItem = prism }
    Component.onDestruction: if (Ui.prismItem === prism) Ui.prismItem = null

    FrameAnimation {
        running: prism.moving && prism.visible && prism.barWin.visible
        onTriggered: prism.tickPhysics(Math.min(0.05, frameTime))
    }
    Timer { interval: 2000; running: true; onTriggered: prism.armed = true }
    Timer {
        id: homeTimer
        interval: Math.max(1000, prism.homeDelay * 1000)
        onTriggered: {
            if (prism.homeDelay <= 0 || prism.facePinned || hover.hovered || drag.active || prism.front === prism.home) return
            if ((prism.barWin.popouts && prism.barWin.popouts.open && prism.ownsItem(prism.barWin.popouts.currentItem))
                || (prism.barWin.bentoView !== "" && prism.ownsItem(prism.barWin.bentoOpener))
                || prism.barWin.herdrPinned === true) { restart(); return }
            prism.rollTo(prism.home)
        }
    }
    PrismReact { prism: prism }

    ShadowCaster { on: prism.slant > 0 && !prism.framed; slantLeft: prism.wing === "left" ? 0 : Math.min(40, prism.slant); slantRight: prism.wing === "right" ? 0 : Math.min(40, prism.slant) }
    FrameWing { prism: prism }
    AdaptiveContainer {
        id: chassis; casts: !(prism.slant > 0) && !prism.framed; onBar: true
        anchors.fill: parent
        chassisProfile: "island"
        edge: prism.barWin.edge; corners: prism.docked ? BarGeometry.wingCorners(prism.wing, prism.barWin.isBottom, prism.slant, prism.height) : null
        barId: prism.barWin.barId; stepKey: prism.barWin.outputName + ":" + prism.barWin.barId; stepFirst: prism.wing === ""
        fillMode: prism.framed || prism.barWin.shape === "frameless" ? "none" : prism.barWin.cfg.islandFills?.[prism.wing || "center"] || chassis.inh("fill", "solid")
        borderMode: prism.framed || prism.barWin.shape === "frameless" ? "none" : chassis.inh("border", "hairline")
        prismRim: prism.barWin.prismRimOn && prism.barWin.shape !== "frameless"
        prismBevel: chassis.prismRim
        prismGlint: prism.barWin.glintValue
        prismWindowOrigin: prism.barWin.windowOrigin
        refractScreen: prism.barWin.screen || null
        surfaceUnder: prism.barWin.dayRibbonOn && prism.barWin.shape !== "frameless" ? prismRibbon : null
        Component { id: prismRibbon; DayRibbon { bar: prism.barWin; chassis: chassis } }

        Item {
            id: view
            anchors { fill: parent; leftMargin: Math.max(0, prism.padL - prism.padR) + (prism.wing === "right" ? reach.extra : 0); rightMargin: Math.max(0, prism.padR - prism.padL) + (prism.wing === "left" ? reach.extra : 0) }
            clip: true   // neighbouring faces must not spill above or below the bar
            Repeater {
                id: faceRep
                onItemAdded: Qt.callLater(prism.recount)
                model: prism.faces
                PrismFace {
                    required property var modelData
                    required property int index
                    barWin: prism.barWin
                    spec: modelData
                    section: prism.wing || "center"
                    showTag: prism.showTag; budget: prism.budget < 0 ? -1 : Math.max(0, prism.budget - prism.padL - prism.padR - prism.sidePipPad)
                    sheen: prism.sheen
                    width: view.width - prism.sidePipPad
                    height: view.height
                    rel: PM.rel(index, prism.angle, prism.n)
                    apo: PM.apothem(view.height, prism.n)
                    tilt: prism.tilt
                    // the target face and its neighbours keep modules loaded, so a roll never lands on an empty face
                    near: Math.abs(PM.rel(index, prism.targetAngle, prism.n)) <= PM.step(prism.n) + 0.5 || Math.cos(rel * Math.PI / 180) > 0.02
                    flash: index === prism.front ? flash : null   // only the front face turns a tile over
                    onNextFace: prism.roll(1)
                }
            }
            PrismFlash { id: flash; anchors.fill: parent; prism: prism }
            // cylindrical drum vignette: top & bottom inner edge shade so turning faces visibly tuck inside
            DrumShade { z: 8; box: chassis; visible: !(prism.slant > 0) }
            PrismRail { prism: prism }
        }
        PrismPips { prism: prism }
    }

    // keyboard focus ring (bar key mode): signal = focus, follows chassis radius
    Rectangle {
        anchors.fill: parent
        visible: prism.activeFocus
        color: "transparent"
        border.width: 1
        border.color: Theme.signal
        radius: Math.min(chassis.radius, height / 2)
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
    // middle-click pins / unpins the current face so homeTimer will not roll it back
    TapHandler {
        acceptedButtons: Qt.MiddleButton
        enabled: !Ui.editMode && prism.n > 1
        onTapped: { prism.facePinned = !prism.facePinned; if (prism.facePinned) homeTimer.stop(); else homeTimer.restart() }
    }
    // double-click toggles Focus (Do Not Disturb; the bar folds into this island while it is on). Only on the island's
    // own ends and gaps: a module's MouseArea takes the press, so double-clicking a module stays that module's (tested)
    TapHandler {
        acceptedButtons: Qt.LeftButton
        enabled: !Ui.editMode && !prism.wing
        onDoubleTapped: NotificationService.setDnd(!NotificationService.dnd)
    }
    HoverHandler {
        id: hover
        // Qt sends a resting pointer's point again with every new frame: only one that moved may ask for more frames
        property real seenX: NaN
        onPointChanged: {
            const x = hover.point.scenePosition.x
            if (!hover.hovered || Theme.reducedMotion || x === seenX) return
            seenX = x
            prism.tiltTarget = -(hover.point.position.x / Math.max(1, prism.width) - 0.5) * 2 * prism.tiltMax
            prism.moving = true
        }
        onHoveredChanged: {
            if (hover.hovered) { homeTimer.stop(); return }
            seenX = NaN
            prism.tiltTarget = 0
            if (Theme.reducedMotion) prism.tilt = 0
            prism.moving = !Theme.reducedMotion
            homeTimer.restart()
        }
    }

    // Edit Mode: the way into the prism's settings (PrismEditPanel); clicking a wing's ◈ opens directly on that wing
    function toggleEdit() {
        const target = prism.wing || "center"
        Ui.selected = null; Ui.selectedCorner = null
        if (Ui.prismEditOpen && Ui.prismEditSide === target) Ui.prismEditOpen = false
        else { Ui.prismEditSide = target; Ui.prismEditOpen = true }
    }
    Rectangle {
        id: editBtn
        visible: Ui.editMode
        z: 20
        x: prism.width - width - 2; y: 2
        width: 20; height: 20; radius: 10
        color: Ui.prismEditOpen ? Theme.signal : editMa.containsMouse ? Theme.elevated : Theme.surface
        border.width: 1; border.color: Ui.prismEditOpen ? Theme.signal : Theme.outline
        Accessible.role: Accessible.Button
        Accessible.name: prism.wing ? qsTr("%1 wing settings").arg(prism.wing) : qsTr("Prism settings")
        Accessible.onPressAction: prism.toggleEdit()
        Text {
            anchors.centerIn: parent; text: "◈"
            color: Ui.prismEditOpen ? Theme.base : Theme.textSecondary   // signal = selection only
            font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
        }
        MouseArea {
            id: editMa
            anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: prism.toggleEdit()
        }
    }
}
