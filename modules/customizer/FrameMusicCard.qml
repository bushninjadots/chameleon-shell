pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// FrameMusicCard — BAR › SCREEN FRAME: readable, wrapping controls & presets for the screen-edge audio swell.
CustomizerCard {
    id: card
    title: qsTr("Frame moves with music")
    badge: on ? qsTr("ON") : qsTr("OFF")
    description: qsTr("The screen frame itself moves with your music: its fill, its line and the bar that is part of it, as one piece. With the frame off, a separate edge appears while music plays.")
    open: card.on

    readonly property var cfg: (ShellState.geometry && ShellState.geometry.frameMusic) || ({})
    readonly property bool on: cfg.enabled === true
    readonly property var edges: Array.isArray(cfg.edges) && cfg.edges.length > 0 ? cfg.edges : ["top", "right", "bottom", "left"]

    function setKey(key, value) { ShellState.set("geometry", "frameMusic." + key, value) }
    function toggleEdge(name) {
        const cur = card.edges.slice()
        const idx = cur.indexOf(name)
        if (idx >= 0) {
            if (cur.length <= 1) return
            cur.splice(idx, 1)
        } else {
            cur.push(name)
        }
        card.setKey("edges", cur)
    }
    function applyPreset(p) {
        ShellState.set("geometry", "frameMusic", Object.assign({}, card.cfg, p))   // one change, one undo
    }

    // the ready style in use, if every setting it chose is still as it left it
    readonly property string style: (card.presets.find(p => Object.keys(p.set).every(k => JSON.stringify(card.cfg[k]) === JSON.stringify(p.set[k]))) || { v: "" }).v

    readonly property var presets: [
        { v: "full", t: qsTr("FULL"), set: { edges: ["top", "right", "bottom", "left"], span: 1.0, depth: 142, taper: 0.0, join: "auto", material: "silk", shape: "flow", effect: "clean", effectStrength: 0.38, bodyOpacity: 0.32, crestStrength: 0.9, glow: 0.52 } },
        { v: "open", t: qsTr("OPEN"), set: { edges: ["left", "bottom", "right"], span: 1.0, depth: 164, taper: 0.0, join: "auto", material: "liquid", shape: "flow", effect: "caustic", effectStrength: 0.48, bodyOpacity: 0.34, crestStrength: 0.94, glow: 0.58 } },
        { v: "rails", t: qsTr("RAILS"), set: { edges: ["left", "right"], span: 0.86, depth: 190, taper: 0.2, join: "separate", material: "aurora", shape: "filament", effect: "afterglow", effectStrength: 0.44, bodyOpacity: 0.1, crestStrength: 1.12, glow: 0.74 } },
        { v: "horizon", t: qsTr("HORIZON"), set: { edges: ["bottom"], span: 0.88, depth: 188, taper: 0.18, join: "auto", material: "silk", shape: "ribbon", effect: "shimmer", effectStrength: 0.28, bodyOpacity: 0.2, crestStrength: 0.88, glow: 0.42 } },
        { v: "contour", t: qsTr("CONTOUR"), set: { edges: ["top", "right", "bottom", "left"], span: 1.0, depth: 128, taper: 0.0, join: "auto", material: "contour", shape: "flow", effect: "clean", effectStrength: 0.38, bodyOpacity: 0.03, crestStrength: 1.06, glow: 0.24 } }
    ]

    TacticalToggle {
        Layout.fillWidth: true
        settingsRow: true
        label: qsTr("Frame moves with music")
        checked: card.on
        settingFile: "geometry"
        settingPath: "frameMusic.enabled"
        onToggled: next => card.setKey("enabled", next)
    }

    ColumnLayout {
        visible: card.on
        Layout.fillWidth: true
        spacing: 8

        CustomizerLabel {
            visible: Theme.reducedMotion
            text: qsTr("Reduced motion is on, so the frame stays still.")
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; wrapMode: Text.Wrap; Layout.fillWidth: true
        }
        TacticalToggle {
            Layout.fillWidth: true
            settingsRow: true
            label: qsTr("Join the bar and the screen frame")
            checked: card.cfg.respectBars !== false
            settingFile: "geometry"
            settingPath: "frameMusic.respectBars"
            onToggled: next => card.setKey("respectBars", next)
        }
        TacticalToggle {
            Layout.fillWidth: true
            settingsRow: true
            label: qsTr("Preview without music")
            checked: Ui.frameMusicPreview          // lasts until this page closes; never saved
            onToggled: next => Ui.frameMusicPreview = next
            Component.onDestruction: Ui.frameMusicPreview = false
        }
        TacticalToggle {
            Layout.fillWidth: true
            settingsRow: true
            label: qsTr("React to the sound")
            checked: card.cfg.audioReactive !== false
            settingFile: "geometry"
            settingPath: "frameMusic.audioReactive"
            onToggled: next => card.setKey("audioReactive", next)
        }

        CustomizerFlowPicker {
            Layout.fillWidth: true
            label: qsTr("Ready styles")
            showLabel: true
            options: card.presets
            current: card.style
            settingFile: "geometry"; settingPath: "frameMusic.depth"   // every style has its own; the reset is FULL, not "off"
            resetAction: () => card.applyPreset(card.presets[0].set)
            onChose: v => card.applyPreset(card.presets.find(p => p.v === v).set)
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            CustomizerLabel { text: qsTr("On these edges"); color: Theme.text; font.pixelSize: Theme.sizeRead }
            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                Repeater {
                    model: ["top", "right", "bottom", "left"]
                    delegate: Rectangle {
                        id: eBtn
                        required property string modelData
                        readonly property string name: ({ top: qsTr("top"), right: qsTr("right"), bottom: qsTr("bottom"), left: qsTr("left") })[modelData]
                        readonly property bool active: card.edges.indexOf(modelData) >= 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        radius: Theme.corner(4)
                        color: eBtn.active ? Theme.signal : Theme.elevated
                        border.width: 1
                        border.color: eBtn.activeFocus ? Theme.text : eBtn.active ? Theme.signal : Theme.hairline
                        activeFocusOnTab: true
                        Accessible.role: Accessible.CheckBox
                        Accessible.name: qsTr("Swell on the %1 edge").arg(eBtn.name)
                        Accessible.checked: eBtn.active
                        Accessible.onPressAction: card.toggleEdge(eBtn.modelData)
                        Keys.onSpacePressed: card.toggleEdge(eBtn.modelData)
                        Keys.onReturnPressed: card.toggleEdge(eBtn.modelData)
                        Keys.onEnterPressed: card.toggleEdge(eBtn.modelData)
                        Text {
                            anchors.centerIn: parent
                            text: eBtn.name.toUpperCase()
                            color: eBtn.active ? Theme.base : Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.sizeXs
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: card.toggleEdge(eBtn.modelData)
                        }
                    }
                }
            }
        }

        CustomizerFlowPicker {
            Layout.fillWidth: true
            label: qsTr("Material")
            showLabel: true
            settingFile: "geometry"
            settingPath: "frameMusic.material"
            options: [{ v: "silk", t: qsTr("SILK") }, { v: "aurora", t: qsTr("AURORA") }, { v: "contour", t: qsTr("CONTOUR") }, { v: "liquid", t: qsTr("LIQUID") }]
            current: String(card.cfg.material || "silk")
            onChose: v => card.setKey("material", v)
        }

        CustomizerFlowPicker {
            Layout.fillWidth: true
            label: qsTr("Colours")
            showLabel: true
            settingFile: "geometry"
            settingPath: "frameMusic.colorMode"
            options: [{ v: "flow", t: qsTr("FLOW") }, { v: "spectrum", t: qsTr("SPECTRUM") }, { v: "pulse", t: qsTr("PULSE") }, { v: "static", t: qsTr("STATIC") }]
            current: String(card.cfg.colorMode || "flow")
            onChose: v => card.setKey("colorMode", v)
        }

        CustomizerPicker {
            Layout.fillWidth: true
            label: qsTr("When silent")
            showLabel: true
            settingFile: "geometry"
            settingPath: "frameMusic.idleMode"
            options: [{ v: "ambient", t: qsTr("GENTLE WAVE") }, { v: "hidden", t: qsTr("PLAIN FRAME") }]
            current: String(card.cfg.idleMode || "ambient")
            onChose: v => card.setKey("idleMode", v)
        }

        CustomizerMore {
            text: qsTr("Shape, effect and direction")
            CustomizerFlowPicker {
                Layout.fillWidth: true
                label: qsTr("Shape")
                showLabel: true
                settingFile: "geometry"
                settingPath: "frameMusic.shape"
                options: [{ v: "flow", t: qsTr("FLOW") }, { v: "ribbon", t: qsTr("RIBBON") }, { v: "cells", t: qsTr("CELLS") }, { v: "filament", t: qsTr("FILAMENT") }]
                current: String(card.cfg.shape || "flow")
                onChose: v => card.setKey("shape", v)
            }
            CustomizerFlowPicker {
                Layout.fillWidth: true
                label: qsTr("Effect")
                showLabel: true
                settingFile: "geometry"
                settingPath: "frameMusic.effect"
                options: [
                    { v: "clean", t: qsTr("CLEAN") }, { v: "shimmer", t: qsTr("SHIMMER") }, { v: "echo", t: qsTr("ECHO") },
                    { v: "prism", t: qsTr("PRISM") }, { v: "bloom", t: qsTr("BLOOM") }, { v: "caustic", t: qsTr("CAUSTIC") }, { v: "afterglow", t: qsTr("AFTERGLOW") }
                ]
                current: String(card.cfg.effect || "clean")
                onChose: v => card.setKey("effect", v)
            }
            CustomizerPicker {
                Layout.fillWidth: true
                label: qsTr("Corners between edges")
                showLabel: true
                settingFile: "geometry"
                settingPath: "frameMusic.join"
                options: [{ v: "auto", t: qsTr("JOINED") }, { v: "separate", t: qsTr("SEPARATE") }]
                current: String(card.cfg.join || "auto")
                onChose: v => card.setKey("join", v)
            }
            CustomizerPicker {
                Layout.fillWidth: true
                label: qsTr("Drawn")
                showLabel: true
                settingFile: "geometry"
                settingPath: "frameMusic.layer"
                options: [{ v: "bottom", t: qsTr("BELOW WINDOWS") }, { v: "top", t: qsTr("ABOVE WINDOWS") }]
                current: String(card.cfg.layer || "bottom")
                onChose: v => card.setKey("layer", v)
            }
            CustomizerPicker {
                Layout.fillWidth: true
                label: qsTr("Flow direction")
                showLabel: true
                settingFile: "geometry"
                settingPath: "frameMusic.flow"
                options: [{ v: "clockwise", t: qsTr("CLOCKWISE") }, { v: "counterclockwise", t: qsTr("COUNTERCLOCKWISE") }]
                current: String(card.cfg.flow || "clockwise")
                onChose: v => card.setKey("flow", v)
            }
            CustomizerFlowPicker {
                Layout.fillWidth: true
                label: qsTr("Listens most to")
                showLabel: true
                settingFile: "geometry"
                settingPath: "frameMusic.profile"
                options: [
                    { v: "flat", t: qsTr("FLAT") }, { v: "bass", t: qsTr("BASS") }, { v: "warm", t: qsTr("WARM") },
                    { v: "vocal", t: qsTr("VOCAL") }, { v: "treble", t: qsTr("TREBLE") }, { v: "smile", t: qsTr("SMILE") }
                ]
                current: String(card.cfg.profile || "flat")
                onChose: v => card.setKey("profile", v)
            }
        }
        CustomizerMore {
            text: qsTr("Fine-tune the movement and light")
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("How far it reaches in"); settingFile: "geometry"; settingPath: "frameMusic.depth"; from: 24; to: 420; step: 2; displayScale: 1; unit: "px"; value: Number(card.cfg.depth ?? 142); onMoved: v => card.setKey("depth", Math.round(v)) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Length along the edge"); settingFile: "geometry"; settingPath: "frameMusic.span"; from: 0.1; to: 1.0; step: 0.02; value: Number(card.cfg.span ?? 1.0); onMoved: v => card.setKey("span", v) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Place along the edge"); enabled: Number(card.cfg.span ?? 1.0) < 1; settingFile: "geometry"; settingPath: "frameMusic.position"; from: 0; to: 1; step: 0.02; value: Number(card.cfg.position ?? 0.5); onMoved: v => card.setKey("position", v) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Fade at the ends"); settingFile: "geometry"; settingPath: "frameMusic.taper"; from: 0; to: 0.5; step: 0.02; value: Number(card.cfg.taper ?? 0.0); onMoved: v => card.setKey("taper", v) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Corner softness"); settingFile: "geometry"; settingPath: "frameMusic.cornerBlend"; from: 0; to: 1; step: 0.02; value: Number(card.cfg.cornerBlend ?? 0.62); onMoved: v => card.setKey("cornerBlend", v) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Thickness"); settingFile: "geometry"; settingPath: "frameMusic.thickness"; from: 0.05; to: 0.7; step: 0.01; value: Number(card.cfg.thickness ?? 0.22); onMoved: v => card.setKey("thickness", v) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Detail"); settingFile: "geometry"; settingPath: "frameMusic.detail"; from: 0; to: 1; step: 0.02; value: Number(card.cfg.detail ?? 0.42); onMoved: v => card.setKey("detail", v) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Light inside"); settingFile: "geometry"; settingPath: "frameMusic.bodyOpacity"; from: 0; to: 1; step: 0.02; value: Number(card.cfg.bodyOpacity ?? 0.32); onMoved: v => card.setKey("bodyOpacity", v) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Line colour"); settingFile: "geometry"; settingPath: "frameMusic.crestStrength"; from: 0; to: 1.5; step: 0.02; value: Number(card.cfg.crestStrength ?? 0.9); onMoved: v => card.setKey("crestStrength", v) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Glow"); settingFile: "geometry"; settingPath: "frameMusic.glow"; from: 0; to: 1; step: 0.02; value: Number(card.cfg.glow ?? 0.52); onMoved: v => card.setKey("glow", v) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Glow spread"); settingFile: "geometry"; settingPath: "frameMusic.glowSpread"; from: 0; to: 1; step: 0.02; value: Number(card.cfg.glowSpread ?? 0.48); onMoved: v => card.setKey("glowSpread", v) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Effect strength"); settingFile: "geometry"; settingPath: "frameMusic.effectStrength"; from: 0; to: 1; step: 0.02; value: Number(card.cfg.effectStrength ?? 0.38); onMoved: v => card.setKey("effectStrength", v) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Swell strength"); settingFile: "geometry"; settingPath: "frameMusic.opacity"; from: 0.1; to: 1; step: 0.02; value: Number(card.cfg.opacity ?? 0.92); onMoved: v => card.setKey("opacity", v) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Sensitivity"); settingFile: "geometry"; settingPath: "frameMusic.sensitivity"; from: 0.2; to: 2.0; step: 0.05; value: Number(card.cfg.sensitivity ?? 1.0); onMoved: v => card.setKey("sensitivity", v) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Bass strength"); settingFile: "geometry"; settingPath: "frameMusic.bassDrive"; from: 0; to: 1.5; step: 0.02; value: Number(card.cfg.bassDrive ?? 0.88); onMoved: v => card.setKey("bassDrive", v) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Treble strength"); settingFile: "geometry"; settingPath: "frameMusic.trebleDrive"; from: 0; to: 1.5; step: 0.02; value: Number(card.cfg.trebleDrive ?? 0.68); onMoved: v => card.setKey("trebleDrive", v) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Beat glow"); settingFile: "geometry"; settingPath: "frameMusic.beatGlow"; from: 0; to: 1.5; step: 0.02; value: Number(card.cfg.beatGlow ?? 0.64); onMoved: v => card.setKey("beatGlow", v) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Motion speed"); settingFile: "geometry"; settingPath: "frameMusic.motionSpeed"; from: 0; to: 2.5; step: 0.05; value: Number(card.cfg.motionSpeed ?? 1.0); onMoved: v => card.setKey("motionSpeed", v) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Resting waviness"); settingFile: "geometry"; settingPath: "frameMusic.idleMotion"; from: 0; to: 1; step: 0.02; value: Number(card.cfg.idleMotion ?? 0.14); onMoved: v => card.setKey("idleMotion", v) }
        }
    }
}
