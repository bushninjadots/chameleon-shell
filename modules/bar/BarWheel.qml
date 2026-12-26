import QtQuick
import qs.services

// BarWheel — the wheel over an empty stretch of the bar nudges a level: the left half brightness, the right half the
// volume, 5 % a notch (touchpads accumulate). Any spot over a module is left alone, so a module's own wheel
// (workspaces, volume…) keeps working, and so is everything outside the bar strip (open popouts, notch bays).
// The panels hang behind the bar in the same window (BarPopoutStage, z -1), so this handler gets their wheel first too:
// it must not block there, or nothing in a panel can be scrolled.
// Off with the bar setting wheelLevels: false.
WheelHandler {
    id: root
    required property var bar
    property real carry: 0
    readonly property real strip: bar ? (bar.barSurfaceH !== undefined ? bar.barSurfaceH : bar.barH) : 0
    enabled: Boolean(bar) && !bar.isRuler && !bar.vertical && !Ui.editMode && ShellState.barValue(bar.barId, "wheelLevels") !== false
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    readonly property var stage: bar?.popouts ?? null
    blocking: !(stage && stage.lastPointer && stage.inPanelZone(stage.lastPointer.x, stage.lastPointer.y))
    onWheel: event => {
        const p = root.parent.mapToItem(null, root.point.position.x, root.point.position.y)
        // the prism island rolls with the wheel: this window-level handler sees the event first, so hand it over
        const sec = n => typeof root.bar.sectionItem === "function" ? root.bar.sectionItem(n)?.prism : null
        const prisms = [root.bar.centerPill, sec("center"), sec("left"), sec("right")]
        for (const pr of prisms) if (pr && typeof pr.wheelBy === "function" && pr.visible && pr.contains2(p.x, p.y)) {
            pr.wheelBy(event.angleDelta.y !== 0 ? event.angleDelta.y : event.pixelDelta.y * 3)
            root.carry = 0
            return
        }
        const inStrip = root.bar.isBottom ? p.y >= root.bar.height - root.strip : p.y <= root.strip
        if (!inStrip || (typeof root.bar.anySlotAt === "function" && root.bar.anySlotAt(p.x, p.y))) { root.carry = 0; return }
        const d = event.angleDelta.y !== 0 ? event.angleDelta.y / 120 : event.pixelDelta.y / 40
        if (Math.sign(d) !== Math.sign(root.carry)) root.carry = 0
        root.carry += d
        const steps = Math.trunc(root.carry)
        if (!steps) return
        root.carry -= steps
        if (p.x >= root.bar.width / 2) AudioService.setVolume(AudioService.volume + steps * 0.05)
        else if (BrightnessService.available) BrightnessService.set(BrightnessService.brightness + steps * 0.05)
    }
}
