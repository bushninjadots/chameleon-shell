pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// Launcher — compact keyboard-first DesktopEntries launcher (<= 480px wide, opens with Ui.launcherOpen).
// Fuzzy subsequence matching + frecency persistence in state/launcher.json via own FileView.
Scope {
    id: root

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    readonly property bool cockpit: (ShellState.bar("top").shape || "") === "notch"

    property string query: ""
    property int currentIndex: 0
    property var usage: ({})

    // ── Usage / frecency persistence (state/launcher.json) ──────────────────────────────────────────
    FileView {
        id: usageFile
        path: Quickshell.shellDir + "/state/launcher.json"
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try {
                const parsed = JSON.parse(text())
                if (parsed && typeof parsed === "object") root.usage = parsed
            } catch (e) {}
        }
    }

    function bumpUsage(appId) {
        if (!appId) return
        const next = JSON.parse(JSON.stringify(root.usage || {}))
        const prev = next[appId] || { count: 0, last: 0 }
        next[appId] = { count: (prev.count || 0) + 1, last: Date.now() }
        root.usage = next
        usageFile.setText(JSON.stringify(next, null, 2) + "\n")
    }

    function frecency(appId) {
        const e = (root.usage || {})[appId]
        if (!e) return 0
        const days = Math.max(0, (Date.now() - (e.last || 0)) / 86400000)
        return Math.log2(1 + (e.count || 0)) * 25 + (days < 1 ? 40 : days < 7 ? 20 : 0)
    }

    // ── Fuzzy matching (exact > prefix > word-boundary > subsequence) ───────────────────────────────
    function fuzzyScore(q, text) {
        if (!text) return -1
        const s = String(text).toLowerCase()
        if (s === q) return 1000
        if (s.indexOf(q) === 0) return 800 - Math.min(80, s.length - q.length)
        const idx = s.indexOf(q)
        if (idx > 0) return (/[\s\-_.]/.test(s[idx - 1]) ? 650 : 450) - Math.min(80, idx)
        // Greedy subsequence with consecutive + word-start bonuses
        let qi = 0
        let score = 0
        let last = -2
        for (let i = 0; i < s.length && qi < q.length; i++) {
            if (s[i] === q[qi]) {
                if (i === last + 1) score += 18
                else if (i === 0 || /[\s\-_.]/.test(s[i - 1])) score += 14
                else score += 4
                last = i
                qi++
            }
        }
        return qi === q.length ? (180 + score - Math.min(60, s.length)) : -1
    }

    readonly property var allEntries: DesktopEntries.applications ? DesktopEntries.applications.values : []

    readonly property var results: {
        const q = root.query.trim().toLowerCase()
        const list = root.allEntries || []
        const scored = []
        for (let i = 0; i < list.length; i++) {
            const e = list[i]
            if (!e || e.noDisplay) continue
            const id = String(e.id || e.name || "")
            const name = String(e.name || "")
            if (!name) continue
            const freq = root.frecency(id)
            if (!q) {
                scored.push({ entry: e, id: id, name: name, sub: String(e.genericName || e.comment || ""), icon: String(e.icon || ""), score: freq })
            } else {
                let best = root.fuzzyScore(q, name)
                const g = root.fuzzyScore(q, e.genericName || "")
                if (g > 0) best = Math.max(best, g * 0.85)
                const c = root.fuzzyScore(q, e.comment || "")
                if (c > 0) best = Math.max(best, c * 0.7)
                const idS = root.fuzzyScore(q, id)
                if (idS > 0) best = Math.max(best, idS * 0.8)
                const kw = e.keywords || []
                for (let k = 0; k < kw.length; k++) {
                    const ks = root.fuzzyScore(q, kw[k])
                    if (ks > 0) best = Math.max(best, ks * 0.75)
                }
                if (best >= 0) {
                    scored.push({ entry: e, id: id, name: name, sub: String(e.genericName || e.comment || ""), icon: String(e.icon || ""), score: best + freq * 0.4 })
                }
            }
        }
        scored.sort((a, b) => (b.score !== a.score ? b.score - a.score : a.name.localeCompare(b.name)))
        return scored.slice(0, 40)
    }

    onQueryChanged: currentIndex = 0

    Connections {
        target: Ui
        function onLauncherOpenChanged() {
            if (Ui.launcherOpen) {
                root.query = ""
                root.currentIndex = 0
                searchInput.forceActiveFocus()
            }
        }
    }

    function moveSelection(delta) {
        const len = root.results.length
        if (len <= 0) { root.currentIndex = 0; return }
        root.currentIndex = (root.currentIndex + delta + len) % len
        listView.positionViewAtIndex(root.currentIndex, ListView.Contain)
    }

    function launchIndex(idx) {
        const item = root.results[idx]
        if (!item || !item.entry) return
        root.bumpUsage(item.id)
        Ui.launcherOpen = false
        try { item.entry.execute() } catch (e) { console.warn("chameleon: launcher execute failed:", item.id, e) }
    }

    component Label: Text {
        color: Theme.text
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeSm
        font.weight: Font.Bold
        font.letterSpacing: 0.4
    }

    PanelWindow {
        id: win
        visible: Ui.launcherOpen
        screen: root.screenNow
        anchors { top: true }
        margins.top: Math.round((screen ? screen.height : 1080) * 0.16)
        implicitWidth: 460
        implicitHeight: Math.max(88, Math.round(frame.implicitHeight))
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "chameleon-launcher"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        HyprlandFocusGrab {
            windows: [win]
            active: win.visible
            onCleared: Ui.launcherOpen = false
        }

        HudFrame {
            id: frame
            width: win.implicitWidth
            tagText: "APP.LAUNCH // EXEC"
            frameStyle: root.cockpit ? "cockpit" : "hairline"
            showFooter: true
            footerText: root.results.length + " APPS  ·  ↑↓ NAV  ·  ⏎ RUN  ·  ESC"

            ColumnLayout {
                width: frame.width - frame.padding * 2
                spacing: 6

                // Search input row
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 26
                    color: Theme.base
                    border.width: 1
                    border.color: searchInput.activeFocus ? Theme.signal : Theme.hairline

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 6

                        Label { text: ">"; color: Theme.signal; font.pixelSize: Theme.sizeMd }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            color: Theme.text
                            selectionColor: Theme.signal
                            selectedTextColor: Theme.base
                            font.family: Theme.font
                            font.features: Theme.fontFeatures
                            font.pixelSize: Theme.sizeMd
                            clip: true
                            text: root.query
                            onTextChanged: root.query = text

                            Keys.onUpPressed: root.moveSelection(-1)
                            Keys.onDownPressed: root.moveSelection(1)
                            Keys.onTabPressed: root.moveSelection(1)
                            Keys.onBacktabPressed: root.moveSelection(-1)
                            Keys.onReturnPressed: root.launchIndex(root.currentIndex)
                            Keys.onEnterPressed: root.launchIndex(root.currentIndex)
                            Keys.onEscapePressed: {
                                if (root.query.length > 0) root.query = ""
                                else Ui.launcherOpen = false
                            }
                            Keys.onPressed: (e) => {
                                if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_J) { root.moveSelection(1); e.accepted = true }
                                else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_K) { root.moveSelection(-1); e.accepted = true }
                            }

                            Text {
                                visible: searchInput.text.length === 0
                                text: "SEARCH APPLICATIONS..."
                                color: Theme.muted
                                font.family: Theme.font
                                font.pixelSize: Theme.sizeSm
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Label {
                            visible: root.query.length > 0
                            text: "✕"
                            color: Theme.muted
                            font.pixelSize: Theme.sizeXs
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -4
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { root.query = ""; searchInput.forceActiveFocus() }
                            }
                        }
                    }
                }

                // Results list (max 8 visible rows = 208px)
                Item {
                    Layout.fillWidth: true
                    implicitHeight: root.results.length > 0
                                  ? Math.min(208, root.results.length * 26)
                                  : 36

                    Label {
                        visible: root.results.length === 0
                        anchors.centerIn: parent
                        text: "NO MATCHING APPLICATIONS"
                        color: Theme.muted
                        font.pixelSize: Theme.sizeXs
                        font.weight: Font.Medium
                    }

                    ListView {
                        id: listView
                        visible: root.results.length > 0
                        anchors.fill: parent
                        clip: true
                        spacing: 2
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.results

                        delegate: Rectangle {
                            id: rowItem
                            required property var modelData
                            required property int index
                            readonly property bool selected: index === root.currentIndex
                            readonly property string iconUrl: modelData.icon ? Quickshell.iconPath(modelData.icon, true) : ""

                            width: listView.width
                            height: 24
                            color: selected
                                 ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.14)
                                 : (rowMouse.containsMouse ? Theme.surface : "transparent")
                            border.width: selected ? 1 : 0
                            border.color: Theme.signal

                            // Left active indicator bar
                            Rectangle {
                                visible: rowItem.selected
                                x: 0; y: 0; width: 2; height: parent.height
                                color: Theme.signal
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 7
                                anchors.rightMargin: 7
                                spacing: 7

                                Image {
                                    visible: rowItem.iconUrl.length > 0 && status === Image.Ready
                                    source: rowItem.iconUrl
                                    sourceSize: Qt.size(16, 16)
                                    width: 16; height: 16
                                    smooth: true
                                }

                                Rectangle {
                                    visible: !(rowItem.iconUrl.length > 0 && parent.children[0].status === Image.Ready)
                                    width: 14; height: 14
                                    color: Theme.elevated
                                    border.width: 1; border.color: Theme.hairline
                                    Label {
                                        anchors.centerIn: parent
                                        text: rowItem.modelData.name.charAt(0).toUpperCase()
                                        color: Theme.muted
                                        font.pixelSize: Theme.sizeXs
                                    }
                                }

                                Label {
                                    text: rowItem.modelData.name
                                    color: rowItem.selected ? Theme.text : Theme.textSecondary
                                    font.pixelSize: Theme.sizeSm
                                    font.weight: rowItem.selected ? Font.Bold : Font.Medium
                                    elide: Text.ElideRight
                                    Layout.maximumWidth: 200
                                }

                                Label {
                                    Layout.fillWidth: true
                                    text: rowItem.modelData.sub
                                    color: Theme.muted
                                    font.pixelSize: Theme.sizeXs
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                }

                                Label {
                                    visible: rowItem.selected
                                    text: "⏎"
                                    color: Theme.signal
                                    font.pixelSize: Theme.sizeXs
                                }
                            }

                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: root.currentIndex = rowItem.index
                                onClicked: root.launchIndex(rowItem.index)
                            }
                        }
                    }
                }
            }
        }
    }
}
