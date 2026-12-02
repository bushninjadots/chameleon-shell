pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// BarSection — one row of bar modules (a section, or the modules of one island). Extracted from DynamicBar.
// shown / contentW count only modules taking room: a folded module's slot leaves the Row (see BarModuleSlot).
Row {
    id: sec
    required property var barWin
    required property string name
    property var customKeys: null
    property bool insideSplitIsland: false
    property bool inSingleBar: false
    property real targetWidth: 0
    readonly property bool activeMode: !barWin.isRuler && (inSingleBar ? barWin.single : !barWin.single)
    readonly property var keys: customKeys !== null ? customKeys : (barWin.cfg[name] || [])
    readonly property var _m: { let w = 0, n = 0; for (let i = 0; i < rep.count; i++) { const it = rep.itemAt(i); if (it && (it.implicitWidth > 0.5 || Ui.editMode)) { w += it.implicitWidth; n++ } } return { w: w, n: n } }
    readonly property real contentW: _m.w
    readonly property int shown: _m.n
    readonly property real gap: (!inSingleBar && (barWin.shape === "islands" || barWin.shape === "pill")) ? 6 : 8
    spacing: shown > 1 && targetWidth > 0 ? Math.max(gap, (targetWidth - contentW) / (shown - 1)) : gap
    Repeater {
        id: rep
        model: sec.activeMode ? sec.keys : []
        BarModuleSlot {
            required property string modelData
            barWin: sec.barWin
            key: modelData
            section: sec.name
            insideSplitIsland: sec.insideSplitIsland
            inSingleBar: sec.inSingleBar
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        }
    }
}
