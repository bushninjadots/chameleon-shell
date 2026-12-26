import QtQuick

// AlbumInkPicture — one of the two covers AlbumInkFigure's grains take their colours from. `crop`: the part of it that is its square middle.
Image {
    property string asked: ""                    // as it was given: `source` may write the same url in another way
    source: asked
    visible: false
    asynchronous: true
    smooth: true
    sourceSize: Qt.size(512, 512)                 // about one pixel a grain
    fillMode: Image.PreserveAspectCrop            // so that the shorter side has 512
    readonly property vector2d crop: implicitWidth > 0 && implicitHeight > 0
        ? Qt.vector2d(Math.min(1, implicitHeight / implicitWidth), Math.min(1, implicitWidth / implicitHeight)) : Qt.vector2d(1, 1)
}
