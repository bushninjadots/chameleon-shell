pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../bar/ModuleCatalog.js" as Catalog

// ModuleRow — one placed bar module in SYS.CFG → BAR → MODULES. The header is always built; the settings
// body lives behind a Loader that only instantiates it while the row is expanded, so every collapsed row
// costs just its header (no Repeaters, no ModuleOptions, no sliders).
ColumnLayout {
    id: row
    required property var tab            // the BarDecalsTab that owns the module list
    required property string mk          // module instance key: "top.right.pinned" | "top.notch0.clock"
    required property string key         // module type: "pinned", "player", ...
    required property string section     // "left" | "center" | "right" | "notch<i>"
    required property bool parked        // the prism replaces the CENTRE list, so this row is not drawn on the bar

    readonly property var ov: (ShellState.layout.moduleOverrides || {})[mk] || {}
    readonly property bool isSplit: ov.split === true || Boolean(ov.attach && ov.attach !== "inherit")
    readonly property string curAttach: ov.attach || "inherit"
    readonly property bool hasOv: Object.keys(ov).length > 0
    readonly property real expanderSpan: Catalog.isVerticalBar(tab.ctx.barId) ? (tab.ctx.screenNow?.height || 0) : (tab.ctx.screenNow?.width || 0)
    function styleValue(k, fallback) { return Number(ShellState.resolve(row.tab.ctx.barId, row.mk, k) ?? fallback) }
    readonly property bool expanded: tab.expandedModKey === mk
    readonly property bool isBay: String(section).indexOf("notch") === 0
    readonly property string sectionLabel: isBay ? "B" + (Number(String(section).slice(5)) + 1) : section.charAt(0).toUpperCase()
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
                Layout.preferredWidth: row.isBay ? 18 : 15; Layout.preferredHeight: 17; color: Theme.base; border.width: 1; border.color: Theme.hairline
                CustomizerLabel { anchors.centerIn: parent; text: row.sectionLabel; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            }
            CustomizerLabel {
                text: row.tab.modLabel(row.key) + (row.hasOv ? "*" : "")
                color: row.isSplit ? Theme.text : Theme.textSecondary
                font.pixelSize: Theme.sizeRead; Layout.fillWidth: true; elide: Text.ElideRight
            }
        }
        RowLayout {
            id: modeRow
            Layout.alignment: Qt.AlignRight; spacing: 3
            CustomizerChoice {
                text: "SPLIT"; active: row.isSplit; Layout.fillWidth: false; implicitWidth: 40; implicitHeight: 24
                onPicked: row.isSplit ? ShellState.setModuleMany(row.mk, { split: undefined, attach: undefined }) : row.tab.splitModule(row.mk, { split: true })
            }
            CustomizerChoice { text: "FLOAT"; hint: "Float this island inside the edge"; active: row.curAttach === "floating"; Layout.fillWidth: false; implicitWidth: 44; implicitHeight: 24; onPicked: row.tab.splitModule(row.mk, { split: true, attach: "floating" }) }
            CustomizerChoice { text: "FLUSH"; hint: "Seat this island flush with the edge"; active: row.curAttach === "flush"; Layout.fillWidth: false; implicitWidth: 44; implicitHeight: 24; onPicked: row.tab.splitModule(row.mk, { split: true, attach: "flush" }) }
            CustomizerChoice { text: "NOTCH"; hint: "Attach this island to the edge as a notch"; active: row.curAttach === "notch"; Layout.fillWidth: false; implicitWidth: 44; implicitHeight: 24; onPicked: row.tab.splitModule(row.mk, { split: true, attach: "notch" }) }
            CustomizerChoice { text: row.expanded ? "▴" : "✎"; hint: "Show module settings"; active: row.expanded; Layout.fillWidth: false; implicitWidth: 22; implicitHeight: 24; onPicked: row.tab.expandedModKey = row.expanded ? "" : row.mk }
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
                CustomizerLabel { text: row.isSplit ? qsTr("ISLAND BACKGROUND") : qsTr("MODULE FILL"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                CustomizerFlowPicker {
                    label: row.isSplit ? qsTr("Island background") : qsTr("Module fill")
                    options: [{ v: "", t: qsTr("Same as bar") }].concat(Catalog.styleOptions.fill.slice(1))
                    current: row.ov.fill || ""; onChose: v => ShellState.setModule(row.mk, "fill", v || undefined)
                }
                IslandBackgrounds { barId: row.tab.ctx.barId; moduleKey: row.mk }
                ModuleOptions { Layout.fillWidth: true; key: row.key; mk: row.mk; ov: row.ov }
                // Expander-specific configuration when this module is an expander*
                ColumnLayout {
                    id: expCol
                    visible: ShellState.isExpanderKey(row.key)
                    Layout.fillWidth: true; spacing: 4
                    readonly property var expMods: Array.isArray(row.ov.modules) ? row.ov.modules : []
                    readonly property var expEvents: Array.isArray(row.ov.peekOnEvents) ? row.ov.peekOnEvents : []
                    RowLayout {
                        Layout.fillWidth: true; spacing: 4
                        CustomizerLabel { text: "EXPANDER // " + expCol.expMods.length + " MODS"; color: Theme.text; font.pixelSize: Theme.sizeRead; Layout.fillWidth: true }
                        CustomizerChoice {
                            text: Ui.previewExpanderKey === row.mk ? "● PREVIEWING" : "PREVIEW OPEN"
                            active: Ui.previewExpanderKey === row.mk
                            Layout.fillWidth: false; implicitWidth: 88; implicitHeight: 24
                            onPicked: Ui.previewExpanderKey = (Ui.previewExpanderKey === row.mk ? "" : row.mk)
                        }
                    }
                    CustomizerLabel { text: "TRIGGER"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                    CustomizerPicker {
                        label: qsTr("Expander trigger")
                        options: [ { v: "hover", t: "HOVER" }, { v: "click", t: "CLICK" }, { v: "hover+click", t: "HOV+PIN" }, { v: "event", t: "EVENT" } ]
                        current: row.ov.trigger || "hover+click"
                        onChose: v => ShellState.setModule(row.mk, "trigger", v)
                    }
                    CustomizerLabel { text: "SLIDE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                    CustomizerPicker {
                        label: qsTr("Expander slide direction")
                        options: Catalog.expanderDirections
                        current: row.ov.direction || "left"
                        onChose: v => ShellState.setModule(row.mk, "direction", v)
                    }
                    CustomizerLabel { text: "GLYPH"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                    CustomizerPicker {
                        label: qsTr("Expander glyph")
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
                            Accessible.name: qsTr("Expander custom label")
                            onTextEdited: edited = true
                            onEditingFinished: if (edited) {
                                edited = false
                                ShellState.setModule(row.mk, "customLabel", text.trim() || undefined)
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 4
                        CustomizerLabel { text: "POCKET"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                        TacticalToggle { settingsRow: true; label: "Count"; checked: row.ov.showCount !== false; onToggled: on => ShellState.setModule(row.mk, "showCount", on) }
                        CustomizerChoice { text: "INHERIT"; active: (row.ov.panelStyle || "inherit") === "inherit"; onPicked: ShellState.setModule(row.mk, "panelStyle", "inherit") }
                        CustomizerChoice { text: "POCKET"; active: row.ov.panelStyle === "detached"; onPicked: ShellState.setModule(row.mk, "panelStyle", "detached") }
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
                        CustomizerSlider { Layout.fillWidth: true; label: "Max width"; from: 140; to: 520; step: 10; unit: "px"; displayScale: 1
                                           value: Catalog.expanderWidth(row.expanderSpan, row.ov.direction, row.ov.maxWidth)
                                           onMoved: v => ShellState.setModule(row.mk, "maxWidth", v) }
                        CustomizerChoice { text: "AUTO"; active: row.ov.maxWidth === undefined
                                           onPicked: ShellState.resetModule(row.mk, "maxWidth") }
                    }
                    CustomizerSlider { Layout.fillWidth: true; label: "Peek hold"; from: 500; to: 6000; step: 100; unit: "ms"; displayScale: 1
                                       value: Number(row.ov.peekHoldMs ?? 2600)
                                       onMoved: v => ShellState.setModule(row.mk, "peekHoldMs", v) }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 3
                        CustomizerLabel { text: "SHOW ON"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                        Repeater {
                            model: [ { v: "notifications", t: "NOTIF" }, { v: "volume", t: "VOL" }, { v: "music", t: "MUSIC" }, { v: "workspace", t: "WS" } ]
                            CustomizerChoice {
                                required property var modelData
                                text: modelData.t; implicitHeight: 24
                                active: expCol.expEvents.indexOf(modelData.v) >= 0
                                onPicked: row.tab.toggleExpEvent(row.mk, row.ov, modelData.v)
                            }
                        }
                    }
                    CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: "MODULES INSIDE EXPANDER (CLICK TO TOGGLE)"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                    Flow {
                        Layout.fillWidth: true; spacing: 3
                        Repeater {
                            model: row.tab.allModKeys
                            CustomizerChoice {
                                required property string modelData
                                Layout.fillWidth: false; implicitWidth: Math.max(48, captionWidth + 14); implicitHeight: 24
                                text: row.tab.modLabel(modelData)
                                active: expCol.expMods.indexOf(modelData) >= 0
                                onPicked: ShellState.toggleExpanderModule(row.tab.ctx.barId, row.mk, modelData, true)
                            }
                        }
                    }
                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline }
                }
                CustomizerLabel { text: "EDGE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                CustomizerPicker {
                    label: qsTr("Module edge")
                    options: Catalog.moduleEdges
                    current: row.curAttach
                    onChose: v => {
                        if (v === "inherit") ShellState.resetModule(row.mk, "attach")
                        else row.tab.splitModule(row.mk, { split: true, attach: v })
                    }
                }
                CustomizerLabel { text: "QUICK LOOKS"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                RowLayout {
                    Layout.fillWidth: true; spacing: 3
                    Repeater {
                        model: Catalog.quickLooks
                        CustomizerChoice {
                            required property var modelData
                            text: modelData.t; hint: modelData.hint
                            onPicked: row.tab.splitModule(row.mk, modelData.patch)
                        }
                    }
                }
                CustomizerLabel { text: "SHAPE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                CustomizerPicker {
                    label: qsTr("Module shape")
                    options: Catalog.styleOptions.shapeOverride
                    current: row.ov.shapeOverride === "inherit" ? "" : (row.ov.shapeOverride || ""); onChose: v => ShellState.setModule(row.mk, "shapeOverride", v || undefined)
                }
                CustomizerLabel { text: "BORDER"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                CustomizerPicker {
                    label: qsTr("Module border")
                    options: Catalog.styleOptions.border
                    current: row.ov.border || ""; onChose: v => ShellState.setModule(row.mk, "border", v || undefined)
                }
                CustomizerLabel { text: "ACCENT COLOUR"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                CustomizerPicker {
                    label: qsTr("Module accent colour")
                    options: Catalog.styleOptions.accent
                    current: row.ov.accent || ""; onChose: v => ShellState.setModule(row.mk, "accent", v || undefined)
                }
                CustomizerLabel { text: "BORDER COLOUR"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                CustomizerPicker {
                    label: qsTr("Module border colour")
                    options: Catalog.styleOptions.borderColor
                    current: row.ov.borderColor || ""; onChose: v => ShellState.setModule(row.mk, "borderColor", v || undefined)
                }
                CustomizerLabel { text: "TEXT COLOUR"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                CustomizerPicker {
                    label: qsTr("Module text colour")
                    options: Catalog.styleOptions.textColor
                    current: row.ov.textColor || ""; onChose: v => ShellState.setModule(row.mk, "textColor", v || undefined)
                }
                CustomizerLabel { text: "DENSITY"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                CustomizerPicker {
                    label: qsTr("Module density")
                    options: Catalog.styleOptions.density
                    current: row.ov.density || ""
                    onChose: v => ShellState.setModule(row.mk, "density", v || undefined)
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    CustomizerSlider { Layout.fillWidth: true; label: "Island radius"; from: 0; to: 14; step: 1; unit: "px"; displayScale: 1
                                       value: Math.min(14, row.styleValue("cornerRadius", 0))   // island modules render at most 14
                                       // test the stored value, not the clamped one: a pill (>= 99) stays read-only, so
                                       // nudging this slider cannot demote it to a 14 px radius
                                       readonly property real stored: row.styleValue("cornerRadius", 0)
                                       enabled: stored < 99; opacity: enabled ? 1 : 0.4
                                       onMoved: v => ShellState.setModule(row.mk, "cornerRadius", v) }
                    CustomizerSlider { Layout.fillWidth: true; label: "Island chamfer"; from: 0; to: Catalog.moduleChamferMax; step: 1; unit: "px"; displayScale: 1
                                       value: row.styleValue("chamferSize", 0)
                                       onMoved: v => ShellState.setModule(row.mk, "chamferSize", v) }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    CustomizerSlider { Layout.fillWidth: true; label: "Opacity"; from: 0; to: 1; step: 0.02
                                       value: row.styleValue("opacity", 0.92)
                                       onMoved: v => ShellState.setModule(row.mk, "opacity", v) }
                    CustomizerSlider { Layout.fillWidth: true; label: "Padding"; from: 4; to: 24; step: 1; unit: "px"; displayScale: 1
                                       value: Number(row.ov.padX ?? (row.ov.shapeOverride === "parallelogram" ? 12 : 8))
                                       onMoved: v => ShellState.setModule(row.mk, "padX", v) }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    CustomizerSlider { Layout.fillWidth: true; label: "Chamfer angle"; from: 15; to: 75; step: 1; unit: "°"; displayScale: 1
                                       value: row.styleValue("chamferAngle", 45)
                                       onMoved: v => ShellState.setModule(row.mk, "chamferAngle", v) }
                    CustomizerSlider { Layout.fillWidth: true; label: "Border width"; from: 0; to: 4; step: 1; unit: "px"; displayScale: 1
                                       value: row.styleValue("borderSize", 1)
                                       onMoved: v => ShellState.setModule(row.mk, "borderSize", v) }
                }
                CustomizerLabel { text: row.isBay ? "SECTION // BAY " + (Number(String(row.section).slice(5)) + 1) : "SECTION"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                RowLayout {
                    Layout.fillWidth: true; spacing: 4
                    CustomizerChoice { text: "L"; active: row.section === "left"; onPicked: { row.tab.expandedModKey = row.tab.ctx.barId + ".left." + row.key; row.tab.moveModSection(row.key, row.section, "left") } }
                    CustomizerChoice { text: "C"; active: row.section === "center"; onPicked: { row.tab.expandedModKey = row.tab.ctx.barId + ".center." + row.key; row.tab.moveModSection(row.key, row.section, "center") } }
                    CustomizerChoice { text: "R"; active: row.section === "right"; onPicked: { row.tab.expandedModKey = row.tab.ctx.barId + ".right." + row.key; row.tab.moveModSection(row.key, row.section, "right") } }
                    CustomizerChoice { visible: row.hasOv; text: "↺ RESET"; onPicked: ShellState.clearModule(row.mk) }
                    CustomizerChoice { text: "STASH"; onPicked: { row.tab.expandedModKey = ""; row.tab.removeMod(row.key, row.section) } }
                }
            }
        }
    }
}
