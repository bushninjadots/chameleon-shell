pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

Item {
    id: slot
    readonly property bool isModuleSlot: true
    required property var win
    required property string key
    required property string section
    property bool insideSplitIsland: false
    property bool inSingleBar: false
    readonly property string moduleKey: win.barId + "." + section + "." + key
    readonly property var ov: (ShellState.layout.moduleOverrides || {})[moduleKey] || {}
    readonly property bool isSplit: ov.split === true || Boolean(ov.attach && ov.attach !== "inherit")
    readonly property string modAttach: (ov.attach && ov.attach !== "inherit") ? ov.attach : "floating"
    readonly property bool modDockedEdge: inSingleBar && isSplit && (modAttach === "flush" || modAttach === "notch")
    readonly property bool modNotch: inSingleBar && isSplit && modAttach === "notch"
    readonly property bool hasShapeOv: Boolean(ov.shapeOverride && ov.shapeOverride !== "inherit")
    readonly property bool boxed: !insideSplitIsland && (isSplit || hasShapeOv || ["fill", "border", "borderSize", "borderColor", "chamferSize", "chamferAngle", "cornerRadius", "skewAngle", "opacity"].some(k => ov[k] !== undefined))
    readonly property string dens: ov.density || win.density
    readonly property real pad: boxed ? (ov.shapeOverride === "parallelogram" ? 12 : 8) : 0
    readonly property real handleW: !win.isBottom && Ui.editMode && section.indexOf("notch") !== 0 ? 12 : 0
    readonly property bool isSelected: Ui.selected !== null && Ui.selected.moduleKey === moduleKey && Ui.selected.barId === win.barId
    opacity: win.dragKey === key ? 0.35 : 1
    implicitWidth: (loader.item ? loader.item.implicitWidth : (failTag.visible ? failTag.implicitWidth : 0)) + pad * 2 + handleW
    implicitHeight: modNotch ? (win.barH + win.rawInset) : Math.max(20, (loader.item ? loader.item.implicitHeight : 0) + (boxed ? 6 : 0))
        AdaptiveContainer {
            visible: slot.boxed
            edge: slot.win.edge
            x: 0
            y: slot.modDockedEdge
                ? (slot.win.isBottom ? 0 : -((slot.win.barH - slot.height) / 2 + (slot.win.attach === "flush" ? 0 : slot.win.inset)))
                : 0
            width: slot.width
            height: slot.modNotch ? (slot.win.barH + slot.win.rawInset) : (slot.modDockedEdge ? slot.win.barH : slot.height)
            barId: slot.win.barId
            moduleKey: slot.moduleKey
            corners: slot.modDockedEdge ? slot.win.flatEdgeCorners : null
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
            x: slot.pad + slot.handleW
            anchors.verticalCenter: parent.verticalCenter
            source: slot.win.resolveModuleSource(slot.key)
            onStatusChanged: if (status === Loader.Error) console.warn("chameleon: module failed:", slot.key, String(source))
            onLoaded: {
                item.bar = win
                item.barId = slot.win.barId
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
            visible: loader.status === Loader.Error
            x: slot.pad + slot.handleW
            anchors.verticalCenter: parent.verticalCenter
            text: "[!] " + slot.key.toUpperCase()
            color: Theme.warning; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
        }
        // Specific-module hover-reveal trigger (when bar.reveal.trigger === "module")
        HoverHandler {
            enabled: slot.win.revealMode !== "all" && slot.win.revealTrigger === "module" && slot.key === slot.win.revealTriggerMod
            onHoveredChanged: slot.win.setRevealZoneHover("mod:" + slot.key, hovered)
        }
        TapHandler {
            enabled: slot.win.revealMode !== "all" && slot.win.revealClickPin && slot.win.revealTrigger === "module" && slot.key === slot.win.revealTriggerMod && !Ui.editMode
            acceptedButtons: Qt.MiddleButton
            onTapped: slot.win.revealPinned = !slot.win.revealPinned
        }
        MouseArea {
            anchors.fill: parent; anchors.margins: -4
            visible: !slot.win.isBottom && Ui.editMode && slot.handleW > 0
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property bool moved: false
            property real sx: 0
            onPressed: e => { moved = false; sx = e.x }
            onPositionChanged: e => {
                if (!moved && Math.abs(e.x - sx) > 6) { moved = true; slot.win.dragKey = slot.key }
                if (moved) { const p = mapToItem(null, e.x, e.y); slot.win.dragX = p.x; slot.win.dragY = p.y }
            }
            onReleased: e => {
                if (moved) { const p = mapToItem(null, e.x, e.y); slot.win.dragKey = ""; slot.win.moveModule(slot.key, slot.section, slot.win.sectionAt(p.x), p.x) }
                else {
                    const p = slot.mapToItem(null, 0, 0)
                    Ui.selected = slot.isSelected ? null : { key: slot.key, section: slot.section, moduleKey: slot.moduleKey, barId: slot.win.barId,
                                                             x: p.x, w: slot.width, y: p.y + slot.height, screen: slot.win.screen }
                }
            }
        }
    }
