pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "ModuleCatalog.js" as Catalog
import "../../components/PlainWords.js" as Plain

Item {
    id: slot
    readonly property bool isModuleSlot: true
    required property var barWin
    required property string key
    required property string section
    property bool insideSplitIsland: false
    property bool inSingleBar: false
    property bool forceVertical: false
    property bool dividerBefore: false          // grouped section: hairline at this slot's leading edge
    property bool overflowHidden: false        // moved behind the section's +N badge (SideFit); still measured
    property real notchMaxH: 0                 // >0 inside a notch bay: max vertical height budget (px)
    readonly property string moduleKey: Catalog.keyOf(slot.barWin.barId, slot.section, slot.key)
    readonly property var ov: (ShellState.layout.moduleOverrides || {})[slot.moduleKey] || {}
    readonly property bool isSplit: slot.ov.split === true || Boolean(slot.ov.attach && slot.ov.attach !== "inherit")
    readonly property string modAttach: (slot.ov.attach && slot.ov.attach !== "inherit") ? slot.ov.attach : "floating"
    readonly property bool modDockedEdge: slot.inSingleBar && slot.isSplit && (slot.modAttach === "flush" || slot.modAttach === "notch")
    readonly property bool modNotch: slot.inSingleBar && slot.isSplit && slot.modAttach === "notch"
    readonly property bool hasShapeOv: Boolean(slot.ov.shapeOverride && slot.ov.shapeOverride !== "inherit")
    readonly property bool boxed: slot.barWin.shape !== "frameless" && !slot.insideSplitIsland && (slot.isSplit || (slot.hasShapeOv && !slot.shapesItself) || ["fill", "border", "borderSize", "borderColor", "opacity"].some(k => slot.ov[k] !== undefined))
    // a module's own shape or corners land on its plate (BarWell); only a fill or border of its own needs a second surface.
    // These draw several small pieces instead of one plate, so a shape for the whole still means a box around them.
    readonly property bool shapesItself: ["herdr", "overview"].indexOf(slot.key) < 0 && !ShellState.isExpanderKey(slot.key)
    readonly property bool inlay: slot.boxed && (!slot.isSplit || slot.vertical || slot.barWin.isCorner === true)          // a box inside an island: plate-sized and quiet unless told otherwise
    readonly property bool ownLine: ["border", "borderSize", "borderColor"].some(k => slot.ov[k] !== undefined)
    readonly property string dens: slot.cell ? "icon" : slot.ov.density || slot.barWin.density
    property var cell: null                 // a corner piece's small button, and the large face in it (Module.cell, Module.face)
    property string face: ""
    property bool rowFirst: true
    property bool rowLast: true
    property real leadGap: 0                // a group of joined buttons starts here
    readonly property bool pillBox: slot.boxed && (slot.ov.shapeOverride === "pill" || Number(ShellState.resolve(slot.barWin.barId, slot.moduleKey, "cornerRadius")) >= 99)
    readonly property real pad: slot.boxed && !slot.vertical ? (slot.ov.padX !== undefined && !slot.insideSplitIsland ? Number(slot.ov.padX)
        : slot.ov.shapeOverride === "parallelogram" ? 12 : slot.pillBox ? Math.max(8, Math.ceil(slot.height / 2)) : 8) : 0
    readonly property bool vertical: slot.forceVertical || Boolean(slot.barWin && slot.barWin.vertical)
    readonly property real handleW: Ui.editMode && slot.section.indexOf("notch") !== 0 ? (slot.vertical ? 0 : 12) : 0
    readonly property real handleH: Ui.editMode && slot.vertical && slot.section.indexOf("notch") !== 0 ? 10 : 0
    // failed or unknown key; kept off failTag.visible, which reads false while the slot itself is hidden (0-width loop)
    readonly property bool failed: loader.status === Loader.Error || loader.modSrc === ""
    // a module with nothing to show (no battery, no drives, silence) takes no room and draws no box
    readonly property bool folded: loader.status === Loader.Ready && loader.item !== null && loader.item.implicitWidth < 0.5
    // while editing it stands in with its name, so it can still be seen, moved and removed
    readonly property bool ghost: folded && Ui.editMode
    readonly property bool isSelected: Ui.selected !== null && Ui.selected.moduleKey === slot.moduleKey
    // the open inspector changes this module too (its CHANGE row says WHOLE BAR or EVERY BAR)
    readonly property bool isAimed: slot.isSelected || (Ui.selected !== null && Ui.selectedReach !== "one"
        && (Ui.selectedReach === "every" || Ui.selected.barId === (slot.barWin.isCorner === true ? "corner" : slot.barWin.barId)))
    readonly property bool contextHidden: ContextProfile.barQuiet && !Ui.editMode && ["cpu", "mem", "net", "stats", "visualizer", "tray", "updates", "weather"].includes(slot.key)
    opacity: (slot.barWin.dragKey === slot.key || (Ui.drag && Ui.drag.key === slot.key)) ? 0.35 : 1
    // a module that folds to zero width (idle visualiser) leaves the Row/Column entirely, so no orphan spacing remains
    visible: !slot.overflowHidden && !slot.contextHidden && (slot.measuredW > 0.5 || Ui.editMode)
    implicitWidth: slot.folded && !slot.ghost ? 0 : (slot.ghost ? ghostTag.implicitWidth : loader.status === Loader.Ready && loader.item ? loader.item.implicitWidth : (slot.failed ? failTag.implicitWidth : 0)) + slot.pad * 2 + slot.handleW + slot.leadGap
    // Stored width breaks the BarSection._all <-> sideFit <-> overflowHidden <-> visible binding loop:
    // hiding a slot drops child implicitWidth to 0, while measuredW stays frozen at the last unhidden width.
    property real measuredW: 0
    function _syncMeasuredW() { if (!slot.overflowHidden && slot.measuredW !== slot.implicitWidth) slot.measuredW = slot.implicitWidth }
    onImplicitWidthChanged: if (!slot.overflowHidden) Qt.callLater(slot._syncMeasuredW)
    onOverflowHiddenChanged: if (!slot.overflowHidden) Qt.callLater(slot._syncMeasuredW)
    Component.onCompleted: slot.measuredW = slot.implicitWidth
    implicitHeight: slot.modNotch ? (slot.barWin.barH + slot.barWin.rawInset) : Math.max(slot.notchMaxH > 0 ? Math.min(20, slot.notchMaxH) : 20, (loader.status === Loader.Ready && loader.item ? loader.item.implicitHeight : (slot.failed ? failTag.implicitHeight : 0)) + (slot.boxed && !slot.inlay ? 6 : 0) + slot.handleH)
        AdaptiveContainer {
            chassisProfile: slot.pillBox ? "inherit" : "island"; onBar: true
            refractScreen: slot.barWin.screen || null
            prismWindowOrigin: slot.barWin.windowOrigin || Qt.point(0, 0)
            visible: slot.boxed
            edge: slot.barWin.edge
            x: 0
            y: slot.modDockedEdge
                ? (slot.barWin.isBottom ? 0 : -((slot.barWin.barH - slot.height) / 2 + (slot.barWin.attach === "flush" ? 0 : slot.barWin.inset)))
                : 0
            width: slot.width
            height: slot.modNotch ? (slot.barWin.barH + slot.barWin.rawInset) : (slot.modDockedEdge ? slot.barWin.barH : slot.height)
            barId: slot.barWin.barId
            moduleKey: slot.moduleKey
            corners: slot.modDockedEdge ? slot.barWin.flatEdgeCorners : null
            fillMode: slot.inlay && slot.ov.fill === undefined ? "solid" : inh("fill", "solid")
            // the bar's own base colour would vanish inside the bar: a solid module stands one step above it
            fillColor: !slot.inlay || fillMode === "glass" || fillMode === "tinted" || fillMode === "none" ? surfaceColor
                : slot.ov.fill === undefined ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.065) : Theme.elevated
            gradTop: slot.inlay ? Qt.lighter(Theme.elevated, 1.25) : Theme.surface
            gradEnd: slot.inlay ? Theme.surface : Theme.base
            borderMode: slot.inlay && !slot.ownLine ? "none" : inh("border", "hairline")
            chamfer: (slot.modNotch && slot.ov.chamferSize === undefined && slot.ov.cornerRadius === undefined) ? Math.max(10, inh("chamferSize", 0)) : inh("chamferSize", 0)
        }
        Rectangle {
            visible: slot.dividerBefore && !slot.vertical
            x: 0; width: 1; height: 14
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.hairline
        }
        Text {
            visible: slot.handleW > 0 || slot.handleH > 0
            anchors.verticalCenter: slot.vertical ? undefined : parent.verticalCenter
            anchors.horizontalCenter: slot.vertical ? parent.horizontalCenter : undefined
            y: slot.vertical ? -1 : 0
            text: slot.vertical ? "··" : "::"; color: Theme.signal; font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold
        }
        Rectangle {
            visible: slot.isAimed || editMa.containsMouse || Ui.editMode
            anchors.fill: parent; anchors.margins: -2; radius: Theme.corner(4)
            color: slot.isAimed ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.08)
                 : editMa.containsMouse ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.06)
                 : "transparent"
            border.width: slot.isAimed ? 1.5 : 1
            border.color: (slot.isAimed || editMa.containsMouse) ? Theme.signal : Theme.hairline
            opacity: (slot.isAimed || editMa.containsMouse) ? 1 : 0.25
        }
        Loader {
            id: loader
            visible: !slot.folded
            readonly property string modSrc: slot.barWin.resolveModuleSource(slot.key)
            x: slot.vertical ? Math.round((slot.width - width) / 2) : (slot.pad + slot.handleW + slot.leadGap)
            y: slot.vertical ? (slot.pad + slot.handleH) : Math.round((slot.height - height) / 2)
            active: slot.barWin.activeBar !== false        // a bar that is off has no modules: nothing in them listens or polls
            source: modSrc !== "" ? Qt.resolvedUrl("../" + modSrc) : ""
            onStatusChanged: if (status === Loader.Error) console.warn("chameleon: module failed:", slot.key, String(source))
            onLoaded: {
                item.bar = slot.barWin
                item.barId = slot.barWin.barId
                item.verticalOverride = Qt.binding(() => slot.forceVertical)
                item.moduleKey = Qt.binding(() => slot.moduleKey)
                item.density = Qt.binding(() => slot.dens)
                item.accentName = Qt.binding(() => slot.ov.accent || "")
                item.textRole = Qt.binding(() => slot.ov.textColor || "")
                item.shapeOverride = Qt.binding(() => slot.ov.shapeOverride || "inherit")
                item.ownPad = Qt.binding(() => slot.boxed ? slot.pad : 0)
                item.surfaceOwned = Qt.binding(() => slot.boxed || slot.insideSplitIsland)
                item.splitIsland = Qt.binding(() => slot.insideSplitIsland)
                item.padXOverride = Qt.binding(() => slot.ov.padX !== undefined ? Number(slot.ov.padX) : -1)
                item.notchMaxH = Qt.binding(() => slot.notchMaxH)
                item.cell = Qt.binding(() => slot.cell)
                item.face = Qt.binding(() => slot.face)
                item.rowFirst = Qt.binding(() => slot.rowFirst)
                item.rowLast = Qt.binding(() => slot.rowLast)
            }
        }
        // failed module stays visible as a warning tag instead of silently vanishing (DESIGN: warning = amber + [!])
        Text {
            id: failTag
            visible: slot.failed   // failed or unknown key: never vanish silently
            x: slot.vertical ? Math.round((parent.width - width) / 2) : (slot.pad + slot.handleW)
            y: slot.vertical ? (slot.pad + slot.handleH) : Math.round((parent.height - height) / 2)
            text: slot.vertical ? "[!]" : ("[!] " + Plain.say(Catalog.label(slot.key)))
            color: Theme.warning; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
        }
        BarLabel {
            id: ghostTag
            visible: slot.ghost
            x: slot.vertical ? Math.round((parent.width - width) / 2) : (slot.pad + slot.handleW)
            y: slot.vertical ? (slot.pad + slot.handleH) : Math.round((parent.height - height) / 2)
            text: slot.vertical ? Plain.say(Catalog.label(slot.key)).slice(0, 4) : Plain.say(Catalog.label(slot.key))
            baseColor: Theme.textSecondary
            font.pixelSize: Theme.sizeXs
        }
        // Specific-module hover-reveal trigger (when bar.reveal.trigger === "module")
        HoverHandler {
            enabled: Boolean(slot.barWin && slot.barWin.revealMode !== undefined && slot.barWin.revealMode !== "all" && slot.barWin.revealTrigger === "module" && slot.key === slot.barWin.revealTriggerMod)
            onHoveredChanged: if (slot.barWin && slot.barWin.setRevealZoneHover) slot.barWin.setRevealZoneHover("mod:" + slot.key, hovered)
        }
        TapHandler {
            enabled: Boolean(slot.barWin && slot.barWin.revealMode !== undefined && slot.barWin.revealMode !== "all" && slot.barWin.revealClickPin && slot.barWin.revealTrigger === "module" && slot.key === slot.barWin.revealTriggerMod && !Ui.editMode)
            acceptedButtons: Qt.MiddleButton
            onTapped: if (slot.barWin) slot.barWin.revealPinned = !slot.barWin.revealPinned
        }
        MouseArea {
            id: editMa
            z: 20
            anchors.fill: parent; anchors.margins: -3
            visible: Ui.editMode
            hoverEnabled: true
            preventStealing: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            Accessible.role: Accessible.Button
            Accessible.name: "Edit module " + slot.key + " on " + slot.barWin.barId + " bar"
            Accessible.onPressAction: if (slot.barWin) selectSlot()
            property bool moved: false
            property real sx: 0
            property real sy: 0
            function screenPt(lx, ly) {
                const p = mapToItem(null, lx, ly)
                const ox = slot.barWin && slot.barWin.screenOriginX !== undefined ? slot.barWin.screenOriginX : 0
                const oy = slot.barWin && slot.barWin.screenOriginY !== undefined ? slot.barWin.screenOriginY : 0
                return { x: ox + p.x, y: oy + p.y }
            }
            // one screen-space selection path for pointer and assistive activation
            function selectSlot() {
                if (!slot.barWin) return
                const p = slot.mapToItem(null, 0, 0)
                const ox = slot.barWin.screenOriginX !== undefined ? slot.barWin.screenOriginX : 0
                const oy = slot.barWin.screenOriginY !== undefined ? slot.barWin.screenOriginY : 0
                Ui.selectedNotch = null; Ui.selectedCorner = null
                Ui.selected = slot.isSelected ? null : { key: slot.key, section: slot.section, moduleKey: slot.moduleKey, barId: slot.barWin.isCorner === true ? "corner" : slot.barWin.barId,
                                                         x: ox + p.x, w: slot.width, y: oy + p.y + slot.height, h: slot.height, screen: slot.barWin.screen }
            }
            onPressed: e => { moved = false; sx = e.x; sy = e.y }
            onPositionChanged: e => {
                if (!pressed || !(e.buttons & Qt.LeftButton)) {
                    if (moved) {
                        moved = false
                        if (slot.barWin && slot.barWin.dragKey !== undefined) slot.barWin.dragKey = ""
                        Ui.clearDrag()
                    }
                    return
                }
                if (!moved && Math.hypot(e.x - sx, e.y - sy) > 4) {
                    moved = true
                    const pt = screenPt(e.x, e.y)
                    if (slot.barWin.dragKey !== undefined) slot.barWin.dragKey = slot.key
                    Ui.startDrag({ key: slot.key, fromBar: slot.barWin.barId, fromSection: slot.section,
                                   screen: slot.barWin.screen, x: pt.x, y: pt.y, w: slot.width, h: slot.height })
                }
                if (moved) {
                    const pt = screenPt(e.x, e.y)
                    if (slot.barWin.dragX !== undefined) { slot.barWin.dragX = pt.x; slot.barWin.dragY = pt.y }
                    Ui.updateDrag(pt.x, pt.y)
                }
            }
            onReleased: e => {
                if (moved) {
                    moved = false
                    const pt = screenPt(e.x, e.y)
                    if (slot.barWin.dragKey !== undefined) slot.barWin.dragKey = ""
                    Ui.updateDrag(pt.x, pt.y)
                    Ui.finishDrag()
                } else selectSlot()
            }
            onCanceled: {
                if (moved) {
                    moved = false
                    if (slot.barWin && slot.barWin.dragKey !== undefined) slot.barWin.dragKey = ""
                    Ui.clearDrag()
                }
            }
            Component.onDestruction: {
                if (moved || (Ui.drag && slot.barWin && Ui.drag.key === slot.key && Ui.drag.fromBar === slot.barWin.barId)) {
                    moved = false
                    if (slot.barWin && slot.barWin.dragKey !== undefined) slot.barWin.dragKey = ""
                    Ui.clearDrag()
                }
            }
        }
    }
