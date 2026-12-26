pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// ActivityPillCard — BAR › NOTCH & PILL card for Dynamic Activity Pill configuration & event filters.
CustomizerCard {
    id: card
    property string barShape: "islands"
    readonly property bool isPillShape: barShape === "cutout" || barShape === "pill-only"
    readonly property bool live: isPillShape || ActivityService.enabled

    readonly property string visualiser: (ShellState.layout.activityPill || {}).visualiser || "off"
    readonly property bool hasNotch: !isPillShape && ["top", "bottom"].some(id => (ShellState.barNotches(id) || []).length > 0)

    title: qsTr("Activity pill")
    open: card.live
    badge: card.isPillShape ? qsTr("ALWAYS ON") : ActivityService.enabled ? qsTr("ON") : qsTr("OFF")
    description: qsTr("The middle of the bar opens for a moment to show music, alerts, volume, timers and more. On a bar with a notch, the notch itself grows. Point at it to keep it, right-click to send it away.")

    TacticalToggle {
        settingsRow: true
        visible: !card.isPillShape
        label: qsTr("Activity pill")
        checked: ActivityService.enabled
        onToggled: v => ShellState.set("layout", "activityPill.enabled", v)
    }
    TacticalToggle {
        settingsRow: true
        visible: card.isPillShape     // only a pill can lean; a notch and a panel stay put
        label: qsTr("Leans towards the pointer")
        checked: ActivityService.magneticLean
        onToggled: v => ShellState.set("layout", "activityPill.magneticLean", v)
    }
    TacticalToggle {
        settingsRow: true
        visible: card.live
        label: qsTr("Live lyrics")
        checked: (ShellState.layout.activityPill || {}).lyrics === true
        onToggled: v => ShellState.set("layout", "activityPill.lyrics", v)
    }
    CustomizerLabel { visible: card.live; text: qsTr("Music visualiser"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    CustomizerPicker {
        visible: card.live
        Layout.fillWidth: true
        label: qsTr("Music visualiser")
        settingFile: "layout"; settingPath: "activityPill.visualiser"
        options: [{ v: "off", t: "OFF" }, { v: "lightning", t: "LIGHTNING" }, { v: "storm", t: "GRAIN STORM" },
            // the desktop visualiser's own, under the names they have there (DesktopWidgetsCard)
            { v: "helix", t: "HELIX" }, { v: "radial", t: "HALO" }, { v: "horizon", t: "HORIZON" }, { v: "liquid", t: "LIQUID" },
            { v: "strands", t: "STRANDS" }, { v: "waves", t: "WAVES" }, { v: "bars", t: "BARS" }, { v: "mirror", t: "MIRROR" },
            { v: "led", t: "LED" }, { v: "spikes", t: "SPIKES" }, { v: "dots", t: "DOTS" }, { v: "scope", t: "SCOPE" }]
        current: card.visualiser
        onChose: v => ShellState.set("layout", "activityPill.visualiser", v)
    }
    CustomizerPicker {
        visible: card.live && !card.isPillShape && card.visualiser !== "off"     // a pill bar is as high as the bar
        Layout.fillWidth: true
        showLabel: true
        label: qsTr("Visualiser size")
        settingFile: "layout"; settingPath: "activityPill.visualiserSize"
        options: [{ v: "small", t: "SMALL" }, { v: "medium", t: "MEDIUM" }, { v: "large", t: "LARGE" }]
        current: (ShellState.layout.activityPill || {}).visualiserSize || "medium"
        onChose: v => ShellState.set("layout", "activityPill.visualiserSize", v)
    }
    TacticalToggle {
        settingsRow: true
        visible: card.live && card.hasNotch && card.visualiser !== "off"     // only a notch can stay open without covering the bar
        label: qsTr("Keep the notch open while music plays")
        checked: (ShellState.layout.activityPill || {}).visualiserStays !== false
        onToggled: v => ShellState.set("layout", "activityPill.visualiserStays", v)
    }
    CustomizerNote { visible: card.live && card.visualiser !== "off" && Theme.reducedMotion; text: qsTr("Resting while reduced motion is on.") }
    CustomizerLabel { visible: card.live; text: qsTr("Show it for"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    Flow {
        visible: card.live
        spacing: 4
        Layout.fillWidth: true
        Repeater {
            // "workspace" is not here: switching workspaces does not open the pill any more
            model: [{ v: "music", t: "MUSIC" }, { v: "notifications", t: "ALERTS" }, { v: "volume", t: "VOLUME" }, { v: "charging", t: "CHARGING" }, { v: "herdr", t: "AGENTS" },
                { v: "recording", t: "RECORDING" }, { v: "timer", t: "TIMERS" }, { v: "transfer", t: "SENDING FILES" }]
            delegate: CustomizerChoice {
                id: evChip
                required property var modelData
                Layout.fillWidth: false
                implicitWidth: Math.max(44, captionWidth + 14)
                implicitHeight: 24
                text: evChip.modelData.t
                active: ActivityService.hasEvent(evChip.modelData.v)
                onPicked: {
                    const cur = Array.isArray(ActivityService.events) ? ActivityService.events.slice() : []
                    const idx = cur.indexOf(evChip.modelData.v)
                    if (idx >= 0) cur.splice(idx, 1)
                    else cur.push(evChip.modelData.v)
                    ShellState.set("layout", "activityPill.events", cur)
                }
            }
        }
    }
    CustomizerSlider {
        visible: card.live
        label: qsTr("Stays for")
        from: 1000; to: 8000; step: 500
        displayScale: 0.001; unit: " s"
        value: ActivityService.holdMs
        Layout.fillWidth: true
        onMoved: v => ShellState.set("layout", "activityPill.holdMs", Math.round(v))
    }
}
