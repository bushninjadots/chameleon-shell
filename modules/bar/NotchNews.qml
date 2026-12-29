import QtQuick
import qs.services
import qs.modules.news
import "./NotchFit.js" as NotchFit

// NotchNews — the news pop-up of a bar with a notch: the notch grows into it (modules/news/NewsFace), as it does for the activity
// pop-up (NotchActivity), which goes first when it has something new to say. NotchMotionHost adds `tick` to the first bay.
// With "Talking edge" the notch's floor and the frame beside it move with the voice.
Item {
    id: nn
    required property var bar
    required property Item hostBox
    required property var ticker
    required property var activity
    anchors.fill: parent

    readonly property var mount: bar ? bar.news : null
    readonly property bool mine: Boolean(mount) && mount.seated && mount.way === "notch"
    readonly property bool wants: mine && mount.opens && !((bar.popouts && bar.popouts.open) || (bar.bentoView || "") !== "" || bar.herdrPinned)
    readonly property bool open: wants && !activity.open
    property real p: open ? 1 : 0
    Behavior on p { NumberAnimation { duration: Theme.animMs(nn.open ? 320 : 200); easing.type: nn.open ? Easing.OutCubic : Easing.InCubic } }

    // what it was stays while it closes
    property bool _card: false
    property string _look: "edge"
    function _keep() { if (open) { _card = NewsVoice.card; _look = NewsVoice.look } }
    onOpenChanged: _keep()
    Connections { target: NewsVoice; function onCardChanged() { nn._keep() } function onLookChanged() { nn._keep() } }

    readonly property var restBay: mine ? NotchFit.bay(bar.baseNotches[0], hostBox.width) : null
    readonly property real sidePad: 6
    readonly property real round: restBay && restBay.radius > 0 ? Math.max(restBay.radius, Math.min(18, restBay.radius * 1.7)) : 0
    readonly property real shoulder: restBay ? restBay.slope + round + sidePad : 0
    readonly property real wantDepth: ticker.occDepth + Math.ceil(face.implicitHeight)
    readonly property real wantW: Math.min(hostBox.width * 0.5, face.implicitWidth + 2 * shoulder)
    property real depthNow: wantDepth
    property real widthNow: wantW
    Behavior on depthNow { enabled: nn.p > 0.5; NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
    Behavior on widthNow { enabled: nn.p > 0.5; NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
    readonly property var tick: p > 0.001 ? ({ p: p, depth: 0, totalDepth: depthNow, width: widthNow, radius: round }) : null
    readonly property real maxDepth: mine ? Math.max(130, wantDepth) : 0

    readonly property var liveBay: mine && bar.notchList.length > 0 ? NotchFit.bay(bar.notchList[0], hostBox.width) : null
    readonly property var band: NotchFit.tickerBand(liveBay, ticker.occDepth, Math.ceil(face.implicitHeight), bar ? bar.barH : 34, sidePad, Boolean(bar && bar.isBottom))
    readonly property real restDepth: restBay ? restBay.depth : 0

    // clicks beside the grown notch go through to the windows (DynamicBar)
    readonly property bool cut: p > 0.001 && mine
    readonly property real half: Math.max(restBay ? restBay.width : 0, wantW) / 2 + 4
    readonly property alias leftOf: leftGap
    readonly property alias rightOf: rightGap
    Item { id: leftGap; y: nn.bar && !nn.bar.isBottom ? nn.bar.barH + nn.restDepth : 0; width: nn.cut && nn.restBay ? Math.max(0, nn.restBay.cx - nn.half) : 0; height: nn.cut ? Math.max(0, nn.wantDepth - nn.restDepth) : 0 }
    Item { id: rightGap; y: leftGap.y; x: nn.cut && nn.restBay ? nn.restBay.cx + nn.half : 0; width: nn.cut ? Math.max(0, nn.hostBox.width - x) : 0; height: leftGap.height }

    Item {
        id: box
        visible: nn.p > 0.01 && nn.band.width > 24
        x: nn.liveBay ? nn.liveBay.cx - width / 2 : 0
        width: nn.band.width
        height: Math.max(0, Math.min(face.implicitHeight, nn.band.bandDepth))
        y: nn.bar && !nn.bar.isBottom ? nn.bar.barH + nn.ticker.occDepth : 0
        clip: true
        opacity: Math.max(0, Math.min(1, (nn.p - 0.4) / 0.6))
        NewsFace {
            id: face
            width: parent.width; height: implicitHeight
            here: nn.p > 0.01; floor: true; card: nn._card; look: nn._look
            upturned: Boolean(nn.bar && nn.bar.isBottom)
            maxW: Math.max(180, Math.min(400, nn.hostBox.width * 0.5 - 2 * nn.shoulder))
        }
    }

    // ── Talking edge ── the floor, and the bar's line out to both sides
    readonly property bool shaken: cut && _look === "edge" && !NewsVoice.plain && liveBay !== null
    readonly property color skin: bar && bar.bezelMerged ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(0.94, ShellState.bezelFinish.opacity)) : nn.hostBox.fillColor || Theme.base
    Loader {
        active: nn.shaken
        sourceComponent: Item {
            readonly property bool up: nn.bar.isBottom
            readonly property real cx: nn.liveBay.cx
            NewsEdge {
                width: Math.max(1, nn.liveBay.width - 2 * (nn.liveBay.slope + nn.liveBay.radius)); height: 44
                x: parent.cx - width / 2
                y: parent.up ? 5 - height : nn.bar.barH + nn.liveBay.depth - 5
                edge: 5; open: nn.p; upturned: parent.up; skin: nn.skin; stroke: ShellState.lineless ? "transparent" : nn.hostBox.lineColor || Theme.rimLine
            }
            NewsEdge {
                visible: !(nn.bar.bezelMerged && Ui.frameSwell[nn.bar.outputName] === true)      // the frame moves with the music there
                width: Math.min(1040, 2 * Math.min(parent.cx, nn.hostBox.width - parent.cx)); height: 32
                x: parent.cx - width / 2
                y: parent.up ? nn.liveBay.depth + 5 - height : nn.bar.barH - 5
                edge: 5; along: true; high: 4.6; from: nn.liveBay.width / 2 + 10; open: nn.p; upturned: parent.up; skin: nn.skin; stroke: ShellState.lineless ? "transparent" : nn.hostBox.lineColor || Theme.rimLine
            }
        }
    }
}
