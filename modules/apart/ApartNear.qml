import QtQuick
import qs.services

// ApartNear — a layer's picture as close as the stage's lens looks (ApartLens). On the open one: scroll to come nearer, pull to
// move about. The hands keep working, only the scale and the place change.
Item {
    id: near
    required property var sheet
    readonly property var lens: sheet.stage.lens
    default property alias inside: held.data
    clip: held.scale > 1.001

    component Glide: NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic }
    Item {
        id: held
        width: near.width; height: near.height
        transformOrigin: Item.TopLeft
        x: near.lens.ox; y: near.lens.oy; scale: near.lens.near
        Behavior on x { enabled: !near.lens.pulled; Glide {} }
        Behavior on y { enabled: !near.lens.pulled; Glide {} }
        Behavior on scale { Glide {} }
    }
    WheelHandler {
        enabled: near.sheet.mine
        target: null
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => near.lens.to(near.lens.near * Math.pow(1.0018, e.angleDelta.y), e.x, e.y)
    }
    DragHandler {
        property point from
        enabled: near.sheet.mine && near.lens.closer
        target: null
        cursorShape: active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        onActiveChanged: { if (active) from = Qt.point(near.lens.ox, near.lens.oy); near.lens.pulled = active }
        onActiveTranslationChanged: if (active) near.lens.move(from.x + activeTranslation.x, from.y + activeTranslation.y)
    }
}
