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
    InkOffNote {}
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: "Ink when a window opens or closes"
        enabled: !InkLevel.plain
        checked: (ShellState.theme || {}).windowInk !== false
        // modules/WindowInk.qml: the Inkform orb assembles a window's outline as it opens and gathers it in as it closes
        onToggled: on => ShellState.set("theme", "windowInk", on)
    }
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: "Window ink: use the app icon's own colours"
        enabled: !InkLevel.plain && (ShellState.theme || {}).windowInk !== false
        checked: (ShellState.theme || {}).windowInkOriginal === true
        // off: the app icon the ink forms is drawn in Matugen colours; on: in the icon's original colours
        onToggled: on => ShellState.set("theme", "windowInkOriginal", on)
    }
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: "Window ink: also when a window moves or floats"
        enabled: !InkLevel.plain && (ShellState.theme || {}).windowInk !== false
        checked: (ShellState.theme || {}).windowInkMove !== false
        onToggled: on => ShellState.set("theme", "windowInkMove", on)
    }
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: "Window ink: also when the workspace changes"
        enabled: !InkLevel.plain && (ShellState.theme || {}).windowInk !== false
        checked: (ShellState.theme || {}).windowInkWorkspace !== false
        onToggled: on => ShellState.set("theme", "windowInkWorkspace", on)
    }
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: "Moving chameleon in new terminals (fastfetch)"
        enabled: !Theme.reducedMotion
        checked: (ShellState.theme || {}).fetchAnim !== false
        // integrations/dropdown/cham-fetch.py: off shows only the still Cheshire frame in new terminals
        onToggled: on => ShellState.set("theme", "fetchAnim", on)
    }
    SpringGraph { id: graph; Layout.fillWidth: true }
    CustomizerDisclosure { id: springRow; text: qsTr("Spring numbers") }
    CustomizerLabel {
        Layout.fillWidth: true
        visible: springRow.open
        text: card.line("OPEN ", card.springs.open) + "  ·  90% " + graph.readout(graph.open90Ms)
        color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium
        wrapMode: Text.WordWrap
    }
    CustomizerLabel {
        Layout.fillWidth: true
        visible: springRow.open
        text: card.line("CLOSE", card.springs.close) + "  ·  90% " + graph.readout(graph.close90Ms)
        color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium
        wrapMode: Text.WordWrap
    }
}
