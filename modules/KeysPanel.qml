pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// KeysPanel — Super+H: every keybind of this system, read live from `hyprctl binds -j` each time it opens.
// Only binds with a description count; hyprland.lua writes them as "Category: text", so categories come
// for free and nothing has to be kept in sync. Same description + several keys → merged into one row.
// Type to filter (matches description, category and keys: "super shift", "screenshot"). Esc closes.
PanelWindow {
    id: win
    visible: Ui.keysOpen
    screen: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "chameleon-keys"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property var groups: []          // [{ cat, rows: [{ text, keys: ["SUPER + Q", …] }] }]
    property string filter: ""
    onVisibleChanged: if (visible) { filter = ""; search.text = ""; reader.running = true; search.forceActiveFocus() }

    function modsOf(mask) {
        const m = []
        if (mask & 64) m.push("SUPER")
        if (mask & 4) m.push("CTRL")
        if (mask & 8) m.push("ALT")
        if (mask & 1) m.push("SHIFT")
        return m
    }
    function keyName(k) {
        const map = { "RETURN": "ENTER", "mouse:272": "LMB", "mouse:273": "RMB", "mouse_down": "WHEEL↓", "mouse_up": "WHEEL↑",
                      "left": "←", "right": "→", "up": "↑", "down": "↓", "Print": "PRINT", "space": "SPACE", "SPACE": "SPACE" }
        if (map[k]) return map[k]
        if (/^XF86/.test(k)) return k.replace(/^XF86/, "").replace(/([a-z])([A-Z])/g, "$1 $2").toUpperCase()
        return k.toUpperCase()
    }
    Process {
        id: reader
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let list = []
                try { list = JSON.parse(text) } catch (e) { return }
                const byDesc = {}, order = []
                for (const b of list) {
                    const d = (b.description || "").trim()
                    if (!d) continue
                    const combo = win.modsOf(b.modmask).concat([win.keyName(b.key)]).join(" + ")
                    if (!byDesc[d]) { byDesc[d] = []; order.push(d) }
                    if (byDesc[d].indexOf(combo) === -1) byDesc[d].push(combo)
                }
                const cats = {}, catOrder = []
                for (const d of order) {
                    const i = d.indexOf(":")
                    const cat = i > 0 ? d.slice(0, i).trim() : "Other"
                    const txt = i > 0 ? d.slice(i + 1).trim() : d
                    if (!cats[cat]) { cats[cat] = []; catOrder.push(cat) }
                    cats[cat].push({ text: txt, keys: byDesc[d] })
                }
                win.groups = catOrder.map(c => ({ cat: c, rows: cats[c] }))
            }
        }
    }
    function match(cat, row) {
        if (!filter) return true
        const hay = (cat + " " + row.text + " " + row.keys.join(" ")).toLowerCase()
        return filter.toLowerCase().split(/[\s,]+/).filter(w => w).every(w => hay.indexOf(w) !== -1)
    }
    readonly property var shown: groups.map(g => ({ cat: g.cat, rows: g.rows.filter(r => match(g.cat, r)) })).filter(g => g.rows.length)
    readonly property int total: groups.reduce((n, g) => n + g.rows.length, 0)

    // dim backdrop; click outside the panel closes
    Rectangle { anchors.fill: parent; color: Theme.base; opacity: 0.55 }
    MouseArea { anchors.fill: parent; onClicked: Ui.keysOpen = false }

    component Mono: Text {
        font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeSm
        font.weight: Font.Bold; font.letterSpacing: 0.6; color: Theme.text
    }

    HudFrame {
        id: panel
        anchors.centerIn: parent
        width: Math.min(parent.width - 80, 1180)
        height: Math.min(parent.height - 100, 760)
        frameStyle: (ShellState.barValue("top", "chamferSize") || 0) > 0 ? "cockpit" : "hairline"
        tagText: "SYS.KEYS // INPUT MAP"
        showFooter: true
        footerText: win.shown.reduce((n, g) => n + g.rows.length, 0) + " / " + win.total + " BINDS  ·  LIVE FROM hyprctl binds -j  ·  ESC CLOSES"
        MouseArea { anchors.fill: parent }   // swallow clicks inside

        Item {
            width: panel.width - panel.padding * 2
            height: panel.height - panel.headerH - panel.footerH - panel.padding * 2

            // search
            Rectangle {
                id: searchBox
                width: Math.min(360, parent.width); height: 22
                color: Theme.base; border.width: 1; border.color: search.activeFocus ? Theme.signal : Theme.hairline
                Mono { x: 8; anchors.verticalCenter: parent.verticalCenter; text: "⌕"; color: Theme.muted }
                TextInput {
                    id: search
                    x: 22; width: parent.width - 30; anchors.verticalCenter: parent.verticalCenter
                    color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeSm
                    selectionColor: Theme.signal; clip: true
                    onTextChanged: win.filter = text
                    Keys.onEscapePressed: { if (text) text = ""; else Ui.keysOpen = false }
                }
                Mono { visible: !search.text; x: 22; anchors.verticalCenter: parent.verticalCenter
                       text: "FILTER  —  e.g. screenshot · super shift · workspace"; color: Theme.muted; font.weight: Font.Medium }
            }

            // categories flow in columns
            Flickable {
                y: searchBox.height + 10
                width: parent.width; height: parent.height - y
                contentHeight: flow.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Flow {
                    id: flow
                    width: parent.width
                    spacing: 14
                    Repeater {
                        model: win.shown
                        Column {
                            id: grp
                            required property var modelData
                            width: (flow.width - 14 * 2) / 3
                            spacing: 2
                            Row {
                                spacing: 6
                                Rectangle { width: 3; height: 10; color: Theme.signal; anchors.verticalCenter: parent.verticalCenter }
                                Mono { text: grp.modelData.cat.toUpperCase(); color: Theme.signal; font.pixelSize: Theme.sizeXs }
                                Mono { text: "// " + grp.modelData.rows.length; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                            }
                            Rectangle { width: parent.width; height: 1; color: Theme.hairline }
                            Repeater {
                                model: grp.modelData.rows
                                Item {
                                    id: row
                                    required property var modelData
                                    required property int index
                                    width: grp.width; height: Math.max(16, keyCol.implicitHeight + 2)
                                    Rectangle { anchors.fill: parent; color: row.index % 2 ? "transparent" : Qt.rgba(Theme.elevated.r, Theme.elevated.g, Theme.elevated.b, 0.35) }
                                    Mono {
                                        x: 4; width: parent.width * 0.48; anchors.verticalCenter: parent.verticalCenter
                                        text: row.modelData.text; color: Theme.textSecondary; font.weight: Font.Medium; font.pixelSize: Theme.sizeSm
                                        elide: Text.ElideRight
                                    }
                                    Column {
                                        id: keyCol
                                        anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter
                                        spacing: 1
                                        Repeater {
                                            model: row.modelData.keys.slice(0, 3)
                                            Row {
                                                id: combo
                                                required property string modelData
                                                anchors.right: parent ? parent.right : undefined
                                                spacing: 2
                                                Repeater {
                                                    model: combo.modelData.split(" + ")
                                                    Rectangle {
                                                        id: cap
                                                        required property string modelData
                                                        width: capT.implicitWidth + 8; height: 13
                                                        color: cap.modelData === "SUPER" ? "transparent" : Theme.base
                                                        border.width: 1; border.color: cap.modelData === "SUPER" ? Theme.signal : Theme.hairline
                                                        Mono { id: capT; anchors.centerIn: parent; text: cap.modelData; font.pixelSize: Theme.sizeXs
                                                               color: cap.modelData === "SUPER" ? Theme.signal : Theme.text }
                                                    }
                                                }
                                            }
                                        }
                                        Mono { visible: row.modelData.keys.length > 3; anchors.right: parent.right
                                               text: "+" + (row.modelData.keys.length - 3) + " MORE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
