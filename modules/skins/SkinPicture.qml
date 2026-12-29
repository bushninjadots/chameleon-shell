import QtQuick
import qs.services
import "../../components/FileUrl.js" as FileUrl

// SkinPicture — one picture of the whole desktop, for SkinScales. spec:
//   { pic, wall }          a picture that was taken; without one, only its wallpaper
//   { pic, its, wall, panels }   a mix: the bars and widgets of `pic` (taken over the wallpaper `its`) over the wallpaper
//                         `wall`; panels: where it has glass (SkinLook.panels): widgets are taken whole, bars are filled in
//   null                   nothing: the real desktop shows
Item {
    id: root
    property var spec: null
    readonly property bool canDraw: GraphicsInfo.api !== GraphicsInfo.Software
    readonly property bool mixed: Boolean(root.spec && root.spec.its && root.spec.pic && root.canDraw)
    readonly property bool plain: Boolean(root.spec) && (!root.spec.pic || picture.status === Image.Error)
    function _over(img) { return img.status !== Image.Loading }         // ready, or it never will be
    readonly property bool ready: !root.spec || _over(picture) && _over(wallImg) && _over(itsImg)
    readonly property size full: Qt.size(Math.max(1, Math.round(root.width)), Math.max(1, Math.round(root.height)))

    Rectangle { anchors.fill: parent; visible: root.spec !== null; color: Theme.base }
    Image {
        id: wallImg
        anchors.fill: parent
        visible: root.plain && !root.mixed; layer.enabled: root.mixed
        source: root.spec && (root.plain || root.spec.its) ? FileUrl.of(root.spec.wall) : ""
        fillMode: Image.PreserveAspectCrop; sourceSize: root.full; asynchronous: true; cache: false
    }
    Image {
        id: itsImg
        anchors.fill: parent; visible: false; layer.enabled: root.mixed
        source: root.spec && root.spec.its ? FileUrl.of(root.spec.its) : ""
        fillMode: Image.PreserveAspectCrop; sourceSize: root.full; asynchronous: true; cache: false
    }
    Image {
        id: picture
        anchors.fill: parent
        visible: !root.mixed; layer.enabled: root.mixed
        source: root.spec ? FileUrl.of(root.spec.pic) : ""
        fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false
    }
    Item {
        id: whole
        anchors.fill: parent; visible: root.mixed
        Repeater {
            model: root.mixed && root.spec.panels ? root.spec.panels : []
            Rectangle {
                required property var modelData
                readonly property real by: root.width / Math.max(1, Screen.width)
                x: modelData[0] * by; y: modelData[1] * by; width: modelData[2] * by; height: modelData[3] * by; radius: modelData[4] ? 0 : Theme.corner(8) * by
                color: Qt.rgba(modelData[4] ? 0 : 1, modelData[4] ? 1 : 0, 0, 1)       // red: whole, green: a bar
            }
        }
    }
    ShaderEffectSource { id: wholeTex; anchors.fill: parent; sourceItem: root.mixed ? whole : null; hideSource: true; visible: false }      // the mix covers it
    Loader {
        anchors.fill: parent
        active: root.mixed
        sourceComponent: ShaderEffect {
            property var pic: picture
            property var its: itsImg
            property var wall: wallImg
            property var panels: wholeTex
            property vector2d dot1: Qt.vector2d(1 / Math.max(1, root.width), 1 / Math.max(1, root.height))
            fragmentShader: Qt.resolvedUrl("../../components/shaders/skin-matte.frag.qsb")
        }
    }
}
