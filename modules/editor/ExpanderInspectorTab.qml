pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.customizer

// Inspector tab for Expander modules: triggers, direction, pocket/glyph styling, event peeks, timing/width, and child membership.
ColumnLayout {
    id: tab

    required property string mk
    required property string bid
    required property var ov
    required property var editor

    readonly property var expMods: Array.isArray(ov.modules) ? ov.modules : []
    readonly property var expEvents: Array.isArray(ov.peekOnEvents) ? ov.peekOnEvents : []

    spacing: 6

    function toggleEvent(ev) {
        const list = expEvents.slice()
        const idx = list.indexOf(ev)
        if (idx >= 0) list.splice(idx, 1)
        else list.push(ev)
        ShellState.setModule(mk, "peekOnEvents", list)
    }

    RowLayout {
        Layout.fillWidth: true; spacing: 4
        EditorLabel { text: "TRIGGER"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 64 }
        Repeater {
            model: [ { v: "hover", t: "HOVER" }, { v: "click", t: "CLICK" }, { v: "hover+click", t: "HOV+PIN" }, { v: "event", t: "EVENT" } ]
            EditorChip { required property var modelData; text: modelData.t; active: (tab.ov.trigger || "hover+click") === modelData.v; onPicked: ShellState.setModule(tab.mk, "trigger", modelData.v) }
        }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 4
        EditorLabel { text: "SLIDE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 64 }
        Repeater {
            model: [ { v: "left", t: "← L" }, { v: "right", t: "R →" }, { v: "both", t: "↔ BOTH" }, { v: "shelf", t: "↕ SHELF" } ]
            EditorChip { required property var modelData; text: modelData.t; active: (tab.ov.direction || "left") === modelData.v; onPicked: ShellState.setModule(tab.mk, "direction", modelData.v) }
        }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 4
        EditorLabel { text: "GLYPH"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 64 }
        Repeater {
            model: [ { v: "chevrons", t: "‹›" }, { v: "plus", t: "+" }, { v: "dots", t: "::" }, { v: "count", t: "+N" }, { v: "custom", t: "TXT" } ]
            EditorChip { required property var modelData; text: modelData.t; active: (tab.ov.glyph || "chevrons") === modelData.v; onPicked: ShellState.setModule(tab.mk, "glyph", modelData.v) }
        }
        EditorChip { text: Ui.previewExpanderKey === tab.mk ? "● OPEN" : "PREVIEW"; active: Ui.previewExpanderKey === tab.mk; onPicked: Ui.previewExpanderKey = (Ui.previewExpanderKey === tab.mk ? "" : tab.mk) }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 4
        EditorLabel { text: "POCKET"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 64 }
        EditorChip { text: "INHERIT"; active: (tab.ov.panelStyle || "inherit") === "inherit"; onPicked: ShellState.setModule(tab.mk, "panelStyle", "inherit") }
        EditorChip { text: "DETACHED"; active: tab.ov.panelStyle === "detached"; onPicked: ShellState.setModule(tab.mk, "panelStyle", "detached") }
        EditorChip { text: "COUNT"; active: tab.ov.showCount !== false; onPicked: ShellState.setModule(tab.mk, "showCount", tab.ov.showCount === false) }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 4
        EditorLabel { text: "SHOW ON"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 64 }
        Repeater {
            model: [ { v: "notifications", t: "NOTIF" }, { v: "volume", t: "VOL" }, { v: "music", t: "MUSIC" }, { v: "workspace", t: "WS" } ]
            EditorChip { required property var modelData; text: modelData.t; active: tab.expEvents.indexOf(modelData.v) >= 0; onPicked: tab.toggleEvent(modelData.v) }
        }
    }
    CustomizerCard {
        title: "Advanced timing & width"
        open: false
        CustomizerSlider { Layout.fillWidth: true; label: "Open delay"; from: 0; to: 800; step: 20; unit: "ms"; displayScale: 1
                           value: tab.ov.openDelayMs !== undefined ? Number(tab.ov.openDelayMs) : 80
                           onMoved: v => ShellState.setModule(tab.mk, "openDelayMs", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Close delay"; from: 150; to: 3000; step: 50; unit: "ms"; displayScale: 1
                           value: tab.ov.closeDelayMs !== undefined ? Number(tab.ov.closeDelayMs) : 550
                           onMoved: v => ShellState.setModule(tab.mk, "closeDelayMs", v) }
        RowLayout {
            Layout.fillWidth: true; spacing: 6
            CustomizerSlider { Layout.fillWidth: true; label: "Max width"; from: 140; to: 520; step: 10; unit: "px"; displayScale: 1
                               value: tab.ov.maxWidth !== undefined ? Number(tab.ov.maxWidth) : 320
                               onMoved: v => ShellState.setModule(tab.mk, "maxWidth", v) }
            EditorChip { text: "AUTO"; Layout.fillWidth: false; implicitWidth: 46; active: tab.ov.maxWidth === undefined
                         onPicked: ShellState.resetModule(tab.mk, "maxWidth") }
        }
    }
    EditorLabel { text: "MODULES INSIDE EXPANDER (" + tab.expMods.length + ")"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
    Flow {
        Layout.fillWidth: true; spacing: 3
        Repeater {
            model: tab.editor.allKeys
            EditorChip {
                id: emChip; required property string modelData
                text: tab.editor.labelOf(modelData)
                active: tab.expMods.indexOf(modelData) >= 0
                width: text.length * 7 + 12; height: implicitHeight
                onPicked: ShellState.toggleExpanderModule(tab.bid, tab.mk, emChip.modelData, true)
            }
        }
    }
}
