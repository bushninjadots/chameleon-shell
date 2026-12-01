pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import qs.modules.customizer
import "../bar/ModuleCatalog.js" as Catalog

PanelWindow {
    required property var editor
    id: insp
    readonly property var sel: Ui.selected
    readonly property bool isExpander: sel !== null && ShellState.isExpanderKey(sel.key)
    readonly property bool isHerdr: sel !== null && sel.key === "herdr"
    property string inspTab: "surface"   // expander | herdr | surface | shape | colors
    onSelChanged: if (sel !== null) inspTab = ShellState.isExpanderKey(sel.key) ? "expander" : sel.key === "herdr" ? "herdr" : "surface"
    visible: Ui.editMode && sel !== null
    screen: insp.editor.screenNow
    anchors { top: true; left: true }
    margins.top: sel ? Math.max(16, Math.min((screen ? screen.height : 1080) - implicitHeight - 16,
        sel.y > (screen ? screen.height : 1080) * 0.55 ? (sel.y - (sel.h || 28) - implicitHeight - 12) : sel.y + 10)) : 0
    margins.left: sel ? Math.max(16, Math.min((screen ? screen.width : 1920) - implicitWidth - 16, sel.x + sel.w / 2 - implicitWidth / 2)) : 0
    implicitWidth: 400
    implicitHeight: Math.min(540, col.implicitHeight + 24)
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-inspector"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    readonly property string mk: sel ? sel.moduleKey : ""
    readonly property string bid: sel ? sel.barId : "top"
    readonly property var ov: (ShellState.layout.moduleOverrides || {})[mk] || {}
    readonly property bool isSplit: ov.split === true || Boolean(ov.attach && ov.attach !== "inherit")
    readonly property string curAttach: ov.attach || "inherit"
    readonly property bool hasAnyOv: Object.keys(ov).length > 0

    function cur(k) { return ShellState.resolve(bid, mk, k) }
    function parentVal(k) { return ShellState.barValue(bid, k) }
    function parentTier(k) { const bp = ((ShellState.geometry.bars || {})[bid]) || {}; return bp[k] !== undefined ? "Bar" : "Global" }
    function isOv(k) { return ShellState.sourceOf(bid, mk, k) === "module" }
    function shapeName(r, c) { return c > 0 && r > 0 ? "Fillet " + c + "/" + r : c > 0 ? "Chamfer " + c + "px" : r >= 99 ? "Pill" : r > 0 ? "Round " + r + "px" : "Square" }
    function title(s) { return s ? s.charAt(0).toUpperCase() + s.slice(1) : "Inherit" }

    AdaptiveContainer {
        barId: "top"
        anchors.fill: parent
        panelOpacity: 0.98
        fillMode: "solid"
        shapeOverride: "inherit"
        radius: Math.min(inh("cornerRadius", 8), 8)
        chamfer: Math.min(inh("chamferSize", 0), 8)
        focus: true
        Keys.onEscapePressed: Ui.selected = null
        Flickable {
            id: inspFlick
            anchors.fill: parent
            anchors.margins: 12
            contentWidth: width
            contentHeight: col.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick

            ColumnLayout {
                id: col
                width: inspFlick.width
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true; spacing: 6
                    ColumnLayout {
                        spacing: 1
                        EditorLabel { text: (insp.sel ? insp.editor.labelOf(insp.sel.key) : ""); font.pixelSize: Theme.sizeLg }
                        EditorLabel { text: insp.mk.toUpperCase().replace(/^TOP\./, "TOP-BAR."); color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                    }
                    Item { Layout.fillWidth: true }
                    EditorChip {
                        visible: insp.hasAnyOv
                        text: "↺ RESET ALL"; Layout.fillWidth: false; implicitWidth: 74
                        onPicked: ShellState.clearModule(insp.mk)
                    }
                    EditorChip { text: "✕"; hint: "Close inspector"; Layout.fillWidth: false; implicitWidth: 24; onPicked: Ui.selected = null }
                }

                ColumnLayout {
                    Layout.fillWidth: true; spacing: 8
                    RowLayout {
                        Layout.fillWidth: true; spacing: 4
                        EditorLabel { text: "ISLAND MODE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 82 }
                        EditorChip {
                            text: "GROUPED"; active: !insp.isSplit
                            onPicked: ShellState.setModuleMany(insp.mk, { split: undefined, attach: undefined })
                        }
                        EditorChip {
                            text: "SPLIT APART"; active: insp.isSplit
                            onPicked: ShellState.setModuleMany(insp.mk, { split: true })
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 3
                        EditorLabel { text: "EDGE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 82 }
                        Repeater {
                            model: [ { v: "inherit", t: "INHERIT" }, { v: "floating", t: "FLOAT" }, { v: "flush", t: "FLUSH" }, { v: "notch", t: "NOTCH" } ]
                            EditorChip {
                                required property var modelData
                                text: modelData.t
                                active: insp.curAttach === modelData.v
                                onPicked: {
                                    if (modelData.v === "inherit") ShellState.setModule(insp.mk, "attach", undefined)
                                    else ShellState.setModuleMany(insp.mk, { split: true, attach: modelData.v })
                                }
                            }
                        }
                    }
                    EditorLabel { text: "Quick looks"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 3
                        EditorChip { text: "GLASS"; hint: "Split into a floating island with a glass pill"; onPicked: ShellState.setModuleMany(insp.mk, { split: true, attach: "floating", fill: "glass", border: "hairline", cornerRadius: 999, chamferSize: 0 }) }
                        EditorChip { text: "NOTCH"; hint: "Split and attach a chamfered notch to the edge"; onPicked: ShellState.setModuleMany(insp.mk, { split: true, attach: "notch", fill: "solid", border: "accent", cornerRadius: 0, chamferSize: 12 }) }
                        EditorChip { text: "COCKPIT"; hint: "Split into a floating island with a double-bevel border"; onPicked: ShellState.setModuleMany(insp.mk, { split: true, attach: "floating", fill: "solid", border: "double-bevel", cornerRadius: 0, chamferSize: 10 }) }
                        EditorChip { text: "BRACKETS"; hint: "Split into a floating island with corner brackets"; onPicked: ShellState.setModuleMany(insp.mk, { split: true, attach: "floating", fill: "none", border: "brackets", cornerRadius: 0, chamferSize: 4 }) }
                        EditorChip { text: "FRAMELESS"; hint: "Split into a floating island with no fill or border"; onPicked: ShellState.setModuleMany(insp.mk, { split: true, attach: "floating", fill: "none", border: "none" }) }
                    }
                }
                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.hairline }

                RowLayout {
                    Layout.fillWidth: true; spacing: 3
                    EditorChip { visible: insp.isExpander; text: "EXPANDER"; active: insp.inspTab === "expander"; onPicked: insp.inspTab = "expander" }
                    EditorChip { visible: insp.isHerdr; text: "HERDR"; active: insp.inspTab === "herdr"; onPicked: insp.inspTab = "herdr" }
                    EditorChip { text: "SURFACE"; active: insp.inspTab === "surface"; onPicked: insp.inspTab = "surface" }
                    EditorChip { text: "SHAPE"; active: insp.inspTab === "shape"; onPicked: insp.inspTab = "shape" }
                    EditorChip { text: "COLORS"; active: insp.inspTab === "colors"; onPicked: insp.inspTab = "colors" }
                }

                HerdrInspectorTab { visible: insp.isHerdr && insp.inspTab === "herdr"; Layout.fillWidth: true; mk: insp.mk; ov: insp.ov }
                ColumnLayout {
                    id: expTabCol
                    visible: insp.isExpander && insp.inspTab === "expander"
                    Layout.fillWidth: true; spacing: 6
                    readonly property var expMods: Array.isArray(insp.ov.modules) ? insp.ov.modules : []
                    readonly property var expEvents: Array.isArray(insp.ov.peekOnEvents) ? insp.ov.peekOnEvents : []
                    RowLayout {
                        Layout.fillWidth: true; spacing: 4
                        EditorLabel { text: "TRIGGER"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 64 }
                        Repeater {
                            model: [ { v: "hover", t: "HOVER" }, { v: "click", t: "CLICK" }, { v: "hover+click", t: "HOV+PIN" }, { v: "event", t: "EVENT" } ]
                            EditorChip { required property var modelData; text: modelData.t; active: (insp.ov.trigger || "hover+click") === modelData.v; onPicked: ShellState.setModule(insp.mk, "trigger", modelData.v) }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 4
                        EditorLabel { text: "SLIDE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 64 }
                        Repeater {
                            model: [ { v: "left", t: "← L" }, { v: "right", t: "R →" }, { v: "both", t: "↔ BOTH" }, { v: "shelf", t: "↕ SHELF" } ]
                            EditorChip { required property var modelData; text: modelData.t; active: (insp.ov.direction || "left") === modelData.v; onPicked: ShellState.setModule(insp.mk, "direction", modelData.v) }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 4
                        EditorLabel { text: "GLYPH"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 64 }
                        Repeater {
                            model: [ { v: "chevrons", t: "‹›" }, { v: "plus", t: "+" }, { v: "dots", t: "::" }, { v: "count", t: "+N" } ]
                            EditorChip { required property var modelData; text: modelData.t; active: (insp.ov.glyph || "chevrons") === modelData.v; onPicked: ShellState.setModule(insp.mk, "glyph", modelData.v) }
                        }
                        EditorChip { text: Ui.previewExpanderKey === insp.mk ? "● OPEN" : "PREVIEW"; active: Ui.previewExpanderKey === insp.mk; onPicked: Ui.previewExpanderKey = (Ui.previewExpanderKey === insp.mk ? "" : insp.mk) }
                    }
                    CustomizerCard {
                        title: "Advanced timing"
                        open: false
                        CustomizerSlider { Layout.fillWidth: true; label: "Open delay"; from: 0; to: 800; step: 20; unit: "ms"; displayScale: 1
                                           value: insp.ov.openDelayMs !== undefined ? Number(insp.ov.openDelayMs) : 80
                                           onMoved: v => ShellState.setModule(insp.mk, "openDelayMs", v) }
                        CustomizerSlider { Layout.fillWidth: true; label: "Close delay"; from: 150; to: 3000; step: 50; unit: "ms"; displayScale: 1
                                           value: insp.ov.closeDelayMs !== undefined ? Number(insp.ov.closeDelayMs) : 550
                                           onMoved: v => ShellState.setModule(insp.mk, "closeDelayMs", v) }
                    }
                    EditorLabel { text: "MODULES INSIDE EXPANDER (" + expTabCol.expMods.length + ")"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                    Flow {
                        Layout.fillWidth: true; spacing: 3
                        Repeater {
                            model: insp.editor.allKeys
                            EditorChip {
                                id: emChip; required property string modelData
                                text: insp.editor.labelOf(modelData)
                                active: expTabCol.expMods.indexOf(modelData) >= 0
                                width: text.length * 7 + 12; height: implicitHeight
                                onPicked: ShellState.toggleExpanderModule(insp.bid, insp.mk, emChip.modelData, true)
                            }
                        }
                    }
                }

                ColumnLayout {
                    visible: insp.inspTab === "surface"
                    Layout.fillWidth: true; spacing: 6
                    EditorRow {
                        visible: insp.sel?.key === "workspaces"
                        title: "WORKSPACE STYLE"
                        value: insp.ov.workspaceStyle === "chevrons" ? "Chevrons" : "Pills"
                        parentText: "Default / Pills"; overridden: insp.isOv("workspaceStyle")
                        resetFn: () => ShellState.resetModule(insp.mk, "workspaceStyle")
                        options: ["Pills", "Chevrons"].map(label => ({ t: label, apply: () => ShellState.setModule(insp.mk, "workspaceStyle", label.toLowerCase()) }))
                    }
                    FrameAttachSection { Layout.fillWidth: true; mk: insp.mk; bid: insp.bid; ov: insp.ov }   // CHAM-27 PLACE in frame
                    EditorRow {
                        title: "FILL"; value: insp.title(insp.cur("fill") || "solid"); overridden: insp.isOv("fill")
                        parentText: insp.parentTier("fill") + " / " + insp.title(insp.parentVal("fill") || "solid")
                        resetFn: () => ShellState.resetModule(insp.mk, "fill")
                        options: ["solid", "glass", "gradient", "tinted", "none"].map(v => ({ t: insp.title(v), apply: () => ShellState.setModule(insp.mk, "fill", v) }))
                    }
                    EditorRow {
                        readonly property var bn: ({ hairline: "Hair", "double-bevel": "Bevel", brackets: "Brack", stepped: "Step", accent: "Acc", glow: "Glow", dashed: "Dash", none: "None" })
                        title: "BORDER"; value: bn[insp.cur("border") || "hairline"]; overridden: insp.isOv("border")
                        parentText: insp.parentTier("border") + " / " + bn[insp.parentVal("border") || "hairline"]
                        resetFn: () => ShellState.resetModule(insp.mk, "border")
                        options: ["hairline", "double-bevel", "brackets", "stepped", "accent", "glow", "dashed", "none"].map(v => ({ t: bn[v], apply: () => ShellState.setModule(insp.mk, "border", v) }))
                    }
                    EditorRow {
                        readonly property var dn: ({ icon: "Icon", compact: "Compact", full: "Full" })
                        title: "DENSITY"; value: dn[insp.cur("density") || "compact"]; overridden: insp.isOv("density")
                        parentText: insp.parentTier("density") + " / " + dn[insp.parentVal("density") || "compact"]
                        resetFn: () => ShellState.resetModule(insp.mk, "density")
                        options: ["icon", "compact", "full"].map(v => ({ t: dn[v], apply: () => ShellState.setModule(insp.mk, "density", v) }))
                    }
                    CustomizerCard {
                        title: "Advanced surface"
                        open: false
                        CustomizerSlider {
                            Layout.fillWidth: true; label: "Background opacity"; from: 0; to: 1; step: 0.02
                            value: insp.cur("opacity") !== undefined ? insp.cur("opacity") : 0.92
                            onMoved: v => ShellState.setModule(insp.mk, "opacity", v)
                        }
                        CustomizerSlider {
                            Layout.fillWidth: true; label: "Padding"; from: 4; to: 24; step: 1; unit: "px"; displayScale: 1
                            value: insp.ov.padX !== undefined ? Number(insp.ov.padX) : 10
                            onMoved: v => ShellState.setModule(insp.mk, "padX", v)
                        }
                        EditorChip {
                            text: "↺ Reset"; hint: "Restore the parent values for these controls"
                            Layout.fillWidth: false; implicitWidth: 76
                            enabled: insp.isOv("opacity") || insp.isOv("padX")
                            onPicked: { ShellState.resetModule(insp.mk, "opacity"); ShellState.resetModule(insp.mk, "padX") }
                        }
                    }
                }

                ColumnLayout {
                    visible: insp.inspTab === "shape"
                    Layout.fillWidth: true; spacing: 6

                    EditorRow {
                        readonly property var sn: ({ inherit: "Inherit", pill: "Pill", chamfer: "Chamfer", square: "Square", parallelogram: "Slant -16°" })
                        title: "SHAPE MODE"; value: sn[insp.ov.shapeOverride || "inherit"]; overridden: insp.isOv("shapeOverride")
                        parentText: "Bar / Inherit"
                        resetFn: () => ShellState.resetModule(insp.mk, "shapeOverride")
                        options: ["inherit", "pill", "chamfer", "square", "parallelogram"].map(v => ({ t: sn[v], apply: () => ShellState.setModule(insp.mk, "shapeOverride", v === "inherit" ? undefined : v) }))
                    }
                    EditorRow {
                        title: "CORNERS"
                        value: insp.shapeName(insp.cur("cornerRadius") || 0, insp.cur("chamferSize") || 0)
                        overridden: insp.isOv("cornerRadius") || insp.isOv("chamferSize")
                        parentText: insp.parentTier("cornerRadius") + " / " + insp.shapeName(insp.parentVal("cornerRadius") || 0, insp.parentVal("chamferSize") || 0)
                        resetFn: () => { ShellState.resetModule(insp.mk, "cornerRadius"); ShellState.resetModule(insp.mk, "chamferSize") }
                        options: [ { t: "Square", r: 0, c: 0 }, { t: "Soft 8", r: 8, c: 0 }, { t: "Pill", r: 999, c: 0 }, { t: "Chamfer", r: 0, c: 12 }, { t: "Fillet", r: 6, c: 12 } ].map(o => ({
                            t: o.t, apply: () => ShellState.setModuleMany(insp.mk, { cornerRadius: o.r, chamferSize: o.c }) }))
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        CustomizerSlider {
                            Layout.fillWidth: true; label: "Corner radius"; from: 0; to: 32; step: 1; unit: "px"; displayScale: 1
                            enabled: (insp.cur("cornerRadius") || 0) < 99; opacity: enabled ? 1 : 0.4   // Pill (>=99) is a mode: a touch must not drop it to 32
                            value: Math.min(32, insp.cur("cornerRadius") || 0)
                            onMoved: v => ShellState.setModule(insp.mk, "cornerRadius", v)
                        }
                        CustomizerSlider {
                            Layout.fillWidth: true; label: "Chamfer cut"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                            value: insp.cur("chamferSize") || 0
                            onMoved: v => ShellState.setModule(insp.mk, "chamferSize", v)
                        }
                    }
                    CustomizerCard {
                        title: "Advanced shape"
                        open: false
                        CustomizerSlider {
                            Layout.fillWidth: true; label: "Chamfer angle"; from: 15; to: 75; step: 1; unit: "°"; displayScale: 1
                            value: insp.cur("chamferAngle") || 45
                            onMoved: v => ShellState.setModule(insp.mk, "chamferAngle", v)
                        }
                        CustomizerSlider {
                            Layout.fillWidth: true; label: "Border thickness"; from: 0; to: 4; step: 1; unit: "px"; displayScale: 1
                            value: insp.cur("borderSize") !== undefined ? insp.cur("borderSize") : 1
                            onMoved: v => ShellState.setModule(insp.mk, "borderSize", v)
                        }
                        EditorChip {
                            text: "↺ Reset"; hint: "Restore the parent values for these controls"
                            Layout.fillWidth: false; implicitWidth: 76
                            enabled: insp.isOv("chamferAngle") || insp.isOv("borderSize")
                            onPicked: { ShellState.resetModule(insp.mk, "chamferAngle"); ShellState.resetModule(insp.mk, "borderSize") }
                        }
                    }
                }

                ColumnLayout {
                    visible: insp.inspTab === "colors"
                    Layout.fillWidth: true; spacing: 6

                    EditorRow {
                        title: "ACCENT"; value: insp.title(insp.cur("accent") || "signal"); overridden: insp.isOv("accent")
                        parentText: "Theme / Signal"
                        resetFn: () => ShellState.resetModule(insp.mk, "accent")
                        options: ["signal", "nominal", "warning", "text", "muted"].map(v => ({ t: insp.title(v), apply: () => ShellState.setModule(insp.mk, "accent", v) }))
                    }
                    EditorRow {
                        title: "TEXT"; value: insp.title(insp.cur("textColor") || "inherit"); overridden: insp.isOv("textColor")
                        parentText: "Theme / Auto"
                        resetFn: () => ShellState.resetModule(insp.mk, "textColor")
                        options: ["text", "secondary", "muted", "signal", "nominal", "warning"].map(v => ({ t: insp.title(v), apply: () => ShellState.setModule(insp.mk, "textColor", v) }))
                    }
                    EditorRow {
                        title: "BORDER"; value: insp.title(insp.cur("borderColor") || "inherit"); overridden: insp.isOv("borderColor")
                        parentText: insp.parentTier("borderColor") + " / " + insp.title(insp.parentVal("borderColor") || "hairline")
                        resetFn: () => ShellState.resetModule(insp.mk, "borderColor")
                        options: ["hairline", "signal", "nominal", "warning", "text", "muted"].map(v => ({ t: insp.title(v), apply: () => ShellState.setModule(insp.mk, "borderColor", v) }))
                    }
                }
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline }
                RowLayout {
                    Layout.fillWidth: true; spacing: 4
                    EditorLabel { text: "SECTION"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                    Repeater {
                        model: [ { v: "left", t: "L" }, { v: "center", t: "C" }, { v: "right", t: "R" } ].concat(ShellState.bar(insp.bid).shape === "notch" && ShellState.frameModeOf(insp.bid) !== "tabs" ? (ShellState.bar(insp.bid).notches || []).map((n, i) => ({ v: "notch" + i, t: "BAY " + (i + 1) })) : [])
                        EditorChip {
                            required property var modelData
                            text: modelData.t; Layout.fillWidth: false; implicitWidth: modelData.t.length > 1 ? 40 : 24
                            active: insp.sel !== null && insp.sel.section === modelData.v
                            onPicked: if (modelData.v.indexOf("notch") !== 0) insp.editor.moveToSection(insp.sel, modelData.v); else { ShellState.layout = Catalog.placeInBay(ShellState.clone(ShellState.layout), insp.bid, insp.sel.key, Number(modelData.v.slice(5))); ShellState.scheduleSave("layout"); Ui.selected = null }
                        }
                    }
                    Item { Layout.fillWidth: true }
                    EditorChip { text: "STASH"; Layout.fillWidth: false; implicitWidth: 48; onPicked: insp.editor.stash(insp.sel) }
                    Item { Layout.preferredWidth: 10 }
                    EditorChip { text: "CLOSE"; Layout.fillWidth: false; implicitWidth: 48; onPicked: Ui.selected = null }
                }
            }
        }
    }
}
