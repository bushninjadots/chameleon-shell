pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "CanvasMath.js" as CM

// CanvasMotion — open/close/mode choreography and camera inertia for CanvasOverview (ceiling trim).
Item {
    id: motion
    required property var ov

    function stopChoreography() {
        openAnim.stop(); closeAnim.stop(); reducedFadeAnim.stop()
        toEditAnim.stop(); toCanvasAnim.stop(); hudAnim.stop()
    }
    function finishClose() {
        ov.phase = "idle"
        ov.backdrop = 0; ov.spineIn = 0; ov.prog = 0; ov.unfold = 0
        ov.editP = 0; ov.wsRailIn = 0; ov.hudP = 0; ov.closeP = 0; ov.targetId = -1; ov.targetAddr = ""
        ov.resetTransient()
    }
    function stopModeAnims() { toEditAnim.stop(); toCanvasAnim.stop(); hudAnim.stop() }
    function toEdit() { toEditAnim.restart() }
    function toCanvas() { toCanvasAnim.restart() }
    function hudTo(target, duration, easing) {
        hudAnim.stop()
        hudAnim.to = target
        hudAnim.duration = Theme.animMs(duration)
        hudAnim.easing.type = easing
        hudAnim.start()
    }

    SequentialAnimation {
        id: openAnim
        ParallelAnimation {
            NumberAnimation {
                target: motion.ov; property: "backdrop"; to: 1
                duration: Theme.animMs(180)
                easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emphasizedDecel
            }
            NumberAnimation {
                target: motion.ov; property: "prog"; to: 1
                duration: Theme.animMs(260)
                easing.type: Easing.Linear
            }
            SequentialAnimation {
                PauseAnimation { duration: Theme.animMs(30) }
                NumberAnimation {
                    target: motion.ov; property: "spineIn"; to: 1
                    duration: Theme.animMs(200)
                    easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emphasizedDecel
                }
            }
            SequentialAnimation {
                PauseAnimation { duration: Theme.animMs(45) }
                NumberAnimation {
                    target: motion.ov; property: "unfold"; to: 1
                    duration: Theme.animMs(200)
                    easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emphasizedDecel
                }
            }
        }
        ScriptAction { script: { motion.ov.phase = "canvas"; motion.ov.tX = 0; motion.ov.tY = 0; motion.ov.tZ = 1 } }
    }

    SequentialAnimation {
        id: closeAnim
        ParallelAnimation {
            NumberAnimation { target: motion.ov; property: "closeP"; to: 1; duration: Theme.animMs(180); easing.type: Easing.OutCubic }
            NumberAnimation { target: motion.ov; property: "backdrop"; to: 0; duration: Theme.animMs(180); easing.type: Easing.OutCubic }
            NumberAnimation { target: motion.ov; property: "unfold"; to: 0; duration: Theme.animMs(120); easing.type: Easing.OutCubic }
            NumberAnimation { target: motion.ov; property: "spineIn"; to: 0; duration: Theme.animMs(120); easing.type: Easing.OutCubic }
            NumberAnimation { target: motion.ov; property: "wsRailIn"; to: 0; duration: Theme.animMs(120); easing.type: Easing.OutCubic }
            NumberAnimation { target: motion.ov; property: "hudP"; to: 0; duration: Theme.animMs(120); easing.type: Easing.OutCubic }
        }
        ScriptAction { script: motion.finishClose() }
    }

    SequentialAnimation {
        id: reducedFadeAnim
        property bool closing: false
        NumberAnimation { id: reducedBackdropAnim; target: motion.ov; property: "backdrop"; duration: 140; easing.type: Easing.OutCubic }
        ScriptAction { script: if (reducedFadeAnim.closing) motion.finishClose() }
    }

    ParallelAnimation {
        id: toEditAnim
        NumberAnimation { target: motion.ov; property: "editP"; to: 1; duration: Theme.animMs(360); easing.type: Easing.InOutCubic }
        NumberAnimation { target: motion.ov; property: "camX"; to: 0; duration: Theme.animMs(320); easing.type: Easing.OutCubic }
        NumberAnimation { target: motion.ov; property: "camY"; to: 0; duration: Theme.animMs(320); easing.type: Easing.OutCubic }
        NumberAnimation { target: motion.ov; property: "camZ"; to: 1; duration: Theme.animMs(320); easing.type: Easing.OutCubic }
        SequentialAnimation {
            NumberAnimation { target: motion.ov; property: "spineIn"; to: 0; duration: Theme.animMs(150); easing.type: Easing.InCubic }
            NumberAnimation { target: motion.ov; property: "wsRailIn"; to: 1; duration: Theme.animMs(210); easing.type: Easing.OutQuart }
        }
    }
    ParallelAnimation {
        id: toCanvasAnim
        NumberAnimation { target: motion.ov; property: "editP"; to: 0; duration: Theme.animMs(360); easing.type: Easing.InOutCubic }
        NumberAnimation { target: motion.ov; property: "camX"; to: 0; duration: Theme.animMs(320); easing.type: Easing.OutCubic }
        NumberAnimation { target: motion.ov; property: "camY"; to: 0; duration: Theme.animMs(320); easing.type: Easing.OutCubic }
        NumberAnimation { target: motion.ov; property: "camZ"; to: 1; duration: Theme.animMs(320); easing.type: Easing.OutCubic }
        SequentialAnimation {
            NumberAnimation { target: motion.ov; property: "wsRailIn"; to: 0; duration: Theme.animMs(150); easing.type: Easing.InCubic }
            NumberAnimation { target: motion.ov; property: "spineIn"; to: 1; duration: Theme.animMs(210); easing.type: Easing.OutQuart }
        }
    }
    NumberAnimation { id: hudAnim; target: motion.ov; property: "hudP"; duration: Theme.animMs(320); easing.type: Easing.InOutCubic }

    Connections {
        target: motion.ov
        function onOpenChanged() {
            const wasClosing = (motion.ov.phase === "closing")
            const curBg = motion.ov.backdrop
            motion.stopChoreography()
            if (motion.ov.open) {
                motion.ov.resetTransient()
                motion.ov.selectedId = motion.ov.activeId
                motion.ov.targetId = motion.ov.activeId
                motion.ov.targetAddr = ""
                motion.ov.forceActiveFocus()
                if (!Theme.settled) {
                    motion.ov.spineIn = 1; motion.ov.prog = 1; motion.ov.unfold = 1; motion.ov.closeP = 0
                    motion.ov.camX = 0; motion.ov.camY = 0; motion.ov.camZ = 1; motion.ov.tX = 0; motion.ov.tY = 0; motion.ov.tZ = 1
                    motion.ov.backdrop = 1; motion.ov.phase = "canvas"
                } else if (Theme.reducedMotion) {
                    motion.ov.spineIn = 1; motion.ov.prog = 1; motion.ov.unfold = 1; motion.ov.closeP = 0
                    motion.ov.editP = 0; motion.ov.wsRailIn = 0; motion.ov.hudP = 0
                    motion.ov.camX = 0; motion.ov.camY = 0; motion.ov.camZ = 1; motion.ov.tX = 0; motion.ov.tY = 0; motion.ov.tZ = 1
                    motion.ov.backdrop = wasClosing ? curBg : 0
                    motion.ov.phase = "canvas"
                    reducedFadeAnim.closing = false
                    reducedBackdropAnim.to = 1
                    reducedBackdropAnim.easing.type = Easing.OutCubic
                    reducedFadeAnim.start()
                } else {
                    motion.ov.backdrop = wasClosing ? curBg : 0
                    motion.ov.spineIn = 0; motion.ov.prog = 0; motion.ov.unfold = 0
                    motion.ov.editP = 0; motion.ov.wsRailIn = 0; motion.ov.hudP = 0; motion.ov.closeP = 0
                    motion.ov.camX = 0; motion.ov.camY = 0; motion.ov.camZ = 1; motion.ov.tX = 0; motion.ov.tY = 0; motion.ov.tZ = 1
                    motion.ov.camMoving = false
                    motion.ov.phase = "opening"
                    openAnim.start()
                }
            } else {
                motion.ov.cancelDrag()
                motion.ov.camMoving = false; motion.ov.vX = 0; motion.ov.vY = 0
                if (motion.ov.phase === "idle") return
                if (!Theme.settled) {
                    motion.finishClose()
                } else if (Theme.reducedMotion) {
                    motion.ov.phase = "closing"
                    reducedFadeAnim.closing = true
                    reducedBackdropAnim.to = 0
                    reducedBackdropAnim.easing.type = Easing.InCubic
                    reducedFadeAnim.start()
                } else {
                    motion.ov.closeP = 0
                    motion.ov.phase = "closing"
                    closeAnim.start()
                }
            }
        }
    }

    FrameAnimation {
        running: motion.ov.shown && motion.ov.camMoving && !Theme.reducedMotion
        onTriggered: {
            const dt = Math.min(0.05, frameTime)
            if (!motion.ov.panPressed && Math.abs(motion.ov.vX) + Math.abs(motion.ov.vY) > 3) {
                motion.ov.tX -= motion.ov.vX * dt / Math.max(0.2, motion.ov.effZoom)
                motion.ov.tY -= motion.ov.vY * dt / Math.max(0.2, motion.ov.effZoom)
                const d = Math.exp(-dt * 6)
                motion.ov.vX *= d; motion.ov.vY *= d
            }
            const a = 1 - Math.exp(-dt * 12)
            motion.ov.camX += (motion.ov.tX - motion.ov.camX) * a
            motion.ov.camY += (motion.ov.tY - motion.ov.camY) * a
            motion.ov.camZ += (motion.ov.tZ - motion.ov.camZ) * a
            if (!motion.ov.panPressed && Math.abs(motion.ov.vX) + Math.abs(motion.ov.vY) <= 3
                    && Math.abs(motion.ov.tX - motion.ov.camX) < 0.2
                    && Math.abs(motion.ov.tY - motion.ov.camY) < 0.2
                    && Math.abs(motion.ov.tZ - motion.ov.camZ) < 0.002) {
                motion.ov.camX = motion.ov.tX; motion.ov.camY = motion.ov.tY; motion.ov.camZ = motion.ov.tZ
                motion.ov.vX = 0; motion.ov.vY = 0; motion.ov.camMoving = false
            }
        }
    }

    function revealSlot(slot) {
        if (!slot || ov.phase !== "canvas" || ov.panPressed || ov.drag) return
        const zoom = Math.max(0.05, ov.fitZoom * (ov.camMoving ? ov.tZ : ov.camZ))
        const camera = { x: ov.camMoving ? ov.tX : ov.camX, y: ov.camMoving ? ov.tY : ov.camY, z: zoom }
        const rect = CM.worldToScreen(camera, slot.x, slot.y, ov.width, ov.height)
        const offsetY = (ov.topClear - 112) * 0.5
        const dx = CM.revealOffset(rect.x, slot.w * zoom, 24, ov.width - 24)
        const dy = CM.revealOffset(rect.y + offsetY, (slot.h + 30) * zoom, ov.topClear, ov.height - 76)
        if (Math.abs(dx) < 1 && Math.abs(dy) < 1) return
        ov.vX = 0; ov.vY = 0
        ov.tX = camera.x + dx / zoom; ov.tY = camera.y + dy / zoom; ov.tZ = zoom / Math.max(0.05, ov.fitZoom)
        if (Theme.animMs(180) > 0) ov.camMoving = true
        else { ov.camX = ov.tX; ov.camY = ov.tY; ov.camZ = ov.tZ; ov.camMoving = false }
    }

    function zoomBy(factor, sx, sy) {
        if (Theme.reducedMotion) {
            motion.ov.camZ = CM.clamp(motion.ov.camZ * factor, 0.45, 2.2)
            motion.ov.tZ = motion.ov.camZ
            return
        }
        const fz = Math.max(0.05, motion.ov.fitZoom)
        const c = CM.zoomAt({ x: motion.ov.tX, y: motion.ov.tY, z: motion.ov.tZ * fz }, factor, sx, sy, motion.ov.width, motion.ov.height, 0.45 * fz, 2.2 * fz)
        motion.ov.tX = c.x; motion.ov.tY = c.y; motion.ov.tZ = c.z / fz; motion.ov.camMoving = true
    }
}
