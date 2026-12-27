pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../services/frame/FrameFx.js" as Fx

// FrameFx — the frame's own effects, each with its switch in geometry.frameMusic: drops that break off on a heavy beat, an edge
// that reaches for the pointer and a floating window, lightning, the song's spark with the cover's colours, alerts that run
// through the frame, and light that drains with the battery. FrameMusicSwell steps it and draws the result
// (shaders/frame-music-swell.frag); the plain numbers live in services/frame/FrameFx.js.
Item {
    id: fx
    required property var swell                 // the FrameMusicSwell it belongs to
    property var cfg: ({})
    property var screen: null
    property bool awake: true

    function amount(key, fallback) { return Fx.unit(cfg[key] ?? fallback) }
    readonly property bool moves: awake && !Theme.reducedMotion
    readonly property bool drops: moves && cfg.drops === true
    readonly property bool living: moves && cfg.living === true
    readonly property bool lightning: moves && cfg.lightning === true
    readonly property bool alerts: moves && cfg.alerts === true
    readonly property bool song: awake && cfg.songSpark === true && MprisService.hasPlayer && MprisService.length > 0
    readonly property bool hears: drops || lightning
    // the light only leaves a frame that runs on its battery
    readonly property real life: awake && cfg.batteryDrain === true && BatteryWatch.discharging ? Fx.charge(BatteryWatch.pct, amount("batteryFrom", 0.3)) : 1
    property real shownLife: life
    Behavior on shownLife { NumberAnimation { duration: Theme.animMs(1400); easing.type: Easing.InOutCubic } }
    readonly property bool coloured: awake && cfg.coverColors === true && cover.inks !== null
    readonly property var inks: coloured ? cover.inks : null
    // how far the plain frame's line takes the music's colours
    readonly property real tint: coloured ? 0.85 : 0

    // what the shader draws
    property var spots: []                      // drops: [x, y, radius, stretch]
    property var pulls: [[0, 0, 1, 0], [0, 0, 1, 0]]        // the edge raised round a point: [x, y, half width, height]
    property var bolts: []                      // [x, y, x, y, strength, seed]
    property var crest: [0, 0, 0, 0]            // alert: place, how far off it the crests are, height, colour (1 = urgent)
    property real clock: 0
    readonly property vector4d spark: {
        if (!song) return Qt.vector4d(0, 0, 0, 0)
        const o = swell.opening, p = Fx.pointAt(o, Math.min(0.9999, _songAt))
        return Qt.vector4d(_songAt, amount("songSparkStrength", 0.7), p.x - o[0], p.y - o[1])
    }

    readonly property bool lively: _drops.length > 0 || _bolts.length > 0 || _wave !== null || _pullsMove
    readonly property bool busy: lively || song && MprisService.playing && moves
    readonly property bool shown: lively || pulls.some(p => p[3] > 0) || song || coloured || shownLife < 1

    property var _drops: []
    property var _bolts: []
    property var _wave: null
    property var _springs: [{ v: 0, s: 0 }, { v: 0, s: 0 }]
    property var _places: [null, null]
    property real _sinceDrop: 9
    property real _sinceBolt: 9
    property var _ear: ({ was: 0, top: 0, rising: false, hit: 0 })
    property real _songAt: 0
    // how high each should rise: the pointer, then a floating window
    readonly property var _goals: living && screen ? [goal(FrameSense.pointer), goal(FrameSense.floating)] : [null, null]
    readonly property bool _pullsMove: _springs.some((s, i) => s.s !== 0 || s.v !== (_goals[i] ? _goals[i].height : 0))
        || _goals.some((g, i) => g && (!_places[i] || Math.abs(g.x - _places[i].x) + Math.abs(g.y - _places[i].y) > 0.5))

    function goal(at) {
        if (!at) return null
        const o = swell.opening, win = at.w !== undefined
        const here = { x: at.x - screen.x, y: at.y - screen.y, w: at.w, h: at.h }
        if (!win && (here.x < 0 || here.y < 0 || here.x > width || here.y > height)) return null
        if (win && (here.x + here.w < 0 || here.y + here.h < 0 || here.x > width || here.y > height)) return null
        const p = win ? Fx.windowPoint(o, here) : here
        const near = Fx.nearest(o, p.x, p.y), foot = Fx.pointAt(o, near.place), force = amount("livingStrength", 0.6)
        const rise = Fx.reachHeight(near.off, 90 + 190 * force, 26 + 84 * force)
        return rise > 0 ? { x: foot.x, y: foot.y, height: rise, wide: win ? 120 : 62 + rise * 0.35 } : null
    }

    property int _users: living ? 1 : 0
    property int _held: 0
    on_UsersChanged: { FrameSense.users += _users - _held; _held = _users }
    Component.onCompleted: { FrameSense.users += _users - _held; _held = _users; if (MprisService.hasPlayer) _songAt = MprisService.progress }
    Component.onDestruction: FrameSense.users -= _held

    // a jump (another song, a seek) is taken at once; between the player's reports the spark walks on by itself
    Connections {
        target: MprisService
        enabled: fx.song
        function onProgressChanged() { if (Math.abs(MprisService.progress - fx._songAt) * MprisService.length > 1.5) fx._songAt = MprisService.progress }
    }
    onSongChanged: _songAt = MprisService.progress

    // an alert that shows a card runs through the frame to where it opens
    property var _known: null
    readonly property var _cards: alerts ? NotificationService.activeToasts : null
    on_CardsChanged: {
        const ids = _cards ? _cards.map(c => c.id) : null
        const fresh = ids && _known ? _cards.filter(c => _known.indexOf(c.id) < 0) : []
        _known = ids
        if (fresh.length) ring(fresh.some(c => c.urgency === "critical"))
    }
    function ring(urgent) {
        const o = swell.opening
        const inNotch = !urgent && (ActivityService.ownsNotifications || Ui.notchOwnsNotifications)      // a notch, or the cards' corner
        _wave = { age: 0, place: Fx.nearest(o, inNotch ? (o[0] + o[2]) / 2 : o[2] - 190, o[1]).place, urgent: urgent }
    }
    function strike(strength) {
        const life = 0.34 + Math.random() * 0.22, n = 1 + (Math.random() < strength ? 1 : 0)
        let list = _bolts
        for (let i = 0; i < n && list.length < 3; i++) list = list.concat([{ ends: Fx.boltEnds(swell.opening, Math.random), age: -0.06 * i, life: life, seed: Math.random() * 90, strength: 0.55 + 0.45 * strength }])
        _bolts = list
        _sinceBolt = 0
    }
    function shed(strength) {
        const size = amount("dropsSize", 0.5)
        let list = _drops
        for (let i = 0, n = 1 + Math.round(strength * 2); i < n && list.length < 6; i++) {
            const place = Fx.dropPlace(swell.opening, Math.random())
            if (!swell.raises(place)) continue
            list = list.concat([Fx.newDrop(swell.opening, place, swell.heightAt(place), size * (0.7 + 0.3 * strength), Math.random)])
        }
        _drops = list
        _sinceDrop = 0
    }

    // one step of everything, after the swell has read the sound
    function step(dt) {
        _ear = Fx.hear(_ear, swell.onset, swell.pulse, dt)
        _sinceDrop += dt; _sinceBolt += dt
        if (drops && _ear.hit > 0.55 && _sinceDrop > 1.6 - 1.3 * amount("dropsAmount", 0.5)) shed(Math.min(1, swell.pulse))
        if (lightning && _ear.hit > 0.9 - 0.35 * amount("lightningStrength", 0.6) && _sinceBolt > 2.4 - 1.8 * amount("lightningStrength", 0.6)) strike(amount("lightningStrength", 0.6))
        if (!lively && !song) return
        clock = (clock + dt) % 3600

        if (_drops.length || spots.length) {
            _drops = _drops.map(d => Fx.stepDrop(d, dt)).filter(d => d)
            spots = _drops.map(d => Fx.dropSpot(d))
        }
        if (_bolts.length || bolts.length) {
            _bolts = _bolts.map(b => Object.assign({}, b, { age: b.age + dt })).filter(b => b.age < b.life)
            bolts = _bolts.map(b => b.ends.concat([b.age < 0 ? 0 : b.strength * Fx.boltGlow(b.age, b.life, b.seed), b.seed + Math.floor(Math.max(0, b.age) * 14) * 7.3]))
        }
        if (_wave) {
            const w = Fx.wave(_wave.age)
            crest = w ? [_wave.place, w.off, w.power * (10 + 46 * amount("alertsStrength", 0.6)), _wave.urgent ? 1 : 0] : [0, 0, 0, 0]
            _wave = w ? Object.assign({}, _wave, { age: _wave.age + dt }) : null
        }
        if (_pullsMove) pull(dt)
        if (song && MprisService.playing) _songAt = Math.min(1, _songAt + dt / MprisService.length)
    }
    function pull(dt) {
        const springs = [], places = []
        for (let i = 0; i < 2; i++) {
            const g = _goals[i], was = _places[i]
            // the foot slides along after what it reaches for; a new one starts where that is
            const k = was && _springs[i].v > 4 ? 1 - Math.exp(-dt * 16) : 1
            places.push(g ? { x: was ? was.x + (g.x - was.x) * k : g.x, y: was ? was.y + (g.y - was.y) * k : g.y, wide: g.wide } : was)
            if (g && Math.abs(places[i].x - g.x) + Math.abs(places[i].y - g.y) < 0.5) { places[i].x = g.x; places[i].y = g.y }
            springs.push(Fx.spring(_springs[i], g ? g.height : 0, dt, 210, 15))
        }
        _springs = springs; _places = places
        pulls = springs.map((s, i) => places[i] ? [places[i].x, places[i].y, places[i].wide, Math.max(0, s.v)] : [0, 0, 1, 0])
    }
    function reset() {
        _drops = []; spots = []; _bolts = []; bolts = []; _wave = null; crest = [0, 0, 0, 0]
        _springs = [{ v: 0, s: 0 }, { v: 0, s: 0 }]; _places = [null, null]; pulls = [[0, 0, 1, 0], [0, 0, 1, 0]]
    }
    onMovesChanged: if (!moves) reset()
    onDropsChanged: if (!drops) { _drops = []; spots = [] }
    onLightningChanged: if (!lightning) { _bolts = []; bolts = [] }
    onAlertsChanged: if (!alerts) { _wave = null; crest = [0, 0, 0, 0] }

    // the cover's three strongest colours, read from a tiny copy of it
    Canvas {
        id: cover
        property var inks: null
        readonly property url art: fx.awake && fx.cfg.coverColors === true && MprisService.hasPlayer ? MprisService.artUrl : ""
        width: 32; height: 32
        opacity: 0
        visible: String(art) !== ""
        renderStrategy: Canvas.Immediate
        onArtChanged: { if (String(art) === "") inks = null; else if (isImageLoaded(art)) requestPaint(); else loadImage(art) }
        onAvailableChanged: if (available && String(art) !== "") loadImage(art)
        onImageLoaded: if (isImageError(art)) inks = null; else requestPaint()      // no colours of the song before
        onPaint: {
            if (String(art) === "" || !isImageLoaded(art)) return
            const c = getContext("2d")
            c.clearRect(0, 0, 32, 32); c.drawImage(art, 0, 0, 32, 32)
            const found = Fx.inks(c.getImageData(0, 0, 32, 32).data)
            inks = found ? found.map(v => Qt.rgba(v[0], v[1], v[2], 1)) : null
            unloadImage(art)
        }
    }
}
