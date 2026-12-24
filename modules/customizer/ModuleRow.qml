pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../bar/ModuleCatalog.js" as Catalog
import "../bar/PillStyle.js" as Pill

// ModuleRow — one placed bar module in SYS.CFG → BAR → MODULES. The header is always built; the settings
// body lives behind a Loader that only instantiates it while the row is expanded, so every collapsed row
// costs just its header (no Repeaters, no ModuleOptions, no sliders).
ColumnLayout {
    id: row
    required property var tab            // the BarDecalsTab that owns the module list
    required property string barId       // "top" … "right", or "corner"
    required property string mk          // module instance key: "top.right.pinned" | "top.notch0.clock"
    required property string key         // module type: "pinned", "player", ...
    required property string section     // "left" | "center" | "right" | "notch<i>"
    required property bool parked        // the prism replaces the CENTRE list, so this row is not drawn on the bar

    // the "all modules" row: the same controls, written to every module of this bar, or to every module there is
    property bool all: false
    property string reach: "bar"         // "bar" | "every"
    readonly property var targets: row.all ? Pill.targets(ShellState.layout, row.barId, row.reach) : [row.mk]
    function put(patch) {
        const own = {}
        for (const k in patch) own[k] = patch[k] === "" ? undefined : patch[k]
        if (own.split && !row.all) row.tab.splitModule(row.mk, own)
        else if (!row.all) ShellState.setModuleMany(row.mk, own)
        else row.tab.styleAll(row.targets, own, row.reach)
    }
    readonly property var ov: row.all ? Pill.common(ShellState.layout.moduleOverrides, row.targets) : (ShellState.layout.moduleOverrides || {})[mk] || {}
    readonly property bool isSplit: ov.split === true || Boolean(ov.attach && ov.attach !== "inherit")
    readonly property string curAttach: ov.attach || "inherit"
    readonly property string styleBar: barId !== "corner" ? barId : section.charAt(0) === "b" ? "bottom" : "top"   // a corner takes the look of the bar beside it
    readonly property var can: Pill.styleControls(barId, section, ov, k => ShellState.resolve(row.styleBar, row.mk, k))
    readonly property bool hasOv: Object.keys(ov).length > 0
    readonly property real expanderSpan: Catalog.isVerticalBar(barId) ? (tab.ctx.screenNow?.height || 0) : (tab.ctx.screenNow?.width || 0)
    function styleValue(k, fallback) { return Number(ShellState.resolve(row.styleBar, row.mk, k) ?? fallback) }
    readonly property bool expanded: tab.expandedModKey === mk
    readonly property bool isBay: String(section).indexOf("notch") === 0
    readonly property string sectionLabel: isBay ? "N" + (Number(String(section).slice(5)) + 1) : barId === "corner" ? section.toUpperCase() : section.charAt(0).toUpperCase()
    opacity: parked ? 0.5 : 1
    Layout.fillWidth: true; spacing: 4

    GridLayout {                             // the buttons drop to their own line when the name would not fit beside them
        Layout.fillWidth: true; columnSpacing: 3; rowSpacing: 3
        columns: nameRow.implicitWidth + modeRow.implicitWidth + columnSpacing <= width ? 2 : 1
        RowLayout {
            id: nameRow
            Layout.fillWidth: true; spacing: 3
            Rectangle {
                radius: Theme.corner(3)
                visible: !row.all
                Layout.preferredWidth: row.sectionLabel.length > 1 ? 20 : 15; Layout.preferredHeight: 17; color: Theme.base; border.width: 1; border.color: Theme.hairline
                CustomizerLabel { anchors.centerIn: parent; text: row.sectionLabel; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            }
            CustomizerLabel {
                text: row.all ? qsTr("ALL MODULES AT ONCE") : row.tab.modLabel(row.key) + (row.hasOv ? "*" : "")
                color: row.isSplit || row.all ? Theme.text : Theme.textSecondary
                font.pixelSize: Theme.sizeRead; Layout.fillWidth: true; elide: Text.ElideRight
            }
        }
        RowLayout {
            id: modeRow
            Layout.alignment: Qt.AlignRight; spacing: 3
            CustomizerChoice {
                visible: row.can.split && !row.all; hint: row.isSplit ? "Put it back with the others" : "Give it its own island"
                text: "SPLIT"; active: row.isSplit; Layout.fillWidth: false; implicitWidth: 40; implicitHeight: 24
                onPicked: row.isSplit ? ShellState.setModuleMany(row.mk, { split: undefined, attach: undefined }) : row.tab.splitModule(row.mk, { split: true })
            }
            CustomizerChoice { text: row.expanded ? "▴" : "✎"; hint: row.all ? qsTr("Shape, border, colours and fill for all of them") : qsTr("Change this module"); active: row.expanded; Layout.fillWidth: false; implicitWidth: 22; implicitHeight: 24; onPicked: row.tab.expandedModKey = row.expanded ? "" : row.mk }
        }
    }

    // The body reads only this row's required properties (through `row`), never a parent item's ad-hoc
    // properties: the Component/ Loader boundary would break those lookups.
    Loader {
        id: bodyLoader
        Layout.fillWidth: true
        active: row.expanded
        asynchronous: true
        visible: active
        sourceComponent: bodyComponent
    }

    Component {
        id: bodyComponent
        Rectangle {
            width: row.width
            implicitHeight: mEditCol.implicitHeight + 12
            color: "transparent"
            ColumnLayout {
                id: mEditCol; x: 6; y: 6; width: parent.width - 12; spacing: 4
                CustomizerPicker {
                    visible: row.all
                    showLabel: true
                    label: qsTr("Change")
                    options: [{ v: "bar", t: row.barId === "corner" ? qsTr("THE CORNERS") : qsTr("THIS BAR") }, { v: "every", t: qsTr("EVERY BAR AND CORNER") }]
                    current: row.reach
                    onChose: v => row.reach = v
                }
                ModuleOptions { Layout.fillWidth: true; key: row.key; mk: row.mk; ov: row.ov }
                CustomizerFlowPicker {
                    showLabel: true
                    label: row.isSplit ? qsTr("Island background") : qsTr("Module fill")
                    options: [{ v: "", t: qsTr("Same as bar") }].concat(Catalog.styleOptions.fill.slice(1))
                    current: row.ov.fill || ""; onChose: v => row.put({ fill: v })
                }
                IslandBackgrounds { visible: !row.all && supported.includes(row.key); barId: row.barId; moduleKey: row.mk }
                // Expander-specific configuration when this module is an expander*
                ColumnLayout {
                    id: expCol
                    visible: ShellState.isExpanderKey(row.key)
                    Layout.fillWidth: true; spacing: 4
                    readonly property var expMods: Array.isArray(row.ov.modules) ? row.ov.modules : []
                    readonly property var expEvents: Array.isArray(row.ov.peekOnEvents) ? row.ov.peekOnEvents : []
                    RowLayout {
                        Layout.fillWidth: true; spacing: 4
                        CustomizerLabel { text: "Folding group · " + expCol.expMods.length + (expCol.expMods.length === 1 ? " module" : " modules"); color: Theme.text; font.pixelSize: Theme.sizeRead; Layout.fillWidth: true }
                        CustomizerChoice {
                            text: Ui.previewExpanderKey === row.mk ? "● PREVIEWING" : "PREVIEW OPEN"
                            active: Ui.previewExpanderKey === row.mk
                            Layout.fillWidth: false; implicitWidth: 88; implicitHeight: 24
                            onPicked: Ui.previewExpanderKey = (Ui.previewExpanderKey === row.mk ? "" : row.mk)
                        }
                    }
                    CustomizerPicker {
                        showLabel: true
                        label: qsTr("Opens on")
                        options: [ { v: "hover", t: "HOVER" }, { v: "click", t: "CLICK" }, { v: "hover+click", t: "HOVER, CLICK PINS" }, { v: "event", t: "EVENT" } ]
                        current: row.ov.trigger || "hover+click"
                        onChose: v => ShellState.setModule(row.mk, "trigger", v)
                    }
                    CustomizerPicker {
                        showLabel: true
                        label: qsTr("Slides out to the")
                        options: Catalog.expanderDirections
                        current: row.ov.direction || "left"
                        onChose: v => ShellState.setModule(row.mk, "direction", v)
                    }
                    CustomizerPicker {
                        showLabel: true
                        label: qsTr("Button shows")
                        options: [ { v: "chevrons", t: "‹›" }, { v: "plus", t: "+" }, { v: "dots", t: "::" }, { v: "count", t: "+N" }, { v: "custom", t: "TEXT" } ]
                        current: row.ov.glyph || "chevrons"
                        onChose: v => ShellState.setModule(row.mk, "glyph", v)
                    }
                    Rectangle {
                        radius: Theme.corner(4)
                        visible: row.ov.glyph === "custom"
                        Layout.fillWidth: true; implicitHeight: 24
                        color: Theme.base; border.width: 1
                        border.color: customLabelInput.activeFocus ? Theme.signal : Theme.hairline
                        TextInput {
                            id: customLabelInput
                            property bool edited: false
                            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                            verticalAlignment: TextInput.AlignVCenter
                            text: row.ov.customLabel || "AUX"
                            color: Theme.text; selectionColor: Theme.signal; selectedTextColor: Theme.base
                            font.family: Theme.font; font.pixelSize: Theme.sizeRead
                            activeFocusOnTab: true; clip: true
                            Accessible.role: Accessible.EditableText
                            Accessible.name: qsTr("Folding group button text")
                            onTextEdited: edited = true
                            onEditingFinished: if (edited) {
                                edited = false
                                ShellState.setModule(row.mk, "customLabel", text.trim() || undefined)
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 4
                        TacticalToggle { settingsRow: true; label: "Show how many are inside"; checked: row.ov.showCount !== false; onToggled: on => ShellState.setModule(row.mk, "showCount", on) }
                    }
                    CustomizerPicker {
                        showLabel: true
                        label: qsTr("Opened group")
                        options: [ { v: "inherit", t: "PART OF THE BAR" }, { v: "detached", t: "ITS OWN BACKGROUND" } ]
                        current: row.ov.panelStyle || "inherit"
                        onChose: v => ShellState.setModule(row.mk, "panelStyle", v)
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        CustomizerSlider { Layout.fillWidth: true; label: "Open delay"; from: 0; to: 800; step: 20; unit: "ms"; displayScale: 1
                                           value: row.ov.openDelayMs !== undefined ? Number(row.ov.openDelayMs) : 80
                                           onMoved: v => ShellState.setModule(row.mk, "openDelayMs", v) }
                        CustomizerSlider { Layout.fillWidth: true; label: "Close delay"; from: 150; to: 3000; step: 50; unit: "ms"; displayScale: 1
                                           value: row.ov.closeDelayMs !== undefined ? Number(row.ov.closeDelayMs) : 550
                                           onMoved: v => ShellState.setModule(row.mk, "closeDelayMs", v) }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        CustomizerSlider { Layout.fillWidth: true; label: "Widest size"; from: 140; to: 520; step: 10; unit: "px"; displayScale: 1
                                           value: Catalog.expanderWidth(row.expanderSpan, row.ov.direction, row.ov.maxWidth)
                                           onMoved: v => ShellState.setModule(row.mk, "maxWidth", v) }
                        CustomizerChoice { text: "AUTO"; active: row.ov.maxWidth === undefined
                                           onPicked: ShellState.resetModule(row.mk, "maxWidth") }
                    }
                    CustomizerSlider { Layout.fillWidth: true; label: "Stays open after an event"; from: 500; to: 6000; step: 100; unit: "ms"; displayScale: 1
                                       value: Number(row.ov.peekHoldMs ?? 2600)
                                       onMoved: v => ShellState.setModule(row.mk, "peekHoldMs", v) }
                    CustomizerNote { text: qsTr("Also open for a moment on") }
                    GridLayout {
                        Layout.fillWidth: true; columnSpacing: 3; rowSpacing: 3; uniformCellWidths: true
                        columns: width < 420 ? 2 : 4
                        Repeater {
                            model: [ { v: "notifications", t: "NOTIFICATIONS" }, { v: "volume", t: "VOLUME" }, { v: "music", t: "MUSIC" }, { v: "workspace", t: "WORKSPACE" } ]
                            CustomizerChoice {
                                required property var modelData
                                Layout.fillWidth: true
                                text: modelData.t; implicitHeight: 24
                                active: expCol.expEvents.indexOf(modelData.v) >= 0
                                onPicked: row.tab.toggleExpEvent(row.mk, row.ov, modelData.v)
                            }
                        }
                    }
                    CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "Modules inside (click one to add or remove it)"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                    Flow {
                        Layout.fillWidth: true; spacing: 3
                        Repeater {
                            model: row.tab.allModKeys
                            CustomizerChoice {
                                required property string modelData
                                Layout.fillWidth: false; implicitWidth: Math.max(48, captionWidth + 14); implicitHeight: 24
                                text: row.tab.modLabel(modelData)
                                active: expCol.expMods.indexOf(modelData) >= 0
                                onPicked: ShellState.toggleExpanderModule(row.barId, row.mk, modelData, true)
                            }
                        }
                    }
                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline }
                }
                CustomizerPicker {
                    visible: row.all && row.can.split
                    showLabel: true
                    label: qsTr("Islands")
                    options: [{ v: "merge", t: qsTr("TOGETHER") }, { v: "split", t: qsTr("EACH ITS OWN") }]
                    current: row.isSplit ? "split" : row.targets.some(k => (ShellState.layout.moduleOverrides || {})[k]?.split) ? "" : "merge"
                    onChose: v => row.put(v === "split" ? { split: true } : { split: undefined, attach: undefined })
                }
                CustomizerPicker {
                    showLabel: true
                    label: qsTr("Edge placement")
                    visible: row.can.edges.length > 0
                    options: row.can.edges
                    current: row.curAttach
                    onChose: v => {
                        if (v === "inherit") row.put({ attach: undefined })
                        else row.put({ split: true, attach: v })
                    }
                }
                CustomizerLabel { text: "Quick looks"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                RowLayout {
                    Layout.fillWidth: true; spacing: 3
                    Repeater {
                        model: row.can.looks
                        CustomizerChoice {
                            required property var modelData
                            text: modelData.t; hint: modelData.hint
                            onPicked: row.put(modelData.patch)
                        }
                    }
                }
                CustomizerPicker {
                    showLabel: true
                    label: qsTr("Module shape")
                    options: Catalog.styleOptions.shapeOverride
                    current: row.ov.shapeOverride === "inherit" ? "" : (row.ov.shapeOverride || ""); onChose: v => row.put({ shapeOverride: v })
                }
                CustomizerPicker {
                    showLabel: true
                    label: qsTr("Module border")
                    options: Catalog.styleOptions.border
                    current: row.ov.border || ""; onChose: v => row.put({ border: v })
                }
                CustomizerPicker {
                    showLabel: true
                    label: qsTr("Module accent colour")
                    options: Catalog.styleOptions.accent
                    current: row.ov.accent || ""; onChose: v => row.put({ accent: v })
                }
                CustomizerPicker {
                    showLabel: true
                    label: qsTr("Module border colour")
                    options: Catalog.styleOptions.borderColor
                    current: row.ov.borderColor || ""; onChose: v => row.put({ borderColor: v })
                }
                CustomizerPicker {
                    showLabel: true
                    label: qsTr("Module text colour")
                    options: Catalog.styleOptions.textColor
                    current: row.ov.textColor || ""; onChose: v => row.put({ textColor: v })
                }
                CustomizerPicker {
                    showLabel: true
                    label: qsTr("Module text")
                    options: Catalog.styleOptions.density
                    current: row.ov.density || ""
                    onChose: v => row.put({ density: v })
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    CustomizerSlider { visible: row.can.rounding; Layout.fillWidth: true; label: "Corner rounding"; from: 0; to: 14; step: 1; unit: "px"; displayScale: 1
                                       value: Math.min(14, row.styleValue("cornerRadius", 0))   // island modules render at most 14
                                       // test the stored value, not the clamped one: a pill (>= 99) stays read-only, so
                                       // nudging this slider cannot demote it to a 14 px radius
                                       readonly property real stored: row.styleValue("cornerRadius", 0)
                                       enabled: stored < 99; opacity: enabled ? 1 : 0.4
                                       onMoved: v => row.put({ cornerRadius: v }) }
                    CustomizerSlider { visible: row.can.cut; Layout.fillWidth: true; label: "Corner cut"; from: 0; to: Catalog.moduleChamferMax; step: 1; unit: "px"; displayScale: 1
                                       value: row.styleValue("chamferSize", 0)
                                       onMoved: v => row.put({ chamferSize: v }) }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    CustomizerSlider { visible: row.can.opacity; Layout.fillWidth: true; label: "Opacity"; from: 0; to: 1; step: 0.02
                                       value: row.styleValue("opacity", 0.92)
                                       onMoved: v => row.put({ opacity: v }) }
                    CustomizerSlider { Layout.fillWidth: true; label: "Padding"; from: 4; to: 24; step: 1; unit: "px"; displayScale: 1
                                       value: Number(row.ov.padX ?? (row.ov.shapeOverride === "parallelogram" ? 12 : 8))
                                       onMoved: v => row.put({ padX: v }) }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    CustomizerSlider { visible: row.can.cutAngle; Layout.fillWidth: true; label: "Cut angle"; from: 15; to: 75; step: 1; unit: "°"; displayScale: 1
                                       value: row.styleValue("chamferAngle", 45)
                                       onMoved: v => row.put({ chamferAngle: v }) }
                    CustomizerSlider { visible: row.can.borderWidth; Layout.fillWidth: true; label: "Border width"; from: 0; to: 4; step: 1; unit: "px"; displayScale: 1
                                       value: row.styleValue("borderSize", 1)
                                       onMoved: v => row.put({ borderSize: v }) }
                }
                CustomizerLabel { visible: !row.all; text: row.isBay ? "Move to (now in notch " + (Number(String(row.section).slice(5)) + 1) + ")" : "Move to"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                RowLayout {
                    visible: !row.all
                    Layout.fillWidth: true; spacing: 4
                    Repeater {
                        model: row.barId === "corner" ? Catalog.cornerIds : Catalog.sectionsFor(row.barId)
                        CustomizerChoice {
                            required property string modelData
                            text: Catalog.placeNames[modelData]; active: row.section === modelData
                            onPicked: if (!active) row.tab.moveMod(row.mk, modelData)
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 4
                    CustomizerChoice { visible: row.hasOv; text: row.all ? qsTr("↺ ALL BACK TO THE BAR'S LOOK") : "↺ RESET"; onPicked: row.all ? row.put(Pill.clearPatch()) : ShellState.clearModule(row.mk) }
                    CustomizerChoice { visible: !row.all; text: row.barId === "corner" ? "TAKE OUT OF THE CORNER" : "TAKE OFF THE BAR"; onPicked: { row.tab.expandedModKey = ""; row.tab.removeMod(row.key, row.section) } }
                }
            }
        }
    }
}
