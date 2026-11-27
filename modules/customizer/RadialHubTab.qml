pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

ColumnLayout {
    id: tab
    required property var ctx
    Layout.fillWidth: true
    spacing: 7

    readonly property var rcfg: ShellState.radial || ShellState.defaultRadial
    readonly property var modeOpts: [
        { v: "projects-github", t: "GIT" },
        { v: "music", t: "MUSIC" },
        { v: "wallpapers-theme", t: "WALL" },
        { v: "folders", t: "DIRS" },
        { v: "quick-settings", t: "QUICK" }
    ]

    CustomizerCard {
        title: "INTERCHANGEABLE RADIAL HUB"
        badge: Ui.radialOpen ? "OPEN" : "READY"

        RowLayout {
            Layout.fillWidth: true; spacing: 6
            CustomizerChoice {
                text: Ui.radialOpen ? "◎ CLOSE RADIAL HUB" : "◎ OPEN RADIAL HUB"
                active: Ui.radialOpen
                onPicked: Ui.radialOpen = !Ui.radialOpen
            }
            CustomizerChoice {
                text: "↺ REFRESH DATA"
                Layout.fillWidth: false; implicitWidth: 108
                onPicked: { GitHubService.refresh(true); FolderService.refresh() }
            }
        }
        CustomizerLabel {
            text: "IPC: qs ipc -p ~/.config/quickshell/chameleon call cfg toggleRadialHub · Scroll spins active quadrant; keys 1–4 switch slots; type to search."
            color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium; wrapMode: Text.Wrap; Layout.fillWidth: true
        }

        Repeater {
            model: [
                { k: "leftFan", t: "Q1 // LEFT FAN" },
                { k: "rightActions", t: "Q2 // RIGHT ACTIONS" },
                { k: "bottomArcs", t: "Q3 // BOTTOM ARCS" },
                { k: "bottomRightGraph", t: "Q4 // TOP GRAPH" }
            ]
            ColumnLayout {
                id: qrow
                required property var modelData
                Layout.fillWidth: true; spacing: 3
                CustomizerLabel { text: qrow.modelData.t; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                CustomizerPicker {
                    options: tab.modeOpts
                    current: ((tab.rcfg && tab.rcfg.slots) || {})[qrow.modelData.k] || "projects-github"
                    onChose: v => ShellState.set("radial", "slots." + qrow.modelData.k, v)
                }
            }
        }
    }

    CustomizerCard {
        title: "GITHUB & LOCAL REPOS"
        badge: ((tab.rcfg && tab.rcfg.repos) || []).length + " REPOS"

        Repeater {
            model: (tab.rcfg && tab.rcfg.repos) || []
            RowLayout {
                id: rrow
                required property var modelData
                required property int index
                Layout.fillWidth: true; spacing: 4
                CustomizerLabel { text: String(rrow.modelData.slug || rrow.modelData.path || ""); font.pixelSize: Theme.sizeXs; Layout.fillWidth: true; elide: Text.ElideRight }
                CustomizerChoice {
                    text: "✕"; Layout.fillWidth: false; implicitWidth: 22; implicitHeight: 17
                    onPicked: {
                        const arr = ShellState.clone((tab.rcfg && tab.rcfg.repos) || [])
                        arr.splice(rrow.index, 1)
                        ShellState.set("radial", "repos", arr)
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 4
            Rectangle {
                Layout.fillWidth: true; implicitHeight: 20
                color: Theme.base; border.width: 1; border.color: repoIn.activeFocus ? Theme.signal : Theme.hairline
                TextInput {
                    id: repoIn; anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6; verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text; selectionColor: Theme.signal; clip: true
                    font.family: Theme.font; font.pixelSize: Theme.sizeXs
                }
                CustomizerLabel { visible: !repoIn.text; x: 6; anchors.verticalCenter: parent.verticalCenter; text: "owner/repo (optional | ~/path)"; color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium }
            }
            CustomizerChoice {
                text: "+ ADD"; Layout.fillWidth: false; implicitWidth: 50; implicitHeight: 20
                onPicked: {
                    const raw = repoIn.text.trim(); if (!raw) return
                    const parts = raw.split("|")
                    const arr = ShellState.clone((tab.rcfg && tab.rcfg.repos) || [])
                    arr.push({ slug: parts[0].trim(), path: parts[1] ? parts[1].trim() : "" })
                    ShellState.set("radial", "repos", arr)
                    repoIn.text = ""
                }
            }
        }
    }

    CustomizerCard {
        title: "PINNED FOLDERS"
        badge: ((tab.rcfg && tab.rcfg.folders) || []).length + " DIRS"

        Repeater {
            model: (tab.rcfg && tab.rcfg.folders) || []
            RowLayout {
                id: frow
                required property var modelData
                required property int index
                Layout.fillWidth: true; spacing: 3
                CustomizerLabel { text: (frow.modelData.name || "") + "  ·  " + (frow.modelData.path || ""); font.pixelSize: Theme.sizeXs; Layout.fillWidth: true; elide: Text.ElideRight }
                CustomizerChoice {
                    text: "↑"; Layout.fillWidth: false; implicitWidth: 20; implicitHeight: 17
                    onPicked: {
                        if (frow.index <= 0) return
                        const arr = ShellState.clone((tab.rcfg && tab.rcfg.folders) || [])
                        const t = arr[frow.index - 1]; arr[frow.index - 1] = arr[frow.index]; arr[frow.index] = t
                        ShellState.set("radial", "folders", arr)
                    }
                }
                CustomizerChoice {
                    text: "✕"; Layout.fillWidth: false; implicitWidth: 20; implicitHeight: 17
                    onPicked: {
                        const arr = ShellState.clone((tab.rcfg && tab.rcfg.folders) || [])
                        arr.splice(frow.index, 1)
                        ShellState.set("radial", "folders", arr)
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 4
            Rectangle {
                Layout.fillWidth: true; implicitHeight: 20
                color: Theme.base; border.width: 1; border.color: dirIn.activeFocus ? Theme.signal : Theme.hairline
                TextInput {
                    id: dirIn; anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6; verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text; selectionColor: Theme.signal; clip: true
                    font.family: Theme.font; font.pixelSize: Theme.sizeXs
                }
                CustomizerLabel { visible: !dirIn.text; x: 6; anchors.verticalCenter: parent.verticalCenter; text: "~/path/to/folder"; color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium }
            }
            CustomizerChoice {
                text: "+ ADD"; Layout.fillWidth: false; implicitWidth: 50; implicitHeight: 20
                onPicked: {
                    const p = dirIn.text.trim(); if (!p) return
                    const nm = p.replace(/\/+$/, "").split("/").pop() || p
                    const arr = ShellState.clone((tab.rcfg && tab.rcfg.folders) || [])
                    arr.push({ name: nm, path: p })
                    ShellState.set("radial", "folders", arr)
                    dirIn.text = ""
                }
            }
        }
    }
}
