import QtQuick
import qs.services

MouseArea {
    id: scroller
    required property ListView view
    required property real cardWidth
    readonly property real pitch: cardWidth + view.spacing
    readonly property real startX: view.originX - view.leftMargin
    property bool scrolling: false
    property bool snapping: false
    property real targetX: 0
    acceptedButtons: Qt.NoButton

    function cancel() {
        settle.stop()
        slide.stop()
        snapping = false
        scrolling = false
    }

    function nearestIndex() {
        return Math.max(0, Math.min(view.count - 1, Math.round((view.contentX - startX) / pitch)))
    }

    function finish() {
        if (!scrolling) return
        const index = nearestIndex()
        slide.stop()
        settle.stop()
        view.currentIndex = index
        view.positionViewAtIndex(index, ListView.Center)
        snapping = false
        scrolling = false
    }

    function moveTo(x, duration) {
        slide.stop()
        slide.to = x
        slide.duration = Theme.animMs(duration)
        slide.start()
    }

    function scroll(pixels, angle) {
        if (view.count < 2 || (!pixels && !angle)) return
        if (!scrolling || snapping || pixels) targetX = view.contentX
        scrolling = true
        snapping = false
        const travel = pixels || angle * pitch / 120
        targetX = Math.max(startX, Math.min(startX + pitch * (view.count - 1), targetX - travel))
        if (pixels) {
            slide.stop()
            view.contentX = targetX
            settle.restart()
        } else {
            settle.stop()
            const index = Math.round((targetX - startX) / pitch)
            targetX = startX + index * pitch
            slide.stop()
            view.contentX += (targetX - view.contentX) * 0.3
            moveTo(targetX, 85)
        }
    }

    onVisibleChanged: if (!visible) cancel()
    onWheel: event => scroll(event.pixelDelta.x || event.pixelDelta.y,
                             event.angleDelta.x || event.angleDelta.y)

    Timer {
        id: settle
        interval: 170
        onTriggered: {
            scroller.snapping = true
            scroller.moveTo(scroller.startX + scroller.nearestIndex() * scroller.pitch, 120)
        }
    }

    NumberAnimation {
        id: slide
        target: scroller.view
        property: "contentX"
        easing.type: Easing.OutCubic
        onFinished: if (!settle.running) scroller.finish()
    }
}
