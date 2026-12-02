import QtQuick
import "WheelSteps.js" as WS

// WheelStepper — a WheelHandler that emits stepped(+1 up / -1 down) per whole step instead of per event (chameleon-j8t):
// one per mouse notch, one per pxPerStep of touchpad travel, horizontal-only scrolls ignored, and with cooldownMs at
// most one step per cooldown for discrete actions. No qs.* imports (testable on its own).
WheelHandler {
    id: root
    property real pxPerStep: 40
    property int cooldownMs: 0
    signal stepped(int dir)
    property var _acc: ({})
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    onWheel: e => {
        const r = WS.feed(root._acc, e.angleDelta.y, e.pixelDelta.y, Date.now(), { pxPerStep: root.pxPerStep, cooldownMs: root.cooldownMs })
        root._acc = r.acc
        for (let i = 0; i < Math.abs(r.steps); i++) root.stepped(r.steps > 0 ? 1 : -1)
    }
}
