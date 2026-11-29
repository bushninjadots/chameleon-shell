pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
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
    margins.top: sel ? sel.y + 10 : 0
    margins.left: sel ? Math.max(16, Math.min((screen ? screen.width : 1920) - implicitWidth - 16, sel.x + sel.w / 2 - implicitWidth / 2)) : 0
    implicitWidth: 400
    implicitHeight: Math.min(540, col.implicitHeight + 24)
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-inspector"
    WlrLayershell.layer: WlrLayer.Overlay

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
                spacing: 7

                // Header
                RowLayout {
                    Layout.fillWidth: true; spacing: 6
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 1
                        EditorLabel { text: (insp.sel ? insp.editor.labelOf(insp.sel.key) : "") + " // MODULE"; font.pixelSize: Theme.sizeLg }
                        EditorLabel { text: insp.mk.toUpperCase().replace(/^TOP\./, "TOP-BAR."); color: Theme.muted; font.pixelSize: Theme.sizeXs }
                    }
                    EditorChip {
                        visible: insp.hasAnyOv
                        text: "↺ RESET ALL"; Layout.fillWidth: false; implicitWidth: 74
                        onPicked: ShellState.clearModule(insp.mk)
                    }
                    EditorLabel { text: "✕"; color: Theme.textSecondary; font.pixelSize: Theme.sizeMd
                            MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: Ui.selected = null } }
                }

                // ── Always-visible Split / Edge Attachment / Quick Visual Presets Card ──
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: splitCard.implicitHeight + 12
                    color: Theme.base; border.width: 1; border.color: insp.isSplit ? Theme.signal : Theme.hairline
                    ColumnLayout {
                        id: splitCard
                        x: 8; y: 6; width: parent.width - 16; spacing: 5

                        RowLayout {
                            Layout.fillWidth: true; spacing: 4
                            EditorLabel { text: "ISLAND MODE"; color: insp.isSplit ? Theme.signal : Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 82 }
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
                            EditorLabel { text: "EDGE"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 82 }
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
                        RowLayout {
                            Layout.fillWidth: true; spacing: 3
                            EditorLabel { text: "QUICK LOOK"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 82 }
                            EditorChip { text: "GLASS"; onPicked: ShellState.setModuleMany(insp.mk, { split: true, attach: "floating", fill: "glass", border: "hairline", cornerRadius: 999, chamferSize: 0 }) }
                            EditorChip { text: "NOTCH"; onPicked: ShellState.setModuleMany(insp.mk, { split: true, attach: "notch", fill: "solid", border: "accent", cornerRadius: 0, chamferSize: 12 }) }
                            EditorChip { text: "COCKPIT"; onPicked: ShellState.setModuleMany(insp.mk, { split: true, attach: "floating", fill: "solid", border: "double-bevel", cornerRadius: 0, chamferSize: 10 }) }
                            EditorChip { text: "BRACKETS"; onPicked: ShellState.setModuleMany(insp.mk, { split: true, attach: "floating", fill: "none", border: "brackets", cornerRadius: 0, chamferSize: 4 }) }
                            EditorChip { text: "FRAMELESS"; onPicked: ShellState.setModuleMany(insp.mk, { split: true, attach: "floating", fill: "none", border: "none" }) }
                        }
                    }
                }

                // ── Sub-tabs: [EXPANDER] | SURFACE | SHAPE | COLORS ──
                RowLayout {
                    Layout.fillWidth: true; spacing: 3
                    EditorChip { visible: insp.isExpander; text: "00 EXPANDER"; active: insp.inspTab === "expander"; onPicked: insp.inspTab = "expander" }
                    EditorChip { visible: insp.isHerdr; text: "00 HERDR"; active: insp.inspTab === "herdr"; onPicked: insp.inspTab = "herdr" }
                    EditorChip { text: "01 SURFACE"; active: insp.inspTab === "surface"; onPicked: insp.inspTab = "surface" }
                    EditorChip { text: "02 SHAPE"; active: insp.inspTab === "shape"; onPicked: insp.inspTab = "shape" }
                    EditorChip { text: "03 COLORS"; active: insp.inspTab === "colors"; onPicked: insp.inspTab = "colors" }
                }

                HerdrInspectorTab { visible: insp.isHerdr && insp.inspTab === "herdr"; Layout.fillWidth: true; mk: insp.mk; ov: insp.ov }
                // TAB 0: EXPANDER CONFIG
                ColumnLayout {
                    id: expTabCol
                    visible: insp.isExpander && insp.inspTab === "expander"
                    Layout.fillWidth: true; spacing: 6
                    readonly property var expMods: Array.isArray(insp.ov.modules) ? insp.ov.modules : []
                    readonly property var expEvents: Array.isArray(insp.ov.peekOnEvents) ? insp.ov.peekOnEvents : []
                    RowLayout {
                        Layout.fillWidth: true; spacing: 4
                        EditorLabel { text: "TRIGGER"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 64 }
                        Repeater {
                            model: [ { v: "hover", t: "HOVER" }, { v: "click", t: "CLICK" }, { v: "hover+click", t: "HOV+PIN" }, { v: "event", t: "EVENT" } ]
                            EditorChip { required property var modelData; text: modelData.t; active: (insp.ov.trigger || "hover+click") === modelData.v; onPicked: ShellState.setModule(insp.mk, "trigger", modelData.v) }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 4
                        EditorLabel { text: "SLIDE"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 64 }
                        Repeater {
                            model: [ { v: "left", t: "← L" }, { v: "right", t: "R →" }, { v: "both", t: "↔ BOTH" }, { v: "shelf", t: "↕ SHELF" } ]
                            EditorChip { required property var modelData; text: modelData.t; active: (insp.ov.direction || "left") === modelData.v; onPicked: ShellState.setModule(insp.mk, "direction", modelData.v) }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 4
                        EditorLabel { text: "GLYPH"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 64 }
                        Repeater {
                            model: [ { v: "chevrons", t: "‹›" }, { v: "plus", t: "+" }, { v: "dots", t: "::" }, { v: "count", t: "+N" } ]
                            EditorChip { required property var modelData; text: modelData.t; active: (insp.ov.glyph || "chevrons") === modelData.v; onPicked: ShellState.setModule(insp.mk, "glyph", modelData.v) }
                        }
                        EditorChip { text: Ui.previewExpanderKey === insp.mk ? "● OPEN" : "PREVIEW"; active: Ui.previewExpanderKey === insp.mk; onPicked: Ui.previewExpanderKey = (Ui.previewExpanderKey === insp.mk ? "" : insp.mk) }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        ParametricSlider { Layout.fillWidth: true; label: "OPEN"; from: 0; to: 800; step: 20; unit: "ms"; displayScale: 1
                                           value: insp.ov.openDelayMs !== undefined ? Number(insp.ov.openDelayMs) : 80
                                           onMoved: v => ShellState.setModule(insp.mk, "openDelayMs", v) }
                        ParametricSlider { Layout.fillWidth: true; label: "LINGER"; from: 150; to: 3000; step: 50; unit: "ms"; displayScale: 1
                                           value: insp.ov.closeDelayMs !== undefined ? Number(insp.ov.closeDelayMs) : 550
                                           onMoved: v => ShellState.setModule(insp.mk, "closeDelayMs", v) }
                    }
                    EditorLabel { text: "MODULES INSIDE EXPANDER (" + expTabCol.expMods.length + ")"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
                    Flow {
                        Layout.fillWidth: true; spacing: 3
                        Repeater {
                            model: insp.editor.allKeys
                            Rectangle {
                                id: emChip; required property string modelData
                                readonly property bool on: expTabCol.expMods.indexOf(modelData) >= 0
                                width: emLbl.implicitWidth + 10; height: 18
                                color: on ? Theme.signal : (emMa.containsMouse ? Theme.elevated : Theme.base)
                                border.width: on ? 0 : 1; border.color: Theme.hairline
                                EditorLabel { id: emLbl; anchors.centerIn: parent; text: insp.editor.labelOf(emChip.modelData); color: emChip.on ? Theme.base : Theme.muted; font.pixelSize: Theme.sizeXs }
                                MouseArea { id: emMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ShellState.toggleExpanderModule(insp.bid, insp.mk, emChip.modelData, true) }
                            }
                        }
                    }
                }

                // TAB 1: SURFACE
                ColumnLayout {
                    visible: insp.inspTab === "surface"
                    Layout.fillWidth: true; spacing: 6
                    MediaLayoutSection { visible: insp.sel?.key === "media"; mk: insp.mk; mode: insp.ov.mediaLayout || "rotor" }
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
                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        ParametricSlider {
                            Layout.fillWidth: true; label: "BG OPACITY"; from: 0; to: 1; step: 0.02
                            value: insp.cur("opacity") !== undefined ? insp.cur("opacity") : 0.92
                            onMoved: v => ShellState.setModule(insp.mk, "opacity", v)
                        }
                        ParametricSlider {
                            Layout.fillWidth: true; label: "PADDING"; from: 4; to: 24; step: 1; unit: "px"; displayScale: 1
                            value: insp.ov.padX !== undefined ? Number(insp.ov.padX) : 10
                            onMoved: v => ShellState.setModule(insp.mk, "padX", v)
                        }
                        EditorLabel {
                            text: "↺"; color: (insp.isOv("opacity") || insp.isOv("padX")) ? Theme.signal : Theme.elevated; font.pixelSize: Theme.sizeLg + 1
                            Layout.alignment: Qt.AlignBottom
                            MouseArea { anchors.fill: parent; anchors.margins: -6; enabled: insp.isOv("opacity") || insp.isOv("padX"); cursorShape: Qt.PointingHandCursor
                                        onClicked: { ShellState.resetModule(insp.mk, "opacity"); ShellState.resetModule(insp.mk, "padX") } }
                        }
                    }
                }

                // TAB 2: SHAPE & BORDERS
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
                        ParametricSlider {
                            Layout.fillWidth: true; label: "RADIUS"; from: 0; to: 32; step: 1; unit: "px"; displayScale: 1
                            value: insp.cur("cornerRadius") || 0
                            onMoved: v => ShellState.setModule(insp.mk, "cornerRadius", v)
                        }
                        ParametricSlider {
                            Layout.fillWidth: true; label: "CHAMFER"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                            value: insp.cur("chamferSize") || 0
                            onMoved: v => ShellState.setModule(insp.mk, "chamferSize", v)
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        ParametricSlider {
                            Layout.fillWidth: true; label: "ANGLE"; from: 15; to: 75; step: 1; unit: "°"; displayScale: 1
                            value: insp.cur("chamferAngle") || 45
                            onMoved: v => ShellState.setModule(insp.mk, "chamferAngle", v)
                        }
                        ParametricSlider {
                            Layout.fillWidth: true; label: "BORDER SIZE"; from: 0; to: 4; step: 1; unit: "px"; displayScale: 1
                            value: insp.cur("borderSize") !== undefined ? insp.cur("borderSize") : 1
                            onMoved: v => ShellState.setModule(insp.mk, "borderSize", v)
                        }
                        EditorLabel {
                            text: "↺"; color: (insp.isOv("chamferAngle") || insp.isOv("borderSize")) ? Theme.signal : Theme.elevated; font.pixelSize: Theme.sizeLg + 1
                            Layout.alignment: Qt.AlignBottom
                            MouseArea { anchors.fill: parent; anchors.margins: -6; enabled: insp.isOv("chamferAngle") || insp.isOv("borderSize"); cursorShape: Qt.PointingHandCursor
                                        onClicked: { ShellState.resetModule(insp.mk, "chamferAngle"); ShellState.resetModule(insp.mk, "borderSize") } }
                        }
                    }
                }

                // TAB 3: COLORS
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
                // Footer: quick section move + STASH + CLOSE
                RowLayout {
                    Layout.fillWidth: true; spacing: 4
                    EditorLabel { text: "SECTION"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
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
                    EditorLabel { text: "STASH"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs
                            MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: insp.editor.stash(insp.sel) } }
                    Item { Layout.preferredWidth: 10 }
                    EditorLabel { text: "CLOSE"; color: Theme.signal; font.pixelSize: Theme.sizeXs
                            MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: Ui.selected = null } }
                }
            }
        }
    }
}
