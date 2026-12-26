pragma ComponentBehavior: Bound
import QtQuick

// WikiShelf — every record in the order it came out, side by side on a line of years. It opens at the one that plays; the
// wheel or a drag moves along it.
ListView {
    id: view
    required property var host                   // WikiWidget
    orientation: ListView.Horizontal
    model: host.records
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: !host.still
    delegate: WikiRecord {
        required property var modelData
        required property int index
        host: view.host
        record: modelData
        now: index === view.host.record
        line: true
        side: view.host.plan.records?.size ?? 60
        width: side + (index === view.count - 1 ? 0 : 14)
    }
    function aim() {
        positionViewAtIndex(host.record >= 0 ? host.record : count - 1, ListView.Center)
        const cell = (host.plan.records?.size ?? 60) + 14      // whole covers
        contentX = originX + Math.max(0, Math.min(contentWidth - width, Math.round((contentX - originX) / cell) * cell))
    }
    onWidthChanged: Qt.callLater(aim)
    onCountChanged: Qt.callLater(aim)
    readonly property int record: host.record
    onRecordChanged: Qt.callLater(aim)
    WheelHandler {
        enabled: !view.host.still
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => { const by = e.pixelDelta.x || e.pixelDelta.y || (e.angleDelta.x || e.angleDelta.y); view.contentX = Math.max(view.originX, Math.min(view.originX + Math.max(0, view.contentWidth - view.width), view.contentX - by)) }
    }
}
