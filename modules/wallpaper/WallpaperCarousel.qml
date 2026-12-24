pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.services
import "WallpaperCarouselMotion.js" as Motion

Item {
    id: root
    required property var items
    required property int currentIndex
    readonly property int count: items.length
    readonly property bool moving: travel.running || drag.active || settle.running
    property real position: 0
    property int destination: 0
    property real lastTime: 0
    property real velocity: 0
    property real dragStart: 0
    property real lastDragPosition: 0
    property real wheelRemainder: 0
    property real entrance: 0
    signal selected(int index)
    signal applied(int index)
    signal shortcutRequested(int key, int modifiers)

    readonly property real cardWidth: Math.max(112, Math.min(250, width * 0.24, height * 0.38))
    readonly property real ringY: height * 0.40
    readonly property real orbitCenterY: root.ringY + hand.height * 0.262
    readonly property real radiusX: Math.min(width * 0.39, 460, Math.max(0, width / 2 - cardWidth / 2 - 8))
    readonly property real radiusY: Math.min(height * 0.35, 300,
        Math.max(0, height - orbitCenterY - cardWidth * 0.28125 - 28))
    readonly property int cardLimit: width < 470 ? 5 : width < 760 ? 7 : 9
    readonly property var cards: Motion.visibleCards(Math.round(position), count, cardLimit)
    focus: true

    Keys.onPressed: event => {
        const stepSize = (event.modifiers & Qt.ShiftModifier) ? 10 : 1
        if (event.key === Qt.Key_L || event.key === Qt.Key_Right) root.step(stepSize)
        else if (event.key === Qt.Key_H || event.key === Qt.Key_Left) root.step(-stepSize)
        else if ((event.key === Qt.Key_Home || event.key === Qt.Key_End) && root.count > 0) {
            const from = Motion.wrap(Math.round(root.position), root.count)
            const desired = event.key === Qt.Key_Home ? 0 : root.count - 1
            let delta = Motion.wrap(desired - from, root.count)
            if (delta > root.count / 2) delta -= root.count
            root.aim(Math.round(root.position) + delta)
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.finish()
            if (root.currentIndex >= 0) root.applied(root.currentIndex)
        } else if ([Qt.Key_Escape, Qt.Key_1, Qt.Key_2, Qt.Key_3, Qt.Key_4, Qt.Key_5, Qt.Key_E, Qt.Key_R].includes(event.key)) {
            root.shortcutRequested(event.key, event.modifiers)
        } else return
        event.accepted = true
    }

    function sync() {
        travel.stop()
        settle.stop()
        wheelRemainder = 0
        position = Math.max(0, currentIndex)
        destination = position
    }

    function commit() {
        const index = Motion.wrap(destination, count)
        position = index < 0 ? 0 : destination
        if (index >= 0 && index !== currentIndex) selected(index)
    }

    function finish() {
        if (settle.running || drag.active) destination = Math.round(position)
        travel.stop()
        settle.stop()
        commit()
    }

    function aim(target) {
        if (count < 2) return
        travel.stop()
        settle.stop()
        destination = target
        if (Theme.reducedMotion || Math.abs(target - position) < 0.001) {
            commit()
            return
        }
        travel.to = destination
        travel.duration = Theme.animMs(Math.min(325, 182 + 28 * Math.abs(target - position)))
        travel.start()
    }

    function step(delta) {
        if (count < 2) return
        const base = travel.running ? destination : Math.round(position)
        aim(base + delta)
    }

    function activate(index, offset) {
        if (index === currentIndex && !moving) applied(index)
        else aim(offset)
    }

    function track(next) {
        const now = Date.now()
        if (lastTime > 0 && now > lastTime) {
            const sample = (next - position) * 1000 / Math.max(8, now - lastTime)
            velocity = 0.45 * velocity + 0.55 * sample
        }
        lastTime = now
        position = next
    }

    function settleGesture() {
        const recent = Date.now() - lastTime < 95 ? velocity : 0
        aim(Motion.projectedTarget(position, recent))
        velocity = 0
        lastTime = 0
    }

    onCurrentIndexChanged: if (currentIndex !== Motion.wrap(position, count) || moving) sync()
    onItemsChanged: sync()
    Component.onCompleted: {
        sync()
        if (!Theme.reducedMotion) rise.start()
        else entrance = 1
    }
    NumberAnimation { id: rise; target: root; property: "entrance"; from: 0; to: 1; duration: Theme.animMs(330); easing.type: Easing.OutCubic }
    NumberAnimation {
        id: travel
        target: root
        property: "position"
        easing.type: Easing.OutCubic
        onFinished: root.commit()
    }
    Timer { id: settle; interval: 85; onTriggered: root.settleGesture() }

    Connections {
        target: Theme
        function onReducedMotionChanged() {
            if (!Theme.reducedMotion) return
            rise.stop()
            root.entrance = 1
            if (root.moving) root.finish()
        }
    }

    Shape {
        id: orbit
        anchors.fill: parent
        opacity: root.entrance
        visible: root.count > 1
        z: -5
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"
            strokeColor: Theme.hairline
            strokeWidth: 1
            startX: root.width / 2 - root.radiusX
            startY: root.orbitCenterY
            PathArc {
                x: root.width / 2 + root.radiusX; y: root.orbitCenterY
                radiusX: root.radiusX; radiusY: root.radiusY
                direction: PathArc.Clockwise
            }
            PathArc {
                x: root.width / 2 - root.radiusX; y: root.orbitCenterY
                radiusX: root.radiusX; radiusY: root.radiusY
                direction: PathArc.Clockwise
            }
        }
    }

    WallpaperHand {
        id: hand
        width: Math.min(root.width * 0.72, root.height * 0.92, 620)
        height: width * 640 / 760
        x: root.width / 2 - width * 0.514
        y: root.ringY - height * 0.238 + (1 - root.entrance) * height * 0.52
        // texture-only source: the MultiEffect below is the one rendered copy
        visible: false
        opacity: root.entrance * 0.96
        z: 3
    }

    MultiEffect {
        source: hand
        x: hand.x; y: hand.y
        width: hand.width; height: hand.height
        visible: root.count > 0 && hand.status === Image.Ready
        opacity: hand.opacity
        z: 4
        colorizationColor: Theme.prismPrimary
        colorization: 0.46
        saturation: -0.28
        shadowEnabled: true
        shadowColor: Theme.isLight ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.82) : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.82)   // a shadow, not a glow, on light
        shadowOpacity: 0.28
        shadowBlur: 0.55
        shadowVerticalOffset: 6
        shadowScale: 1.04
    }

    Repeater {
        model: Math.min(root.count, root.cardLimit)
        WallpaperCarouselCard {
            required property int index
            readonly property var slot: root.cards[index]
            readonly property real offset: slot ? slot.offset - root.position : 0
            readonly property real angle: Math.PI * 0.83 + offset * 2 * Math.PI / Math.max(1, root.cards.length)
            readonly property real depth: -Math.cos(angle)
            readonly property real edge: Motion.edgeFade(offset, root.cards.length)
            entry: slot ? root.items[slot.index] : null
            selected: Boolean(slot) && Math.abs(offset) < 0.5
            applied: Boolean(slot) && (root.items[slot.index] && typeof root.items[slot.index] === "object"
                ? (Boolean(root.items[slot.index].localPath) && root.items[slot.index].localPath === WallpaperService.current)
                : root.items[slot.index] === WallpaperService.current)
            width: root.cardWidth
            height: width * 0.5625
            x: root.width / 2 - width / 2
            y: root.orbitCenterY - height / 2
            orbitX: Math.sin(angle) * root.radiusX
            orbitY: -Math.cos(angle) * root.radiusY
            z: selected ? 8 : depth > 0.25 ? 5 + depth : depth
            scale: 0.48 + 0.52 * ((depth + 1) / 2)
            opacity: root.entrance * edge * (0.54 + 0.46 * ((depth + 1) / 2))
            enabled: Boolean(slot) && opacity > 0.1
            yaw: Theme.reducedMotion ? 0 : -Math.sin(angle) * 24
            onActivated: if (slot) root.activate(slot.index, slot.offset)
        }
    }

    Text {
        anchors.centerIn: parent
        visible: root.count === 0
        text: WallpaperService.scanning ? qsTr("Loading wallpapers…") : qsTr("No wallpapers in this view")
        color: Theme.text
        font.family: Theme.font
        font.pixelSize: Theme.sizeMd
    }

    Text {
        visible: root.count > 0
        text: qsTr("Scroll or drag to browse, Enter to apply, Esc to close")
        color: Theme.textSecondary
        font.family: Theme.font
        font.pixelSize: Theme.sizeRead
        z: 5
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: 2
        }
    }

    WheelHandler {
        orientation: Qt.Vertical | Qt.Horizontal
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const angle = event.angleDelta.y || event.angleDelta.x
            const pixels = event.pixelDelta.x || event.pixelDelta.y
            if (root.count < 2) return
            if (Theme.reducedMotion || Math.abs(angle) >= 120 || !pixels) {
                root.wheelRemainder += angle || pixels * 3
                if (Math.abs(root.wheelRemainder) >= 120) {
                    const steps = Math.trunc(root.wheelRemainder / 120)
                    root.wheelRemainder -= steps * 120
                    root.step(-steps)
                }
                return
            }
            travel.stop()
            root.track(root.position - pixels / 112)
            settle.restart()
        }
    }

    DragHandler {
        id: drag
        enabled: root.count > 1
        target: null
        yAxis.enabled: false
        onActiveChanged: {
            if (active) {
                travel.stop()
                settle.stop()
                root.dragStart = root.position
                root.lastDragPosition = 0
                root.lastTime = 0
                root.velocity = 0
            } else if (Theme.reducedMotion) {
                root.step(Math.sign(-root.lastDragPosition))
            } else {
                root.settleGesture()
            }
        }
        onActiveTranslationChanged: if (active) {
            root.lastDragPosition = activeTranslation.x
            if (!Theme.reducedMotion) root.track(root.dragStart - activeTranslation.x / 132)
        }
    }
}
