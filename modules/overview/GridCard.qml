pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "OverviewMath.js" as OM

// GridCard — one workspace card in the bar overview's horizontal bay. Fixed height (cardMetrics), screen-proportioned
// live miniature, header "NN NAME n WIN", current accent rule + CURRENT, a drop highlight while a window is carried
// over it, and a dashed +NEW card in the same row. Interaction is delegated to GridOverview.
Item {
    id: card
    required property var slot          // { id, name, fresh } from OverviewMath.slots()
    required property int index
    required property var host          // GridOverview

    readonly property int wsId: card.slot.id
    readonly property bool fresh: card.slot.fresh === true
    readonly property bool current: !card.fresh && card.wsId === card.host.activeId
    readonly property bool drop: !card.fresh && card.host.dropWs === card.wsId
    readonly property bool ring: card.host.focusCard === card.index
    readonly property bool hovered: hit.containsMouse
    readonly property var metrics: card.host.metrics
    readonly property var wins: OM.windowsOn(card.host.clients, card.wsId)
    readonly property int count: card.wins.length
    readonly property real pad: card.metrics.pad || 8
    readonly property real headH: 14
    readonly property real footH: 14
    readonly property var rects: OM.miniRects(card.host.clients, card.wsId, card.host.screenRect, card.metrics.miniW)
    readonly property var ringRect: card.ring && card.host.focusWin >= 0 && card.host.focusWin < card.wins.length
        ? card.rects.find(r => r.addr === String(card.wins[card.host.focusWin].address || "")) : null
    readonly property real reveal: card.host.revealFor(card.index)

    width: card.metrics.w
    height: card.metrics.h
    opacity: card.reveal
    transform: Translate {
        y: (Theme.reducedMotion ? 0 : 12 * (1 - card.reveal)) + (card.drop ? -4 : 0)
        Behavior on y { enabled: !Theme.reducedMotion && card.reveal >= 1; NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
    }

    CutShape {
        anchors.fill: parent
        tr: 8; bl: 4
        dashed: card.fresh
        fill: card.fresh ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.55)
            : card.drop ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.10)
            : card.current ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.95)
            : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.82)
        stroke: card.drop || card.current ? Theme.signal
            : card.fresh ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.30)
            : card.hovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.55)
            : Theme.hairline
        strokeWidth: card.drop ? 2 : 1
    }
    Rectangle {                              // current / drop accent rule on the card's floor
        visible: card.current || card.drop
        x: card.pad; y: card.height - 3
        width: card.width - card.pad * 2; height: 2
        radius: 1
        color: Theme.signal
    }

    MouseArea {                              // empty card space switches workspace (windows sit above and win their press)
        id: hit
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onClicked: card.host.pick(card.index)
    }

    // empty card: the workspace number is the watermark, with the instruction inside the miniature frame
    Item {
        anchors.fill: mini
        visible: !card.fresh && card.count === 0
        z: 2
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -10
            text: OM.pad2(card.wsId)
            color: Theme.textSecondary
            opacity: card.current ? 0.20 : 0.12
            font.family: Theme.fontMono
            font.features: Theme.fontFeatures
            font.pixelSize: Math.round(Theme.sizeXl * 1.7)
            font.weight: Font.DemiBold
        }
        Rectangle {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Theme.spaceSm }
            width: instr.implicitWidth + 14; height: 18
            radius: Theme.radiusMd
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.82)
            border.width: 1; border.color: Theme.hairline
            Text {
                id: instr
                anchors.centerIn: parent
                text: qsTr("DROP A WINDOW TO FILL")
                color: Theme.textSecondary
                font.family: Theme.font
                font.pixelSize: Theme.sizeXs
                font.letterSpacing: 0.6
            }
        }
    }

    // +NEW: dashed bay, no miniature
    Item {
        visible: card.fresh
        anchors.fill: parent
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -8
            text: "+"
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Math.round(Theme.sizeXl * 1.7)
            font.weight: Font.Light
        }
        Text {
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.verticalCenter; topMargin: 14 }
            text: qsTr("NEW WORKSPACE")
            color: Theme.textSecondary
            font.family: Theme.font
            font.pixelSize: Theme.sizeXs
            font.letterSpacing: 1
        }
        Text {
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.verticalCenter; topMargin: 28 }
            text: qsTr("OPENS EMPTY")
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: Theme.sizeXs
        }
    }

    Item {
        id: head
        visible: !card.fresh
        x: card.pad; y: card.pad
        width: card.width - card.pad * 2
        height: card.headH
        Row {
            width: parent.width
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spaceSm
            Text {
                id: num
                text: OM.pad2(card.wsId)
                color: card.current || card.drop ? Theme.signalInk : Theme.text
                font.family: Theme.fontMono
                font.features: Theme.fontFeatures
                font.pixelSize: Theme.sizeMd
                font.weight: Font.DemiBold
            }
            Text {
                width: parent.width - num.width - cnt.width - 12
                anchors.baseline: num.baseline
                text: OM.wsName(card.slot, card.host.clients).toUpperCase()
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.textSecondary
                font.family: Theme.font
                font.pixelSize: Theme.sizeSm
                font.letterSpacing: 1
            }
            Text {
                id: cnt
                anchors.baseline: num.baseline
                text: card.count + qsTr(" WIN")
                color: Theme.textSecondary
                font.family: Theme.fontMono
                font.features: Theme.fontFeatures
                font.pixelSize: Theme.sizeXs
            }
        }
    }

    WorkspaceMini {
        id: mini
        visible: !card.fresh
        x: card.pad
        y: card.pad + card.headH + 4
        width: card.metrics.miniW
        wsId: card.wsId
        clients: card.host.clients
        screenRect: card.host.screenRect
        reserved: card.host.reserved
        wallpaper: card.host.wallpaper
        focusedAddress: card.host.focusedAddress
        liftedAddress: card.host.dragAddr
        interactive: true
        capture: card.host.live && card.host.shown ? ((card.current || card.hovered || card.ring) ? 2 : 1) : 0
        space: card.host
        onGrabbed: (r, src, x, y) => card.host.grab(card, r, src, x, y)
        onDragged: (x, y) => card.host.dragTo(x, y)
        onDropped: card.host.release()
        onCancelled: card.host.cancelDrag()
        onMiddleClicked: a => card.host.closeWindow(a)
    }

    Text {
        visible: !card.fresh
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: card.pad; bottomMargin: 5 }
        text: card.drop ? qsTr("DROP TO MOVE") : card.current ? qsTr("CURRENT") : card.count > 0 ? qsTr("CLICK TO FOCUS") : qsTr("CLICK TO SWITCH")
        color: card.drop || card.current ? Theme.signalInk : Theme.muted
        font.family: Theme.font
        font.pixelSize: Theme.sizeXs
        font.letterSpacing: 0.8
    }

    // keyboard focus ring around the selected window inside the selected card
    Item {
        visible: card.ringRect !== null
        x: mini.x + (card.ringRect ? card.ringRect.x : 0)
        y: mini.y + (card.ringRect ? card.ringRect.y : 0)
        width: card.ringRect ? Math.max(4, card.ringRect.w) : 0
        height: card.ringRect ? Math.max(4, card.ringRect.h) : 0
        z: 30
        Rectangle {
            anchors.fill: parent
            color: "transparent"
            border.width: 1.5
            border.color: Theme.signal
        }
    }

    // keyboard card ring: a plain white frame, never mistaken for the vermilion CURRENT marker
    Rectangle {
        visible: card.ring
        anchors.fill: parent
        anchors.margins: 1
        color: "transparent"
        border.width: 1.5
        border.color: Theme.text
        radius: Theme.radiusXs
        z: 40
        Accessible.ignored: true
    }

    Accessible.role: Accessible.Button
    Accessible.name: card.fresh ? qsTr("New workspace")
        : qsTr("Workspace ") + card.wsId + ", " + OM.wsName(card.slot, card.host.clients) + ", " + card.count
          + (card.count === 1 ? qsTr(" window") : qsTr(" windows")) + (card.current ? qsTr(", current") : "")
    Accessible.onPressAction: card.host.pick(card.index)
}
