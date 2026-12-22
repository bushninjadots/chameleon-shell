pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.services

// PetPerchHost — DeskPet's side of the prism trip (chameleon-til): is there a prism on Cham's screen to climb to, and
// the click-through PetPerch actor while PetBrain is in "perch". On landing he carries on from under the prism.
Item {
    id: host
    required property var pet
    property var rect: null
    property bool hamster: false          // a prism trip where he runs it like a hamster wheel (PetPerch)
    property var gap: null                 // set: this trip is a stay in the top bar's gap (PetBarNest), not the prism
    property int tries: 0

    // the centre prism on Cham's screen, in that screen's coordinates; null = nothing to climb to
    function prismRect() {
        const it = Ui.prismItem
        if (!it || !it.visible || !it.barWin || it.barWin.screen !== host.pet.screen || it.width <= 0) return null
        const p = it.mapToItem(null, 0, 0)
        return { x: (it.barWin.screenOriginX || 0) + p.x, y: (it.barWin.screenOriginY || 0) + p.y, w: it.width, h: it.height }
    }
    // DeskPet.startHop: true when he went up instead of hopping
    // the widest free span of the top bar on his screen (between islands and corner pods, or inside a single bar), at least 110 px; or null
    function barGap() {
        const scr = host.pet.screen
        if (!scr) return null
        const spans = []
        let band = null
        const isl = Ui.barIslands || []
        for (let i = 0; i < isl.length; i++) {
            const s = isl[i]
            if (!s || !s.visible || s.width <= 0 || !s.barWin || s.barWin.screen !== scr) continue
            const p = s.mapToItem(null, 0, 0), w = s.barWin
            const x = (w.screenOriginX || 0) + p.x
            spans.push([x, x + s.width])
            if (!band) band = { y: (w.screenOriginY || 0) + p.y + (w.rawInset || 0) + (w.floatRimY || 0), h: w.barH || 32 }
        }
        if (!band) {
            // Single-bar modes (cutout, full, pill) hide SectionStrips; ask the top bar window for its inner sections
            let single = null
            for (let i = 0; i < isl.length; i++) {
                const w = isl[i] ? isl[i].barWin : null
                if (w && w.screen === scr && typeof w.singleBarBand === "function") {
                    single = w.singleBarBand()
                    if (single) break
                }
            }
            if (!single) return null
            band = { y: single.y, h: single.h }
            for (let i = 0; i < single.spans.length; i++) spans.push(single.spans[i])
            spans.push([-1, single.x0]); spans.push([single.x1, scr.width + 1])
        } else {
            const cs = Ui.cornerSizes || {}
            const l = (cs[scr.name + ":tl"] || { w: 0 }).w, r = (cs[scr.name + ":tr"] || { w: 0 }).w
            spans.push([-1, l + 8]); spans.push([scr.width - r - 8, scr.width + 1])
        }
        spans.sort((a, b) => a[0] - b[0])
        let best = null, end = spans[0][1]
        for (let i = 1; i < spans.length; i++) {
            const g0 = end + 14, g1 = spans[i][0] - 14
            if (g1 - g0 >= 110 && (!best || g1 - g0 > best.x1 - best.x0)) best = { x0: g0, x1: g1, y: band.y + band.h / 2, h: band.h }
            end = Math.max(end, spans[i][1])
        }
        return best
    }
    // where: "prism" | "bar" | "" (either, at random, whichever exists)
    function tryClimb(force, where) {
        host.hamster = where === "hamster" || (where !== "prism" && Math.random() < 0.5)
        if (where === "hamster") where = "prism"
        const pr = where === "bar" ? null : host.prismRect()
        const gp = where === "prism" ? null : host.barGap()
        if (!pr && !gp) return false
        const toBar = gp && (!pr || where === "bar" || Math.random() < 0.5)
        host.rect = toBar ? null : pr
        host.gap = toBar ? gp : null
        host.pet.feed("perchStart", { force: force === true, wake: force === true })   // asked for: wakes him
        return host.pet.brain.state === "perch"
    }
    // IPC petClimb / petBar: retry every 0.5 s for 15 s until he is free to go (wandering or curious, not mid-hop)
    property string askWhere: ""
    Connections {
        target: Ui
        function onPetClimbAsked(where) {
            host.askWhere = where
            if (host.tryClimb(true, where)) { retry.stop(); return }
            host.tries = 30
            retry.restart()
        }
    }
    Timer { id: retry; interval: 500; repeat: true; onTriggered: { const ok = host.tryClimb(true, host.askWhere); if (ok || --host.tries <= 0) { stop(); console.info("petClimb:", ok ? "climbing" : "gave up, state " + host.pet.brain.state + (host.pet.brain.hopping ? " (hopping)" : "") + (host.pet.brain.paused ? " (paused)" : "") + (host.rect || host.gap ? "" : " (no prism or free bar gap on his screen)")) } } }

    LazyLoader {
        active: host.pet.brain.state === "perch" && host.rect !== null && host.gap === null
        PetPerch {
            screen: host.pet.screen
            startX: host.pet.origin.x - (host.pet.screen ? host.pet.screen.x : 0) + host.pet.phys.x
            floorY: host.pet.origin.y - (host.pet.screen ? host.pet.screen.y : 0) + host.pet.phys.y
            prismRect: host.rect
            hamster: host.hamster
            skinColor: host.pet.skinColor
            onFinished: landX => Qt.callLater(() => host.pet.landFromPerch(landX))   // not from inside its own animation
        }
    }
    LazyLoader {
        active: host.pet.brain.state === "perch" && host.gap !== null
        PetBarNest {
            screen: host.pet.screen
            startX: host.pet.origin.x - (host.pet.screen ? host.pet.screen.x : 0) + host.pet.phys.x
            floorY: host.pet.origin.y - (host.pet.screen ? host.pet.screen.y : 0) + host.pet.phys.y
            gap: host.gap
            skinColor: host.pet.skinColor
            onFinished: landX => Qt.callLater(() => host.pet.landFromPerch(landX))   // gap stays set until the next trip: its bindings never see null
        }
    }
}
