pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// DeckKeyMap — KEYS as a drawn keyboard (Alt+K). One modifier layer at a time (chips on top): bound keys are lit and
// carry their action, free keys stay dim, modifier keys light up for the active layer, and keys the board has no cap
// for (mouse wheel, odd names) fall into the OTHER strip so nothing is hidden. Hover reads the action in the detail
// bar; a click selects that row, so the inspector shows it. Key names come from deck-scan (SUPER/CTRL/ALT/SHIFT + KEY).
// The prompt keeps keyboard focus: this file only draws and answers the mouse, plus cycleLayer() for a key hook.
Item {
    id: root
    required property var deckWin
    property string activeLayer: ""
    property var hovered: null
    readonly property var selected: deckWin.current

    // layer id ("SUPER+SHIFT", "" = no modifier) -> { KEY: item }; only items of the KEYS tab
    readonly property var layers: {
        const out = ({})
        for (const it of DeckService.items) {
            if (it.kind !== "key") continue
            for (const combo of (it.keys || [])) {
                const parts = String(combo).split("+"), key = parts.pop(), id = parts.join("+")
                out[id] = out[id] || ({})
                if (!out[id][key]) out[id][key] = it
            }
        }
        return out
    }
    readonly property var layerIds: Object.keys(layers).sort((a, b) => Object.keys(layers[b]).length - Object.keys(layers[a]).length)
    readonly property var bound: layers[activeLayer] || ({})
    readonly property var mods: activeLayer ? activeLayer.split("+") : []

    // geometry in key units: 15 wide; row 0 is the media strip
    readonly property real gap: 4
    readonly property real unit: Math.max(20, (width - 16 - 14 * gap) / 15)
    // key height fills what the chips, the OTHER strip and the detail bar leave (6.8 rows: media strip + 6 key rows)
    readonly property real keyH: Math.max(30, Math.min(56, (height - chips.height - 2 - 10 - 46 - 10 - (others.length > 0 ? 34 : 0) - 6 * gap) / 6.8))
    readonly property real mediaH: Math.round(keyH * 0.8)
    readonly property var caps: {
        const rows = [
            [["VOL DOWN"], ["VOL UP"], ["MUTE"], ["MIC MUTE"], ["BRIGHT DOWN"], ["BRIGHT UP"], ["PREV"], ["PLAY"], ["PAUSE"], ["NEXT"]].map(k => [k[0], 1.5]),
            [["GRAVE", 1, "`"]].concat("1234567890".split("").map(k => [k, 1]), [["MINUS", 1, "-"], ["EQUAL", 1, "="], ["BACKSPACE", 2, "BKSP"]]),
            [["TAB", 1.5]].concat("QWERTYUIOP".split("").map(k => [k, 1]), [["BRACKETLEFT", 1, "["], ["BRACKETRIGHT", 1, "]"], ["BACKSLASH", 1.5, "\\"]]),
            [["ESCAPE", 1.75, "ESC"]].concat("ASDFGHJKL".split("").map(k => [k, 1]), [["SEMICOLON", 1, ";"], ["APOSTROPHE", 1, "'"], ["ENTER", 2.25]]),
            [["SHIFT", 2.25, "", true]].concat("ZXCVBNM".split("").map(k => [k, 1]), [["COMMA", 1, ","], ["PERIOD", 1, "."], ["SLASH", 1, "/"], ["SHIFT", 2.75, "", true]]),
            [["CTRL", 1.5, "", true], ["SUPER", 1.5, "", true], ["ALT", 1.5, "", true], ["SPACE", 6.5], ["LEFT", 1, "←"], ["UP", 1, "↑"], ["DOWN", 1, "↓"], ["RIGHT", 1, "→"]],
            [["LMB"], ["RMB"], ["WHEELUP"], ["WHEELDOWN"], ["PRINT"], ["DELETE"], ["HOME"], ["END"]].map(k => [k[0], 1.875])
        ]
        const out = []
        rows.forEach((row, r) => {
            let x = 0
            row.forEach(k => { out.push({ id: k[0], w: k[1], legend: k[2] || k[0], mod: k[3] === true, row: r, x: x }); x += k[1] })
        })
        return out
    }
    readonly property var placed: caps.filter(c => !c.mod).map(c => c.id)
    readonly property var others: Object.keys(bound).filter(k => placed.indexOf(k) < 0).map(k => ({ key: k, item: bound[k] }))
    readonly property var shown: hovered || selected

    function layerLabel(id) { return id === "" ? qsTr("NO MOD") : id }
    function cycleLayer(d) {
        if (!layerIds.length) return
        activeLayer = layerIds[(Math.max(0, layerIds.indexOf(activeLayer)) + d + layerIds.length) % layerIds.length]
    }
    function pick(item) {
        const i = item ? deckWin.rows.findIndex(r => r.item.id === item.id) : -1
        if (i >= 0) deckWin.select(i)
    }
    function comboOf(item) { return item && item.keys && item.keys.length ? item.keys[0] : "" }

    // start on the busiest layer; follow the selection when it lives on another layer (↑↓ in the prompt)
    onLayerIdsChanged: if (layerIds.indexOf(activeLayer) < 0) activeLayer = layerIds.indexOf("SUPER") >= 0 ? "SUPER" : (layerIds[0] || "")
    onSelectedChanged: {
        const it = selected
        if (!it || it.kind !== "key" || !it.keys || !it.keys.length) return
        const here = it.keys.some(c => c.split("+").slice(0, -1).join("+") === activeLayer)
        if (!here) activeLayer = it.keys[0].split("+").slice(0, -1).join("+")
    }
    opacity: Theme.reducedMotion ? 1 : 0
    Component.onCompleted: if (!Theme.reducedMotion) enter.start()
    OpacityAnimator { id: enter; target: root; from: 0; to: 1; duration: Theme.animMs(160); easing.type: Easing.OutCubic }

    // layer chips
    Flow {
        id: chips
        x: 8; y: 2; width: root.width - 16; spacing: 6
        Repeater {
            model: root.layerIds.slice(0, 8)
            Rectangle {
                id: chip
                required property string modelData
                readonly property bool on: modelData === root.activeLayer
                height: 24; width: chipT.implicitWidth + 18; radius: Theme.corner(6)
                color: on ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16) : (chipHit.containsMouse ? Theme.surface : "transparent")
                border.width: 1; border.color: on ? Theme.signal : Theme.hairline
                ChamLabel {
                    id: chipT
                    anchors.centerIn: parent
                    text: root.layerLabel(chip.modelData) + "  " + Object.keys(root.layers[chip.modelData]).length
                    font.pixelSize: Theme.sizeXs; color: chip.on ? Theme.text : Theme.textSecondary
                }
                MouseArea {
                    id: chipHit
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Show the %1 layer").arg(root.layerLabel(chip.modelData))
                    onClicked: root.activeLayer = chip.modelData
                }
            }
        }
    }

    // the board
    Item {
        id: board
        x: 8; y: chips.y + chips.height + 10; width: root.width - 16
        Repeater {
            model: root.caps
            Rectangle {
                id: cap
                required property var modelData
                readonly property var item: modelData.mod ? null : (root.bound[modelData.id] || null)
                readonly property bool lit: modelData.mod ? root.mods.indexOf(modelData.id) >= 0 : item !== null
                readonly property bool sel: item !== null && root.selected !== null && root.selected.id === item.id
                readonly property bool hot: item !== null && root.hovered === item
                x: modelData.x * (root.unit + root.gap)
                y: modelData.row === 0 ? 0 : root.mediaH + root.gap + (modelData.row - 1) * (root.keyH + root.gap)
                width: modelData.w * root.unit + (modelData.w - 1) * root.gap
                height: modelData.row === 0 ? root.mediaH : root.keyH
                radius: Theme.corner(5)
                color: sel ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.18)
                     : hot ? Theme.elevated
                     : lit ? Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, modelData.mod ? 0.22 : 0.10)
                     : Theme.surface
                border.width: 1
                border.color: sel ? Theme.signal : lit ? Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.55) : Theme.hairline
                opacity: lit || modelData.mod ? 1 : 0.55
                Behavior on color { enabled: !Theme.reducedMotion; ColorAnimation { duration: Theme.animMs(120) } }
                Behavior on opacity { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(120) } }
                ChamLabel {
                    x: 4; y: 3; width: parent.width - 8
                    text: cap.modelData.legend; elide: Text.ElideRight
                    font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                    color: cap.lit ? Theme.text : Theme.muted
                }
                ChamLabel {
                    visible: cap.item !== null && cap.modelData.row > 0
                    x: 4; y: 15; width: parent.width - 8; height: parent.height - 17
                    text: cap.item ? cap.item.name : ""
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere; maximumLineCount: cap.height >= 50 ? 3 : 2; elide: Text.ElideRight
                    font.pixelSize: Theme.sizeXs; color: cap.sel ? Theme.text : Theme.textSecondary
                }
                MouseArea {
                    anchors.fill: parent; enabled: cap.item !== null; hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button
                    Accessible.name: cap.item ? qsTr("%1: %2").arg(cap.modelData.id).arg(cap.item.name) : cap.modelData.id
                    onEntered: root.hovered = cap.item
                    onExited: if (root.hovered === cap.item) root.hovered = null
                    onClicked: root.pick(cap.item)
                }
            }
        }
    }

    // OTHER: bound on this layer but with no cap on the board
    Flow {
        id: strip
        x: 8; y: board.y + root.mediaH + 6 * root.gap + 6 * root.keyH + root.gap + 6; width: root.width - 16; spacing: 6
        height: Math.min(52, implicitHeight); clip: true
        visible: root.others.length > 0
        Repeater {
            model: root.others
            Rectangle {
                id: oth
                required property var modelData
                height: 22; width: othT.implicitWidth + 14; radius: Theme.corner(5)
                color: root.selected && root.selected.id === modelData.item.id ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.18) : Theme.surface
                border.width: 1; border.color: root.selected && root.selected.id === modelData.item.id ? Theme.signal : Theme.hairline
                ChamLabel { id: othT; anchors.centerIn: parent; text: oth.modelData.key + "  " + oth.modelData.item.name; font.pixelSize: Theme.sizeXs; color: Theme.textSecondary }
                MouseArea {
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("%1: %2").arg(oth.modelData.key).arg(oth.modelData.item.name)
                    onEntered: root.hovered = oth.modelData.item
                    onExited: if (root.hovered === oth.modelData.item) root.hovered = null
                    onClicked: root.pick(oth.modelData.item)
                }
            }
        }
    }

    // detail bar: the hovered action, else the selected one
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 8; rightMargin: 8 }
        height: 46; radius: Theme.corner(6); color: Theme.surface; border.width: 1; border.color: Theme.hairline
        ChamLabel {
            x: 12; y: 8; width: parent.width - 24; elide: Text.ElideRight
            text: root.shown && root.shown.kind === "key" ? root.shown.name : qsTr("Hover a lit key · click selects it")
            font.pixelSize: Theme.sizeMd; font.weight: Font.Bold; color: root.shown ? Theme.text : Theme.muted
        }
        ChamLabel {
            x: 12; y: 26; width: parent.width - 24; elide: Text.ElideRight
            text: root.shown && root.shown.kind === "key" ? root.comboOf(root.shown) + "  ·  " + String(root.shown.group).replace(/^KEYS \/\/ /, "") : ""
            font.pixelSize: Theme.sizeXs; color: Theme.textSecondary
        }
    }
}
