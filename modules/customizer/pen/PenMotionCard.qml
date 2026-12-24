pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.customizer
import "../../../components/Spring.js" as Spring

// PenMotionCard — THEME › MOTION, the one motion card (the old Theme › Motion picker merged in). Chameleon has no free stiffness/damping tokens: each motion preset sets a
// style (which picks the springs in components/Spring.js) and a speed factor (the duration scale). The graph plots
// exactly those springs.
CustomizerCard {
    id: card
    required property var ctx
    readonly property var springs: Spring.preset(Theme.motionSpring)
    // what the current preset does to a surface growing out of the bar (Theme.revealOpacity / revealScale, Spring.js)
    readonly property var styleCopy: ({
        m3: "Panels slide out of the bar and stop right in place.",
        snappy: "Slides like M3, a third faster.",
        fluid: "Slides like M3, a little slower.",
        bouncy: "Slides out, springs a little past its place, then settles.",
        smooth: "Slides like M3, but takes the longest.",
        fade: "Fades in where it stands, without sliding.",
        pop: "Grows from small to full size while it fades in, with a little spring.",
        zoom: "Shrinks slightly into place while it fades in."
    })
    function ratio(s) { return s[1] / (2 * Math.sqrt(s[0])) }
    function line(name, s) { return name + "  k " + Math.round(s[0]) + "  c " + s[1].toFixed(1) + "  ζ " + card.ratio(s).toFixed(2) }

    title: "Motion"
    badge: Theme.reducedMotion ? "REDUCED" : Theme.motionName.toUpperCase()
    description: "How panels open and close. The graph shows the movement: the accent line is opening, the grey one closing. Reduced motion makes everything appear at once."

    CustomizerPicker {
        showLabel: true
        label: qsTr("Motion style")
        options: [ { v: "m3", t: "M3" }, { v: "snappy", t: "SNAPPY" }, { v: "fluid", t: "FLUID" }, { v: "bouncy", t: "BOUNCY" },
                   { v: "smooth", t: "SMOOTH" }, { v: "fade", t: "FADE" }, { v: "pop", t: "POP" }, { v: "zoom", t: "ZOOM" } ]
        current: Theme.motionName
        // set directly, like Reduced motion: a motion preset is not destructive, so no 10 s auto-revert toast
        onChose: v => ShellState.set("theme", "motion", v)
    }
    CustomizerLabel {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: Theme.reducedMotion ? "Reduced motion: every surface appears and leaves at once." : (card.styleCopy[Theme.motionName] || "")
        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
    }
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: "Reduced motion"
        checked: Theme.reducedMotion
        onToggled: on => ShellState.set("theme", "reducedMotion", on)
    }
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: "Reduced motion also stops window animations"
        checked: ((ShellState.hypr || {}).animations || {}).followReducedMotion !== false
        // Hyprland gets your WINDOWS animation setting back when Reduced motion turns off (services/Hypr.qml calmWindows)
        onToggled: on => ShellState.set("hypr", "animations.followReducedMotion", on)
    }
    SpringGraph { id: graph; Layout.fillWidth: true }
    CustomizerMore {
        text: qsTr("Spring numbers")
        CustomizerLabel {
            Layout.fillWidth: true
            text: card.line("OPEN ", card.springs.open) + "  ·  90% " + graph.readout(graph.open90Ms)
            color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium
            wrapMode: Text.WordWrap
        }
        CustomizerLabel {
            Layout.fillWidth: true
            text: card.line("CLOSE", card.springs.close) + "  ·  90% " + graph.readout(graph.close90Ms)
            color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium
            wrapMode: Text.WordWrap
        }
    }
}
