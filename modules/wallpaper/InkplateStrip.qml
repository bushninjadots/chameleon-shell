pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "./InkplateEngine.js" as IE

// InkplateStrip — 30fps palette-tinted living tendrils, recycled FilmstripWheel contact sheet
// with distance depth, kinetic bend, ★ badges, closing CornerBrackets, and scrubbable vernier ruler.
Item {
    id: root
    required property var modelList
    required property int curIdx
    required property var stars
    required property real applyPulse
    required property real time
    required property real previewCenterX
    property string accentCss: ""

    signal tileSelected(int index, int dir)
    signal tileTracked(int index, int dir)
    signal tileApplied(int index)

    readonly property int cardWidth: 174
    readonly property int cardHeight: 100
    readonly property real kineticBend: Theme.reducedMotion ? 0 : Math.max(-0.035, Math.min(0.035, reelWheel.bend))
    property int _targetIdx: -1
    readonly property bool moving: reelWheel.gliding || reelWheel.scrolling

    function snapTo(idx) { _targetIdx = -1; if (idx >= 0) reelWheel.snapTo(idx) }
    function glideTo(idx) { _targetIdx = idx; if (idx >= 0) reelWheel.glideTo(idx) }
    function finishWheel() { reelWheel.finish() }
    function setCurrentIndex(idx) {
        _targetIdx = idx
        if (reel.currentIndex !== idx) reel.currentIndex = idx
        else if (idx >= 0) reelWheel.glideTo(idx)
    }
    function handleWheel(e) {
        _targetIdx = -1
        const px = e.pixelDelta.x || e.pixelDelta.y, ang = e.angleDelta.y || e.angleDelta.x
        if (px && (reelWheel.scrolling || Math.abs(ang) < 120)) reelWheel.scroll(px)
        else reelWheel.step(ang || px * 3)
    }

    // the stage's clock runs at full rate only while something moves and 15 fps when idle; repaint on its ticks
    onTimeChanged: if (root.visible) tendrilCanvas.requestPaint()

    Canvas {
        id: tendrilCanvas
        anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: -14 }
        height: 26; z: 5
        onPaint: {
            const c = getContext("2d"); if (!c || width < 10) return
            c.clearRect(0, 0, width, height)
            const tgtX = reel.currentItem ? Math.max(40, Math.min(width - 40, reel.currentItem.x - reel.contentX + reel.currentItem.width * 0.5)) : (width * 0.5)
            const curves = IE.tendrilCurves(root.previewCenterX, 0, tgtX, height, root.time)
            const primaryInk = root.accentCss || Theme.signal
            for (let i = 0; i < curves.length; i++) {
                const cv = curves[i]; c.beginPath(); c.moveTo(cv.sx, cv.sy); c.bezierCurveTo(cv.c1x, cv.c1y, cv.c2x, cv.c2y, cv.ex, cv.ey)
                c.lineWidth = cv.primary ? 1.2 : 0.55
                c.strokeStyle = cv.primary ? primaryInk : Qt.rgba(Theme.prismSecondary.r, Theme.prismSecondary.g, Theme.prismSecondary.b, 0.34)
                c.stroke()
                if (cv.primary && !Theme.reducedMotion) {
                    for (let d = 0; d < 3; d++) {
                        const pt = IE.bezierPoint(cv, (root.time * 0.42 + d * 0.33) % 1)
                        c.fillStyle = primaryInk; c.fillRect(pt[0] - 1.2, pt[1] - 1.2, 2.4, 2.4)
                    }
                }
            }
        }
    }

    ListView {
        id: reel
        anchors { top: parent.top; left: parent.left; right: parent.right; bottom: ruler.top; bottomMargin: 4 }
        orientation: ListView.Horizontal; spacing: 10; clip: true; cacheBuffer: 900; reuseItems: true
        leftMargin: Math.max(0, (reel.width - root.cardWidth) / 2); rightMargin: leftMargin
        highlightRangeMode: ListView.NoHighlightRange; interactive: false
        currentIndex: root.curIdx      // a strip built on a view change starts on the pick, not on picture 1
        model: root.modelList; boundsBehavior: Flickable.StopAtBounds
        onCurrentIndexChanged: {
            if (root._targetIdx >= 0 && reelWheel.gliding && currentIndex !== root._targetIdx) return
            if (currentIndex >= 0 && currentIndex < root.modelList.length && currentIndex !== root.curIdx) root.tileTracked(currentIndex, currentIndex > root.curIdx ? 1 : -1)
        }

        delegate: Item {
            id: tile
            required property var modelData
            required property int index
            property bool thumbMissing: false
            readonly property int thumbsRevision: WallpaperService.thumbsRev
            readonly property bool sel: tile.index === root.curIdx
            readonly property bool isStar: !tile.modelData.isRemote && root.stars.indexOf(tile.modelData.path) >= 0
            readonly property string directUrl: tile.modelData.isRemote ? String(tile.modelData.entry?.thumbs?.large || tile.modelData.thumb || "") : IE.toFileUrl(tile.modelData.path)
            width: root.cardWidth; height: root.cardHeight
            opacity: tile.sel || tm.containsMouse ? 1.0 : 0.72
            // selection = brackets + full opacity; tiles keep one height so the strip's baseline stays even
            Behavior on opacity { NumberAnimation { duration: Theme.animMs(180) } }
            ListView.onReused: thumbMissing = false
            onModelDataChanged: thumbMissing = false
            onThumbsRevisionChanged: thumbMissing = false

            transform: Matrix4x4 { matrix: Qt.matrix4x4(1, root.kineticBend, 0, -root.kineticBend * tile.height / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }

            Image {
                anchors.fill: parent; anchors.margins: tile.sel ? 2 : 4
                fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: true; sourceSize: Qt.size(240, 160)
                source: tile.thumbMissing ? tile.directUrl : (tile.modelData.thumb || tile.directUrl)
                onStatusChanged: if (status === Image.Error && !tile.thumbMissing && tile.directUrl) tile.thumbMissing = true
            }
            Rectangle {
                visible: tile.isStar; anchors { top: parent.top; right: parent.right; margins: 6 }
                width: 16; height: 16; radius: 8; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.78)
                Text { anchors.centerIn: parent; text: "★"; color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeRead } }
            }
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: tile.sel ? 2 : 4 }
                height: Theme.sizeRead + 11; visible: tile.sel || tm.containsMouse
                color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.88)
                Text { anchors { fill: parent; leftMargin: 6; rightMargin: 6 } verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; textFormat: Text.PlainText; text: tile.modelData.title; color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeRead } }
            }
            InUseMark { visible: !tile.modelData.isRemote && tile.modelData.path === WallpaperService.current; anchors { top: parent.top; left: parent.left; margins: 8 } }
            CornerBrackets {
                visible: tile.sel; anchors.fill: parent
                anchors.margins: 1 - root.applyPulse * 3
                bracketSize: 11; strokeWidth: 1.8 + root.applyPulse * 1.2; chamfer: 0; color: Theme.signal
            }
            MouseArea {
                id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button; Accessible.name: tile.modelData.title
                onClicked: root.tileSelected(tile.index, tile.index >= root.curIdx ? 1 : -1)
                onDoubleClicked: root.tileApplied(tile.index)
            }
        }
    }

    FilmstripWheel { id: reelWheel; anchors.fill: reel; view: reel; cardWidth: root.cardWidth; onGlidingChanged: if (!gliding) root._targetIdx = -1 }

    Item {
        id: ruler
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 12; visible: root.modelList.length > 1

        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 1; color: Theme.hairline; opacity: 0.7 }
        Repeater {
            model: 41
            Rectangle { required property int index; x: Math.round(index / 40 * (parent.width - 1)); width: 1; height: index % 10 === 0 ? 7 : 3; anchors.bottom: parent.bottom; color: Theme.hairline }
        }
        Rectangle {
            readonly property real frac: root.modelList.length > 1 ? Math.max(0, Math.min(1, root.curIdx / (root.modelList.length - 1))) : 0
            x: Math.round(frac * (parent.width - 6)); width: 6; height: 9; radius: 1; anchors.verticalCenter: parent.verticalCenter; color: Theme.signal
        }
        MouseArea {
            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
            function scrub(px) { const n = root.modelList.length; if (n > 1) root.tileSelected(Math.max(0, Math.min(n - 1, Math.round(px / Math.max(1, width) * (n - 1)))), 0) }
            onPressed: e => scrub(e.x)
            onPositionChanged: e => { if (pressed) scrub(e.x) }
        }
    }
}
