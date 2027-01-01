pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.customizer
import "../bar/ModuleCatalog.js" as Catalog

// Inspector tab for Expander modules: triggers, direction, pocket/glyph styling, event peeks, timing/width, and child membership.
ColumnLayout {
    id: tab

    required property string mk
    required property string bid
    required property var ov
    required property var editor

    readonly property var expMods: Array.isArray(ov.modules) ? ov.modules : []
    readonly property var expEvents: Array.isArray(ov.peekOnEvents) ? ov.peekOnEvents : []

    readonly property real expanderSpan: Catalog.isVerticalBar(tab.bid) ? (tab.editor.screenNow?.height || 0) : (tab.editor.screenNow?.width || 0)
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
        EditorLabel { text: "Opens on"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.preferredWidth: 64 }
        Repeater {
            model: [ { v: "hover", t: "HOVER" }, { v: "click", t: "CLICK" }, { v: "hover+click", t: "HOVER + PIN" }, { v: "event", t: "EVENT" } ]
            EditorChip { required property var modelData; text: modelData.t; active: (tab.ov.trigger || "hover+click") === modelData.v; onPicked: ShellState.setModule(tab.mk, "trigger", modelData.v) }
        }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 4
        EditorLabel { text: "Slides"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.preferredWidth: 64 }
        Repeater {
            model: Catalog.expanderDirections
            EditorChip { required property var modelData; text: modelData.t; active: (tab.ov.direction || "left") === modelData.v; onPicked: ShellState.setModule(tab.mk, "direction", modelData.v) }
        }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 4
        EditorLabel { text: "Button"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.preferredWidth: 64 }
        Repeater {
            model: [ { v: "chevrons", t: "‹›" }, { v: "plus", t: "+" }, { v: "dots", t: "::" }, { v: "count", t: "+N" }, { v: "custom", t: "TEXT" } ]
            EditorChip { required property var modelData; text: modelData.t; active: (tab.ov.glyph || "chevrons") === modelData.v; onPicked: ShellState.setModule(tab.mk, "glyph", modelData.v) }
        }
        EditorChip { text: Ui.previewExpanderKey === tab.mk ? "● Open" : "Preview"; active: Ui.previewExpanderKey === tab.mk; onPicked: Ui.previewExpanderKey = (Ui.previewExpanderKey === tab.mk ? "" : tab.mk) }
    }
    Rectangle {
        radius: Theme.corner(4)
        visible: tab.ov.glyph === "custom"
        Layout.fillWidth: true; implicitHeight: 24
        color: Theme.base; border.width: 1
        border.color: customLabelInput.activeFocus ? Theme.signal : Theme.outline
        TextInput {
            id: customLabelInput
            property bool edited: false
            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
            verticalAlignment: TextInput.AlignVCenter
            text: tab.ov.customLabel || "AUX"
            color: Theme.text; selectionColor: Theme.signal; selectedTextColor: Theme.base
            font.family: Theme.font; font.pixelSize: Theme.sizeRead
            activeFocusOnTab: true; clip: true
            Accessible.role: Accessible.EditableText
            Accessible.name: qsTr("Folding group button text")
            onTextEdited: edited = true
            onEditingFinished: if (edited) {
                edited = false
                ShellState.setModule(tab.mk, "customLabel", text.trim() || undefined)
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 4
        EditorLabel { text: "Opened"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.preferredWidth: 64 }
        EditorChip { text: "Part of the bar"; active: (tab.ov.panelStyle || "inherit") === "inherit"; onPicked: ShellState.setModule(tab.mk, "panelStyle", "inherit") }
        EditorChip { text: "Own background"; active: tab.ov.panelStyle === "detached"; onPicked: ShellState.setModule(tab.mk, "panelStyle", "detached") }
        EditorChip { text: "Count"; active: tab.ov.showCount !== false; onPicked: ShellState.setModule(tab.mk, "showCount", tab.ov.showCount === false) }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 4
        EditorLabel { text: "Show on"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.preferredWidth: 64 }
        Repeater {
            model: [ { v: "notifications", t: "ALERTS" }, { v: "volume", t: "VOLUME" }, { v: "music", t: "MUSIC" }, { v: "workspace", t: "SPACES" } ]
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
        CustomizerSlider { Layout.fillWidth: true; label: "Stays open after an event"; from: 500; to: 6000; step: 100; unit: "ms"; displayScale: 1
                           value: Number(tab.ov.peekHoldMs ?? 2600)
                           onMoved: v => ShellState.setModule(tab.mk, "peekHoldMs", v) }
        RowLayout {
            Layout.fillWidth: true; spacing: 6
            CustomizerSlider { Layout.fillWidth: true; label: "Widest size"; from: 140; to: 520; step: 10; unit: "px"; displayScale: 1
                               value: Catalog.expanderWidth(tab.expanderSpan, tab.ov.direction, tab.ov.maxWidth)
                               onMoved: v => ShellState.setModule(tab.mk, "maxWidth", v) }
            EditorChip { text: "Auto"; Layout.fillWidth: false; implicitWidth: 46; active: tab.ov.maxWidth === undefined
                         onPicked: ShellState.resetModule(tab.mk, "maxWidth") }
        }
    }
    EditorLabel { text: "Modules inside the group (" + tab.expMods.length + ")"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    Flow {
        Layout.fillWidth: true; spacing: 3
        Repeater {
            model: Catalog.keys()
            EditorChip {
                id: emChip; required property string modelData
                text: tab.editor.labelOf(modelData)
                active: tab.expMods.indexOf(modelData) >= 0
                width: captionWidth + 14; height: implicitHeight
                onPicked: ShellState.toggleExpanderModule(tab.bid, tab.mk, emChip.modelData, true)
            }
        }
    }
}
