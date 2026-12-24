pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import qs.modules.wallpaper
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
    property bool markInUse: true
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
        // live, not a one-off grab: the picture loads after the card exists, and cards are recycled and resized. A one-off grab
        // stayed black, or kept the previous picture stretched. It re-renders only when the card's content changes.
        live: root.visible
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
        property real glowMix: !root.selected && cardMa.containsMouse ? 0.55 : 0.0   // never tint the picked one: its colors are what you are choosing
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

    InUseMark {
        readonly property bool pointed: root.shapeKind === 2 || root.shapeKind > 3        // hexagon, diamonds, triangles: centered, below the tip
        visible: root.markInUse && !root.isRemote && root.rawPath !== "" && root.rawPath === WallpaperService.current
        x: pointed ? (root.width - width) / 2 : root.shapeKind === 3 ? 6 + Math.abs(root.skewPx) * 2 : 6
        y: root.shapeKind === 2 ? root.height * 0.13 : root.shapeKind === 4 || root.shapeKind === 5 ? root.height * 0.27 : root.shapeKind === 6 ? root.height * 0.5 : 6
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
        // kept inside the cut shape: hexagon and triangles narrow towards an end, slanted cards lose their corners
        readonly property real sideInset: 6 + (root.shapeKind === 3 ? Math.abs(root.skewPx) : root.shapeKind === 2 ? root.width * 0.04 : root.shapeKind >= 4 ? root.width * 0.18 : 0)
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: sideInset; rightMargin: sideInset
                  bottomMargin: 6 + (root.shapeKind === 2 ? root.height * 0.24 : root.shapeKind === 4 || root.shapeKind === 5 ? root.height * 0.42 : root.shapeKind === 7 ? root.height * 0.62 : 0) }
        height: Theme.sizeRead + 11; radius: Theme.corner(4)
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.88)
        border.width: 1; border.color: root.selected ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.45) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
        Text {
            anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
            verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
            textFormat: Text.PlainText
            text: root.titleText
            color: Theme.text
            font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Medium }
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
