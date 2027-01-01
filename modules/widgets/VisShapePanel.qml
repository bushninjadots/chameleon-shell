pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "../../services/widgets/VisShapeFields.js" as VF

// VisShapePanel — the widget editor's Shape panel for one visualiser widget: sliders for bar count, thickness, lean and
// bend, plus peak caps. Opens beside the widget (WidgetEditOverlay's SHAPE chip) so the real widget stays in view.
// Dragging previews through the frame's WidgetVisualContext draft (no disk write per frame) and saves once on release;
// keys, the wheel and resets save at once. Escape or DONE closes; ↺ on a row puts that row back to the style's own.
FocusScope {
    id: panel
    required property var host            // WidgetFrame
    property bool open: false
    readonly property var wd: host.widgetData || ({})
    readonly property QtObject ctx: host.visualContext
    readonly property string style: String(wd.style || "horizon")
    readonly property string styleName: style === "radial" ? "HALO" : style.toUpperCase()   // SYS.CFG's names
    readonly property bool usable: VF.supportsAny(style)                  // LIQUID: one shader surface, no options
    readonly property bool helix: style === "helix"                       // its own four options instead
    readonly property bool partial: usable && !VF.KEYS.concat(["visCaps"]).every(k => VF.supports(style, k))
    readonly property bool anySet: VF.KEYS.some(k => VF.isSet(k, wd[k])) || VF.capsValue(wd.visCaps) !== "" || VF.HELIX.some(k => wd[k] !== undefined && wd[k] !== null)

    visible: open
    width: 300
    height: col.implicitHeight + 16
    Accessible.role: Accessible.Dialog
    Accessible.name: qsTr("Visualiser shape")
    Keys.onEscapePressed: panel.close()
    onVisibleChanged: if (!visible && open) close()
    Component.onDestruction: dropDraft()

    function show() { open = true; forceActiveFocus() }
    function close() { dropDraft(); open = false }
    function saved(key) { return VF.read(key, wd[key]) }
    function value(key) {
        const d = ctx ? ctx.draft : null
        return d && d.hasOwnProperty(key) ? VF.read(key, d[key]) : saved(key)
    }
    function preview(key, v) {
        if (!ctx) return
        const d = Object.assign({}, ctx.draft || {})
        d[key] = VF.store(key, v)
        ctx.draft = d
    }
    function dropDraft(key) {
        if (!ctx || !ctx.draft) return
        const d = Object.assign({}, ctx.draft)
        if (key) delete d[key]; else VF.KEYS.concat(VF.HELIX).forEach(k => delete d[k])
        ctx.draft = Object.keys(d).length ? d : null
    }
    function put(patch) {
        Object.keys(patch).forEach(k => dropDraft(k))
        WidgetLayoutService.update(host.outputName, wd.id, patch, host.bounds)
    }
    function commit(key, v) {
        const p = {}
        p[key] = VF.store(key, v)
        put(p)
    }
    function resetAll() { put({ visCount: null, visWeight: null, visLean: null, visBend: null, visCaps: null, helixAngle: null, helixInks: null, helixReact: null, helixTurn: null }) }

    component Row2: Item { implicitHeight: 22; width: col.width }
    component ShapeSlider: ParametricSlider {
        id: sl
        required property string key
        readonly property var f: VF.field(key)
        width: col.width
        settingsRow: true; resettable: true; trackTouched: false
        enabled: VF.supports(panel.style, key)
        from: f.from; to: f.to; step: f.step
        value: panel.value(key)
        valueText: VF.text(key, value)
        customized: VF.isSet(key, panel.wd[key])
        onMoved: v => sl.dragging ? panel.preview(sl.key, v) : panel.commit(sl.key, v)
        onDraggingChanged: if (!sl.dragging) panel.commit(sl.key, sl.value)
        onResetRequested: panel.commit(sl.key, sl.f.def)
    }

    Rectangle { anchors.fill: parent; radius: Theme.corner(6); color: Theme.surface; border.width: 1; border.color: Theme.outline }

    Column {
        id: col
        x: 8; y: 8; width: parent.width - 16
        spacing: 6
        Row2 {
            Text { anchors.verticalCenter: parent.verticalCenter; text: qsTr("Shape · %1").arg(panel.styleName)
                   color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold; font.letterSpacing: 0.8 }
        }
        Text {
            visible: !panel.usable && !panel.helix
            width: col.width; wrapMode: Text.Wrap
            text: qsTr("Liquid is one poured surface with no bars to panel. Pick another layout with the layout chip to use these.")
            color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeRead
        }
        Column {
            width: col.width; spacing: 6
            visible: panel.helix
            VisShapeChoice { host: panel; key: "helixAngle"; label: qsTr("Angle"); options: [ { v: "auto", t: qsTr("Auto") }, { v: "up", t: qsTr("Up") }, { v: "tilt", t: qsTr("Tilt") }, { v: "across", t: qsTr("Across") } ] }
            VisShapeChoice { host: panel; key: "helixInks"; label: qsTr("Colours"); options: [ { v: "four", t: qsTr("Four inks") }, { v: "theme", t: qsTr("Theme") } ] }
            ShapeSlider { key: "helixReact"; label: qsTr("Reaction") }
            ShapeSlider { key: "helixTurn"; label: qsTr("Turning speed") }
        }
        Column {
            width: col.width; spacing: 6
            visible: !panel.helix
            enabled: panel.usable
            opacity: enabled ? 1 : 0.45
            ShapeSlider { key: "visCount"; label: qsTr("Bars") }
            ShapeSlider { key: "visWeight"; label: qsTr("Thickness") }
            ShapeSlider { key: "visLean"; label: qsTr("Lean") }
            ShapeSlider { key: "visBend"; label: qsTr("Bend") }
            Row2 {
                enabled: VF.supports(panel.style, "visCaps")
                opacity: enabled ? 1 : 0.45
                Text { anchors.verticalCenter: parent.verticalCenter; text: qsTr("Peak caps"); color: Theme.textSecondary
                       font.family: Theme.font; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold; font.letterSpacing: 0.8 }
                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 4
                    Repeater {
                        model: [ { v: "", t: qsTr("Style") }, { v: "on", t: qsTr("On") }, { v: "off", t: qsTr("Off") } ]
                        VisShapeChip {
                            required property var modelData
                            text: modelData.t
                            on: VF.capsValue(panel.wd.visCaps) === modelData.v
                            onHit: panel.put({ visCaps: modelData.v === "" ? null : modelData.v === "on" })
                        }
                    }
                }
            }
            Text {
                visible: panel.partial
                width: col.width; wrapMode: Text.Wrap
                text: qsTr("Greyed-out rows don't apply to %1.").arg(panel.styleName)
                color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeRead
            }
        }
        Row2 {
            VisShapeChip { anchors.left: parent.left; text: qsTr("Reset all"); enabled: panel.anySet; onHit: panel.resetAll() }
            VisShapeChip { anchors.right: parent.right; text: qsTr("Done"); on: true; onHit: panel.close() }
        }
    }
}
