pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../bar/ModuleCatalog.js" as Catalog

CustomizerCard {
    id: card
    required property var tab
    title: "Bar modules"
    description: "Split gives a module its own island and switches a continuous bar to Islands. Stash removes it from the bar. Click a stashed module to add it on the right."
    badge: card.tab.activeMods.length + " ACTIVE"
    // chameleon-66b: with the prism on (and a shape that seats it) the CENTRE list is not drawn; the faces are
    readonly property var prismCfg: card.tab.ctx.bar().prism || ({})
    readonly property bool prismReplacesCenter: card.prismCfg.enabled === true && ["cutout", "islands", "frameless"].indexOf(card.tab.ctx.bar().shape || "islands") >= 0
        RowLayout {
            visible: card.prismReplacesCenter
            Layout.fillWidth: true; spacing: Theme.spaceSm
            CustomizerLabel {
                Layout.fillWidth: true; wrapMode: Text.Wrap
                text: qsTr("The prism is on: CENTRE modules (C) are not shown. The prism's faces show instead.")
                color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
            }
            CustomizerChoice { text: qsTr("EDIT FACES"); Layout.fillWidth: false; implicitWidth: 72; onPicked: Ui.settingsTab = "bar/prism" }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: Theme.spaceXs
            CustomizerChoice { text: ":: LIVE DRAG"; active: Ui.editMode; onPicked: Ui.editMode = !Ui.editMode }
            CustomizerChoice { text: "+ EXPANDER"; onPicked: { const res = ShellState.addExpander(card.tab.ctx.barId, "right"); if (res) card.tab.expandedModKey = res.moduleKey } }
            CustomizerChoice { text: "SPLIT ALL"; onPicked: ShellState.splitAllModules(card.tab.ctx.barId, true) }
            CustomizerChoice { text: "MERGE ALL"; onPicked: ShellState.splitAllModules(card.tab.ctx.barId, false) }
        }

        Repeater {
            model: card.tab.activeMods
            ColumnLayout {
                id: mrow
                required property var modelData
                readonly property string mk: modelData.mk
                readonly property var ov: (ShellState.layout.moduleOverrides || {})[mk] || {}
                readonly property bool isSplit: ov.split === true || Boolean(ov.attach && ov.attach !== "inherit")
                readonly property string curAttach: ov.attach || "inherit"
                readonly property bool hasOv: Object.keys(ov).length > 0
                readonly property real expanderSpan: Catalog.isVerticalBar(card.tab.ctx.barId) ? (card.tab.ctx.screenNow?.height || 0) : (card.tab.ctx.screenNow?.width || 0)
                function styleValue(key, fallback) { return Number(ShellState.resolve(card.tab.ctx.barId, mrow.mk, key) ?? fallback) }
                readonly property bool expanded: card.tab.expandedModKey === mk
                readonly property bool parked: card.prismReplacesCenter && modelData.section === "center"
                opacity: parked ? 0.5 : 1
                Layout.fillWidth: true; spacing: Theme.spaceXs

                RowLayout {
                    Layout.fillWidth: true; spacing: 3
                    Rectangle {
                        Layout.preferredWidth: 15; Layout.preferredHeight: 17; color: Theme.base; border.width: 1; border.color: Theme.hairline
                        CustomizerLabel { anchors.centerIn: parent; text: mrow.modelData.section.charAt(0).toUpperCase(); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                    }
                    CustomizerLabel {
                        text: card.tab.modLabel(mrow.modelData.key) + (mrow.hasOv ? "*" : "")
                        color: mrow.isSplit ? Theme.text : Theme.textSecondary
                        font.pixelSize: Theme.sizeRead; Layout.fillWidth: true; elide: Text.ElideRight
                    }
                    CustomizerChoice {
                        text: "SPLIT"; active: mrow.isSplit; Layout.fillWidth: false; implicitWidth: 40; implicitHeight: 24
                        onPicked: mrow.isSplit ? ShellState.setModuleMany(mrow.mk, { split: undefined, attach: undefined }) : card.tab.splitModule(mrow.mk, { split: true })
                    }
                    CustomizerChoice { text: "FLOAT"; hint: "Float this island inside the edge"; active: mrow.curAttach === "floating"; Layout.fillWidth: false; implicitWidth: 44; implicitHeight: 24; onPicked: card.tab.splitModule(mrow.mk, { split: true, attach: "floating" }) }
                    CustomizerChoice { text: "FLUSH"; hint: "Seat this island flush with the edge"; active: mrow.curAttach === "flush"; Layout.fillWidth: false; implicitWidth: 44; implicitHeight: 24; onPicked: card.tab.splitModule(mrow.mk, { split: true, attach: "flush" }) }
                    CustomizerChoice { text: "NOTCH"; hint: "Attach this island to the edge as a notch"; active: mrow.curAttach === "notch"; Layout.fillWidth: false; implicitWidth: 44; implicitHeight: 24; onPicked: card.tab.splitModule(mrow.mk, { split: true, attach: "notch" }) }
                    CustomizerChoice { text: mrow.expanded ? "▴" : "✎"; hint: "Show module settings"; active: mrow.expanded; Layout.fillWidth: false; implicitWidth: 22; implicitHeight: 24; onPicked: card.tab.expandedModKey = mrow.expanded ? "" : mrow.mk }
                }

                Rectangle {
                    visible: mrow.expanded
                    Layout.fillWidth: true
                    implicitHeight: mEditCol.implicitHeight + 12
                    color: "transparent"
                    ColumnLayout {
                        id: mEditCol; x: 7; y: 6; width: parent.width - 14; spacing: 5
                        ModuleOptions { Layout.fillWidth: true; key: mrow.modelData.key; mk: mrow.mk; ov: mrow.ov }
                        // Expander-specific configuration when this module is an expander*
                        ColumnLayout {
                            id: expCol
                            visible: ShellState.isExpanderKey(mrow.modelData.key)
                            Layout.fillWidth: true; spacing: Theme.spaceXs
                            readonly property var expMods: Array.isArray(mrow.ov.modules) ? mrow.ov.modules : []
                            readonly property var expEvents: Array.isArray(mrow.ov.peekOnEvents) ? mrow.ov.peekOnEvents : []
                            RowLayout {
                                Layout.fillWidth: true; spacing: Theme.spaceXs
                                CustomizerLabel { text: "EXPANDER // " + expCol.expMods.length + " MODS"; color: Theme.text; font.pixelSize: Theme.sizeRead; Layout.fillWidth: true }
                                CustomizerChoice {
                                    text: Ui.previewExpanderKey === mrow.mk ? "● PREVIEWING" : "PREVIEW OPEN"
                                    active: Ui.previewExpanderKey === mrow.mk
                                    Layout.fillWidth: false; implicitWidth: 88; implicitHeight: 24
                                    onPicked: Ui.previewExpanderKey = (Ui.previewExpanderKey === mrow.mk ? "" : mrow.mk)
                                }
                            }
                            CustomizerLabel { text: "TRIGGER"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                            CustomizerPicker {
                                options: [ { v: "hover", t: "HOVER" }, { v: "click", t: "CLICK" }, { v: "hover+click", t: "HOV+PIN" }, { v: "event", t: "EVENT" } ]
                                current: mrow.ov.trigger || "hover+click"
                                onChose: v => ShellState.setModule(mrow.mk, "trigger", v)
                            }
                            CustomizerLabel { text: "SLIDE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                            CustomizerPicker {
                                options: Catalog.expanderDirections
                                current: mrow.ov.direction || "left"
                                onChose: v => ShellState.setModule(mrow.mk, "direction", v)
                            }
                            CustomizerLabel { text: "GLYPH"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                            CustomizerPicker {
                                options: [ { v: "chevrons", t: "‹›" }, { v: "plus", t: "+" }, { v: "dots", t: "::" }, { v: "count", t: "+N" }, { v: "custom", t: "TEXT" } ]
                                current: mrow.ov.glyph || "chevrons"
                                onChose: v => ShellState.setModule(mrow.mk, "glyph", v)
                            }
                            Rectangle {
                                visible: mrow.ov.glyph === "custom"
                                Layout.fillWidth: true; implicitHeight: 24
                                color: Theme.base; border.width: 1
                                border.color: customLabelInput.activeFocus ? Theme.signal : Theme.hairline
                                TextInput {
                                    id: customLabelInput
                                    property bool edited: false
                                    anchors.fill: parent; anchors.leftMargin: Theme.spaceMd; anchors.rightMargin: Theme.spaceMd
                                    verticalAlignment: TextInput.AlignVCenter
                                    text: mrow.ov.customLabel || "AUX"
                                    color: Theme.text; selectionColor: Theme.signal; selectedTextColor: Theme.base
                                    font.family: Theme.font; font.pixelSize: Theme.sizeRead
                                    activeFocusOnTab: true; clip: true
                                    Accessible.role: Accessible.EditableText
                                    Accessible.name: qsTr("Expander custom label")
                                    onTextEdited: edited = true
                                    onEditingFinished: if (edited) {
                                        edited = false
                                        ShellState.setModule(mrow.mk, "customLabel", text.trim() || undefined)
                                    }
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: Theme.spaceXs
                                CustomizerLabel { text: "POCKET"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                                TacticalToggle { settingsRow: true; label: "Count"; checked: mrow.ov.showCount !== false; onToggled: on => ShellState.setModule(mrow.mk, "showCount", on) }
                                CustomizerChoice { text: "INHERIT"; active: (mrow.ov.panelStyle || "inherit") === "inherit"; onPicked: ShellState.setModule(mrow.mk, "panelStyle", "inherit") }
                                CustomizerChoice { text: "POCKET"; active: mrow.ov.panelStyle === "detached"; onPicked: ShellState.setModule(mrow.mk, "panelStyle", "detached") }
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: Theme.spaceMd
                                CustomizerSlider { Layout.fillWidth: true; label: "Open delay"; from: 0; to: 800; step: 20; unit: "ms"; displayScale: 1
                                                   value: mrow.ov.openDelayMs !== undefined ? Number(mrow.ov.openDelayMs) : 80
                                                   onMoved: v => ShellState.setModule(mrow.mk, "openDelayMs", v) }
                                CustomizerSlider { Layout.fillWidth: true; label: "Close delay"; from: 150; to: 3000; step: 50; unit: "ms"; displayScale: 1
                                                   value: mrow.ov.closeDelayMs !== undefined ? Number(mrow.ov.closeDelayMs) : 550
                                                   onMoved: v => ShellState.setModule(mrow.mk, "closeDelayMs", v) }
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: Theme.spaceSm
                                CustomizerSlider { Layout.fillWidth: true; label: "Max width"; from: 140; to: 520; step: 10; unit: "px"; displayScale: 1
                                                   value: Catalog.expanderWidth(mrow.expanderSpan, mrow.ov.direction, mrow.ov.maxWidth)
                                                   onMoved: v => ShellState.setModule(mrow.mk, "maxWidth", v) }
                                CustomizerChoice { text: "AUTO"; active: mrow.ov.maxWidth === undefined
                                                   onPicked: ShellState.resetModule(mrow.mk, "maxWidth") }
                            }
                            CustomizerSlider { Layout.fillWidth: true; label: "Peek hold"; from: 500; to: 6000; step: 100; unit: "ms"; displayScale: 1
                                               value: Number(mrow.ov.peekHoldMs ?? 2600)
                                               onMoved: v => ShellState.setModule(mrow.mk, "peekHoldMs", v) }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 3
                                CustomizerLabel { text: "SHOW ON"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                                Repeater {
                                    model: [ { v: "notifications", t: "NOTIF" }, { v: "volume", t: "VOL" }, { v: "music", t: "MUSIC" }, { v: "workspace", t: "WS" } ]
                                    CustomizerChoice {
                                        required property var modelData
                                        text: modelData.t; implicitHeight: 24
                                        active: expCol.expEvents.indexOf(modelData.v) >= 0
                                        onPicked: card.tab.toggleExpEvent(mrow.mk, mrow.ov, modelData.v)
                                    }
                                }
                            }
                            CustomizerLabel { text: "MODULES INSIDE EXPANDER (CLICK TO TOGGLE)"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                            Flow {
                                Layout.fillWidth: true; spacing: 3
                                Repeater {
                                    model: card.tab.allModKeys
                                    CustomizerChoice {
                                        required property string modelData
                                        Layout.fillWidth: false; implicitWidth: Math.max(48, text.length * 6 + 12); implicitHeight: 24
                                        text: card.tab.modLabel(modelData)
                                        active: expCol.expMods.indexOf(modelData) >= 0
                                        onPicked: ShellState.toggleExpanderModule(card.tab.ctx.barId, mrow.mk, modelData, true)
                                    }
                                }
                            }
                            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline }
                        }
                        CustomizerLabel { text: "EDGE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                        CustomizerPicker {
                            options: Catalog.moduleEdges
                            current: mrow.curAttach
                            onChose: v => {
                                if (v === "inherit") ShellState.resetModule(mrow.mk, "attach")
                                else card.tab.splitModule(mrow.mk, { split: true, attach: v })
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
                                    onPicked: card.tab.splitModule(mrow.mk, modelData.patch)
                                }
                            }
                        }
                        CustomizerLabel { text: "SHAPE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                        CustomizerPicker {
                            options: Catalog.styleOptions.shapeOverride
                            current: mrow.ov.shapeOverride === "inherit" ? "" : (mrow.ov.shapeOverride || ""); onChose: v => ShellState.setModule(mrow.mk, "shapeOverride", v || undefined)
                        }
                        CustomizerLabel { text: "FILL"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                        CustomizerPicker {
                            options: Catalog.styleOptions.fill
                            current: mrow.ov.fill || ""; onChose: v => ShellState.setModule(mrow.mk, "fill", v || undefined)
                        }
                        CustomizerLabel { text: "BORDER"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                        CustomizerPicker {
                            options: Catalog.styleOptions.border
                            current: mrow.ov.border || ""; onChose: v => ShellState.setModule(mrow.mk, "border", v || undefined)
                        }
                        CustomizerLabel { text: "ACCENT COLOUR"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                        CustomizerPicker {
                            options: Catalog.styleOptions.accent
                            current: mrow.ov.accent || ""; onChose: v => ShellState.setModule(mrow.mk, "accent", v || undefined)
                        }
                        CustomizerLabel { text: "BORDER COLOUR"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                        CustomizerPicker {
                            options: Catalog.styleOptions.borderColor
                            current: mrow.ov.borderColor || ""; onChose: v => ShellState.setModule(mrow.mk, "borderColor", v || undefined)
                        }
                        CustomizerLabel { text: "TEXT COLOUR"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                        CustomizerPicker {
                            options: Catalog.styleOptions.textColor
                            current: mrow.ov.textColor || ""; onChose: v => ShellState.setModule(mrow.mk, "textColor", v || undefined)
                        }
                        CustomizerLabel { text: "DENSITY"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                        CustomizerPicker {
                            options: Catalog.styleOptions.density
                            current: mrow.ov.density || ""
                            onChose: v => ShellState.setModule(mrow.mk, "density", v || undefined)
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: Theme.spaceMd
                            CustomizerSlider { Layout.fillWidth: true; label: "Corner radius"; from: 0; to: 14; step: 1; unit: "px"; displayScale: 1
                                               value: Math.min(14, mrow.styleValue("cornerRadius", 0))   // island modules render at most 14
                                               enabled: value < 99; opacity: enabled ? 1 : 0.4
                                               onMoved: v => ShellState.setModule(mrow.mk, "cornerRadius", v) }
                            CustomizerSlider { Layout.fillWidth: true; label: "Chamfer"; from: 0; to: Catalog.moduleChamferMax; step: 1; unit: "px"; displayScale: 1
                                               value: mrow.styleValue("chamferSize", 0)
                                               onMoved: v => ShellState.setModule(mrow.mk, "chamferSize", v) }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: Theme.spaceMd
                            CustomizerSlider { Layout.fillWidth: true; label: "Opacity"; from: 0; to: 1; step: 0.02
                                               value: mrow.styleValue("opacity", 0.92)
                                               onMoved: v => ShellState.setModule(mrow.mk, "opacity", v) }
                            CustomizerSlider { Layout.fillWidth: true; label: "Padding"; from: 4; to: 24; step: 1; unit: "px"; displayScale: 1
                                               value: Number(mrow.ov.padX ?? (mrow.ov.shapeOverride === "parallelogram" ? 12 : 8))
                                               onMoved: v => ShellState.setModule(mrow.mk, "padX", v) }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: Theme.spaceMd
                            CustomizerSlider { Layout.fillWidth: true; label: "Chamfer angle"; from: 15; to: 75; step: 1; unit: "°"; displayScale: 1
                                               value: mrow.styleValue("chamferAngle", 45)
                                               onMoved: v => ShellState.setModule(mrow.mk, "chamferAngle", v) }
                            CustomizerSlider { Layout.fillWidth: true; label: "Border width"; from: 0; to: 4; step: 1; unit: "px"; displayScale: 1
                                               value: mrow.styleValue("borderSize", 1)
                                               onMoved: v => ShellState.setModule(mrow.mk, "borderSize", v) }
                        }
                        CustomizerLabel { text: "SECTION"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                        RowLayout {
                            Layout.fillWidth: true; spacing: Theme.spaceXs
                            CustomizerChoice { text: "L"; active: mrow.modelData.section === "left"; onPicked: { card.tab.expandedModKey = card.tab.ctx.barId + ".left." + mrow.modelData.key; card.tab.moveModSection(mrow.modelData.key, mrow.modelData.section, "left") } }
                            CustomizerChoice { text: "C"; active: mrow.modelData.section === "center"; onPicked: { card.tab.expandedModKey = card.tab.ctx.barId + ".center." + mrow.modelData.key; card.tab.moveModSection(mrow.modelData.key, mrow.modelData.section, "center") } }
                            CustomizerChoice { text: "R"; active: mrow.modelData.section === "right"; onPicked: { card.tab.expandedModKey = card.tab.ctx.barId + ".right." + mrow.modelData.key; card.tab.moveModSection(mrow.modelData.key, mrow.modelData.section, "right") } }
                            CustomizerChoice { visible: mrow.hasOv; text: "↺ RESET"; onPicked: ShellState.clearModule(mrow.mk) }
                            CustomizerChoice { text: "STASH"; onPicked: { card.tab.expandedModKey = ""; card.tab.removeMod(mrow.modelData.key, mrow.modelData.section) } }
                        }
                    }
                }
            }
        }

        Rectangle { visible: card.tab.unusedMods.length > 0; Layout.fillWidth: true; height: 1; color: Theme.hairline }
        Flow {
            visible: card.tab.unusedMods.length > 0; Layout.fillWidth: true; spacing: Theme.spaceXs
            Repeater {
                model: card.tab.unusedMods
                CustomizerChoice {
                    id: uChip
                    required property string modelData
                    text: "+ " + card.tab.modLabel(modelData)
                    width: Math.max(55, text.length * 7 + 10)
                    height: implicitHeight
                    hint: "Add " + card.tab.modLabel(modelData).toLowerCase() + " to the right section"
                    onPicked: card.tab.addMod(uChip.modelData, "right")
                }
            }
        }
    }
