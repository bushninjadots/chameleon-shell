import QtQuick
import qs.services
import qs.components
import "./NotchFit.js" as NotchFit

// ExpanderStrip — one inline pocket of the bar extender.
// Measures whole child modules, keeps as many as maxW allows, and puts the +N badge inside the row so it can
// never cover a module. Width measurements are queued: a delegate's width must never re-enter the model that
// created it (that produced DelegateModel index warnings and binding loops).
Item {
    id: cs
    required property var keys
    required property bool slideFromRight
    required property real maxW
    required property var host

    readonly property bool isVert: Boolean(host.vertical)
    readonly property bool isPill: host.panelStyle === "detached" && (Number(ShellState.resolve(host.barId, host.moduleKey, "cornerRadius")) >= 99 || (host.ov && host.ov.shapeOverride === "pill"))
    readonly property real padX: host.panelStyle === "detached" ? (isPill ? 10 : 8) : 2
    readonly property real innerBudget: Math.max(40, maxW - padX * 2)
    readonly property real naturalW: innerRow.implicitWidth + (innerRow.implicitWidth > 0 ? padX * 2 : 0)
    readonly property real naturalH: innerRow.implicitHeight + (innerRow.implicitHeight > 0 ? 4 : 0)
    readonly property bool shown: keys.length > 0 && host.expanded

    property var widths: ({})
    property var pendingWidths: ({})
    property bool widthFlushQueued: false
    property bool refitQueued: false
    property var shownKeys: []
    property int hiddenCount: 0
    readonly property var hiddenKeys: keys.slice(shownKeys.length)
    readonly property alias overflowOpen: overflowBadge.overflowOpen

    function noteWidth(k, w) {
        if (!k || !(w >= 0) || (pendingWidths[k] !== undefined ? pendingWidths[k] : widths[k]) === w) return
        const p = Object.assign({}, pendingWidths); p[k] = w; pendingWidths = p
        if (!widthFlushQueued) { widthFlushQueued = true; Qt.callLater(cs.flushWidths) }
    }
    function flushWidths() {
        widthFlushQueued = false
        if (Object.keys(pendingWidths).length === 0) return
        widths = Object.assign({}, widths, pendingWidths)
        pendingWidths = ({})
        if (!refitQueued) { refitQueued = true; Qt.callLater(cs.refit) }
    }
    function refit() {
        refitQueued = false
        const first = NotchFit.fittedKeys(keys, widths, innerBudget, 12, 0, 44)
        const over = first.length < keys.length
        // 12 px row gap + 24 px interactive badge: the +N must sit after the last module, never on it
        const next = over ? NotchFit.fittedKeys(keys, widths, innerBudget, 12, 36, 44) : first
        const same = next.length === shownKeys.length && next.every((k, i) => shownKeys[i] === k)
        if (!same) shownKeys = next
        if (hiddenCount !== keys.length - next.length) hiddenCount = keys.length - next.length
    }

    onKeysChanged: refit()
    onInnerBudgetChanged: refit()
    Connections {
        target: cs.host
        function onExpandedChanged() { cs.refit() }
    }
    Component.onCompleted: refit()

    visible: keys.length > 0 && (host.expanded || (isVert ? height : width) > 0.5)
    clip: true
    implicitWidth: width
    implicitHeight: height
    width: host.expanded ? Math.round(isVert ? Math.max(24, naturalW) : naturalW) : 0
    height: isVert ? (host.expanded ? Math.round(naturalH) : 0) : 24
    opacity: host.reveal

    AdaptiveContainer {
        visible: host.panelStyle === "detached" && (cs.isVert ? cs.height : cs.width) > 12
        anchors.fill: parent
        chassisProfile: cs.isPill ? "inherit" : "island"; onBar: true
        barId: host.barId
        moduleKey: host.moduleKey
        edge: host.isBottom ? "bottom" : "top"
        textFloor: 0.5
        selected: host.pinned
    }

    Grid {
        id: innerRow
        columns: cs.isVert ? 1 : Math.max(1, cs.shownKeys.filter(k => cs.widths[k] !== 0).length + (cs.hiddenCount > 0 ? 1 : 0))   // Grid still spaces out hidden columns
        spacing: cs.isVert ? 8 : 12
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        x: cs.isVert ? Math.round((cs.width - implicitWidth) / 2)
         : ((cs.slideFromRight ? cs.padX : Math.round(cs.width - implicitWidth - cs.padX)) + Math.round((1 - host.reveal) * (cs.slideFromRight ? 8 : -8)))
        y: cs.isVert ? ((cs.slideFromRight ? 2 : Math.round(cs.height - implicitHeight - 2)) + Math.round((1 - host.reveal) * (cs.slideFromRight ? 8 : -8)))
         : Math.round((cs.height - implicitHeight) / 2)

        Repeater {
            model: cs.keys     // all of them: those past the room are hidden, never rebuilt (a new one reports a loading width)
            Item {
                id: cSlot
                required property string modelData
                readonly property string src: host.bar && typeof host.bar.resolveModuleSource === "function"
                    ? host.bar.resolveModuleSource(modelData) : ""
                readonly property bool past: cs.hiddenKeys.indexOf(modelData) >= 0      // behind +N: keeps its last width
                onPastChanged: if (!past) Qt.callLater(cSlot.measure)
                visible: !past && (!cLoader.item || cLoader.item.implicitWidth > 0.5)   // a folded module leaves no gap
                implicitWidth: cLoader.item ? cLoader.item.implicitWidth : 0
                implicitHeight: cLoader.item ? cLoader.item.implicitHeight : 20
                onImplicitWidthChanged: if (cLoader.item) cSlot.measure()
                onImplicitHeightChanged: if (cLoader.item) cSlot.measure()
                function measure() { if (cLoader.item && !past) cs.noteWidth(modelData, implicitWidth < 0.5 ? 0 : cs.isVert ? implicitHeight : implicitWidth) }
                Loader {
                    id: cLoader
                    active: cs.shown && cSlot.src !== ""
                    source: active ? Qt.resolvedUrl("../" + cSlot.src) : ""
                    anchors.centerIn: parent
                    onLoaded: {
                        if (!item) return
                        item.barId = host.barId
                        item.moduleKey = host.barId + ".exp." + cSlot.modelData
                        item.density = Qt.binding(() => host.density)
                        item.bar = host.bar
                        item.accentName = Qt.binding(() => host.accentName)
                        item.textRole = Qt.binding(() => host.textRole)
                        Qt.callLater(() => { if (cSlot && typeof cSlot.measure === "function") cSlot.measure() })   // it may be gone by then
                    }
                }
            }
        }

        OverflowBadge {
            id: overflowBadge
            visible: cs.hiddenCount > 0 && cs.host.expanded
            barWin: cs.host.bar
            hiddenKeys: cs.hiddenKeys
            sectionPrefix: cs.host.moduleKey + (cs.slideFromRight ? ":r" : ":l")
            accentName: cs.host.accentName
            textRole: cs.host.textRole
            enabledTrigger: !Ui.editMode && cs.host.expanded
        }
    }
}
