pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "SideFit.js" as SideFit
import "Plates.js" as Plates

// BarSection — one row of bar modules (a section, or the modules of one island). Extracted from DynamicBar.
// shown / contentW count only modules taking room: a folded module's slot leaves the Row (see BarModuleSlot).
// budget >= 0 (side sections that can't fit beside the centre): modules past it move, from the inner end, behind a
// +N badge (SideFit.js); fullW is the width with everything shown, the input to the budgets.
Row {
    id: sec
    required property var barWin
    required property string name
    property var customKeys: null
    property bool insideSplitIsland: false
    property bool inSingleBar: false
    // grouped: the modules share one well drawn by the host (DynamicBar groupPlate); they drop their own boxes
    // and a hairline divider separates neighbours
    property bool grouped: false
    property real targetWidth: 0
    property real budget: -1
    readonly property var keys: customKeys !== null ? customKeys : (barWin.cfg[name] || [])
    // the slots there are, asked again whenever one comes or goes: a Repeater does not report a new list that is as long as the
    // old one, and an island kept the width of the modules it held before
    property int slotsRev: 0
    function recount() { slotsRev++ }
    readonly property var _all: {
        const widths = {}
        let w = 0, n = 0
        for (let i = 0; sec.slotsRev >= 0 && i < rep.count; i++) {
            const it = rep.itemAt(i)
            if (!it) continue
            const mw = it.measuredW
            widths[it.key] = mw
            if (mw > 0.5 || Ui.editMode) { w += mw; n++ }
        }
        return { widths: widths, full: w + Math.max(0, n - 1) * sec.gap }
    }
    readonly property real fullW: _all.full
    readonly property bool trimStart: name === "right"
    readonly property var hiddenKeys: (budget < 0 || Ui.editMode) ? [] : SideFit.hidden(keys, _all.widths, budget, gap, 28 + gap, trimStart)
    // Measured once, after everything that changed in this turn and before the next frame. As a binding it was a loop: the width of
    // the row gives a button its room, that changes the button's width, and the second change was dropped
    property var _m: ({ w: 0, n: 0 })
    function remeasure() { Qt.callLater(sec.measure) }
    function measure() {
        let w = 0, n = 0
        for (let i = 0; i < rep.count; i++) {
            const it = rep.itemAt(i)
            if (it && !it.overflowHidden && (it.implicitWidth > 0.5 || Ui.editMode)) { w += it.implicitWidth; n++ }
        }
        if (hiddenKeys.length > 0) { w += (trimStart ? badgeStart : badgeEnd).implicitWidth; n++ }
        if (w !== _m.w || n !== _m.n) _m = { w: w, n: n }
    }
    onSlotsRevChanged: remeasure()
    onHiddenKeysChanged: remeasure()
    Connections { target: Ui; function onEditModeChanged() { sec.remeasure() } }
    readonly property real contentW: _m.w
    readonly property int shown: _m.n
    readonly property int firstShown: {
        for (let i = 0; sec.slotsRev >= 0 && i < rep.count; i++) {
            const it = rep.itemAt(i)
            if (it && it.visible) return i
        }
        return -1
    }
    readonly property string plateKind: String(ShellState.barValue(barWin.barId, "buttonStyle") || "")
    readonly property bool joined: plateKind === "segments" && !grouped
    readonly property real gap: grouped ? 0 : Plates.gap(plateKind, (!inSingleBar && (barWin.shape === "islands" || barWin.shape === "pill")) ? 6 : 8)
    // joined buttons: the workspaces are a group of their own, the rest of the row another
    function lead(i) { return joined && i > firstShown && (keys[i] === "workspaces" || keys[i - 1] === "workspaces") ? 8 : 0 }
    readonly property int lastShown: {
        let at = -1
        for (let i = 0; sec.slotsRev >= 0 && i < rep.count; i++) { const it = rep.itemAt(i); if (it && it.visible) at = i }
        return at
    }
    spacing: shown > 1 && targetWidth > 0 ? Math.max(gap, (targetWidth - contentW) / (shown - 1)) : gap
    OverflowBadge {
        id: badgeStart
        barWin: sec.barWin
        hiddenKeys: sec.trimStart ? sec.hiddenKeys : []
        sectionPrefix: sec.name
        enabledTrigger: !Ui.editMode
        onImplicitWidthChanged: sec.remeasure()
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    }
    Repeater {
        id: rep
        model: sec.keys
        onItemAdded: Qt.callLater(sec.recount)
        onItemRemoved: Qt.callLater(sec.recount)
        BarModuleSlot {
            required property string modelData
            barWin: sec.barWin
            key: modelData
            section: sec.name
            required property int index
            leadGap: sec.lead(index)
            rowFirst: !sec.joined || index === sec.firstShown || leadGap > 0
            rowLast: !sec.joined || index === sec.lastShown || sec.lead(index + 1) > 0
            insideSplitIsland: sec.insideSplitIsland || sec.grouped
            inSingleBar: sec.inSingleBar
            dividerBefore: sec.grouped && index > sec.firstShown && sec.firstShown >= 0
            overflowHidden: sec.hiddenKeys.indexOf(modelData) >= 0
            onImplicitWidthChanged: sec.remeasure()
            onOverflowHiddenChanged: sec.remeasure()
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        }
    }
    OverflowBadge {
        id: badgeEnd
        barWin: sec.barWin
        hiddenKeys: sec.trimStart ? [] : sec.hiddenKeys
        sectionPrefix: sec.name
        enabledTrigger: !Ui.editMode
        onImplicitWidthChanged: sec.remeasure()
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    }
}
