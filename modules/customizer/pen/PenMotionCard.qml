pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.customizer
import "../../../components/Spring.js" as Spring

// PenMotionCard — STYLE › MOTION, the one motion card (the old Theme › Motion picker merged in). Chameleon has no free stiffness/damping tokens: each motion preset sets a
// style (which picks the springs in components/Spring.js) and a speed factor (the duration scale). The graph plots
// exactly those springs.
CustomizerCard {
    id: card
    required property var ctx
    readonly property var springs: Spring.preset(Theme.motionStyle)
    function ratio(s) { return s[1] / (2 * Math.sqrt(s[0])) }
    function line(name, s) { return name + "  k " + Math.round(s[0]) + "  c " + s[1].toFixed(1) + "  ζ " + card.ratio(s).toFixed(2) }

    title: "Motion"
    badge: Theme.reducedMotion ? "REDUCED" : Theme.motionName.toUpperCase() + " · ×" + Number(Theme.motionPreset.speed).toFixed(2)
    description: "The preset sets the spring style and the duration scale; the graph plots it (accent: open, grey: close). Reduced motion shortens Chameleon transitions. Hyprland window animations are in WINDOWS."

    CustomizerPicker {
        options: [ { v: "m3", t: "M3" }, { v: "snappy", t: "SNAPPY" }, { v: "fluid", t: "FLUID" }, { v: "bouncy", t: "BOUNCY" },
                   { v: "smooth", t: "SMOOTH" }, { v: "fade", t: "FADE" }, { v: "pop", t: "POP" }, { v: "zoom", t: "ZOOM" } ]
        current: Theme.motionName
        onChose: v => card.ctx.risky("Motion " + String(v).toUpperCase(), () => ShellState.set("theme", "motion", v))
    }
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: "Reduced motion"
        checked: Theme.reducedMotion
        onToggled: on => ShellState.set("theme", "reducedMotion", on)
    }
    SpringGraph { id: graph; Layout.fillWidth: true }
    CustomizerLabel {
        Layout.fillWidth: true
        text: card.line("OPEN ", card.springs.open) + "  ·  90% " + graph.msText(graph.open90Ms) + " MS"
        color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium
        elide: Text.ElideRight
    }
    CustomizerLabel {
        Layout.fillWidth: true
        text: card.line("CLOSE", card.springs.close) + "  ·  90% " + graph.msText(graph.close90Ms) + " MS"
        color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium
        elide: Text.ElideRight
    }
}
