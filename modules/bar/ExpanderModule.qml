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
    readonly property bool pointerInside: toggleHover.hovered || leftHover.hovered || rightHover.hovered || shelfHovered || leftStrip.overflowOpen || rightStrip.overflowOpen
    property bool hoverOpen: false
    property bool pinned: false
    property bool eventPeek: false
    readonly property bool previewOn: Ui.previewExpanderKey === exp.moduleKey || Ui.previewExpanderKey === "*"
    readonly property bool isOpen: (childModules.length > 0) && (pinned || hoverOpen || eventPeek || previewOn || leftStrip.overflowOpen || rightStrip.overflowOpen)

    // Layout is applied once (width snaps); only the content reveals. This keeps a 220 ms width animation
    // out of the bar's Row/layout pass. Reduced motion collapses the reveal to the settled state.
    property real reveal: 0
    property bool closing: false
    readonly property bool expanded: isOpen || closing
    Behavior on reveal { NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }

    // Width budget for the inline pockets: leaves room for neighbouring chassis and falls back to a clipped
    // row with an overflow marker instead of painting under the right/left section.
    readonly property real budget: {
        const override = Number((ov.maxWidth !== undefined ? ov.maxWidth : 0)) || 0
        if (override > 0) return Math.max(120, override)
        const w = exp.bar && Number(exp.bar.width) > 0 ? Number(exp.bar.width) : 1920
        const frac = isShelf ? 0.9 : direction === "both" ? 0.34 : 0.44
        return Math.max(140, Math.min(520, w * frac))
    }

    function togglePin() {
        if (Ui.editMode || childModules.length === 0) return
        if (pinned) {
            pinned = false
            closeTimer.stop()
            // unpinning while hovered must not leave a hover-triggered expander closed until re-entry
            if ((trigger === "hover" || trigger === "hover+click") && pointerInside) {
                if (openDelayMs <= 0) hoverOpen = true
                else openTimer.restart()
            } else if (trigger === "click" || trigger === "event") {
                hoverOpen = false
            }
        } else {
            pinned = true
        }
    }

    function closeFromKeyboard() {
        shelfFocus.end()
        pinned = false
        hoverOpen = false
        eventPeek = false
        openTimer.stop()
        closeTimer.stop()
        peekTimer.stop()
        toggleChip.forceActiveFocus(Qt.ShortcutFocusReason)
    }

    function activateFromKeyboard() {
        if (isShelf && !isOpen) shelfFocus.begin()
        togglePin()
    }
    ExpanderShelfFocus { id: shelfFocus; bar: exp.bar; opener: toggleChip; onDismissed: exp.closeFromKeyboard() }

    Keys.onShortcutOverride: event => {
        if (event.key === Qt.Key_Escape && exp.isOpen) event.accepted = true
    }
    Keys.onEscapePressed: event => {
        event.accepted = exp.isOpen
        if (event.accepted) exp.closeFromKeyboard()
    }

    onPointerInsideChanged: {
        if (Ui.editMode) { hoverOpen = false; eventPeek = false; openTimer.stop(); closeTimer.stop(); return }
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
        if (isOpen) { closing = false; reveal = 1 }
        else { closing = true; reveal = 0; closeLayout.restart() }
        if (exp.bar && typeof exp.bar.notifyExpander === "function")
            exp.bar.notifyExpander(exp.moduleKey, isOpen)
    }
    Timer { id: closeLayout; interval: Theme.animMs(160); onTriggered: exp.closing = false }
    Component.onCompleted: if (isOpen) { closing = false; reveal = 1 }
    Connections {
        target: Ui
        function onEditModeChanged() {
            if (!Ui.editMode) return
            exp.pinned = false; exp.hoverOpen = false; exp.eventPeek = false
            exp.openTimer.stop(); exp.closeTimer.stop()
        }
    }
    Component.onDestruction: {
        if (exp.bar && typeof exp.bar.notifyExpander === "function")
            exp.bar.notifyExpander(exp.moduleKey, false)
    }

    Timer { id: openTimer; interval: Math.max(1, exp.openDelayMs); onTriggered: if (exp.pointerInside) exp.hoverOpen = true }
    Timer { id: closeTimer; interval: exp.closeDelayMs; onTriggered: if (!exp.pointerInside) exp.hoverOpen = false }
    Timer { id: peekTimer; interval: exp.peekHoldMs; onTriggered: exp.eventPeek = false }

    function triggerEventPeek(kind) {
        if (Ui.editMode || !_ready || childModules.length === 0) return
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


    Row {
        id: mainRow
        height: parent.height
        spacing: 0

        // Left-expanding pocket
        ExpanderStrip {
            id: leftStrip
            host: exp
            keys: exp.leftChildren
            slideFromRight: false
            maxW: exp.budget * (exp.direction === "both" ? 0.5 : 1)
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
            Keys.onSpacePressed: exp.activateFromKeyboard()
            Keys.onReturnPressed: exp.activateFromKeyboard()
            Keys.onEnterPressed: exp.activateFromKeyboard()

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
                onClicked: mouse => exp.togglePin()
            }
        }

        // Right-expanding pocket
        ExpanderStrip {
            id: rightStrip
            host: exp
            keys: exp.rightChildren
            slideFromRight: true
            maxW: exp.budget * (exp.direction === "both" ? 0.5 : 1)
            HoverHandler { id: rightHover }
        }
    }

    // Detached Shelf Popup (for direction === "shelf")
    PopupWindow {
        id: shelfWin
        visible: exp.isShelf && exp.isOpen && !shelfFocus.waiting
        grabFocus: shelfFocus.keyboard
        onVisibleChanged: if (!visible && shelfFocus.keyboard && !shelfFocus.waiting) exp.closeFromKeyboard()
        anchor.item: toggleChip
        anchor.edges: exp.isBottom ? Edges.Top : Edges.Bottom
        anchor.gravity: exp.isBottom ? Edges.Top : Edges.Bottom
        anchor.margins.top: exp.isBottom ? 0 : 6
        anchor.margins.bottom: exp.isBottom ? 6 : 0
        implicitWidth: Math.max(64, shelfRow.implicitWidth + 20)
        implicitHeight: Math.max(30, shelfRow.implicitHeight + 12)
        color: "transparent"

        AdaptiveContainer {
            focus: true
            Keys.onEscapePressed: exp.closeFromKeyboard()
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
