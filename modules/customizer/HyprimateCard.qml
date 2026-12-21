pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// HyprimateCard — native JustinBacher/hyprimate Hyprland plugin controls (window & workspace morphs).
CustomizerCard {
    id: card
    readonly property var hm: (ShellState.hypr && ShellState.hypr.hyprimate) || ({
        enabled: false, windowStyle: "liquid", windowOpen: true, windowClose: true,
        windowMove: true, openDuration: 450, closeDuration: 400, moveDuration: 300,
        workspaceEnabled: false, workspaceStyle: "rotation", workspaceDuration: 500,
        cubeVariant: "solid", lavaVariant: "crust_plates", swarmSprite: "spider", swarmSpeed: 1400
    })
    function setOpt(key, val) { Hypr.setHyprOption("hyprimate." + key, val) }

    title: qsTr("Window Animations (Hyprimate)")
    badge: card.hm.enabled ? qsTr("HYPRIMATE · ") + String(card.hm.windowStyle || "liquid").toUpperCase() : qsTr("OFF")
    description: qsTr("Native JustinBacher/hyprimate plugin for physical window open/close/move warps and 3D workspace transitions. Pauses automatically under Reduced motion. Requires hyprimate.so in ~/.local/lib/hyprland/plugins/.")

    GridLayout {
        Layout.fillWidth: true; columns: 2; rowSpacing: 4; columnSpacing: 8
        TacticalToggle { settingsRow: true; label: qsTr("Hyprimate plugin"); checked: card.hm.enabled === true; onToggled: on => card.setOpt("enabled", on) }
        TacticalToggle { settingsRow: true; label: qsTr("Workspace transitions"); enabled: card.hm.enabled === true; checked: card.hm.workspaceEnabled === true; onToggled: on => card.setOpt("workspaceEnabled", on) }
    }

    ColumnLayout {
        enabled: card.hm.enabled === true
        Layout.fillWidth: true; spacing: 8

        CustomizerFlowPicker {
            label: qsTr("Window style")
            options: [
                { v: "liquid", t: "LIQUID" },
                { v: "paper", t: "PAPER" },
                { v: "cloth", t: "CLOTH" },
                { v: "swarm", t: "SWARM" },
                { v: "bubble", t: "BUBBLE" },
                { v: "smoke", t: "SMOKE" },
                { v: "burn", t: "BURN · WIP" },
                { v: "construction", t: "BUILD · EXP" }
            ]
            current: card.hm.windowStyle || "liquid"
            onChose: v => card.setOpt("windowStyle", v)
        }

        GridLayout {
            Layout.fillWidth: true; columns: 3; rowSpacing: 4; columnSpacing: 8
            TacticalToggle { settingsRow: true; label: qsTr("Open"); checked: card.hm.windowOpen !== false; onToggled: on => card.setOpt("windowOpen", on) }
            TacticalToggle { settingsRow: true; label: qsTr("Close"); checked: card.hm.windowClose !== false; onToggled: on => card.setOpt("windowClose", on) }
            TacticalToggle { settingsRow: true; label: qsTr("Move"); checked: card.hm.windowMove !== false; onToggled: on => card.setOpt("windowMove", on) }
        }

        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Open speed"); from: 100; to: 2000; step: 25; unit: "ms"; displayScale: 1
                               value: Math.round(Number(card.hm.openDuration ?? 450)); onMoved: v => card.setOpt("openDuration", Math.round(v)) }
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Close speed"); from: 100; to: 2000; step: 25; unit: "ms"; displayScale: 1
                               value: Math.round(Number(card.hm.closeDuration ?? 400)); onMoved: v => card.setOpt("closeDuration", Math.round(v)) }
        }

        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: qsTr("Move speed"); from: 100; to: 1500; step: 25; unit: "ms"; displayScale: 1
                               value: Math.round(Number(card.hm.moveDuration ?? 300)); onMoved: v => card.setOpt("moveDuration", Math.round(v)) }
            CustomizerSlider { Layout.fillWidth: true; enabled: card.hm.workspaceEnabled === true; label: qsTr("Workspace speed"); from: 100; to: 2000; step: 25; unit: "ms"; displayScale: 1
                               value: Math.round(Number(card.hm.workspaceDuration ?? 500)); onMoved: v => card.setOpt("workspaceDuration", Math.round(v)) }
        }

        CustomizerFlowPicker {
            visible: card.hm.windowStyle === "swarm"
            label: qsTr("Swarm sprite")
            options: [
                { v: "spider", t: "SPIDER" },
                { v: "beetle", t: "BEETLE" },
                { v: "ant", t: "ANT" },
                { v: "bat", t: "BAT" },
                { v: "moth", t: "MOTH" }
            ]
            current: card.hm.swarmSprite || "spider"
            onChose: v => card.setOpt("swarmSprite", v)
        }

        CustomizerSlider {
            visible: card.hm.windowStyle === "swarm"
            Layout.fillWidth: true; label: qsTr("Swarm speed"); from: 300; to: 4000; step: 50; displayScale: 1
            value: Math.round(Number(card.hm.swarmSpeed ?? 1400)); onMoved: v => card.setOpt("swarmSpeed", Math.round(v))
        }

        CustomizerFlowPicker {
            enabled: card.hm.workspaceEnabled === true
            label: qsTr("Workspace style")
            options: [
                { v: "rotation", t: "ROTATION" },
                { v: "cube", t: "CUBE" },
                { v: "planet_hop", t: "PLANET HOP · WIP" },
                { v: "lava", t: "LAVA · WIP" }
            ]
            current: card.hm.workspaceStyle || "rotation"
            onChose: v => card.setOpt("workspaceStyle", v)
        }

        CustomizerFlowPicker {
            visible: card.hm.workspaceEnabled === true && card.hm.workspaceStyle === "cube"
            label: qsTr("Cube variant")
            options: [
                { v: "solid", t: "SOLID" },
                { v: "inside_out", t: "INSIDE OUT" }
            ]
            current: card.hm.cubeVariant || "solid"
            onChose: v => card.setOpt("cubeVariant", v)
        }

        CustomizerFlowPicker {
            visible: card.hm.workspaceEnabled === true && card.hm.workspaceStyle === "lava"
            label: qsTr("Lava variant")
            options: [
                { v: "crust_plates", t: "CRUST PLATES" },
                { v: "cooling_flow", t: "COOLING FLOW" },
                { v: "basalt_flow", t: "BASALT FLOW" },
                { v: "pahoehoe", t: "PAHOEHOE" }
            ]
            current: card.hm.lavaVariant || "crust_plates"
            onChose: v => card.setOpt("lavaVariant", v)
        }
    }
}
