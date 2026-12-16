pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components
import qs.modules.bento

// DashboardSlot — draggable card wrapper with per-slot Loader, staggered entrance, fieldset legend, and delete chip.
Item {
    id: wrapper

    property string key: ""
    property var slot: ({ x: 0, y: 0, w: 0, h: 0 })
    property bool editing: false
    property bool active: false
    property bool retainCard: false
    property bool _loadedOnce: false
    readonly property bool placed: slot.w > 0 && slot.h > 0
    property int delay: 0
    property url cardUrl: ""
    property var panelBridge: null
    property string legend: ""
    property bool showLegend: false
    property real cardRadius: 12
    property int cardBorder: 1
    property real surfaceAlpha: 0.92
    property string subtitle: ""
    property bool extensionCard: false

    signal dragStarted(string key)
    signal dragMoved(string key, real bx, real by)
    signal dragDropped(string key, real bx, real by)
    signal deleteClicked(string key)
    signal dragCancelled()
    signal moveRequested(string key, int dx, int dy)
    signal editFocused(string key)

    readonly property bool dragging: grip.drag.active
    readonly property bool hovered: cardHover.hovered

    visible: placed
    readonly property var localBridge: QtObject {
        property bool visible: wrapper.active && wrapper.placed && wrapper.visible
        property string view: wrapper.panelBridge ? wrapper.panelBridge.view : "home"
        property bool cockpit: wrapper.panelBridge ? wrapper.panelBridge.cockpit : false
        property bool twoCol: wrapper.panelBridge ? wrapper.panelBridge.twoCol : true
        property bool editLayout: wrapper.editing
        property var bar: wrapper.panelBridge ? wrapper.panelBridge.bar : ({})
        property var boxItem: null
        function requestClose() { if (wrapper.panelBridge) wrapper.panelBridge.requestClose() }
        function registerTextFocus(on) { if (wrapper.panelBridge) wrapper.panelBridge.registerTextFocus(on) }
        function openSubView(v) { if (wrapper.panelBridge) wrapper.panelBridge.openSubView(v) }
        function openAgenda(d) { if (wrapper.panelBridge) wrapper.panelBridge.openAgenda(d) }
        function changed() { if (wrapper.panelBridge) wrapper.panelBridge.changed() }
    }
    x: slot.x
    y: slot.y
    width: slot.w
    height: slot.h
    z: dragging ? 12 : 0
    scale: dragging && !Theme.reducedMotion ? 1.03 : 1.0
    Behavior on scale { NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
    Behavior on x { enabled: !dragging && !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(240); easing.type: Easing.OutCubic } }
    Behavior on y { enabled: !dragging && !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(240); easing.type: Easing.OutCubic } }

    function rebind() {
        x = Qt.binding(() => slot.x)
        y = Qt.binding(() => slot.y)
    }

    Item {
        id: entrance
        anchors.fill: parent
        opacity: Theme.reducedMotion ? 1 : 0
        transform: Translate { id: enterTr; y: Theme.reducedMotion ? 0 : 18 }

        function play() {
            if (Theme.reducedMotion) { enterAnim.stop(); opacity = 1; enterTr.y = 0; return }
            opacity = 0; enterTr.y = 18; enterAnim.restart()
        }
        onVisibleChanged: if (wrapper.active && wrapper.visible) play()
        Component.onCompleted: if (wrapper.active && wrapper.visible) play()
        Connections {
            target: wrapper
            function onActiveChanged() {
                if (wrapper.active && wrapper.visible) entrance.play()
                else { enterAnim.stop(); entrance.opacity = 0; enterTr.y = 0 }
            }
        }
        Connections {
            target: Theme
            function onReducedMotionChanged() { if (Theme.reducedMotion && wrapper.active) { enterAnim.stop(); entrance.opacity = 1; enterTr.y = 0 } }
        }
        SequentialAnimation {
            id: enterAnim
            PauseAnimation { duration: Theme.animMs(wrapper.delay) }
            ParallelAnimation {
                NumberAnimation { target: entrance; property: "opacity"; to: 1; duration: Theme.animMs(260); easing.type: Easing.OutCubic }
                NumberAnimation { target: enterTr; property: "y"; to: 0; duration: Theme.animMs(320); easing.type: Easing.OutCubic }
            }
        }

        Rectangle {
            id: cardBg
            anchors.fill: parent
            radius: wrapper.cardRadius
            color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, wrapper.surfaceAlpha)
            border.width: wrapper.editing ? Math.max(1, wrapper.cardBorder) : wrapper.cardBorder
            border.color: wrapper.dragging ? Theme.signal
                        : wrapper.editing ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.5)
                        : wrapper.hovered ? Theme.textSecondary : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
            Behavior on border.color { ColorAnimation { duration: Theme.animMs(140) } }
            HoverHandler { id: cardHover }
            Rectangle {
                x: Math.max(6, cardBg.radius); y: 1; width: Math.max(0, cardBg.width - x * 2); height: 1
                color: Theme.glassSheenTop
            }

            Flickable {
                id: cardFlick
                anchors.fill: parent
                anchors.margins: 10
                contentHeight: cardLoader.item ? Math.max(0, cardLoader.item.implicitHeight || 0) : fallbackCol.implicitHeight
                interactive: !wrapper.editing && contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                Loader {
                    id: cardLoader
                    width: cardFlick.width
                    active: wrapper.placed && (wrapper.active || (wrapper.retainCard && wrapper._loadedOnce)) && String(wrapper.cardUrl).length > 0 && wrapper.panelBridge !== null
                    visible: wrapper.active
                    onLoaded: wrapper._loadedOnce = true
                    function syncCard() {
                        if (!active || !wrapper.panelBridge) return
                        if (source !== wrapper.cardUrl || status === Loader.Error || !source.toString()) setSource(wrapper.cardUrl, { panel: wrapper.localBridge })
                    }
                    onActiveChanged: syncCard()
                    Component.onCompleted: syncCard()
                }
                Connections { target: wrapper; function onCardUrlChanged() { wrapper._loadedOnce = false; cardLoader.syncCard() }
                    function onPanelBridgeChanged() { cardLoader.syncCard() } }
                Column {
                    id: fallbackCol
                    visible: !cardLoader.active || cardLoader.status === Loader.Error
                    width: cardFlick.width
                    spacing: 4
                    BentoLabel { text: wrapper.legend.toUpperCase(); textFormat: Text.PlainText; font.pixelSize: Theme.sizeMd; color: Theme.text }
                    BentoLabel { text: cardLoader.status === Loader.Error ? qsTr("Card could not be loaded") : wrapper.subtitle; textFormat: Text.PlainText; font.pixelSize: Theme.sizeSm; color: Theme.textSecondary; wrapMode: Text.Wrap; width: parent.width }
                }
            }
        }
    }

    // Optional fieldset legend straddling the top border
    Rectangle {
        visible: wrapper.showLegend && wrapper.legend !== "" && wrapper.visible
        x: 12; y: -Math.round(height / 2)
        width: legLbl.implicitWidth + 8
        height: legLbl.implicitHeight + 2
        color: Theme.base
        z: 6
        BentoLabel {
            id: legLbl
            anchors.centerIn: parent
            text: wrapper.legend.toLowerCase()
            font.pixelSize: Theme.sizeSm
            color: wrapper.hovered ? Theme.signal : Theme.muted
        }
    }

    MouseArea {
        id: grip
        property bool moved: false
        anchors { top: parent.top; left: parent.left; right: delBtn.left; margins: 8 }
        height: 30
        enabled: wrapper.editing
        visible: enabled
        hoverEnabled: wrapper.editing
        preventStealing: true
        activeFocusOnTab: enabled
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Move %1; arrow keys reorder").arg(wrapper.legend)
        onActiveFocusChanged: if (activeFocus) wrapper.editFocused(wrapper.key)
        Keys.onLeftPressed: e => { wrapper.moveRequested(wrapper.key, -1, 0); e.accepted = true }
        Keys.onRightPressed: e => { wrapper.moveRequested(wrapper.key, 1, 0); e.accepted = true }
        Keys.onUpPressed: e => { wrapper.moveRequested(wrapper.key, 0, -1); e.accepted = true }
        Keys.onDownPressed: e => { wrapper.moveRequested(wrapper.key, 0, 1); e.accepted = true }
        Rectangle {
            anchors.fill: parent; radius: 5; color: Theme.elevated; border.width: 1; border.color: grip.activeFocus ? Theme.signal : Theme.hairline
            BentoLabel { anchors.centerIn: parent; text: "⠿ " + wrapper.legend; color: Theme.text; font.pixelSize: Theme.sizeRead }
        }
        acceptedButtons: Qt.LeftButton
        cursorShape: wrapper.editing ? Qt.SizeAllCursor : Qt.ArrowCursor
        drag.target: wrapper
        onEnabledChanged: if (!enabled) Qt.callLater(wrapper.rebind)
        onPressed: { moved = false; grip.forceActiveFocus(Qt.MouseFocusReason) }
        onPositionChanged: mouse => {
            if (!drag.active || !wrapper.parent) return
            if (!moved) { moved = true; wrapper.dragStarted(wrapper.key) }
            const p = grip.mapToItem(wrapper.parent, mouse.x, mouse.y)
            wrapper.dragMoved(wrapper.key, p.x, p.y)
        }
        onReleased: mouse => {
            if (moved && wrapper.parent) {
                const p = grip.mapToItem(wrapper.parent, mouse.x, mouse.y)
                wrapper.dragDropped(wrapper.key, p.x, p.y)
            }
            else wrapper.dragCancelled()
            moved = false
            Qt.callLater(wrapper.rebind)
        }
        onCanceled: { wrapper.dragCancelled(); Qt.callLater(wrapper.rebind) }
    }

    Rectangle {
        id: delBtn
        visible: wrapper.editing && wrapper.visible
        anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 8
        width: 32; height: 32; radius: 16
        z: 10
        color: delHit.containsMouse ? Theme.warning : Theme.elevated
        border.width: 1; border.color: Theme.hairline
        scale: delHit.pressed && !Theme.reducedMotion ? 0.9 : 1
        BentoLabel {
            anchors.centerIn: parent
            text: "✕"
            font.pixelSize: Theme.sizeMd
            color: delHit.containsMouse ? Theme.base : Theme.textSecondary
        }
        PanelAction {
            id: delHit
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            label: qsTr("Remove %1 from board").arg(wrapper.legend)
            onActivated: wrapper.deleteClicked(wrapper.key)
        }
    }
}
