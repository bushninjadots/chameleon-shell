import QtQuick

// PopoutGrowClip — the page of a popout that grows out of its bar (PopoutGrow, BentoGrow): shown inside the drawn box
// only, and pushed back behind the bar by `slide` px while it opens. Children keep the coordinates of this item's parent.
Item {
    id: clipBox
    required property QtObject box       // { x, y, width, height } of the drawn outline
    property bool moving: false
    property real slide: 0
    default property alias content: inner.data
    x: box.x; y: box.y
    width: box.width; height: box.height
    clip: moving
    Item {
        id: inner
        x: -clipBox.x; y: clipBox.slide - clipBox.y
        width: clipBox.parent ? clipBox.parent.width : 0
        height: clipBox.parent ? clipBox.parent.height : 0
    }
}
