pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// MonitorProfilePicker — per-monitor layout overrides (layout.screenProfiles.<output>) in SYS.CFG → BAR.
CustomizerCard {
    id: root
    title: qsTr("Monitors")
    advanced: true
    badge: selectedOutput ? selectedOutput : qsTr("ALL MONITORS")
    description: qsTr("Pick a monitor to give its bar its own shape, density, height and gap. Everything else follows the settings for all monitors.")

    property string selectedOutput: ""
    readonly property var screens: Quickshell.screens || []
    readonly property var prof: selectedOutput ? ShellState.screenProfile(selectedOutput) : ({})

    function setProf(key, val) {
        if (!selectedOutput) return
        ShellState.set("layout", "screenProfiles." + selectedOutput + "." + key, val)
    }
    function setEnabled(on) {
        if (!selectedOutput) return
        ShellState.set("layout", "screenProfiles." + selectedOutput + ".barEnabled", on ? undefined : false)
        ShellState.set("layout", "screenProfiles." + selectedOutput + ".enabled", undefined)
    }

    Flow {
        Layout.fillWidth: true
        spacing: 4
        CustomizerChoice {
            text: qsTr("ALL MONITORS")
            width: Math.max(44, captionWidth + 16)     // a Flow gives no width
            active: root.selectedOutput === ""
            onPicked: root.selectedOutput = ""
        }
        Repeater {
            model: root.screens
            delegate: CustomizerChoice {
                required property var modelData
                readonly property string outName: modelData ? String(modelData.name || "") : ""
                text: outName || "?"
                width: Math.max(44, captionWidth + 16)
                active: root.selectedOutput === outName
                onPicked: root.selectedOutput = outName
            }
        }
    }

    ColumnLayout {
        visible: root.selectedOutput !== ""
        Layout.fillWidth: true
        spacing: 8

        TacticalToggle {
            settingsRow: true
            label: qsTr("Bar enabled on %1").arg(root.selectedOutput)
            checked: root.prof.barEnabled !== false && root.prof.enabled !== false
            onToggled: v => root.setEnabled(v)
            resetAction: () => root.setEnabled(true)
        }

        CustomizerPicker {
            showLabel: true
            label: qsTr("Monitor bar shape")
            options: [
                { v: "", t: "SAME AS ALL" }, { v: "frameless", t: "FRAMELESS" }, { v: "islands", t: "ISLANDS" }, { v: "pill", t: "PILL" },
                { v: "notch", t: "NOTCH" }, { v: "full", t: "FULL" }, { v: "cutout", t: "CUTOUT" }, { v: "pill-only", t: "PILL ONLY" }
            ]
            current: root.prof.barShape || ""
            onChose: v => root.setProf("barShape", v || undefined)
        }

        CustomizerPicker {
            showLabel: true
            label: qsTr("Monitor density")
            options: [ { v: "", t: "SAME AS ALL" }, { v: "icon", t: "ICON" }, { v: "compact", t: "COMPACT" }, { v: "full", t: "FULL" } ]
            current: root.prof.density || ""
            onChose: v => root.setProf("density", v || undefined)
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            CustomizerSlider {
                Layout.fillWidth: true; label: qsTr("Height")
                from: 22; to: 46; step: 1; unit: "px"; displayScale: 1
                value: root.prof.height !== undefined ? Number(root.prof.height) : Number(ShellState.bar("top").height ?? 30)
                onMoved: v => root.setProf("height", Math.round(v))
            }
            CustomizerSlider {
                Layout.fillWidth: true; label: qsTr("Gap around the bar")
                from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                value: root.prof.gapsOut !== undefined ? Number(root.prof.gapsOut) : Number(ShellState.bar("top").gapsOut ?? 6)
                onMoved: v => root.setProf("gapsOut", Math.round(v))
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Item { Layout.fillWidth: true }
            CustomizerChoice {
                text: qsTr("↺ RESET MONITOR")
                active: false
                onPicked: ShellState.set("layout", "screenProfiles." + root.selectedOutput, undefined)
            }
        }
    }
}
