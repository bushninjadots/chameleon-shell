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
    spacing: 7

    readonly property var rcfg: ShellState.radial || ShellState.defaultRadial
    readonly property var hde: (ShellState.hypr && ShellState.hypr.decoration) || ({})
    readonly property var modeOpts: [
        { v: "projects-github", t: "GIT" },
        { v: "quick-settings", t: "QUICK" },
        { v: "music", t: "MEDIA" },
        { v: "wallpapers-theme", t: "WALL" },
        { v: "folders", t: "DIRS" }
    ]

    // ── 1. CHAM-20 MECHANICAL DIAL OPTIONS ──
    CustomizerCard {
        title: "MECHANICAL DIAL OPTIONS (CHAM-20)"
        badge: Ui.radialOpen ? "LIVE" : "READY"

        RowLayout {
            Layout.fillWidth: true; spacing: 6
            CustomizerChoice {
                text: Ui.radialOpen ? "◎ CLOSE ORBITAL DIAL" : "◎ OPEN ORBITAL DIAL"
                active: Ui.radialOpen
                onPicked: Ui.radialOpen = !Ui.radialOpen
            }
            CustomizerChoice {
                text: "↺ REFRESH"
                Layout.fillWidth: false; implicitWidth: 86
                onPicked: { GitHubService.refresh(true); FolderService.refresh(); WallpaperService.scan() }
            }
        }

        RowLayout {
            Layout.fillWidth: true; spacing: 10
            TacticalToggle {
                label: "VISUALIZER 360"
                checked: tab.rcfg.visualizer360 !== false
                onToggled: on => ShellState.set("radial", "visualizer360", on)
            }
            TacticalToggle {
                label: "CALIBRATION GRID"
                checked: tab.rcfg.showGrid !== false
                onToggled: on => ShellState.set("radial", "showGrid", on)
            }
        }

        RowLayout {
            Layout.fillWidth: true; spacing: 8
            ParametricSlider {
                Layout.fillWidth: true; label: "DIAL SCALE"; from: 0.72; to: 1.25; step: 0.02
                value: Number(tab.rcfg.scale) || 1.0
                onMoved: v => ShellState.set("radial", "scale", Math.round(v * 100) / 100)
            }
            ParametricSlider {
                Layout.fillWidth: true; label: "THICKNESS"; from: 0.8; to: 3.0; step: 0.1; unit: "px"; displayScale: 1
                value: Number(tab.rcfg.thickness) || 1.5
                onMoved: v => ShellState.set("radial", "thickness", Math.round(v * 10) / 10)
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            ParametricSlider {
                Layout.fillWidth: true; label: "OPACITY"; from: 0.40; to: 0.98; step: 0.02
                value: tab.rcfg.backdropOpacity !== undefined ? Number(tab.rcfg.backdropOpacity) : 0.88
                onMoved: v => ShellState.set("radial", "backdropOpacity", Math.round(v * 100) / 100)
            }
            ParametricSlider {
                Layout.fillWidth: true; label: "DISLOCATION"; from: 0; to: 44; step: 2; unit: "px"; displayScale: 1
                value: tab.rcfg.dislocationPx !== undefined ? Number(tab.rcfg.dislocationPx) : 32
                onMoved: v => ShellState.set("radial", "dislocationPx", v)
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            ParametricSlider {
                Layout.fillWidth: true; label: "BLUR SIZE"; from: 1; to: 18; step: 1; unit: "px"; displayScale: 1
                value: tab.hde.blur_size !== undefined ? Number(tab.hde.blur_size) : 6
                onMoved: v => Hypr.setHyprOption("decoration.blur_size", v)
            }
            ParametricSlider {
                Layout.fillWidth: true; label: "BLUR PASSES"; from: 1; to: 5; step: 1; unit: "x"; displayScale: 1
                value: tab.hde.blur_passes !== undefined ? Number(tab.hde.blur_passes) : 2
                onMoved: v => Hypr.setHyprOption("decoration.blur_passes", v)
            }
        }

        CustomizerLabel { text: "QUICK VISUAL PRESETS"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        RowLayout {
            Layout.fillWidth: true; spacing: 3
            CustomizerChoice { text: "COCKPIT"; onPicked: ShellState.applyPreset("cyber-cockpit") }
            CustomizerChoice { text: "TACTICAL"; onPicked: ShellState.applyPreset("tactical-cockpit") }
            CustomizerChoice { text: "HUD MAX"; onPicked: ShellState.applyPreset("hud-max") }
            CustomizerChoice { text: "WHISPER"; onPicked: ShellState.applyPreset("whisper-minimal") }
            CustomizerChoice { text: "MONO"; onPicked: ShellState.applyPreset("monochrome-wireframe") }
        }
    }

    // ── 1b. KINETIC CORNER QUARTER-ARC INSTRUMENT (CHAM-21) ──
    CustomizerCard {
        id: arcCard
        title: "KINETIC CORNER ARC (CHAM-21)"
        badge: ((arcCard.ac.enabled === true) ? (arcCard.ac.mode || "hover-peek") : "off").toUpperCase()
        readonly property var ac: (ShellState.geometry && ShellState.geometry.cornerArc) || ({})

        RowLayout {
            Layout.fillWidth: true; spacing: 8
            TacticalToggle {
                label: "CORNER ARC ACTIVE"
                checked: arcCard.ac.enabled === true
                onToggled: on => ShellState.set("geometry", "cornerArc.enabled", on)
            }
            CustomizerChoice {
                text: "↺ WEATHER"
                Layout.fillWidth: false; implicitWidth: 84
                onPicked: WeatherService.refresh(true)
            }
        }
        CustomizerLabel { visible: arcCard.ac.enabled === true; text: "CORNER ANCHOR"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            visible: arcCard.ac.enabled === true
            options: [ { v: "bottom-right", t: "BOT-RIGHT" }, { v: "bottom-left", t: "BOT-LEFT" }, { v: "top-right", t: "TOP-RIGHT" }, { v: "top-left", t: "TOP-LEFT" } ]
            current: arcCard.ac.corner || "bottom-right"
            onChose: v => ShellState.set("geometry", "cornerArc.corner", v)
        }
        CustomizerLabel { visible: arcCard.ac.enabled === true; text: "PERSISTENCE MODE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            visible: arcCard.ac.enabled === true
            options: [ { v: "docked", t: "DOCKED" }, { v: "hover-peek", t: "HOVER-PEEK" }, { v: "pinned", t: "PINNED" } ]
            current: arcCard.ac.mode || "hover-peek"
            onChose: v => ShellState.set("geometry", "cornerArc.mode", v)
        }
        CustomizerLabel { visible: arcCard.ac.enabled === true; text: "DEFAULT FACE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            visible: arcCard.ac.enabled === true
            options: [ { v: "composite", t: "COMP" }, { v: "chrono", t: "CHRONO" }, { v: "vinyl", t: "VINYL" }, { v: "calendar", t: "CAL" }, { v: "notifications", t: "NOTIF" } ]
            current: arcCard.ac.defaultFace || "composite"
            onChose: v => ShellState.set("geometry", "cornerArc.defaultFace", v)
        }
    }

    // ── 2. INTERCHANGEABLE DIAGONAL SECTORS ──
    CustomizerCard {
        title: "SECTOR ASSIGNMENTS"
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
                CustomizerLabel { text: qrow.modelData.t; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                CustomizerPicker {
                    options: tab.modeOpts
                    current: ((tab.rcfg && tab.rcfg.slots) || {})[qrow.modelData.k] || "projects-github"
                    onChose: v => ShellState.set("radial", "slots." + qrow.modelData.k, v)
                }
            }
        }
    }

    // ── 3. GITHUB & LOCAL REPOS ──
    CustomizerCard {
        title: "GITHUB & LOCAL REPOS"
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

    // ── 4. PINNED FOLDERS ──
    CustomizerCard {
        title: "PINNED FOLDERS"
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
