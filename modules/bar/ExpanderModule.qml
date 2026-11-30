pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import qs.services
import qs.components

// ExpanderModule — parametric sliding/shelf expander bar module.
// Supports hover, click, hover+click (hover peeks, click pins), and event auto-peek.
// Slides smoothly left, right, both, or drops/rises into a detached AdaptiveContainer shelf.
// Collapsed child modules are kept inactive so refcounted services (SystemStats, AudioService) stay idle.
Module {
    id: exp

    readonly property var ov: (ShellState.layout.moduleOverrides || {})[exp.moduleKey] || ({})
    readonly property var childModules: Array.isArray(ov.modules) ? ov.modules.filter(k => k && !ShellState.isExpanderKey(k)) : []
    readonly property string trigger: ov.trigger || "hover+click"     // hover | click | hover+click | event
    readonly property string direction: ov.direction || "left"        // left | right | both | shelf
    readonly property int openDelayMs: ov.openDelayMs !== undefined ? Math.max(0, Number(ov.openDelayMs)) : 80
    readonly property int closeDelayMs: ov.closeDelayMs !== undefined ? Math.max(100, Number(ov.closeDelayMs)) : 550
    readonly property string glyphMode: ov.glyph || "chevrons"        // chevrons | plus | dots | count | custom
    readonly property string customLabel: ov.customLabel || "AUX"
    readonly property bool showCount: ov.showCount !== false
    readonly property string panelStyle: ov.panelStyle || "inherit"   // inherit | detached
    readonly property var peekEvents: Array.isArray(ov.peekOnEvents) ? ov.peekOnEvents : []
    readonly property int peekHoldMs: ov.peekHoldMs !== undefined ? Math.max(500, Number(ov.peekHoldMs)) : 2600
    readonly property bool isBottom: exp.bar ? exp.bar.isBottom : (exp.barId === "bottom")

    readonly property var leftChildren: {
        if (direction === "left") return childModules
        if (direction === "both") return childModules.slice(0, Math.ceil(childModules.length / 2))
        return []
    }
    readonly property var rightChildren: {
        if (direction === "right") return childModules
        if (direction === "both") return childModules.slice(Math.ceil(childModules.length / 2))
        return []
    }
    readonly property bool isShelf: direction === "shelf"

    property bool _ready: false
    Timer { interval: 1500; running: true; onTriggered: exp._ready = true }

    property bool shelfHovered: false
    readonly property bool pointerInside: toggleHover.hovered || leftHover.hovered || rightHover.hovered || shelfHovered
    property bool hoverOpen: false
    property bool pinned: false
    property bool eventPeek: false
    readonly property bool previewOn: Ui.previewExpanderKey === exp.moduleKey || Ui.previewExpanderKey === "*"
    readonly property bool isOpen: (childModules.length > 0) && (pinned || hoverOpen || eventPeek || previewOn)

    property real slideFrac: isOpen && !isShelf ? 1.0 : 0.0
    Behavior on slideFrac { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }

    function togglePin() {
        if (Ui.editMode || childModules.length === 0) return
        if (pinned) {
            pinned = false
            hoverOpen = false
            closeTimer.stop()
        } else {
            pinned = true
        }
    }

    onPointerInsideChanged: {
        if (Ui.editMode) return
        if (trigger === "hover" || trigger === "hover+click") {
            if (pointerInside) {
                closeTimer.stop()
                if (!hoverOpen) {
                    if (openDelayMs <= 0) hoverOpen = true
                    else openTimer.restart()
                }
            } else {
                openTimer.stop()
                if (hoverOpen) closeTimer.restart()
            }
        }
    }
    onIsOpenChanged: {
        if (exp.bar && typeof exp.bar.notifyExpander === "function")
            exp.bar.notifyExpander(exp.moduleKey, isOpen)
    }
    Component.onDestruction: {
        if (exp.bar && typeof exp.bar.notifyExpander === "function")
            exp.bar.notifyExpander(exp.moduleKey, false)
    }

    Timer { id: openTimer; interval: Math.max(1, exp.openDelayMs); onTriggered: if (exp.pointerInside) exp.hoverOpen = true }
    Timer { id: closeTimer; interval: exp.closeDelayMs; onTriggered: if (!exp.pointerInside) exp.hoverOpen = false }
    Timer { id: peekTimer; interval: exp.peekHoldMs; onTriggered: exp.eventPeek = false }

    function triggerEventPeek(kind) {
        if (!_ready || childModules.length === 0) return
        if (peekEvents.indexOf(kind) < 0) return
        eventPeek = true
        peekTimer.restart()
    }

    Connections {
        target: NotificationService
        function onUnreadCountChanged() { if (NotificationService.unreadCount > 0) exp.triggerEventPeek("notifications") }
    }
    Connections {
        target: AudioService
        function onVolumeChanged() { exp.triggerEventPeek("volume") }
        function onMutedChanged() { exp.triggerEventPeek("volume") }
    }
    Connections {
        target: Hyprland
        function onFocusedWorkspaceChanged() { exp.triggerEventPeek("workspace") }
    }
    Connections {
        target: Mpris.players
        function onValuesChanged() { exp.triggerEventPeek("music") }
    }

    function glyphText() {
        const open = exp.isOpen
        if (glyphMode === "plus") return open ? "−" : "+"
        if (glyphMode === "dots") return open ? "⋮" : "::"
        if (glyphMode === "count") return open ? "›‹" : ("+" + childModules.length)
        if (glyphMode === "custom") return customLabel
        // chevrons (direction-aware)
        if (isShelf) return open ? (isBottom ? "▾" : "▴") : (isBottom ? "▴" : "▾")
        if (direction === "left") return open ? "›" : "‹"
        if (direction === "right") return open ? "‹" : "›"
        return open ? "›‹" : "‹›"
    }

    implicitWidth: mainRow.implicitWidth
    implicitHeight: 20

    component ChildStrip: Item {
        id: cs
        required property var keys
        required property bool slideFromRight
        readonly property real naturalW: innerRow.implicitWidth + (innerRow.implicitWidth > 0 ? padX * 2 : 0)
        readonly property real padX: exp.panelStyle === "detached" ? 6 : 2
        readonly property bool shown: keys.length > 0 && exp.slideFrac > 0.005

        visible: keys.length > 0 && (exp.slideFrac > 0.005 || width > 0.5)
        clip: true
        implicitWidth: Math.round(naturalW * exp.slideFrac)
        width: implicitWidth
        implicitHeight: 20
        height: 20
        opacity: Math.min(1, exp.slideFrac * 1.35)

        Rectangle {
            visible: exp.panelStyle === "detached" && cs.width > 4
            anchors.fill: parent
            color: Theme.elevated
            border.width: 1
            border.color: exp.pinned ? exp.accentColor : Theme.hairline
        }

        Row {
            id: innerRow
            height: parent.height
            spacing: 12
            x: cs.slideFromRight
                ? cs.padX
                : Math.round(cs.width - implicitWidth - cs.padX)

            Repeater {
                model: cs.keys
                Item {
                    id: cSlot
                    required property string modelData
                    readonly property string src: exp.bar && typeof exp.bar.resolveModuleSource === "function"
                        ? exp.bar.resolveModuleSource(modelData) : ""
                    implicitWidth: cLoader.item ? cLoader.item.implicitWidth : 0
                    implicitHeight: cLoader.item ? cLoader.item.implicitHeight : 20
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                    Loader {
                        id: cLoader
                        active: cs.shown && cSlot.src !== ""
                        source: active ? Qt.resolvedUrl("../" + cSlot.src) : ""
                        anchors.verticalCenter: parent.verticalCenter
                        onLoaded: {
                            if (!item) return
                            item.barId = exp.barId
                            item.moduleKey = exp.barId + ".exp." + cSlot.modelData
                            item.density = Qt.binding(() => exp.density)
                            item.bar = exp.bar
                            item.accentName = Qt.binding(() => exp.accentName)
                            item.textRole = Qt.binding(() => exp.textRole)
                        }
                    }
                }
            }
        }
    }

    Row {
        id: mainRow
        height: parent.height
        spacing: 0

        // Left-expanding pocket
        ChildStrip {
            id: leftStrip
            keys: exp.leftChildren
            slideFromRight: false
            HoverHandler { id: leftHover }
        }

        // Toggle chip
        Item {
            id: toggleChip
            implicitWidth: chipRow.implicitWidth + 8
            width: implicitWidth
            height: 20
            activeFocusOnTab: !Ui.editMode && exp.childModules.length > 0
            Accessible.role: Accessible.Button
            Accessible.name: exp.isOpen ? "Collapse expander" : "Open expander"
            Accessible.description: exp.childModules.length + " modules"
            Accessible.onPressAction: exp.togglePin()
            Keys.onSpacePressed: exp.togglePin()
            Keys.onReturnPressed: exp.togglePin()

            Rectangle {
                anchors.fill: parent
                color: exp.pinned
                    ? Qt.rgba(exp.accentColor.r, exp.accentColor.g, exp.accentColor.b, 0.16)
                    : (toggleHover.hovered || exp.isOpen ? Qt.rgba(Theme.elevated.r, Theme.elevated.g, Theme.elevated.b, 0.7) : "transparent")
                border.width: (toggleChip.activeFocus || exp.pinned || toggleHover.hovered) ? 1 : 0
                border.color: toggleChip.activeFocus ? Theme.text : exp.pinned ? exp.accentColor : Theme.hairline
            }

            Row {
                id: chipRow
                anchors.centerIn: parent
                spacing: 4
                Rectangle {
                    visible: exp.pinned
                    width: 4; height: 4; radius: 2
                    color: exp.accentColor
                    anchors.verticalCenter: parent.verticalCenter
                }
                BarLabel {
                    text: exp.glyphText()
                    baseColor: exp.isOpen ? exp.accentColor : Theme.text
                    strong: exp.isOpen
                    anchors.verticalCenter: parent.verticalCenter
                }
                BarLabel {
                    visible: exp.showCount && !exp.isOpen && exp.glyphMode !== "count" && exp.childModules.length > 0
                    text: "+" + exp.childModules.length
                    baseColor: Theme.muted
                    ignoreTextOverride: true
                    font.pixelSize: Theme.sizeXs
                    anchors.verticalCenter: parent.verticalCenter
                }
                BarLabel {
                    visible: exp.childModules.length === 0
                    text: "0"
                    baseColor: Theme.muted
                    font.pixelSize: Theme.sizeXs
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            HoverHandler { id: toggleHover }
            MouseArea {
                anchors.fill: parent
                enabled: !Ui.editMode
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.MiddleButton || exp.trigger !== "event") exp.togglePin()
                }
            }
        }

        // Right-expanding pocket
        ChildStrip {
            id: rightStrip
            keys: exp.rightChildren
            slideFromRight: true
            HoverHandler { id: rightHover }
        }
    }

    // Detached Shelf Popup (for direction === "shelf")
    PopupWindow {
        id: shelfWin
        visible: exp.isShelf && exp.isOpen
        anchor.item: toggleChip
        anchor.edges: exp.isBottom ? Edges.Top : Edges.Bottom
        anchor.gravity: exp.isBottom ? Edges.Top : Edges.Bottom
        anchor.margins.top: exp.isBottom ? 0 : 6
        anchor.margins.bottom: exp.isBottom ? 6 : 0
        implicitWidth: Math.max(64, shelfRow.implicitWidth + 20)
        implicitHeight: Math.max(30, shelfRow.implicitHeight + 12)
        color: "transparent"

        AdaptiveContainer {
            anchors.fill: parent
            chassisProfile: "panel"
            barId: exp.barId
            moduleKey: exp.panelStyle === "detached" ? exp.moduleKey : ""
            edge: exp.isBottom ? "bottom" : "top"
            panelOpacity: 0.96

            HoverHandler { onHoveredChanged: exp.shelfHovered = hovered }

            Row {
                id: shelfRow
                anchors.centerIn: parent
                spacing: 12
                Repeater {
                    model: exp.isShelf ? exp.childModules : []
                    Item {
                        id: sSlot
                        required property string modelData
                        readonly property string src: exp.bar && typeof exp.bar.resolveModuleSource === "function"
                            ? exp.bar.resolveModuleSource(modelData) : ""
                        implicitWidth: sLoader.item ? sLoader.item.implicitWidth : 0
                        implicitHeight: sLoader.item ? sLoader.item.implicitHeight : 20
                        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                        Loader {
                            id: sLoader
                            active: shelfWin.visible && sSlot.src !== ""
                            source: active ? Qt.resolvedUrl("../" + sSlot.src) : ""
                            anchors.verticalCenter: parent.verticalCenter
                            onLoaded: {
                                if (!item) return
                                item.barId = exp.barId
                                item.moduleKey = exp.barId + ".exp." + sSlot.modelData
                                item.density = Qt.binding(() => exp.density)
                                item.bar = exp.bar
                                item.accentName = Qt.binding(() => exp.accentName)
                                item.textRole = Qt.binding(() => exp.textRole)
                            }
                        }
                    }
                }
            }
        }
    }
}
