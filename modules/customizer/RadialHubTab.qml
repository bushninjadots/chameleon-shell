pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// RadialHubTab — CHAM-20 Mechanical Orbital Dial & Sector Options.
ColumnLayout {
    id: tab
    required property var ctx
    Layout.fillWidth: true
    spacing: 16

    readonly property var rcfg: ShellState.radial || ShellState.defaultRadial
    readonly property var hde: (ShellState.hypr && ShellState.hypr.decoration) || ({})
    readonly property var modeOpts: [
        { v: "projects-github", t: "GIT" },
        { v: "quick-settings", t: "QUICK" },
        { v: "music", t: "MEDIA" },
        { v: "wallpapers-theme", t: "WALL" },
        { v: "folders", t: "DIRS" }
    ]

    CustomizerCard {
        title: "Radial dial"
        description: "Preview the radial hub and tune its size, background, spectrum and focus displacement."
        badge: Ui.radialOpen ? "LIVE" : "READY"

        RowLayout {
            Layout.fillWidth: true; spacing: 6
            CustomizerChoice {
                text: Ui.radialOpen ? "◎ CLOSE ORBITAL DIAL" : "◎ OPEN ORBITAL DIAL"
                active: Ui.radialOpen
                onPicked: tab.ctx.toggleHub()
            }
            CustomizerChoice {
                text: "↺ REFRESH"
                Layout.fillWidth: false; implicitWidth: 86
                onPicked: { GitHubService.refresh(true); FolderService.refresh(); WallpaperService.scan() }
            }
        }

        RowLayout {
            Layout.fillWidth: true; spacing: 10
            TacticalToggle { settingsRow: true;
                label: "Visualizer 360"
                checked: tab.rcfg.visualizer360 !== false
                onToggled: on => ShellState.set("radial", "visualizer360", on)
            }
            TacticalToggle { settingsRow: true;
                label: "Calibration grid"
                checked: tab.rcfg.showGrid !== false
                onToggled: on => ShellState.set("radial", "showGrid", on)
            }
        }

        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider {
                Layout.fillWidth: true; label: "Dial scale"; from: 0.72; to: 1.25; step: 0.02
                value: Number(tab.rcfg.scale) || 1.0
                onMoved: v => ShellState.set("radial", "scale", Math.round(v * 100) / 100)
            }
            CustomizerSlider {
                Layout.fillWidth: true; label: "Thickness"; from: 0.8; to: 3.0; step: 0.1; unit: "px"; displayScale: 1
                value: Number(tab.rcfg.thickness) || 1.5
                onMoved: v => ShellState.set("radial", "thickness", Math.round(v * 10) / 10)
            }
        }
        CustomizerCard {
            title: "Advanced surface and motion"
            open: false
            RowLayout {
                Layout.fillWidth: true; spacing: 8
                CustomizerSlider {
                    Layout.fillWidth: true; label: "Opacity"; from: 0.40; to: 0.98; step: 0.02
                    value: tab.rcfg.backdropOpacity !== undefined ? Number(tab.rcfg.backdropOpacity) : 0.88
                    onMoved: v => ShellState.set("radial", "backdropOpacity", Math.round(v * 100) / 100)
                }
                CustomizerSlider {
                    Layout.fillWidth: true; label: "Dislocation"; from: 0; to: 44; step: 2; unit: "px"; displayScale: 1
                    value: tab.rcfg.dislocationPx !== undefined ? Number(tab.rcfg.dislocationPx) : 32
                    onMoved: v => ShellState.set("radial", "dislocationPx", v)
                }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 8
                CustomizerSlider {
                    Layout.fillWidth: true; label: "Blur size"; from: 1; to: 18; step: 1; unit: "px"; displayScale: 1
                    value: tab.hde.blur_size !== undefined ? Number(tab.hde.blur_size) : 6
                    onMoved: v => Hypr.setHyprOption("decoration.blur_size", v)
                }
                CustomizerSlider {
                    Layout.fillWidth: true; label: "Blur passes"; from: 1; to: 5; step: 1; unit: "x"; displayScale: 1
                    value: tab.hde.blur_passes !== undefined ? Number(tab.hde.blur_passes) : 2
                    onMoved: v => Hypr.setHyprOption("decoration.blur_passes", v)
                }
            }
        }
        CustomizerLabel { text: "QUICK VISUAL PRESETS"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
        RowLayout {
            Layout.fillWidth: true; spacing: 3
            CustomizerChoice { text: "COCKPIT"; onPicked: tab.ctx.previewPreset("cyber-cockpit", "COCKPIT") }
            CustomizerChoice { text: "TACTICAL"; onPicked: tab.ctx.previewPreset("tactical-cockpit", "TACTICAL") }
            CustomizerChoice { text: "HUD MAX"; onPicked: tab.ctx.previewPreset("hud-max", "HUD MAX") }
            CustomizerChoice { text: "WHISPER"; onPicked: tab.ctx.previewPreset("whisper-minimal", "WHISPER") }
            CustomizerChoice { text: "MONO"; onPicked: tab.ctx.previewPreset("monochrome-wireframe", "MONO") }
        }
    }

    // ── 1b. KINETIC CORNER QUARTER-ARC INSTRUMENT (CHAM-21) ──
    CustomizerCard {
        id: arcCard
        title: "Corner arc"
        description: "Pick a screen corner, how the arc opens, and the face it shows first."
        badge: ((arcCard.ac.enabled === true) ? (arcCard.ac.mode || "hover-peek") : "off").toUpperCase()
        readonly property var ac: (ShellState.geometry && ShellState.geometry.cornerArc) || ({})

        RowLayout {
            Layout.fillWidth: true; spacing: 8
            TacticalToggle { settingsRow: true;
                label: "Corner arc active"
                checked: arcCard.ac.enabled === true
                onToggled: on => ShellState.set("geometry", "cornerArc.enabled", on)
            }
            CustomizerChoice {
                text: "↺ WEATHER"
                Layout.fillWidth: false; implicitWidth: 84
                onPicked: WeatherService.refresh(true)
            }
        }
        CustomizerLabel { visible: arcCard.ac.enabled === true; text: "CORNER ANCHOR"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            visible: arcCard.ac.enabled === true
            options: [ { v: "bottom-right", t: "BOT-RIGHT" }, { v: "bottom-left", t: "BOT-LEFT" }, { v: "top-right", t: "TOP-RIGHT" }, { v: "top-left", t: "TOP-LEFT" } ]
            current: arcCard.ac.corner || "bottom-right"
            onChose: v => ShellState.set("geometry", "cornerArc.corner", v)
        }
        CustomizerLabel { visible: arcCard.ac.enabled === true; text: "PERSISTENCE MODE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            visible: arcCard.ac.enabled === true
            options: [ { v: "docked", t: "DOCKED" }, { v: "hover-peek", t: "HOVER-PEEK" }, { v: "pinned", t: "PINNED" } ]
            current: arcCard.ac.mode || "hover-peek"
            onChose: v => ShellState.set("geometry", "cornerArc.mode", v)
        }
        CustomizerLabel { visible: arcCard.ac.enabled === true; text: "DEFAULT FACE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            visible: arcCard.ac.enabled === true
            options: [ { v: "composite", t: "COMP" }, { v: "chrono", t: "CHRONO" }, { v: "vinyl", t: "VINYL" }, { v: "calendar", t: "CAL" }, { v: "notifications", t: "NOTIF" } ]
            current: arcCard.ac.defaultFace || "composite"
            onChose: v => ShellState.set("geometry", "cornerArc.defaultFace", v)
        }
    }

    CustomizerCard {
        title: "Sector assignments"
        description: "Choose the tool or information shown in each quadrant of the radial hub."
        badge: "4 QUADRANTS"
        open: false

        Repeater {
            model: [
                { k: "leftFan", t: "Q1 // TOP-LEFT (225°)" },
                { k: "rightActions", t: "Q2 // TOP-RIGHT (315°)" },
                { k: "bottomArcs", t: "Q3 // BOTTOM-LEFT (135°)" },
                { k: "bottomRightGraph", t: "Q4 // BOTTOM-RIGHT (45°)" }
            ]
            ColumnLayout {
                id: qrow
                required property var modelData
                Layout.fillWidth: true; spacing: 3
                CustomizerLabel { text: qrow.modelData.t; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                CustomizerPicker {
                    options: tab.modeOpts
                    current: ((tab.rcfg && tab.rcfg.slots) || {})[qrow.modelData.k] || "projects-github"
                    onChose: v => ShellState.set("radial", "slots." + qrow.modelData.k, v)
                }
            }
        }
    }

    property string repoError: ""
    property string folderError: ""
    function addRepo() {
        const parts = repoIn.text.trim().split("|").map(part => part.trim())
        const slug = parts[0], path = parts[1] || ""
        if (!/^[\w.-]+\/[\w.-]+$/.test(slug) || parts.length > 2) {
            repoError = "Enter a GitHub repository as owner/repo."
            return
        }
        const list = (rcfg.repos || []).slice()
        if (list.some(repo => repo.slug === slug && (repo.path || "") === path)) {
            repoError = "That repository is already listed."
            return
        }
        list.push({ slug, path })
        ShellState.set("radial", "repos", list)
        repoIn.clear()
        repoError = ""
    }

    function addFolder() {
        const path = dirIn.text.trim().replace(/\/+$/, "") || (dirIn.text.trim() === "/" ? "/" : "")
        if (!path.startsWith("/") && !path.startsWith("~/")) {
            folderError = "Enter an absolute folder path or one starting with ~/."
            return
        }
        const list = (rcfg.folders || []).slice()
        if (list.some(folder => folder.path === path)) {
            folderError = "That folder is already pinned."
            return
        }
        list.push({ name: path.split("/").pop() || path, path })
        ShellState.set("radial", "folders", list)
        dirIn.clear()
        folderError = ""
    }

    CustomizerCard {
        title: "GitHub and local repositories"
        description: "Enter owner/repo, optionally followed by a vertical bar and a local path. Press Enter to add it."
        badge: ((tab.rcfg && tab.rcfg.repos) || []).length + " REPOS"
        open: false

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
                    id: repoIn; Accessible.name: "Repository and optional local path"; onAccepted: tab.addRepo(); onTextEdited: tab.repoError = ""; anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6; verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text; selectionColor: Theme.signal; clip: true
                    font.family: Theme.font; font.pixelSize: Theme.sizeXs
                }
                CustomizerLabel { visible: !repoIn.text; x: 6; anchors.verticalCenter: parent.verticalCenter; text: "owner/repo (optional | ~/path)"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium }
            }
            CustomizerChoice {
                text: "+ ADD"; Layout.fillWidth: false; implicitWidth: 50; implicitHeight: 20
                enabled: repoIn.text.trim().length > 0
                onPicked: tab.addRepo()
            }
        }
        CustomizerLabel { visible: tab.repoError.length > 0; Layout.fillWidth: true; wrapMode: Text.Wrap; text: tab.repoError }
    }

    CustomizerCard {
        title: "Pinned folders"
        description: "Enter a folder path and press Enter. The arrow moves a folder up the list."
        badge: ((tab.rcfg && tab.rcfg.folders) || []).length + " DIRS"
        open: false

        Repeater {
            model: (tab.rcfg && tab.rcfg.folders) || []
            RowLayout {
                id: frow
                required property var modelData
                required property int index
                Layout.fillWidth: true; spacing: 3
                CustomizerLabel { text: (frow.modelData.name || "") + "  ·  " + (frow.modelData.path || ""); font.pixelSize: Theme.sizeXs; Layout.fillWidth: true; elide: Text.ElideRight }
                CustomizerChoice {
                    text: "↑"; enabled: frow.index > 0; hint: "Move folder up"; Layout.fillWidth: false; implicitWidth: 20; implicitHeight: 17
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
                    id: dirIn; Accessible.name: "Folder path"; onAccepted: tab.addFolder(); onTextEdited: tab.folderError = ""; anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6; verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text; selectionColor: Theme.signal; clip: true
                    font.family: Theme.font; font.pixelSize: Theme.sizeXs
                }
                CustomizerLabel { visible: !dirIn.text; x: 6; anchors.verticalCenter: parent.verticalCenter; text: "~/path/to/folder"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium }
            }
            CustomizerChoice {
                text: "+ ADD"; Layout.fillWidth: false; implicitWidth: 50; implicitHeight: 20
                enabled: dirIn.text.trim().length > 0
                onPicked: tab.addFolder()
            }
        }
        CustomizerLabel { visible: tab.folderError.length > 0; Layout.fillWidth: true; wrapMode: Text.Wrap; text: tab.folderError }
    }
}
