pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "OverviewMath.js" as OM

// OverviewStage — the big preview of the selected workspace (sandbox .sw-stage): cut-corner panel (switcher token
// c(0, 26, 0, 10)), head "NN NAME  n windows  [CURRENT]" and a miniature whose windows can be grabbed. Changing the
// workspace slides the old miniature out and the new one in from the side it came from (±40 px, fading).
Item {
    id: stage
    property var host: null             // OverviewContent
    property real reveal: 1
    property bool dropHover: false
    readonly property var slot: stage.host ? stage.host.slotList[stage.host.selected] || null : null
    readonly property int wsId: stage.slot ? stage.slot.id : -1
    readonly property int count: stage.host ? OM.windowsOn(stage.host.clients, stage.wsId).length : 0
    readonly property real miniW: width - 28
    property int frontWs: -1
    property int backWs: -1
    property int dir: 0
    property real swap: 1
    readonly property Item canvas: canvasBox

    // show a workspace; dir -1 / 1 slides, 0 swaps in place
    function show(ws, d) {
        if (ws === stage.frontWs) return
        stage.backWs = stage.frontWs
        stage.frontWs = ws
        stage.dir = d
        const mid = swapAnim.running && stage.swap > 0.001
        swapAnim.stop()
        if (d === 0 || Theme.animMs(300) === 0) { stage.swap = 1; return }
        // reversing mid-swap continues from the current blend instead of flashing the old mini back
        if (!mid) stage.swap = 0
        swapAnim.restart()
    }
    NumberAnimation { id: swapAnim; target: stage; property: "swap"; to: 1; duration: Theme.animMs(300); easing.type: Easing.OutCubic }

    height: head.height + canvasBox.height + 14
    opacity: stage.reveal
    transform: [
        Translate { y: 14 * (1 - stage.reveal) },
        Scale { origin.x: stage.width / 2; origin.y: stage.height / 2; xScale: 0.96 + 0.04 * stage.reveal; yScale: xScale }
    ]

    CutShape {
        anchors.fill: parent
        tr: 26; bl: 10
        fill: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.88)
        stroke: Theme.hairline
    }
    Item {
        id: head
        x: 16; width: stage.width - 32
        height: 46
        Row {
            y: 14
            spacing: Theme.spaceLg
            Text {
                id: num
                text: OM.pad2(Math.max(0, stage.wsId))
                color: Theme.signalInk
                font.family: Theme.fontDisplay
                font.features: Theme.fontFeatures
                font.pixelSize: Math.round(Theme.sizeXl * 1.25)     // sandbox 22 px heading; derived from sizeXl
                font.weight: (ShellState.layout.skin || "none") === "relay" ? Font.Medium : Font.Bold
                font.letterSpacing: (ShellState.layout.skin || "none") === "none" ? -0.4 : 2
            }
            Text {
                anchors.baseline: num.baseline
                text: stage.host ? OM.wsName(stage.slot, stage.host.clients).toUpperCase() : ""
                textFormat: Text.PlainText
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.sizeMd
                font.weight: Font.DemiBold
                font.letterSpacing: 1.8
            }
            Text {
                anchors.baseline: num.baseline
                text: OM.metaText(stage.count)
                color: Theme.textSecondary
                font.family: Theme.font
                font.pixelSize: Theme.sizeMd
            }
        }
        Item {
            anchors { right: parent.right; top: parent.top; topMargin: Theme.spaceXl }
            width: live.implicitWidth + 14; height: live.implicitHeight + 4
            opacity: stage.host && stage.wsId === stage.host.activeId ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.animMs(140) } }
            CutShape { anchors.fill: parent; br: 6; fill: Theme.signal; strokeWidth: 0 }
            Text {
                id: live
                anchors.centerIn: parent
                text: qsTr("CURRENT")
                color: Theme.base
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeXs
                font.letterSpacing: 1
            }
        }
    }
    Item {
        id: canvasBox
        x: 14; y: head.height
        width: stage.miniW
        height: front.height
        Rectangle {                     // drop target outline (sandbox .sw-canvas.drop)
            anchors.fill: parent; anchors.margins: -4
            visible: stage.dropHover
            color: "transparent"
            border.width: 1
            border.color: Theme.signal
        }
        WorkspaceMini {
            visible: stage.swap < 1 && stage.backWs >= 0
            width: stage.miniW
            opacity: 1 - stage.swap
            transform: Translate { x: -stage.dir * 40 * stage.swap }
            wsId: stage.backWs
            clients: stage.host ? stage.host.clients : []
            screenRect: stage.host ? stage.host.screenRect : ({ x: 0, y: 0, w: 1920, h: 1080 })
            reserved: stage.host ? stage.host.reserved : [0, 0, 0, 0]
            wallpaper: stage.host ? stage.host.wallpaper : ""
            focusedAddress: stage.host ? stage.host.focusedAddress : ""
        }
        WorkspaceMini {
            id: front
            width: stage.miniW
            opacity: stage.swap
            transform: Translate { x: stage.dir * 40 * (1 - stage.swap) }
            wsId: stage.frontWs
            clients: stage.host ? stage.host.clients : []
            screenRect: stage.host ? stage.host.screenRect : ({ x: 0, y: 0, w: 1920, h: 1080 })
            reserved: stage.host ? stage.host.reserved : [0, 0, 0, 0]
            wallpaper: stage.host ? stage.host.wallpaper : ""
            focusedAddress: stage.host ? stage.host.focusedAddress : ""
            liftedAddress: stage.host ? stage.host.dragAddr : ""
            showTitles: true
            interactive: stage.swap >= 1
            capture: stage.host && stage.host.live && stage.host.shown ? (stage.swap >= 1 ? 2 : 1) : 0
            space: stage.host
            onGrabbed: (r, src, x, y) => stage.host.grab(r, src, x, y)
            onDragged: (x, y) => stage.host.dragTo(x, y)
            onDropped: stage.host.release()
            onCancelled: stage.host.cancelDrag()
            onMiddleClicked: a => stage.host.closeWindow(a)
        }
        MouseArea {                     // double-click the empty stage = go there
            anchors.fill: parent
            z: -1
            onDoubleClicked: if (stage.host) stage.host.go(stage.wsId)
        }
    }
}
