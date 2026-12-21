pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// PrismFlash — how the prism answers something happening (PrismReact): it does not roll and nothing is replaced.
// The event's module (workspaces after a switch, the player on a new track, …) flips in at the end of the front face
// beside what is already there, stays a few seconds and flips away. If the front face already holds it, that module
// just nods (turns over and back). PrismFace draws both from key / outA / inA. Reduced motion: it appears and leaves.
// Privacy is pinned: while anything uses the mic, camera or screen (PrivacyWatch) the privacy module stays popped in
// (on no face needed); other events swap in over it for their few seconds and then hand the slot back.
Item {
    id: flash
    required property var prism
    property string key: ""
    property real outA: 0                    // degrees the slot's own module has turned away
    property real inA: 90                    // degrees the event's module is still turned away (90 = edge-on, hidden)
    readonly property real eye: Math.max(48, height * 2.6)   // same close eye as PrismFace
    visible: false

    readonly property bool pinned: PrivacyWatch.active && flash.prism.react !== false && !flash.prism.wing   // the centre prism only, not each wing
    onPinnedChanged: if (flash.pinned) flash.show("privacy"); else if (flash.key === "privacy") flash.hide()
    Component.onCompleted: if (flash.pinned) flash.show("privacy")

    // the first of keys that one of this prism's faces holds; "" = none (then nothing happens, like the old roll)
    function pick(keys) {
        const want = typeof keys === "string" ? [keys] : keys
        if (want[0] === "privacy") return flash.pinned ? "privacy" : ""
        const fs = flash.prism.faces || []
        for (let w = 0; w < want.length; w++)
            for (let i = 0; i < fs.length; i++) { const ks = fs[i].keys || []; for (let j = 0; j < ks.length; j++) if (ks[j] === want[w]) return want[w] }
        return ""
    }
    function show(keys) {
        const k = flash.pick(keys)
        if (!k) return
        if (flash.key !== "" && (flipIn.running || hold.running || flash.key === "privacy" && flash.inA < 1)) { flash.key = k; flash.holdUnlessPinned(); return }   // already up: swap
        flash.key = k
        if (Theme.reducedMotion) { flash.outA = 90; flash.inA = 0; flash.holdUnlessPinned(); return }
        flipBack.stop(); flipIn.restart()
    }
    function holdUnlessPinned() { if (flash.key === "privacy") hold.stop(); else hold.restart() }
    function hide() {
        hold.stop()
        if (flash.pinned && flash.key !== "privacy") { flash.key = "privacy"; return }   // hand the slot back to the pin
        if (Theme.reducedMotion) { flash.inA = 90; flash.outA = 0; flash.key = ""; return }
        flipIn.stop(); flipBack.restart()
    }

    SequentialAnimation {
        id: flipIn
        NumberAnimation { target: flash; property: "outA"; to: 90; duration: Theme.animMs(150); easing.type: Easing.InQuad }
        // the motion preset's entrance curve (DESIGN.md: no default overshoot; a bouncy preset is the user's choice)
        NumberAnimation { target: flash; property: "inA"; from: -90; to: 0; duration: Theme.animMs(220); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emphasizedDecel }
        ScriptAction { script: flash.holdUnlessPinned() }
    }
    SequentialAnimation {
        id: flipBack
        NumberAnimation { target: flash; property: "inA"; to: 90; duration: Theme.animMs(150); easing.type: Easing.InQuad }
        NumberAnimation { target: flash; property: "outA"; from: -90; to: 0; duration: Theme.animMs(220); easing.type: Easing.OutCubic }
        ScriptAction { script: flash.key = "" }
    }
    Timer { id: hold; interval: Math.round(Math.max(1, Math.min(10, Number(flash.prism.pcfg.flashSec ?? 3.5))) * 1000); onTriggered: flash.hide() }

}
