import QtQuick
import Quickshell.Widgets
import qs.services

// InkPictureFace — one of the two pictures of InkPicture. An upright photo keeps its top: that is where the faces are.
ClippingRectangle {
    id: face
    property string source: ""
    property string name: ""
    readonly property bool loading: art.status === Image.Loading
    color: Theme.elevated
    Text {
        anchors.centerIn: parent
        visible: art.status !== Image.Ready
        textFormat: Text.PlainText
        text: face.name.charAt(0).toUpperCase()
        color: Theme.text
        font { family: Theme.fontDisplay; pixelSize: Math.max(Theme.sizeMd, Math.round(face.height * 0.42)); weight: Font.Bold }
    }
    Image {
        id: art
        anchors.fill: parent
        source: face.source
        sourceSize.width: 640
        fillMode: Image.PreserveAspectCrop
        verticalAlignment: implicitHeight > implicitWidth * 1.05 ? Image.AlignTop : Image.AlignVCenter
        asynchronous: true
        mipmap: true
    }
}
