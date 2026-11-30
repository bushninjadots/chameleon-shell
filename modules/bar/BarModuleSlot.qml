pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

Item {
    id: slot
    readonly property bool isModuleSlot: true
    required property var barWin
    required property string key
    required property string section
    property bool insideSplitIsland: false
    property bool inSingleBar: false
    readonly property string moduleKey: slot.barWin.barId + "." + slot.section + "." + slot.key
    readonly property var ov: (ShellState.layout.moduleOverrides || {})[slot.moduleKey] || {}
    readonly property bool isSplit: slot.ov.split === true || Boolean(slot.ov.attach && slot.ov.attach !== "inherit")
    readonly property string modAttach: (slot.ov.attach && slot.ov.attach !== "inherit") ? slot.ov.attach : "floating"
    readonly property bool modDockedEdge: slot.inSingleBar && slot.isSplit && (slot.modAttach === "flush" || slot.modAttach === "notch")
    readonly property bool modNotch: slot.inSingleBar && slot.isSplit && slot.modAttach === "notch"
    readonly property bool hasShapeOv: Boolean(slot.ov.shapeOverride && slot.ov.shapeOverride !== "inherit")
    readonly property bool boxed: !slot.insideSplitIsland && (slot.isSplit || slot.hasShapeOv || ["fill", "border", "borderSize", "borderColor", "chamferSize", "chamferAngle", "cornerRadius", "skewAngle", "opacity"].some(k => slot.ov[k] !== undefined))
    readonly property string dens: slot.ov.density || slot.barWin.density
    readonly property bool pillBox: slot.boxed && (slot.ov.shapeOverride === "pill" || Number(ShellState.resolve(slot.barWin.barId, slot.moduleKey, "cornerRadius")) >= 99)
    readonly property real pad: slot.boxed ? (slot.ov.shapeOverride === "parallelogram" ? 12 : slot.pillBox ? Math.max(8, Math.ceil(slot.height / 2)) : 8) : 0
    readonly property real handleW: !slot.barWin.isBottom && Ui.editMode && slot.section.indexOf("notch") !== 0 ? 12 : 0
    // failed or unknown key; kept off failTag.visible, which reads false while the slot itself is hidden (0-width loop)
    readonly property bool failed: loader.status === Loader.Error || loader.modSrc === ""
    readonly property bool isSelected: Ui.selected !== null && Ui.selected.moduleKey === slot.moduleKey && Ui.selected.barId === slot.barWin.barId
    opacity: slot.barWin.dragKey === slot.key ? 0.35 : 1
    // a module that folds to zero width (idle visualiser) leaves the Row entirely, so no orphan spacing remains
    visible: slot.implicitWidth > 0.5 || Ui.editMode
    implicitWidth: (loader.status === Loader.Ready && loader.item ? loader.item.implicitWidth : (slot.failed ? failTag.implicitWidth : 0)) + slot.pad * 2 + slot.handleW
    implicitHeight: slot.modNotch ? (slot.barWin.barH + slot.barWin.rawInset) : Math.max(20, (loader.status === Loader.Ready && loader.item ? loader.item.implicitHeight : 0) + (slot.boxed ? 6 : 0))
        AdaptiveContainer {
            chassisProfile: slot.pillBox ? "inherit" : "island"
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
            chamfer: (slot.modNotch && slot.ov.chamferSize === undefined && slot.ov.cornerRadius === undefined) ? Math.max(10, inh("chamferSize", 0)) : inh("chamferSize", 0)
        }
        Text {
            visible: slot.handleW > 0
            anchors.verticalCenter: parent.verticalCenter
            text: "::"; color: Theme.signal; font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold
        }
        Rectangle {
            visible: slot.isSelected
            anchors.fill: parent; anchors.margins: -4
            color: "transparent"; border.width: 1; border.color: Theme.signal
        }
        Loader {
            id: loader
            readonly property string modSrc: slot.barWin.resolveModuleSource(slot.key)
            x: slot.pad + slot.handleW
            anchors.verticalCenter: parent.verticalCenter
            source: modSrc !== "" ? Qt.resolvedUrl("../" + modSrc) : ""
            onStatusChanged: if (status === Loader.Error) console.warn("chameleon: module failed:", slot.key, String(source))
            onLoaded: {
                item.bar = slot.barWin
                item.barId = slot.barWin.barId
                item.moduleKey = Qt.binding(() => slot.moduleKey)
                item.density = Qt.binding(() => slot.dens)
                item.accentName = Qt.binding(() => slot.ov.accent || "")
                item.textRole = Qt.binding(() => slot.ov.textColor || "")
                item.shapeOverride = Qt.binding(() => slot.ov.shapeOverride || "inherit")
            }
        }
        // failed module stays visible as a warning tag instead of silently vanishing (DESIGN: warning = amber + [!])
        Text {
            id: failTag
            visible: slot.failed   // failed or unknown key: never vanish silently
            x: slot.pad + slot.handleW
            anchors.verticalCenter: parent.verticalCenter
            text: "[!] " + slot.key.toUpperCase()
            color: Theme.warning; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
        }
        // Specific-module hover-reveal trigger (when bar.reveal.trigger === "module")
        HoverHandler {
            enabled: slot.barWin.revealMode !== "all" && slot.barWin.revealTrigger === "module" && slot.key === slot.barWin.revealTriggerMod
            onHoveredChanged: slot.barWin.setRevealZoneHover("mod:" + slot.key, hovered)
        }
        TapHandler {
            enabled: slot.barWin.revealMode !== "all" && slot.barWin.revealClickPin && slot.barWin.revealTrigger === "module" && slot.key === slot.barWin.revealTriggerMod && !Ui.editMode
            acceptedButtons: Qt.MiddleButton
            onTapped: slot.barWin.revealPinned = !slot.barWin.revealPinned
        }
        MouseArea {
            anchors.fill: parent; anchors.margins: -4
            visible: !slot.barWin.isBottom && Ui.editMode && slot.handleW > 0
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property bool moved: false
            property real sx: 0
            onPressed: e => { moved = false; sx = e.x }
            onPositionChanged: e => {
                if (!moved && Math.abs(e.x - sx) > 6) { moved = true; slot.barWin.dragKey = slot.key }
                if (moved) { const p = mapToItem(null, e.x, e.y); slot.barWin.dragX = p.x; slot.barWin.dragY = p.y }
            }
            onReleased: e => {
                if (moved) { const p = mapToItem(null, e.x, e.y); slot.barWin.dragKey = ""; slot.barWin.moveModule(slot.key, slot.section, slot.barWin.sectionAt(p.x), p.x) }
                else {
                    const p = slot.mapToItem(null, 0, 0)
                    Ui.selected = slot.isSelected ? null : { key: slot.key, section: slot.section, moduleKey: slot.moduleKey, barId: slot.barWin.barId,
                                                             x: p.x, w: slot.width, y: p.y + slot.height, screen: slot.barWin.screen }
                }
            }
        }
    }
