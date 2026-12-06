pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

CustomizerCard {
    id: card
    required property var tab
    title: "Bar modules"
    description: "Split gives a module its own island and switches a continuous bar to Islands. Stash removes it from the bar. Click a stashed module to add it on the right."
    badge: card.tab.activeMods.length + " ACTIVE"
        RowLayout {
            Layout.fillWidth: true; spacing: 4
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
                readonly property bool expanded: card.tab.expandedModKey === mk
                Layout.fillWidth: true; spacing: 4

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
                        text: "SPLIT"; active: mrow.isSplit; Layout.fillWidth: false; implicitWidth: 40; implicitHeight: 17
                        onPicked: mrow.isSplit ? ShellState.setModuleMany(mrow.mk, { split: undefined, attach: undefined }) : card.tab.splitModule(mrow.mk, { split: true })
                    }
                    CustomizerChoice { text: "FLOAT"; hint: "Float this island inside the edge"; active: mrow.curAttach === "floating"; Layout.fillWidth: false; implicitWidth: 44; implicitHeight: 19; onPicked: card.tab.splitModule(mrow.mk, { split: true, attach: "floating" }) }
                    CustomizerChoice { text: "FLUSH"; hint: "Seat this island flush with the edge"; active: mrow.curAttach === "flush"; Layout.fillWidth: false; implicitWidth: 44; implicitHeight: 19; onPicked: card.tab.splitModule(mrow.mk, { split: true, attach: "flush" }) }
                    CustomizerChoice { text: "NOTCH"; hint: "Attach this island to the edge as a notch"; active: mrow.curAttach === "notch"; Layout.fillWidth: false; implicitWidth: 44; implicitHeight: 19; onPicked: card.tab.splitModule(mrow.mk, { split: true, attach: "notch" }) }
                    CustomizerChoice { text: mrow.expanded ? "▴" : "✎"; hint: "Show module settings"; active: mrow.expanded; Layout.fillWidth: false; implicitWidth: 22; implicitHeight: 17; onPicked: card.tab.expandedModKey = mrow.expanded ? "" : mrow.mk }
                }

                Rectangle {
                    visible: mrow.expanded
                    Layout.fillWidth: true
                    implicitHeight: mEditCol.implicitHeight + 12
                    color: "transparent"
                    ColumnLayout {
                        id: mEditCol; x: 7; y: 6; width: parent.width - 14; spacing: 5
                        TacticalToggle {
                            visible: mrow.modelData.key === "player"
                            settingsRow: true; Layout.fillWidth: true
                            label: "Visualiser"
                            checked: mrow.ov.vis === true
                            onToggled: on => ShellState.setModule(mrow.mk, "vis", on)
                        }
                        TacticalToggle {
                            visible: mrow.modelData.key === "player"
                            settingsRow: true; Layout.fillWidth: true
                            label: "Lyric line in pill"
                            checked: mrow.ov.pillLyrics === true
                            onToggled: on => ShellState.setModule(mrow.mk, "pillLyrics", on)
                        }
                        ColumnLayout {
                            visible: mrow.modelData.key === "overview"
                            Layout.fillWidth: true
                            spacing: 4
                            CustomizerLabel {
                                text: "NOTCH SWITCHER"
                                color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
                            }
                            CustomizerPicker {
                                options: [ { v: "cells", t: "CELLS" }, { v: "pins", t: "PINS" } ]
                                current: mrow.ov.notchStyle === "pins" ? "pins" : "cells"
                                onChose: v => ShellState.setModule(mrow.mk, "notchStyle", v === "cells" ? undefined : v)
                            }
                            CustomizerLabel {
                                text: "OVERVIEW LAYOUT"
                                color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
                            }
                            CustomizerPicker {
                                options: [ { v: "pins", t: "GRID" }, { v: "strip", t: "STRIP" } ]
                                current: mrow.ov.style === "strip" ? "strip" : "pins"
                                onChose: v => ShellState.setModule(mrow.mk, "style", v)
                            }
                        }
                        ColumnLayout {
                            id: pinBox
                            visible: mrow.modelData.key === "pinned"
                            Layout.fillWidth: true
                            spacing: 5
                            property string pinQuery: ""

                            CustomizerLabel {
                                text: "PINNED APPS · " + card.tab.pinnedApps(mrow.ov).length + " / " + card.tab.pinnedCap
                                color: Theme.text; font.pixelSize: Theme.sizeRead
                            }
                            CustomizerLabel {
                                visible: card.tab.pinnedApps(mrow.ov).length === 0
                                text: "NO PINS · THE MODULE IS HIDDEN"
                                color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
                            }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 3
                                Repeater {
                                    model: card.tab.pinnedApps(mrow.ov)
                                    Row {
                                        required property string modelData
                                        spacing: 2
                                        CustomizerChoice {
                                            text: "←"
                                            hint: "Move " + card.tab.appLabel(modelData) + " left"
                                            implicitWidth: 20; implicitHeight: 19
                                            onPicked: card.tab.movePinnedApp(mrow.mk, mrow.ov, modelData, -1)
                                        }
                                        CustomizerChoice {
                                            text: card.tab.appLabel(modelData) + "  ×"
                                            hint: "Remove " + card.tab.appLabel(modelData)
                                            implicitWidth: Math.max(60, text.length * 6 + 14)
                                            implicitHeight: 19
                                            onPicked: card.tab.removePinnedApp(mrow.mk, mrow.ov, modelData)
                                        }
                                        CustomizerChoice {
                                            text: "→"
                                            hint: "Move " + card.tab.appLabel(modelData) + " right"
                                            implicitWidth: 20; implicitHeight: 19
                                            onPicked: card.tab.movePinnedApp(mrow.mk, mrow.ov, modelData, 1)
                                        }
                                    }
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 22
                                color: Theme.base
                                border.width: 1
                                border.color: pinInput.activeFocus ? Theme.signal : Theme.hairline
                                TextInput {
                                    id: pinInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: Theme.text
                                    selectionColor: Theme.signal
                                    selectedTextColor: Theme.base
                                    font.family: Theme.font
                                    font.features: Theme.fontFeatures
                                    font.pixelSize: Theme.sizeRead
                                    clip: true
                                    text: pinBox.pinQuery
                                    onTextEdited: pinBox.pinQuery = text
                                    Accessible.role: Accessible.EditableText
                                    Accessible.name: qsTr("Search installed apps")
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: pinInput.text.length === 0
                                        text: "SEARCH INSTALLED APPS…"
                                        color: Theme.textSecondary
                                        font.family: Theme.font
                                        font.features: Theme.fontFeatures
                                        font.pixelSize: Theme.sizeRead
                                    }
                                }
                            }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 3
                                Repeater {
                                    model: card.tab.pinnedCandidates(mrow.ov, pinBox.pinQuery)
                                    CustomizerChoice {
                                        required property var modelData
                                        text: "+ " + modelData.name
                                        hint: modelData.comment || modelData.id
                                        implicitWidth: Math.max(60, text.length * 6 + 14)
                                        implicitHeight: 19
                                        onPicked: {
                                            card.tab.addPinnedApp(mrow.mk, mrow.ov, modelData.id)
                                            pinBox.pinQuery = ""
                                            pinInput.text = ""
                                        }
                                    }
                                }
                            }
                        }
                        // Expander-specific configuration when this module is an expander*
                        ColumnLayout {
                            id: expCol
                            visible: ShellState.isExpanderKey(mrow.modelData.key)
                            Layout.fillWidth: true; spacing: 4
                            readonly property var expMods: Array.isArray(mrow.ov.modules) ? mrow.ov.modules : []
                            readonly property var expEvents: Array.isArray(mrow.ov.peekOnEvents) ? mrow.ov.peekOnEvents : []
                            RowLayout {
                                Layout.fillWidth: true; spacing: 4
                                CustomizerLabel { text: "EXPANDER // " + expCol.expMods.length + " MODS"; color: Theme.text; font.pixelSize: Theme.sizeRead; Layout.fillWidth: true }
                                CustomizerChoice {
                                    text: Ui.previewExpanderKey === mrow.mk ? "● PREVIEWING" : "PREVIEW OPEN"
                                    active: Ui.previewExpanderKey === mrow.mk
                                    Layout.fillWidth: false; implicitWidth: 88; implicitHeight: 17
                                    onPicked: Ui.previewExpanderKey = (Ui.previewExpanderKey === mrow.mk ? "" : mrow.mk)
                                }
                            }
                            CustomizerPicker {
                                options: [ { v: "hover", t: "HOVER" }, { v: "click", t: "CLICK" }, { v: "hover+click", t: "HOV+PIN" }, { v: "event", t: "EVENT" } ]
                                current: mrow.ov.trigger || "hover+click"
                                onChose: v => ShellState.setModule(mrow.mk, "trigger", v)
                            }
                            CustomizerPicker {
                                options: [ { v: "left", t: "← LEFT" }, { v: "right", t: "RIGHT →" }, { v: "both", t: "↔ BOTH" }, { v: "shelf", t: "↕ SHELF" } ]
                                current: mrow.ov.direction || "left"
                                onChose: v => ShellState.setModule(mrow.mk, "direction", v)
                            }
                            CustomizerPicker {
                                options: [ { v: "chevrons", t: "‹›" }, { v: "plus", t: "+" }, { v: "dots", t: "::" }, { v: "count", t: "+N" }, { v: "custom", t: "TEXT" } ]
                                current: mrow.ov.glyph || "chevrons"
                                onChose: v => ShellState.setModule(mrow.mk, "glyph", v)
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 4
                                TacticalToggle { settingsRow: true; label: "Count"; checked: mrow.ov.showCount !== false; onToggled: on => ShellState.setModule(mrow.mk, "showCount", on) }
                                CustomizerChoice { text: "INHERIT"; active: (mrow.ov.panelStyle || "inherit") === "inherit"; onPicked: ShellState.setModule(mrow.mk, "panelStyle", "inherit") }
                                CustomizerChoice { text: "POCKET"; active: mrow.ov.panelStyle === "detached"; onPicked: ShellState.setModule(mrow.mk, "panelStyle", "detached") }
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                CustomizerSlider { Layout.fillWidth: true; label: "Open"; from: 0; to: 800; step: 20; unit: "ms"; displayScale: 1
                                                   value: mrow.ov.openDelayMs !== undefined ? Number(mrow.ov.openDelayMs) : 80
                                                   onMoved: v => ShellState.setModule(mrow.mk, "openDelayMs", v) }
                                CustomizerSlider { Layout.fillWidth: true; label: "Linger"; from: 150; to: 3000; step: 50; unit: "ms"; displayScale: 1
                                                   value: mrow.ov.closeDelayMs !== undefined ? Number(mrow.ov.closeDelayMs) : 550
                                                   onMoved: v => ShellState.setModule(mrow.mk, "closeDelayMs", v) }
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 3
                                CustomizerLabel { text: "EVENTS"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                                Repeater {
                                    model: [ { v: "notifications", t: "NOTIF" }, { v: "volume", t: "VOL" }, { v: "music", t: "MUSIC" }, { v: "workspace", t: "WS" } ]
                                    CustomizerChoice {
                                        required property var modelData
                                        text: modelData.t; implicitHeight: 17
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
                                        Layout.fillWidth: false; implicitWidth: Math.max(48, text.length * 6 + 12); implicitHeight: 17
                                        text: card.tab.modLabel(modelData)
                                        active: expCol.expMods.indexOf(modelData) >= 0
                                        onPicked: ShellState.toggleExpanderModule(card.tab.ctx.barId, mrow.mk, modelData, true)
                                    }
                                }
                            }
                            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 3
                            CustomizerChoice { text: "GLASS"; onPicked: card.tab.splitModule(mrow.mk, { split: true, attach: "floating", fill: "glass", border: "hairline", cornerRadius: 999, chamferSize: 0 }) }
                            CustomizerChoice { text: "NOTCH"; onPicked: card.tab.splitModule(mrow.mk, { split: true, attach: "notch", fill: "solid", border: "accent", cornerRadius: 0, chamferSize: 12 }) }
                            CustomizerChoice { text: "COCKPIT"; onPicked: card.tab.splitModule(mrow.mk, { split: true, attach: "floating", fill: "solid", border: "double-bevel", cornerRadius: 0, chamferSize: 10 }) }
                            CustomizerChoice { text: "FRAMELESS"; hint: "No fill, no border"; onPicked: card.tab.splitModule(mrow.mk, { split: true, attach: "floating", fill: "none", border: "none" }) }
                        }
                        CustomizerPicker {
                            options: [ { v: "", t: "AUTO" }, { v: "pill", t: "PILL" }, { v: "chamfer", t: "CHAMF" }, { v: "square", t: "SQR" }, { v: "parallelogram", t: "SLANT" } ]
                            current: mrow.ov.shapeOverride || ""; onChose: v => ShellState.setModule(mrow.mk, "shapeOverride", v || undefined)
                        }
                        CustomizerPicker {
                            options: [ { v: "", t: "AUTO" }, { v: "solid", t: "SOLID" }, { v: "glass", t: "GLASS" }, { v: "tinted", t: "TINT" }, { v: "none", t: "NONE" } ]
                            current: mrow.ov.fill || ""; onChose: v => ShellState.setModule(mrow.mk, "fill", v || undefined)
                        }
                        CustomizerPicker {
                            options: [ { v: "", t: "AUTO" }, { v: "hairline", t: "HAIR" }, { v: "double-bevel", t: "BEVEL" }, { v: "stepped", t: "STEP" }, { v: "accent", t: "ACC" }, { v: "none", t: "NONE" } ]
                            current: mrow.ov.border || ""; onChose: v => ShellState.setModule(mrow.mk, "border", v || undefined)
                        }
                        CustomizerPicker {
                            options: [ { v: "", t: "A:AUTO" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" }, { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" }, { v: "muted", t: "MUTE" } ]
                            current: mrow.ov.accent || ""; onChose: v => ShellState.setModule(mrow.mk, "accent", v || undefined)
                        }
                        CustomizerPicker {
                            options: [ { v: "", t: "B:AUTO" }, { v: "hairline", t: "HAIR" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" }, { v: "warning", t: "WARN" }, { v: "text", t: "TXT" } ]
                            current: mrow.ov.borderColor || ""; onChose: v => ShellState.setModule(mrow.mk, "borderColor", v || undefined)
                        }
                        CustomizerPicker {
                            options: [ { v: "", t: "T:AUTO" }, { v: "text", t: "TXT" }, { v: "muted", t: "MUTE" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" }, { v: "warning", t: "WARN" } ]
                            current: mrow.ov.textColor || ""; onChose: v => ShellState.setModule(mrow.mk, "textColor", v || undefined)
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            CustomizerSlider { Layout.fillWidth: true; label: "Radius"; from: 0; to: 32; step: 1; unit: "px"; displayScale: 1
                                               value: mrow.ov.cornerRadius !== undefined ? Number(mrow.ov.cornerRadius) : (card.tab.ctx.g("cornerRadius") || 0)
                                               onMoved: v => ShellState.setModule(mrow.mk, "cornerRadius", v) }
                            CustomizerSlider { Layout.fillWidth: true; label: "Chamfer"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                                               value: mrow.ov.chamferSize !== undefined ? Number(mrow.ov.chamferSize) : (card.tab.ctx.g("chamferSize") || 0)
                                               onMoved: v => ShellState.setModule(mrow.mk, "chamferSize", v) }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            CustomizerSlider { Layout.fillWidth: true; label: "Opacity"; from: 0; to: 1
                                               value: mrow.ov.opacity !== undefined ? Number(mrow.ov.opacity) : (card.tab.ctx.g("opacity") || 0.92)
                                               onMoved: v => ShellState.setModule(mrow.mk, "opacity", v) }
                            CustomizerSlider { Layout.fillWidth: true; label: "Border"; from: 0; to: 4; step: 1; unit: "px"; displayScale: 1
                                               value: mrow.ov.borderSize !== undefined ? Number(mrow.ov.borderSize) : (card.tab.ctx.g("borderSize") !== undefined ? card.tab.ctx.g("borderSize") : 1)
                                               onMoved: v => ShellState.setModule(mrow.mk, "borderSize", v) }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 4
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
            visible: card.tab.unusedMods.length > 0; Layout.fillWidth: true; spacing: 4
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
