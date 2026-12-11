pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "PetVitals.js" as PV

// PetVitalsHost — Cham reacts to the computer (PetVitals.js): Do Not Disturb puts him to sleep under "z z", a low
// battery makes him sleepy and slow, a busy CPU makes him pant and sweat, music makes him bop, a herdr agent that
// needs you wakes him with a bubble, a still pointer near him gets a tongue flick (a fly), and petting builds an
// affection that persists in hud.pet.memory (a fond Cham wakes more often and wiggles when you come close).
// Holds SystemStats (2 s /proc read) and HerdrService (as a count-only watcher: 15 s poll + live events, only with hud.pet.messenger) while he exists.
// Options: hud.pet.vitals / music / messenger (default on).
Item {
    id: host
    required property var pet                                  // DeskPet
    readonly property var cfg: ShellState.hud.pet || ({})
    readonly property bool on: host.cfg.vitals !== false
    readonly property bool messenger: host.cfg.messenger !== false
    readonly property bool dnd: host.on && NotificationService.dnd
    property bool hot: false                                     // CPU hysteresis, stepped on each reading (not a binding)
    Connections { target: SystemStats; function onCpuChanged() { host.hot = PV.hotStep(host.hot, SystemStats.cpu) } }
    readonly property var cond: host.on ? PV.condition({ battery: BatteryWatch.pct, discharging: BatteryWatch.discharging, cpu: SystemStats.cpu,
                                                         dnd: NotificationService.dnd, playing: host.cfg.music !== false && MprisService.playing,
                                                         hot: host.hot }) : PV.condition(null)
    readonly property bool droopy: host.cond.droopy
    readonly property bool panting: host.cond.panting
    readonly property int waiting: host.messenger && HerdrService.available ? HerdrService.needsYouCount : 0
    readonly property var mem: PV.decay(host.cfg.memory || ({}), PV.dayOf(Date.now()))
    readonly property real affection: host.mem.affection
    // excited: a short bright flush when music starts, the charger goes in or a toast lands (PetVitals.tint)
    property bool excited: false
    Timer { id: calm; interval: 2600; onTriggered: host.excited = false }
    function excite() { if (host.on) { host.excited = true; calm.restart() } }
    Connections { target: MprisService; function onPlayingChanged() { if (MprisService.playing) host.excite() } }
    Connections { target: BatteryWatch; function onDischargingChanged() { if (!BatteryWatch.discharging) host.excite() } }
    readonly property var tintSpec: PV.tint(host.pet.brain.state, host.cond, host.excited)
    readonly property color tint: ({ primary: Theme.prismPrimary, secondary: Theme.prismSecondary, tertiary: Theme.prismTertiary,
                                     surface: Theme.surface, dark: Theme.base,
                                     pale: Qt.tint(Theme.surface, Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.5)) })[host.tintSpec.key] || Theme.prismPrimary
    readonly property real tintAmount: host.tintSpec.amount
    property string _prevState: ""
    property int _lastWaiting: 0

    function tune(mood) { return PV.tune(mood, host.cond, host.affection) }
    // deferred: writing hud while shell.qml's LazyLoader is still creating him would re-enter its "active" binding
    function save(m) { Qt.callLater(() => ShellState.set("hud", "pet.memory", { affection: m.affection, lastDay: m.lastDay, todayGain: m.todayGain })) }

    onCondChanged: Qt.callLater(host.pet.schedule)
    onDndChanged: {
        if (host.dnd) host.pet.forceSleep()
        host.pet.gate(host.pet.blocked)                          // DeskPet.gate folds dnd in
    }
    onWaitingChanged: {
        if (host.waiting > host._lastWaiting) host.pet.feed("nudge")
        host._lastWaiting = host.waiting
    }
    Component.onCompleted: {
        if (host.dnd) Qt.callLater(() => { host.pet.forceSleep(); host.pet.gate(host.pet.blocked) })
        const stored = host.cfg.memory || ({})
        if (stored.lastDay !== host.mem.lastDay) host.save(host.mem)      // a new day: apply the decay once
        host._lastWaiting = host.waiting
    }

    // feeds: CPU while he exists; herdr only with the messenger on
    property bool _stats: false
    property bool _herdr: false
    function hold() {
        const s = host.on && host.pet.visible, h = s && host.messenger
        if (s !== host._stats) { host._stats = s; SystemStats.users += s ? 1 : -1 }
        if (h !== host._herdr) { host._herdr = h; HerdrService.watchers += h ? 1 : -1 }
    }
    onOnChanged: host.hold()
    onMessengerChanged: host.hold()
    Connections { target: host.pet; function onVisibleChanged() { host.hold() } }
    Component.onDestruction: {
        if (host._stats) SystemStats.users -= 1
        if (host._herdr) HerdrService.watchers -= 1
    }
    Timer { running: true; interval: 0; onTriggered: host.hold() }

    // state changes: petting builds affection; a fond Cham wiggles when you come close
    Connections {
        target: host.pet
        function onBrainChanged() {
            const s = host.pet.brain.state
            if (s === host._prevState) return
            if (s === "petted") host.save(PV.petted(host.cfg.memory || ({}), PV.dayOf(Date.now())))
            if (s === "curious" && host.pet.brain.pointerIn && host.affection >= 60 && !Theme.reducedMotion)
                host.pet.phys = Object.assign({}, host.pet.phys, { squashV: host.pet.phys.squashV + 1.6 })
            host._prevState = s
        }
    }

    // a fly: the pointer parked near him for 2.5 s gets a tongue flick (PetBrain rate-limits flicks to one per 20 s)
    Timer {
        interval: 2500
        running: host.on && !Theme.reducedMotion && host.pet.brain.still === true && host.pet.pointer !== null
        onTriggered: host.pet.feed("snack")
    }

    // music: a small bop from his feet, on the render thread; only while awake, grounded and on screen
    readonly property bool bopping: host.cond.dancing && !Theme.reducedMotion && host.pet.visible && host.pet.brain.state !== "sleep"
                                    && host.pet.brain.state !== "held" && host.pet.phys.grounded === true
    SequentialAnimation {
        id: bop
        running: host.bopping
        loops: Animation.Infinite
        alwaysRunToEnd: true                                   // ends at scale 1 by itself (no write to his scale)
        ScaleAnimator { target: host.pet.body; from: 1; to: 1.06; duration: Theme.animMs(240); easing.type: Easing.OutQuad }
        ScaleAnimator { target: host.pet.body; from: 1.06; to: 1; duration: Theme.animMs(260); easing.type: Easing.InQuad }    }
}
