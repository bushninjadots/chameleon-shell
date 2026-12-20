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

    title: qsTr("Activity pill")
    open: card.live
    badge: card.isPillShape ? qsTr("ALWAYS ON") : ActivityService.enabled ? qsTr("ON") : qsTr("OFF")
    description: qsTr("Transform the center pill temporarily for music, alerts, volume, timers, recording, transfers, or waiting agents.")

    TacticalToggle {
        settingsRow: true
        visible: !card.isPillShape
        label: qsTr("Dynamic activity pill")
        checked: ActivityService.enabled
        onToggled: v => ShellState.set("layout", "activityPill.enabled", v)
    }
    TacticalToggle {
        settingsRow: true
        visible: card.live
        label: qsTr("Magnetic lean")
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
    CustomizerLabel { visible: card.live; text: qsTr("ACTIVITY EVENTS"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    Flow {
        visible: card.live
        spacing: 4
        Layout.fillWidth: true
        Repeater {
            model: ["music", "notifications", "volume", "charging", "workspace", "herdr", "recording", "timer", "transfer"]
            delegate: CustomizerChoice {
                id: evChip
                required property string modelData
                TextMetrics { id: evTm; font.family: Theme.font; font.pixelSize: Theme.sizeSm; text: evChip.modelData.toUpperCase() }
                Layout.fillWidth: false
                implicitWidth: Math.max(44, Math.ceil(evTm.advanceWidth) + 14)
                implicitHeight: 24
                text: evChip.modelData.toUpperCase()
                active: ActivityService.hasEvent(evChip.modelData)
                onPicked: {
                    const cur = Array.isArray(ActivityService.events) ? ActivityService.events.slice() : []
                    const idx = cur.indexOf(evChip.modelData)
                    if (idx >= 0) cur.splice(idx, 1)
                    else cur.push(evChip.modelData)
                    ShellState.set("layout", "activityPill.events", cur)
                }
            }
        }
    }
    CustomizerSlider {
        visible: card.live
        label: qsTr("Pill hold time")
        from: 1000; to: 8000; step: 500
        displayScale: 1; unit: " ms"
        value: ActivityService.holdMs
        Layout.fillWidth: true
        onMoved: v => ShellState.set("layout", "activityPill.holdMs", Math.round(v))
    }
}
