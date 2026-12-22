pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "../InkplateEngine.js" as IE

// WallCard — recycled SDF-masked wallpaper card (round, chamfer, hex, skewed blade).
Item {
    id: root
    property var itemData: null
    property bool selected: false
    property bool starred: false
    property int shapeKind: 0          // 0=round, 1=chamfer, 2=hex, 3=skew blade
    property real cornerRadius: Theme.corner(8)
    property real skewPx: 0
    property real dimFactor: 0
    property real applyPulse: 0
    property bool showTitle: false
    property int sourceSizeW: 360
    property int sourceSizeH: 240
    readonly property bool hovered: cardMa.containsMouse

    signal clicked()
    signal doubleClicked()

    property bool thumbMissing: false
    readonly property int thumbsRev: WallpaperService.thumbsRev
    onItemDataChanged: thumbMissing = false
    onThumbsRevChanged: thumbMissing = false

    readonly property bool isRemote: Boolean(itemData && itemData.isRemote)
    readonly property string rawPath: itemData ? String(itemData.path || "") : ""
    readonly property string directUrl: itemData ? (isRemote ? String(itemData.entry?.thumbs?.large || itemData.thumb || "") : IE.toFileUrl(rawPath)) : ""
    readonly property string thumbUrl: itemData ? String(itemData.thumb || "") : ""
    readonly property bool usingThumb: !thumbMissing && thumbUrl.length > 0
    readonly property string resolvedUrl: usingThumb ? thumbUrl : directUrl
    readonly property string titleText: itemData ? String(itemData.title || "") : ""
    readonly property bool useShader: GraphicsInfo.api !== GraphicsInfo.Software

    Item {
        id: texWrap
        anchors.fill: parent
        visible: true
        clip: !root.useShader

        Rectangle {
            anchors.fill: parent
            radius: root.shapeKind === 0 ? Math.min(root.cornerRadius, width * 0.45) : 0
            color: Theme.base
        }

        Image {
            id: thumbImg
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            smooth: true
            // Cached thumbnails are already 320x180: decode them natively instead of upscaling to card size.
            sourceSize: root.usingThumb ? Qt.size(0, 0) : Qt.size(root.sourceSizeW, root.sourceSizeH)
            source: root.resolvedUrl
            onStatusChanged: if (status === Image.Error && !root.thumbMissing && root.directUrl && root.resolvedUrl !== root.directUrl) root.thumbMissing = true
        }
    }

    ShaderEffectSource {
        id: texSrc
        anchors.fill: parent
        visible: false
        sourceItem: root.useShader ? texWrap : null
        hideSource: root.useShader
        live: false
        smooth: true
    }

    ShaderEffect {
        id: cardFx
        anchors.fill: parent
        visible: root.useShader
        property variant source: texSrc
        property vector2d itemSize: Qt.vector2d(Math.max(4, width), Math.max(4, height))
        property real shapeKind: root.shapeKind
        property real cornerRadius: root.cornerRadius
        property real borderWidth: root.selected ? 2.0 : (cardMa.containsMouse ? 1.5 : 1.0)
        property real skewPx: root.skewPx
        property real dimFactor: root.selected || cardMa.containsMouse ? 0.0 : root.dimFactor
        property real glowMix: root.selected ? 1.0 : (cardMa.containsMouse ? 0.55 : 0.0)
        property color borderColor: root.selected ? Theme.signal : (cardMa.containsMouse ? Theme.prismPrimary : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.22))
        property color glowColor: Theme.prismPrimary
        fragmentShader: Qt.resolvedUrl("../../../components/shaders/wall-card.frag.qsb")
    }

    Rectangle {
        visible: !root.useShader
        anchors.fill: parent
        color: "transparent"
        radius: root.shapeKind === 0 ? Math.min(root.cornerRadius, width * 0.45) : 0
        border.width: root.selected ? 2 : 1
        border.color: root.selected ? Theme.signal : Theme.hairline
    }

    CornerBrackets {
        visible: root.selected && root.shapeKind < 2
        anchors.fill: parent
        anchors.margins: 2 - root.applyPulse * 3
        bracketSize: 11
        strokeWidth: 1.8 + root.applyPulse * 1.2
        chamfer: 0
        color: Theme.signal
    }

    Rectangle {
        visible: root.starred
        anchors { top: parent.top; right: parent.right; margins: 6 }
        width: 17; height: 17; radius: 8.5
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.82)
        border.width: 1; border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.2)
        Text { anchors.centerIn: parent; text: "★"; color: Theme.signal; font { family: Theme.font; pixelSize: Theme.sizeXs } }
    }

    Rectangle {
        visible: (root.showTitle || root.selected || cardMa.containsMouse) && root.titleText.length > 0
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 6 }
        height: 22; radius: Theme.corner(4)
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.84)
        border.width: 1; border.color: root.selected ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.45) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
        Text {
            anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
            verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
            textFormat: Text.PlainText
            text: root.titleText
            color: root.selected ? Theme.signal : Theme.text
            font { family: Theme.font; pixelSize: Theme.sizeXs; weight: Font.Medium }
        }
    }

    MouseArea {
        id: cardMa
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button
        Accessible.name: root.titleText
        onClicked: root.clicked()
        onDoubleClicked: root.doubleClicked()
    }
}
