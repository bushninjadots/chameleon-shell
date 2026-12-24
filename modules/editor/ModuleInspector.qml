pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import qs.modules.customizer
import "../bar/ModuleCatalog.js" as Catalog
import "../bar/PillStyle.js" as Pill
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
    // beside the module on a side bar, below or above it elsewhere: never over the bar it belongs to
    readonly property bool beside: sel !== null && Catalog.isVerticalBar(sel.barId)
    margins.top: sel ? Math.max(16, Math.min((screen ? screen.height : 1080) - implicitHeight - 16,
        beside ? sel.y - (sel.h || 28) : sel.y > (screen ? screen.height : 1080) * 0.55 ? (sel.y - (sel.h || 28) - implicitHeight - 12) : sel.y + 10)) : 0
    margins.left: sel ? Math.max(16, Math.min((screen ? screen.width : 1920) - implicitWidth - 16, !beside ? sel.x + sel.w / 2 - implicitWidth / 2 : sel.barId === "left" ? sel.x + sel.w + 16 : sel.x - implicitWidth - 16)) : 0
    implicitWidth: 400
    implicitHeight: Math.min(660, col.implicitHeight + 24)
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-inspector"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: insp.editor.keyOwner === "module" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

    readonly property string mk: sel ? sel.moduleKey : ""
    readonly property string bid: sel ? sel.barId : "top"
    readonly property string styleBar: bid !== "corner" ? bid : sel && String(sel.section).charAt(0) === "b" ? "bottom" : "top"   // a corner takes the look of the bar beside it
    // what a change goes to: this module, every module of its bar (or of the corners), or every module there is
    property string reach: "one"         // one | bar | every
    Binding { target: Ui; property: "selectedReach"; value: insp.visible ? insp.reach : "one" }
    readonly property bool all: insp.reach !== "one"
    onVisibleChanged: if (!visible) insp.reach = "one"
    readonly property var targets: insp.all ? Pill.targets(ShellState.layout, insp.bid, insp.reach) : [insp.mk]
    readonly property var ov: insp.all ? Pill.common(ShellState.layout.moduleOverrides, insp.targets) : (ShellState.layout.moduleOverrides || {})[mk] || {}
    readonly property bool isSplit: ov.split === true || Boolean(ov.attach && ov.attach !== "inherit")
    readonly property bool singleBar: ["pill", "notch", "full"].indexOf(ShellState.bar(bid).shape) >= 0
    readonly property string curAttach: ov.attach || "inherit"
    readonly property bool hasStyle: Pill.styleKeys.some(k => insp.ov[k] !== undefined)

    readonly property var can: Pill.styleControls(bid, sel && !insp.all ? sel.section : "", ov, k => insp.cur(k))
    function put(patch) {                             // an island of its own needs a bar made of islands (Settings does the same)
        if (patch.split) for (const id of (insp.reach === "every" ? Catalog.barIds : [insp.bid]))
            if (["pill", "notch", "full"].includes(ShellState.bar(id).shape)) ShellState.set("layout", "bars." + id + ".shape", "islands")
        if (insp.all) ShellState.setModules(insp.targets, patch, Pill.patchFor)
        else ShellState.setModuleMany(insp.mk, patch)
    }
    function drop(...keys) { const p = {}; for (const k of keys) p[k] = undefined; insp.put(p) }
    function cur(k) { return insp.ov[k] !== undefined && insp.ov[k] !== Pill.MIXED ? insp.ov[k] : insp.parentVal(k) }
    // the shared value under this module's own override: section, bar or global (services/state/ModuleStyle.js)
    function parentVal(k) { return MS.lookup(ShellState.geometry, null, styleBar, mk, k).value }
    function parentTier(k) { const s = MS.lookup(ShellState.geometry, null, styleBar, mk, k).source; return ({ global: qsTr("All bars"), bar: qsTr("This bar"), section: qsTr("This part of the bar") })[s] || "" }
    function isOv(k) { return insp.ov[k] !== undefined }
    function shapeName(r, c) { return c > 0 && r > 0 ? "Rounded cut " + c + "/" + r : c > 0 ? "Cut " + c + "px" : r >= 99 ? "Pill" : r > 0 ? "Round " + r + "px" : "Square" }
    function title(s) { return s ? s.charAt(0).toUpperCase() + s.slice(1) : "Same as bar" }

    function styleChoices(key) {
        return Catalog.styleOptions[key].map(o => ({ t: o.t, apply: () => insp.put({ [key]: o.v || undefined }) }))
    }
    function styleLabel(key, value) {
        if (value === Pill.MIXED) return qsTr("DIFFERENT")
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
                        visible: insp.bid === "corner"
                        text: qsTr("CORNER SHAPE"); hint: qsTr("Change the shape of this corner"); Layout.fillWidth: false; implicitWidth: captionWidth + 16
                        onPicked: { const s = insp.sel; Ui.selected = null; Ui.selectedCorner = { cornerId: s.section, screen: s.screen } }
                    }
                    EditorChip {
                        visible: insp.hasStyle
                        text: qsTr("↺ SAME AS BAR"); hint: insp.all ? qsTr("Take away the style these modules have of their own") : qsTr("Take away this module's own style; its options stay"); Layout.fillWidth: false; implicitWidth: captionWidth + 16
                        onPicked: insp.put(Pill.clearPatch())
                    }
                    EditorChip { text: "✕"; hint: qsTr("Close inspector"); Layout.fillWidth: false; implicitWidth: 24; onPicked: Ui.selected = null }
                }

                // one pill or all of them: the same controls below, aimed at more modules
                EditorOptionRow {
                    Layout.fillWidth: true
                    title: qsTr("CHANGE")
                    choices: [{ v: "one", t: qsTr("THIS ONE") }, { v: "bar", t: insp.bid === "corner" ? qsTr("ALL CORNERS") : qsTr("WHOLE BAR") }, { v: "every", t: qsTr("EVERY BAR") }]
                    current: insp.reach
                    onPicked: v => { insp.reach = v; if (v !== "one" && ["expander", "herdr", "options"].includes(insp.inspTab)) insp.inspTab = "surface" }
                }
                EditorLabel {
                    visible: insp.all
                    Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.textSecondary
                    text: qsTr("What you pick now goes to %1 modules at once. Ctrl+Z takes it back.").arg(insp.targets.length)
                }

                ColumnLayout {
                    Layout.fillWidth: true; spacing: 8
                    RowLayout {
                        visible: insp.can.split
                        Layout.fillWidth: true; spacing: 4
                        EditorLabel { text: qsTr("ISLAND"); color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 82 }
                        EditorChip {
                            text: qsTr("WITH THE OTHERS"); active: !insp.isSplit
                            onPicked: insp.put( { split: undefined, attach: undefined })
                        }
                        EditorChip {
                            text: qsTr("ITS OWN ISLAND"); active: insp.isSplit
                            hint: qsTr("Give this module its own island")
                            onPicked: insp.put({ split: true })
                        }
                    }
                    CustomizerLabel {
                        visible: insp.can.split && insp.singleBar
                        text: qsTr("This bar is one piece. Giving a module its own island or edge turns the whole bar into islands.")
                        color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; wrapMode: Text.Wrap; Layout.fillWidth: true
                    }
                    RowLayout {
                        visible: insp.can.edges.length > 0
                        Layout.fillWidth: true; spacing: 3
                        EditorLabel { text: qsTr("EDGE"); color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 82 }
                        Repeater {
                            model: insp.can.edges
                            EditorChip {
                                required property var modelData
                                text: modelData.t
                                active: insp.curAttach === modelData.v
                                onPicked: {
                                    if (modelData.v === "inherit") insp.put({ attach: undefined })
                                    else insp.put({ split: true, attach: modelData.v })
                                }
                            }
                        }
                    }
                    EditorLabel { text: qsTr("QUICK LOOKS"); color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 3
                        Repeater {
                            model: insp.can.looks
                            EditorChip {
                                required property var modelData
                                text: modelData.t; hint: modelData.hint
                                onPicked: insp.put(modelData.patch)
                            }
                        }
                    }
                }
                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) }

                RowLayout {
                    Layout.fillWidth: true; spacing: 3
                    EditorChip { visible: !insp.all && insp.isExpander; text: qsTr("GROUP"); active: insp.inspTab === "expander"; onPicked: insp.inspTab = "expander" }
                    EditorChip { visible: !insp.all && insp.isHerdr; text: qsTr("HERDR"); active: insp.inspTab === "herdr"; onPicked: insp.inspTab = "herdr" }
                    EditorChip { visible: !insp.all && insp.hasOptions; text: qsTr("OPTIONS"); active: insp.inspTab === "options"; onPicked: insp.inspTab = "options" }
                    EditorChip { text: qsTr("FILL & BORDER"); active: insp.inspTab === "surface"; onPicked: insp.inspTab = "surface" }
                    EditorChip { text: qsTr("SHAPE"); active: insp.inspTab === "shape"; onPicked: insp.inspTab = "shape" }
                    EditorChip { text: qsTr("COLOURS"); active: insp.inspTab === "colors"; onPicked: insp.inspTab = "colors" }
                }

                HerdrInspectorTab { visible: insp.isHerdr && insp.inspTab === "herdr"; Layout.fillWidth: true; mk: insp.mk; ov: insp.ov }
                ModuleOptions { visible: insp.hasOptions && insp.inspTab === "options"; Layout.fillWidth: true; key: insp.sel ? insp.sel.key : ""; mk: insp.mk; ov: insp.ov }
                ExpanderInspectorTab { visible: insp.isExpander && insp.inspTab === "expander"; Layout.fillWidth: true; mk: insp.mk; bid: insp.bid; ov: insp.ov; editor: insp.editor }

                ColumnLayout {
                    visible: insp.inspTab === "surface"
                    Layout.fillWidth: true; spacing: 6
                    FrameAttachSection { visible: !insp.all && ShellState.bezelWidth > 0; Layout.fillWidth: true; mk: insp.mk; bid: insp.bid; ov: insp.ov }   // CHAM-27 PLACE in frame
                    EditorRow {
                        title: qsTr("FILL"); value: insp.styleLabel("fill", insp.ov.fill || ""); overridden: insp.isOv("fill")
                        parentText: insp.parentTier("fill") + " / " + insp.styleLabel("fill", insp.parentVal("fill") || "solid")
                        resetFn: () => insp.drop("fill")
                        options: insp.styleChoices("fill")
                    }
                    EditorRow {
                        title: qsTr("BORDER"); value: insp.styleLabel("border", insp.ov.border || ""); overridden: insp.isOv("border")
                        parentText: insp.parentTier("border") + " / " + insp.styleLabel("border", insp.parentVal("border") || "hairline")
                        resetFn: () => insp.drop("border")
                        options: insp.styleChoices("border")
                    }
                    EditorRow {
                        title: qsTr("TEXT"); value: insp.styleLabel("density", insp.ov.density || ""); overridden: insp.isOv("density")
                        parentText: insp.parentTier("density") + " / " + insp.styleLabel("density", insp.parentVal("density") || "compact")
                        resetFn: () => insp.drop("density")
                        options: insp.styleChoices("density")
                    }
                    IslandBackgrounds { visible: !insp.all && supported.includes(key); barId: insp.bid; moduleKey: insp.mk; hasModule: insp.sel !== null }
                    CustomizerCard {
                        title: qsTr("Advanced surface")
                        open: false
                        CustomizerSlider {
                            visible: insp.can.opacity; Layout.fillWidth: true; label: qsTr("Opacity"); from: 0; to: 1; step: 0.02
                            value: insp.cur("opacity") ?? 0.92
                            onMoved: v => insp.put({ opacity: v })
                        }
                        CustomizerSlider {
                            Layout.fillWidth: true; label: qsTr("Padding"); from: 4; to: 24; step: 1; unit: "px"; displayScale: 1
                            value: insp.ov.padX !== undefined ? Number(insp.ov.padX) : insp.ov.shapeOverride === "parallelogram" ? 12 : 8   // BarModuleSlot.pad fallback
                            onMoved: v => insp.put({ padX: v })
                        }
                        EditorChip {
                            text: qsTr("↺ Reset"); hint: qsTr("Restore the parent values for these controls")
                            Layout.fillWidth: false; implicitWidth: 76
                            enabled: insp.isOv("opacity") || insp.isOv("padX")
                            onPicked: insp.drop("opacity", "padX")
                        }
                    }
                }

                ColumnLayout {
                    visible: insp.inspTab === "shape"
                    Layout.fillWidth: true; spacing: 6

                    EditorRow {
                        title: qsTr("SHAPE"); value: insp.styleLabel("shapeOverride", insp.ov.shapeOverride === "inherit" ? "" : (insp.ov.shapeOverride || "")); overridden: insp.isOv("shapeOverride")
                        parentText: qsTr("Same as bar")
                        resetFn: () => insp.drop("shapeOverride")
                        options: insp.styleChoices("shapeOverride")
                    }
                    EditorRow {
                        visible: insp.can.rounding
                        title: qsTr("CORNERS")
                        value: insp.shapeName(insp.cur("cornerRadius") || 0, insp.cur("chamferSize") || 0)
                        overridden: insp.isOv("cornerRadius") || insp.isOv("chamferSize")
                        parentText: insp.parentTier("cornerRadius") + " / " + insp.shapeName(insp.parentVal("cornerRadius") || 0, insp.parentVal("chamferSize") || 0)
                        resetFn: () => insp.drop("cornerRadius", "chamferSize")
                        options: [ { t: "Square", r: 0, c: 0 }, { t: "Soft 8", r: 8, c: 0 }, { t: "Pill", r: 999, c: 0 }, { t: "Cut", r: 0, c: 8 }, { t: "Rounded cut", r: 6, c: 8 } ].map(o => ({
                            t: o.t, apply: () => insp.put( { cornerRadius: o.r, chamferSize: o.c }) }))
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 8
                        CustomizerSlider {
                            visible: insp.can.rounding; Layout.fillWidth: true; label: qsTr("Corner rounding"); from: 0; to: 14; step: 1; unit: "px"; displayScale: 1
                            enabled: (insp.cur("cornerRadius") || 0) < 99; opacity: enabled ? 1 : 0.4   // Pill (>=99) is a mode: a touch must not drop it to 14; island modules render at most 14 (AdaptiveContainer)
                            value: Math.min(14, insp.cur("cornerRadius") || 0)
                            onMoved: v => insp.put({ cornerRadius: v })
                        }
                        CustomizerSlider {
                            visible: insp.can.cut; Layout.fillWidth: true; label: qsTr("Corner cut"); from: 0; to: Catalog.moduleChamferMax; step: 1; unit: "px"; displayScale: 1
                            value: insp.cur("chamferSize") || 0
                            onMoved: v => insp.put({ chamferSize: v })
                        }
                    }
                    CustomizerCard {
                        title: qsTr("Advanced shape")
                        visible: insp.can.cutAngle || insp.can.borderWidth
                        open: false
                        CustomizerSlider {
                            visible: insp.can.cutAngle; Layout.fillWidth: true; label: qsTr("Cut angle"); from: 15; to: 75; step: 1; unit: "°"; displayScale: 1
                            value: insp.cur("chamferAngle") || 45
                            onMoved: v => insp.put({ chamferAngle: v })
                        }
                        CustomizerSlider {
                            visible: insp.can.borderWidth; Layout.fillWidth: true; label: qsTr("Border width"); from: 0; to: 4; step: 1; unit: "px"; displayScale: 1
                            value: insp.cur("borderSize") !== undefined ? insp.cur("borderSize") : 1
                            onMoved: v => insp.put({ borderSize: v })
                        }
                        EditorChip {
                            text: qsTr("↺ Reset"); hint: qsTr("Restore the parent values for these controls")
                            Layout.fillWidth: false; implicitWidth: 76
                            enabled: insp.isOv("chamferAngle") || insp.isOv("borderSize")
                            onPicked: insp.drop("chamferAngle", "borderSize")
                        }
                    }
                }

                ColumnLayout {
                    visible: insp.inspTab === "colors"
                    Layout.fillWidth: true; spacing: 6

                    EditorRow {
                        title: qsTr("ACCENT COLOUR"); value: insp.styleLabel("accent", insp.ov.accent || ""); overridden: insp.isOv("accent")
                        parentText: qsTr("Same as bar")
                        resetFn: () => insp.drop("accent")
                        options: insp.styleChoices("accent")
                    }
                    EditorRow {
                        title: qsTr("TEXT COLOUR"); value: insp.styleLabel("textColor", insp.ov.textColor || ""); overridden: insp.isOv("textColor")
                        parentText: qsTr("Same as bar")
                        resetFn: () => insp.drop("textColor")
                        options: insp.styleChoices("textColor")
                    }
                    EditorRow {
                        title: qsTr("BORDER COLOUR"); value: insp.styleLabel("borderColor", insp.ov.borderColor || ""); overridden: insp.isOv("borderColor")
                        parentText: insp.parentTier("borderColor") + " / " + insp.styleLabel("borderColor", insp.parentVal("borderColor") || "")
                        resetFn: () => insp.drop("borderColor")
                        options: insp.styleChoices("borderColor")
                    }
                }
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) }
                RowLayout {
                    visible: !insp.all
                    Layout.fillWidth: true; spacing: 4
                    EditorLabel { text: qsTr("PLACE"); color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.alignment: Qt.AlignTop; Layout.topMargin: 6 }
                    Flow {
                    Layout.fillWidth: true; spacing: 4
                    Repeater {
                        model: insp.bid === "corner" ? Catalog.cornerIds.map(c => ({ v: c, t: insp.editor.placeName(c) })) : Catalog.sectionsFor(insp.bid).map(s => ({ v: s, t: insp.editor.placeName(s) })).concat(ShellState.bar(insp.bid).shape === "notch" && ShellState.frameModeOf(insp.bid) !== "tabs" ? (ShellState.bar(insp.bid).notches || []).map((n, i) => ({ v: "notch" + i, t: qsTr("NOTCH %1").arg(i + 1) })) : [])
                        EditorChip {
                            required property var modelData
                            text: modelData.t; width: captionWidth + 14
                            active: insp.sel !== null && insp.sel.section === modelData.v
                            onPicked: if (insp.bid === "corner") insp.editor.moveToSection(insp.sel, "corner." + modelData.v); else if (modelData.v.indexOf("notch") !== 0) insp.editor.moveToSection(insp.sel, modelData.v); else { ShellState.layout = Catalog.placeInBay(ShellState.clone(ShellState.layout), insp.bid, insp.sel.key, Number(modelData.v.slice(5))); ShellState.scheduleSave("layout"); Ui.selected = null }
                        }
                    }
                    }
                    EditorChip { text: qsTr("REMOVE"); Layout.alignment: Qt.AlignTop; hint: insp.bid === "corner" ? qsTr("Take it out of the corner (Delete)") : qsTr("Take it off the bar (Delete)"); Layout.fillWidth: false; implicitWidth: captionWidth + 16; onPicked: insp.editor.stash(insp.sel) }
                }
                EditorLabel {
                    visible: !insp.all
                    Layout.fillWidth: true
                    text: insp.sel && Catalog.sectionsFor(insp.bid).indexOf(insp.sel.section) >= 0 && insp.sel.barId !== "corner"
                        ? qsTr("Arrow keys move it along the bar · Delete removes it · Ctrl+Z undoes") : qsTr("Delete removes it · Ctrl+Z undoes")
                    color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium; font.letterSpacing: 0
                }
            }
        }
    }
}
