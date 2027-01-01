pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "Geometry.js" as G
import "StepShape.js" as S

// StepHost — the steps of a stepped border on one bar, island, corner or frame side: where they are (StepShape.plan), what they
// do, and what is drawn in them. It draws no outline itself: the host puts `corners` in its own path and draws `notches`.
//   shape  original | deeper | double | drop | three
//   show   line (nothing: the bare step) | battery | volume | cpu | song | day   the line fills up
//          workspaces   the step slides under the workspace you are on
//          music        the step comes out while music plays, with moving bars in it
//          open         the step comes out for a song, a timer or a warning (StepNews), then folds
// A line is only drawn when it measures something (a fill, or the news that came out); a step at rest is the outline alone.
Item {
    id: root
    property real bodyW: width
    property real bodyH: height
    property string edge: "top"                  // the screen edge the bar sits on
    property string shape: "original"
    property string show: "line"
    property var notches: []
    property var groups: []                      // [{ c, w }] along the bar: one step each with "three"
    property var blocked: []                     // [{ a, b }] no step there (a cutout)
    property var mouth: null                     // { a, b } an open panel hangs there: no step on the side facing the desktop
    property real margin: 0                      // round or cut ends
    property bool first: true                    // of several islands on a bar, the one that opens (StepNews.acts)
    property int rank: ["top", "bottom", "left", "right"].indexOf(edge)
    property bool insists: false                 // set to open by itself on this bar or module, not by the look of all bars
    property bool quiet: false                   // a panel is open here
    property Item holder: null                   // the workspaces must be inside it to be followed
    property string barKey: ""                // "<output>:<bar>"
    property var screen: null
    property color lineColor: Theme.rim

    readonly property var spec: G.stepSpec(bodyW, bodyH)
    readonly property bool vertical: spec !== null && spec.vertical
    readonly property string leadSide: vertical ? (edge === "right" ? "left" : "right") : edge === "bottom" ? "top" : "bottom"
    readonly property string backSide: ({ left: "right", right: "left", top: "bottom", bottom: "top" })[leadSide]
    readonly property var leadNotches: (notches || []).map(n => G.flipEdge(n.edge, edge === "bottom") === leadSide ? n : ({ width: 0, depth: 0, pos: 0 }))

    // ── what it does ──
    readonly property bool mine: S.opens.indexOf(show) >= 0 && StepNews.acts(root)
    readonly property bool wantsOut: mine && !quiet && !Ui.editMode && visible
        && (show === "music" ? MprisService.playing && !Theme.reducedMotion : show === "open" && StepNews.kind !== "")
    property real out: wantsOut ? 1 : 0
    Behavior on out { NumberAnimation { duration: root.wantsOut ? Theme.animPanel : Theme.animMove; easing.type: root.wantsOut ? Easing.OutCubic : Easing.InOutCubic } }

    // the workspace button, followed through its parents (each x / y read here is tracked)
    function sceneAt(item) { let v = 0; for (let i = item; i; i = i.parent) v += vertical ? i.y : i.x; return v }
    function holds(item) { if (!holder) return true; for (let i = item; i; i = i.parent) if (i === holder) return true; return false }
    readonly property Item target: { const t = show === "workspaces" ? Ui.stepTargets[barKey] || null : null; return t && holds(t) ? t : null }
    property real followC: target ? sceneAt(target) - sceneAt(root) + (vertical ? target.height : target.width) / 2 : 0
    property bool settled: false
    onTargetChanged: { settled = false; if (target) Qt.callLater(() => root.settled = true) }
    Behavior on followC { enabled: root.settled; NumberAnimation { duration: Theme.animPanel; easing.type: Easing.OutCubic } }

    readonly property bool listens: S.opens.indexOf(show) >= 0 && visible && spec !== null && spec.long >= 90
    property bool _listening: false
    function listen(on) { if (on !== _listening) { _listening = on; StepNews.join(root, on) } }
    onListensChanged: listen(listens)
    property bool _ready: false
    Component.onCompleted: { listen(listens); Qt.callLater(() => root._ready = true) }
    Component.onDestruction: { listen(false); hear(false) }
    onShowChanged: if (_ready) Qt.callLater(() => { if (root.show === "open" && root.mine) StepNews.sample() })      // just picked: show what it does
    readonly property bool hears: show === "music" && out > 0
    property bool _hearing: false
    function hear(on) { if (on !== _hearing) { _hearing = on; AudioService.spectrumUsers += on ? 1 : -1 } }
    onHearsChanged: hear(hears)

    // ── where the steps are ──
    readonly property var plan: spec === null ? null : S.plan({
        long: spec.long, short: spec.short, width: spec.width, vertical: vertical, shape: shape, margin: margin,
        show: show === "workspaces" && !target || !mine && S.opens.indexOf(show) >= 0 ? "line" : show,
        follow: target ? { c: followC, w: (vertical ? target.height : target.width) + (vertical ? 8 : 14) } : null,
        notches: leadNotches, blocked: blocked, mouth: mouth, groups: groups, out: out, openW: words.want
    })
    readonly property var map: plan === null ? null : ({ [leadSide]: plan.lead, [backSide]: plan.back })
    readonly property var corners: S.sides(map)          // for Geometry.path's `steps`
    readonly property var drawn: plan ? S.grown(notches, plan.grow) : notches
    readonly property real grew: plan && plan.grow.length ? plan.grow[0].by : 0

    // ── what is drawn in them ──
    readonly property var mains: plan ? plan.lead.filter(s => s.main) : []       // one, or one in each notch for music
    readonly property var main: mains.length ? mains[0] : null
    readonly property bool acts: main !== null && (target !== null || mine)
    // [{ c, len, v (in from the edge), show }] on the side facing the desktop
    readonly property var lines: {
        if (!plan || spec.long < 90) return []
        const news = show === "open" && out > 0.05 && acts
        const what = news ? "part" : S.opens.indexOf(show) >= 0 || show === "line" ? "" : show !== "workspaces" ? show
            : first && !Ui.stepTargets[barKey] ? "workspaces" : ""        // no workspaces on this bar to follow: the line shows them
        const s = main, len = s ? S.flat(s) - 4 : 0
        if (what === "" || len < 10) return []
        return [{ c: s.c, len: len, show: what, v: (s.d < 0 || grew > 0 ? s.d + 2 : Math.max(1, s.d - 2.2)) - s.base - grew }]
    }
    // a box on `side`: `c` along, `len` long, from v to v + t in from the edge
    function boxOf(side, c, len, v, t) {
        const a = Math.round(c - len / 2), n = Math.round(len)
        return side === "bottom" ? Qt.rect(a, bodyH - v - t, n, t) : side === "top" ? Qt.rect(a, v, n, t)
             : side === "right" ? Qt.rect(bodyW - v - t, a, t, n) : Qt.rect(v, a, t, n)
    }
    readonly property var none: ({ c: 0, len: 0, v: 0, show: "" })
    Repeater {
        model: root.lines.length
        StepGauge {
            required property int index
            readonly property var line: root.lines[index] || root.none
            readonly property rect box: root.boxOf(root.leadSide, line.c, line.len, line.v, 2)
            x: box.x; y: box.y; width: box.width; height: box.height
            show: line.show; part: StepNews.part; warn: line.show === "part" && StepNews.warning
            vertical: root.vertical; screen: root.screen; lineColor: root.lineColor
        }
    }

    // the middle of what has come out: from the resting edge (or the notch's floor) to the outer one
    readonly property real depth: main === null ? 0 : grew > 0 ? grew : Math.max(0, -main.d)
    function wellOf(s) { return s ? boxOf(leadSide, s.c, Math.max(0, S.flat(s) - (grew > 0 ? 0 : 4)), -s.base - depth, depth) : Qt.rect(0, 0, 0, 0) }
    readonly property rect well: wellOf(main)

    // music: bars on both sides of a middle line, loudest in the middle (low notes there, high notes out to both ends)
    Repeater {
        model: root.show === "music" && root.out > 0.3 && root.acts ? root.mains.length : 0
        Item {
            id: pit
            required property int index
            readonly property rect box: root.wellOf(root.mains[index])
            readonly property int bars: Math.max(0, Math.min(48, Math.floor((root.vertical ? box.height : box.width) / 5)))
            x: box.x; y: box.y; width: box.width; height: box.height
            opacity: Math.max(0, root.out * 1.5 - 0.5)
            Repeater {
                model: pit.bars
                Rectangle {
                    required property int index
                    readonly property var levels: AudioService.spectrum || []
                    readonly property real at: Math.abs(index + 0.5 - pit.bars / 2) / (pit.bars / 2)
                    readonly property real level: levels.length ? Number(levels[Math.min(levels.length - 1, Math.floor(at * levels.length))]) || 0 : 0
                    readonly property real tall: 2 + Math.max(0, root.depth - 5) * level
                    x: root.vertical ? (pit.width - width) / 2 : index * 5 + 1
                    y: root.vertical ? index * 5 + 1 : (pit.height - height) / 2
                    width: root.vertical ? tall : 3; height: root.vertical ? 3 : tall
                    radius: 1
                    color: Qt.rgba(root.lineColor.r, root.lineColor.g, root.lineColor.b, 1)
                }
            }
        }
    }

    // news: what it is and how far along
    Item {
        id: words
        readonly property bool on: root.show === "open" && root.out > 0
        readonly property real want: root.show !== "open" ? 0 : root.vertical ? 66 : Math.min(180, title.implicitWidth) + (detail.text ? detail.implicitWidth + 10 : 0) + 50
        readonly property real gap: detail.visible ? 8 : 0
        visible: on && opacity > 0.01
        opacity: Math.max(0, root.out * 2 - 1)
        x: root.well.x + (root.vertical ? (root.leadSide === "right" ? 6 : 10) : 4)
        y: root.vertical ? root.well.y : root.leadSide === "bottom" ? root.well.y + 1 : root.well.y + 5
        width: Math.max(0, root.well.width - (root.vertical ? 18 : 8)); height: Math.max(0, root.well.height - (root.vertical ? 0 : 6))
        Text {
            id: title
            readonly property real room: root.vertical ? words.width : words.width - (detail.visible ? detail.implicitWidth + words.gap : 0)
            width: Math.min(implicitWidth, Math.max(0, room))
            x: root.vertical ? 0 : Math.round((words.width - width - (detail.visible ? detail.implicitWidth + words.gap : 0)) / 2)
            y: root.vertical ? Math.round(words.height / 2 - height - 1) : Math.round((words.height - height) / 2)
            text: StepNews.title; elide: Text.ElideRight; maximumLineCount: 1; textFormat: Text.PlainText
            color: StepNews.warning ? Theme.warning : Theme.text
            font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
        }
        Text {
            id: detail
            visible: text !== "" && (root.vertical || words.width > implicitWidth + 60)
            x: root.vertical ? 0 : title.x + title.width + words.gap
            y: root.vertical ? Math.round(words.height / 2 + 1) : title.y
            width: root.vertical ? words.width : implicitWidth; elide: Text.ElideRight
            text: StepNews.detail; textFormat: Text.PlainText
            color: Theme.textSecondary
            font.family: Theme.font; font.pixelSize: Theme.sizeXs
        }
    }
    Accessible.role: wantsOut && show === "open" ? Accessible.AlertMessage : Accessible.Graphic
    Accessible.name: wantsOut && show === "open" ? StepNews.title + " " + StepNews.detail : ""
}
