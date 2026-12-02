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

    readonly property bool isPill: host.panelStyle === "detached" && (Number(ShellState.resolve(host.barId, host.moduleKey, "cornerRadius")) >= 99 || (host.ov && host.ov.shapeOverride === "pill"))
    readonly property real padX: host.panelStyle === "detached" ? (isPill ? 10 : 8) : 2
    readonly property real innerBudget: Math.max(40, maxW - padX * 2)
    readonly property real naturalW: innerRow.implicitWidth + (innerRow.implicitWidth > 0 ? padX * 2 : 0)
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
        if (!k || w <= 0 || widths[k] === w || pendingWidths[k] === w) return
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

    visible: keys.length > 0 && (host.expanded || width > 0.5)
    clip: true
    implicitWidth: width
    width: host.expanded ? Math.round(naturalW) : 0
    implicitHeight: 20
    height: 20
    opacity: host.reveal

    AdaptiveContainer {
        visible: host.panelStyle === "detached" && cs.width > 12
        anchors.fill: parent
        chassisProfile: cs.isPill ? "inherit" : "island"
        barId: host.barId
        moduleKey: host.moduleKey
        edge: host.isBottom ? "bottom" : "top"
        textFloor: 0.5
        selected: host.pinned
    }

    Row {
        id: innerRow
        height: parent.height
        spacing: 12
        x: (cs.slideFromRight
            ? cs.padX
            : Math.round(cs.width - implicitWidth - cs.padX))
           + Math.round((1 - host.reveal) * (cs.slideFromRight ? 8 : -8))

        Repeater {
            model: cs.shownKeys
            Item {
                id: cSlot
                required property string modelData
                readonly property string src: host.bar && typeof host.bar.resolveModuleSource === "function"
                    ? host.bar.resolveModuleSource(modelData) : ""
                implicitWidth: cLoader.item ? cLoader.item.implicitWidth : 0
                implicitHeight: cLoader.item ? cLoader.item.implicitHeight : 20
                anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                onImplicitWidthChanged: if (implicitWidth > 0) cs.noteWidth(modelData, implicitWidth)
                Loader {
                    id: cLoader
                    active: cs.shown && cSlot.src !== ""
                    source: active ? Qt.resolvedUrl("../" + cSlot.src) : ""
                    anchors.verticalCenter: parent.verticalCenter
                    onLoaded: {
                        if (!item) return
                        item.barId = host.barId
                        item.moduleKey = host.barId + ".exp." + cSlot.modelData
                        item.density = Qt.binding(() => host.density)
                        item.bar = host.bar
                        item.accentName = Qt.binding(() => host.accentName)
                        item.textRole = Qt.binding(() => host.textRole)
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
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        }
    }
}
