pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import qs.modules.customizer
import "../bar/ModuleCatalog.js" as Catalog
import "../../services/state/ModuleStyle.js" as MS

PanelWindow {
    required property var editor
    id: insp
    readonly property var sel: Ui.selected
    readonly property bool isExpander: sel !== null && ShellState.isExpanderKey(sel.key)
    readonly property bool isHerdr: sel !== null && sel.key === "herdr"
    readonly property bool hasOptions: sel !== null && Catalog.optionKeys.indexOf(sel.key) >= 0
    property string inspTab: "surface"   // expander | herdr | options | surface | shape | colors
    onSelChanged: if (sel !== null) inspTab = ShellState.isExpanderKey(sel.key) ? "expander" : sel.key === "herdr" ? "herdr"
        : Catalog.optionKeys.indexOf(sel.key) >= 0 ? "options" : "surface"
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
    WlrLayershell.keyboardFocus: insp.editor.keyOwner === "module" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

    readonly property string mk: sel ? sel.moduleKey : ""
    readonly property string bid: sel ? sel.barId : "top"
    readonly property var ov: (ShellState.layout.moduleOverrides || {})[mk] || {}
    readonly property bool isSplit: ov.split === true || Boolean(ov.attach && ov.attach !== "inherit")
    readonly property bool singleBar: ["pill", "notch", "full"].indexOf(ShellState.bar(bid).shape) >= 0
    readonly property string curAttach: ov.attach || "inherit"
    readonly property bool hasAnyOv: Object.keys(ov).length > 0

    function cur(k) { return ShellState.resolve(bid, mk, k) }
    // the shared value under this module's own override: section, bar or global (services/state/ModuleStyle.js)
    function parentVal(k) { return MS.lookup(ShellState.geometry, null, bid, mk, k).value }
    function parentTier(k) { const s = MS.lookup(ShellState.geometry, null, bid, mk, k).source; return s.charAt(0).toUpperCase() + s.slice(1) }
    function isOv(k) { return ShellState.sourceOf(bid, mk, k) === "module" }
    function shapeName(r, c) { return c > 0 && r > 0 ? "Fillet " + c + "/" + r : c > 0 ? "Chamfer " + c + "px" : r >= 99 ? "Pill" : r > 0 ? "Round " + r + "px" : "Square" }
    function title(s) { return s ? s.charAt(0).toUpperCase() + s.slice(1) : "Inherit" }

    function styleChoices(key) {
        return Catalog.styleOptions[key].map(o => ({ t: o.t, apply: () => ShellState.setModule(insp.mk, key, o.v || undefined) }))
    }
    function styleLabel(key, value) {
        const option = Catalog.styleOptions[key].find(o => o.v === value)
        return option ? option.t : insp.title(value)
    }

    AdaptiveContainer {
        barId: "top"
        anchors.fill: parent
        panelOpacity: Math.max(0.94, inh("opacity", 0.94))
        fillMode: inh("fill", "glass") === "none" ? "glass" : inh("fill", "glass")
        shapeOverride: "inherit"
        radius: Theme.corner(10)
        chamfer: Math.min(inh("chamferSize", 0), 8)
        focus: true
        Keys.onPressed: e => insp.editor.handleKey(e)
        Rectangle { anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12 } height: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10); Accessible.ignored: true }   // glass sheen
        // global layout.inkBackdrop silk, loaded by URL so no module import can turn circular
        Loader {
            anchors.fill: parent; z: -1
            readonly property bool want: insp.visible
            onWantChanged: want ? setSource(Qt.resolvedUrl("../bento/BentoInkBackdrop.qml"), { shown: false }) : setSource("")
            Component.onCompleted: if (want) setSource(Qt.resolvedUrl("../bento/BentoInkBackdrop.qml"), { shown: false })
            onLoaded: {
                item.showAmbientOrb = false; item.silkOpacity = 0.14; item.settleWhenIdle = true; item.useExternalPointer = true
                item.shown = Qt.binding(() => insp.visible)
                item.extMousePos = Qt.binding(() => inspInk.pointerPos)
                item.extMouseStrength = Qt.binding(() => inspInk.pointerStrength)
            }
        }
        PointerInkLayer { id: inspInk; anchors.fill: parent; z: 55; active: insp.visible }   // pointer ink wake (layout.pointerInk)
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
                        EditorLabel { text: insp.sel ? [insp.editor.barName(insp.bid), insp.sel.section.indexOf("notch") === 0 ? qsTr("NOTCH %1").arg(Number(insp.sel.section.slice(5)) + 1) : insp.editor.placeName(insp.sel.section)].join(" · ") : ""; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                    }
                    Item { Layout.fillWidth: true }
                    EditorChip {
                        visible: insp.hasAnyOv
                        text: qsTr("↺ RESET ALL"); Layout.fillWidth: false; implicitWidth: captionWidth + 16
                        onPicked: ShellState.clearModule(insp.mk)
                    }
                    EditorChip { text: "✕"; hint: qsTr("Close inspector"); Layout.fillWidth: false; implicitWidth: 24; onPicked: Ui.selected = null }
                }

                ModuleStyleSummary { moduleKey: insp.mk; overrides: insp.ov }

                ColumnLayout {
                    Layout.fillWidth: true; spacing: 8
                    RowLayout {
                        Layout.fillWidth: true; spacing: 4
                        EditorLabel { text: qsTr("ISLAND MODE"); color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 82 }
                        EditorChip {
                            text: qsTr("GROUPED"); active: !insp.isSplit
                            onPicked: ShellState.setModuleMany(insp.mk, { split: undefined, attach: undefined })
                        }
                        EditorChip {
                            text: qsTr("SPLIT APART"); active: insp.isSplit; enabled: !insp.singleBar
                            hint: insp.singleBar ? "Split islands need the Islands or Frameless bar shape" : "Give this module its own island"
                            onPicked: ShellState.setModuleMany(insp.mk, { split: true })
                        }
                    }
                    CustomizerLabel {
                        visible: insp.singleBar
                        text: qsTr("This bar is one piece; switch the bar to Islands or Frameless for split modules.")
                        color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; wrapMode: Text.Wrap; Layout.fillWidth: true
                    }
                    RowLayout {
                        visible: !insp.singleBar
                        Layout.fillWidth: true; spacing: 3
                        EditorLabel { text: qsTr("EDGE"); color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 82 }
                        Repeater {
                            model: Catalog.moduleEdges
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
                    EditorLabel { visible: !insp.singleBar; text: qsTr("QUICK LOOKS"); color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                    RowLayout {
                        visible: !insp.singleBar
                        Layout.fillWidth: true; spacing: 3
                        Repeater {
                            model: Catalog.quickLooks
                            EditorChip {
                                required property var modelData
                                text: modelData.t; hint: modelData.hint
                                onPicked: ShellState.setModuleMany(insp.mk, modelData.patch)
                            }
                        }
                    }
                }
                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) }

                RowLayout {
                    Layout.fillWidth: true; spacing: 3
                    EditorChip { visible: insp.isExpander; text: qsTr("EXPANDER"); active: insp.inspTab === "expander"; onPicked: insp.inspTab = "expander" }
                    EditorChip { visible: insp.isHerdr; text: qsTr("HERDR"); active: insp.inspTab === "herdr"; onPicked: insp.inspTab = "herdr" }
                    EditorChip { visible: insp.hasOptions; text: qsTr("OPTIONS"); active: insp.inspTab === "options"; onPicked: insp.inspTab = "options" }
                    EditorChip { text: qsTr("SURFACE"); active: insp.inspTab === "surface"; onPicked: insp.inspTab = "surface" }
                    EditorChip { text: qsTr("SHAPE"); active: insp.inspTab === "shape"; onPicked: insp.inspTab = "shape" }
                    EditorChip { text: qsTr("COLORS"); active: insp.inspTab === "colors"; onPicked: insp.inspTab = "colors" }
                }

                HerdrInspectorTab { visible: insp.isHerdr && insp.inspTab === "herdr"; Layout.fillWidth: true; mk: insp.mk; ov: insp.ov }
                ModuleOptions { visible: insp.hasOptions && insp.inspTab === "options"; Layout.fillWidth: true; key: insp.sel ? insp.sel.key : ""; mk: insp.mk; ov: insp.ov }
                ExpanderInspectorTab { visible: insp.isExpander && insp.inspTab === "expander"; Layout.fillWidth: true; mk: insp.mk; bid: insp.bid; ov: insp.ov; editor: insp.editor }

                ColumnLayout {
                    visible: insp.inspTab === "surface"
                    Layout.fillWidth: true; spacing: 6
                    FrameAttachSection { Layout.fillWidth: true; mk: insp.mk; bid: insp.bid; ov: insp.ov }   // CHAM-27 PLACE in frame
                    IslandBackgrounds { barId: insp.bid; moduleKey: insp.mk; hasModule: insp.sel !== null }
                    EditorRow {
                        title: qsTr("FILL"); value: insp.styleLabel("fill", insp.isOv("fill") ? insp.cur("fill") : ""); overridden: insp.isOv("fill")
                        parentText: insp.parentTier("fill") + " / " + insp.styleLabel("fill", insp.parentVal("fill") || "solid")
                        resetFn: () => ShellState.resetModule(insp.mk, "fill")
                        options: insp.styleChoices("fill")
                    }
                    EditorRow {
                        title: qsTr("BORDER"); value: insp.styleLabel("border", insp.isOv("border") ? insp.cur("border") : ""); overridden: insp.isOv("border")
                        parentText: insp.parentTier("border") + " / " + insp.styleLabel("border", insp.parentVal("border") || "hairline")
                        resetFn: () => ShellState.resetModule(insp.mk, "border")
                        options: insp.styleChoices("border")
                    }
                    EditorRow {
                        title: qsTr("DENSITY"); value: insp.styleLabel("density", insp.isOv("density") ? insp.cur("density") : ""); overridden: insp.isOv("density")
                        parentText: insp.parentTier("density") + " / " + insp.styleLabel("density", insp.parentVal("density") || "compact")
                        resetFn: () => ShellState.resetModule(insp.mk, "density")
                        options: insp.styleChoices("density")
                    }
                    CustomizerCard {
                        title: qsTr("Advanced surface")
                        open: false
                        CustomizerSlider {
                            Layout.fillWidth: true; label: qsTr("Opacity"); from: 0; to: 1; step: 0.02
                            value: insp.cur("opacity") ?? 0.92
                            onMoved: v => ShellState.setModule(insp.mk, "opacity", v)
                        }
                        CustomizerSlider {
                            Layout.fillWidth: true; label: qsTr("Padding"); from: 4; to: 24; step: 1; unit: "px"; displayScale: 1
                            value: insp.ov.padX !== undefined ? Number(insp.ov.padX) : insp.ov.shapeOverride === "parallelogram" ? 12 : 8   // BarModuleSlot.pad fallback
                            onMoved: v => ShellState.setModule(insp.mk, "padX", v)
                        }
                        EditorChip {
                            text: qsTr("↺ Reset"); hint: qsTr("Restore the parent values for these controls")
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
                        title: qsTr("SHAPE"); value: insp.styleLabel("shapeOverride", insp.ov.shapeOverride === "inherit" ? "" : (insp.ov.shapeOverride || "")); overridden: insp.isOv("shapeOverride")
                        parentText: qsTr("Bar / Inherit")
                        resetFn: () => ShellState.resetModule(insp.mk, "shapeOverride")
                        options: insp.styleChoices("shapeOverride")
                    }
                    EditorRow {
                        title: qsTr("CORNERS")
                        value: insp.shapeName(insp.cur("cornerRadius") || 0, insp.cur("chamferSize") || 0)
                        overridden: insp.isOv("cornerRadius") || insp.isOv("chamferSize")
                        parentText: insp.parentTier("cornerRadius") + " / " + insp.shapeName(insp.parentVal("cornerRadius") || 0, insp.parentVal("chamferSize") || 0)
                        resetFn: () => { ShellState.resetModule(insp.mk, "cornerRadius"); ShellState.resetModule(insp.mk, "chamferSize") }
                        options: [ { t: "Square", r: 0, c: 0 }, { t: "Soft 8", r: 8, c: 0 }, { t: "Pill", r: 999, c: 0 }, { t: "Chamfer", r: 0, c: 8 }, { t: "Fillet", r: 6, c: 8 } ].map(o => ({
                            t: o.t, apply: () => ShellState.setModuleMany(insp.mk, { cornerRadius: o.r, chamferSize: o.c }) }))
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        CustomizerSlider {
                            Layout.fillWidth: true; label: qsTr("Corner radius"); from: 0; to: 14; step: 1; unit: "px"; displayScale: 1
                            enabled: (insp.cur("cornerRadius") || 0) < 99; opacity: enabled ? 1 : 0.4   // Pill (>=99) is a mode: a touch must not drop it to 14; island modules render at most 14 (AdaptiveContainer)
                            value: Math.min(14, insp.cur("cornerRadius") || 0)
                            onMoved: v => ShellState.setModule(insp.mk, "cornerRadius", v)
                        }
                        CustomizerSlider {
                            Layout.fillWidth: true; label: qsTr("Chamfer"); from: 0; to: Catalog.moduleChamferMax; step: 1; unit: "px"; displayScale: 1
                            value: insp.cur("chamferSize") || 0
                            onMoved: v => ShellState.setModule(insp.mk, "chamferSize", v)
                        }
                    }
                    CustomizerCard {
                        title: qsTr("Advanced shape")
                        open: false
                        CustomizerSlider {
                            Layout.fillWidth: true; label: qsTr("Chamfer angle"); from: 15; to: 75; step: 1; unit: "°"; displayScale: 1
                            value: insp.cur("chamferAngle") || 45
                            onMoved: v => ShellState.setModule(insp.mk, "chamferAngle", v)
                        }
                        CustomizerSlider {
                            Layout.fillWidth: true; label: qsTr("Border width"); from: 0; to: 4; step: 1; unit: "px"; displayScale: 1
                            value: insp.cur("borderSize") !== undefined ? insp.cur("borderSize") : 1
                            onMoved: v => ShellState.setModule(insp.mk, "borderSize", v)
                        }
                        EditorChip {
                            text: qsTr("↺ Reset"); hint: qsTr("Restore the parent values for these controls")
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
                        title: qsTr("ACCENT COLOUR"); value: insp.styleLabel("accent", insp.isOv("accent") ? insp.cur("accent") : ""); overridden: insp.isOv("accent")
                        parentText: qsTr("Theme / Signal")
                        resetFn: () => ShellState.resetModule(insp.mk, "accent")
                        options: insp.styleChoices("accent")
                    }
                    EditorRow {
                        title: qsTr("TEXT COLOUR"); value: insp.styleLabel("textColor", insp.isOv("textColor") ? insp.cur("textColor") : ""); overridden: insp.isOv("textColor")
                        parentText: qsTr("Theme / Auto")
                        resetFn: () => ShellState.resetModule(insp.mk, "textColor")
                        options: insp.styleChoices("textColor")
                    }
                    EditorRow {
                        title: qsTr("BORDER COLOUR"); value: insp.styleLabel("borderColor", insp.isOv("borderColor") ? insp.cur("borderColor") : ""); overridden: insp.isOv("borderColor")
                        parentText: insp.parentTier("borderColor") + " / " + insp.styleLabel("borderColor", insp.parentVal("borderColor") || "inherit")
                        resetFn: () => ShellState.resetModule(insp.mk, "borderColor")
                        options: insp.styleChoices("borderColor")
                    }
                }
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) }
                RowLayout {
                    Layout.fillWidth: true; spacing: 4
                    EditorLabel { text: qsTr("PLACE"); color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                    Repeater {
                        model: Catalog.sectionsFor(insp.bid).map(s => ({ v: s, t: insp.editor.placeName(s) })).concat(ShellState.bar(insp.bid).shape === "notch" && ShellState.frameModeOf(insp.bid) !== "tabs" ? (ShellState.bar(insp.bid).notches || []).map((n, i) => ({ v: "notch" + i, t: "BAY " + (i + 1) })) : [])
                        EditorChip {
                            required property var modelData
                            text: modelData.t; Layout.fillWidth: false; implicitWidth: captionWidth + 14
                            active: insp.sel !== null && insp.sel.section === modelData.v
                            onPicked: if (modelData.v.indexOf("notch") !== 0) insp.editor.moveToSection(insp.sel, modelData.v); else { ShellState.layout = Catalog.placeInBay(ShellState.clone(ShellState.layout), insp.bid, insp.sel.key, Number(modelData.v.slice(5))); ShellState.scheduleSave("layout"); Ui.selected = null }
                        }
                    }
                    Item { Layout.fillWidth: true }
                    EditorChip { text: qsTr("REMOVE"); hint: qsTr("Take it off the bar (Delete)"); Layout.fillWidth: false; implicitWidth: captionWidth + 16; onPicked: insp.editor.stash(insp.sel) }
                }
                EditorLabel {
                    Layout.fillWidth: true
                    text: insp.sel && Catalog.sectionsFor(insp.bid).indexOf(insp.sel.section) >= 0 && insp.sel.barId !== "corner"
                        ? qsTr("Arrow keys move it along the bar · Delete removes it · Ctrl+Z undoes") : qsTr("Delete removes it · Ctrl+Z undoes")
                    color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium; font.letterSpacing: 0
                }
            }
        }
    }
}
