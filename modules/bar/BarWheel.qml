import QtQuick
import qs.services

// BarWheel — the wheel over an empty stretch of the bar nudges a level: the left half brightness, the right half the
// volume, 5 % a notch (touchpads accumulate). Any spot over a module is left alone, so a module's own wheel
// (workspaces, volume…) keeps working, and so is everything outside the bar strip (open popouts, notch bays).
// Off with the bar setting wheelLevels: false.
WheelHandler {
    id: root
    required property var bar
    property real carry: 0
    readonly property real strip: bar ? (bar.barSurfaceH !== undefined ? bar.barSurfaceH : bar.barH) : 0
    enabled: Boolean(bar) && !bar.isRuler && !bar.vertical && !Ui.editMode && ShellState.barValue(bar.barId, "wheelLevels") !== false
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    onWheel: event => {
        const p = root.parent.mapToItem(null, root.point.position.x, root.point.position.y)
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
