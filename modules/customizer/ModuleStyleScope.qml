pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../bar/ModuleCatalog.js" as Catalog
import "../../services/state/ModuleStyle.js" as MS

// ModuleStyleScope — which modules the Module style card edits: one bar, one section, or a hand-picked set.
// Shell-wide defaults live in THEME › CORNERS & GLASS / THEME › COLOURS & TEXT. Emits a plain scope object (services/state/ModuleStyle.js).
ColumnLayout {
    id: sc
    required property string defaultBar      // SYS.CFG's current bar (ctx.barId)
    property string kind: "bar"              // bar | section | selected
    property string barId: defaultBar
    property string section: MS.sectionsOf(barId)[0]
    property var picked: []                  // module keys for kind "selected"
    readonly property var placedBars: MS.barIds.filter(b => MS.barModules(ShellState.layout, b).length > 0)
    readonly property var allModules: MS.modulesIn(ShellState.layout, { kind: "all" })
    readonly property var scope: kind === "section" ? { kind: "section", barId: barId, section: section }
        : kind === "selected" ? { kind: "selected", modules: picked.filter(mk => allModules.some(m => m.mk === mk)) }
        : { kind: "bar", barId: barId }
    readonly property int count: MS.modulesIn(ShellState.layout, scope).length
    readonly property string barName: barTitle(barId)
    readonly property string name: kind === "section" ? qsTr("%1 · %2").arg(barName).arg(section.toUpperCase())
        : kind === "selected" ? qsTr("%1 picked").arg(scope.modules.length)
        : qsTr("%1 bar").arg(barName)

    function barTitle(b) { return ({ top: qsTr("TOP"), bottom: qsTr("BOTTOM"), left: qsTr("LEFT"), right: qsTr("RIGHT") })[b] || String(b).toUpperCase() }
    function where(m) { return m.barId === "corner" ? qsTr("CORNER") : barTitle(m.barId) + " · " + (m.section.indexOf("notch") === 0 ? qsTr("BAY %1").arg(Number(m.section.slice(5)) + 1) : m.section.toUpperCase()) }
    function toggle(mk) { picked = picked.indexOf(mk) >= 0 ? picked.filter(k => k !== mk) : picked.concat([mk]) }
    onBarIdChanged: if (MS.sectionsOf(barId).indexOf(section) < 0) section = MS.sectionsOf(barId)[0]

    Layout.fillWidth: true
    spacing: 6

    CustomizerPicker {
        showLabel: true
        label: qsTr("Style applies to")
        options: [ { v: "bar", t: qsTr("BAR"), hint: qsTr("Every module on one bar (the shell-wide style lives in THEME › CORNERS & GLASS)") },
                   { v: "section", t: qsTr("SECTION"), hint: qsTr("One section of one bar") },
                   { v: "selected", t: qsTr("PICK"), hint: qsTr("Modules you pick below") } ]
        current: sc.kind
        onChose: v => sc.kind = v
    }
    CustomizerPicker {
        visible: sc.kind === "bar" || sc.kind === "section"
        options: sc.placedBars.map(b => ({ v: b, t: sc.barTitle(b) }))
        current: sc.barId
        onChose: v => sc.barId = v
    }
    CustomizerPicker {
        visible: sc.kind === "section"
        options: MS.sectionsOf(sc.barId).map(s => ({ v: s, t: s.toUpperCase() }))
        current: sc.section
        onChose: v => sc.section = v
    }
    Flow {
        visible: sc.kind === "selected"
        Layout.fillWidth: true
        spacing: 4
        Repeater {
            model: sc.kind === "selected" ? sc.allModules : []
            CustomizerChoice {
                required property var modelData
                width: captionWidth + 18
                text: Catalog.label(modelData.key)
                hint: sc.where(modelData)
                active: sc.picked.indexOf(modelData.mk) >= 0
                Accessible.name: qsTr("%1, %2").arg(text).arg(hint)
                onPicked: sc.toggle(modelData.mk)
            }
        }
    }
}
