pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "OverviewMath.js" as OM

// GridCard — one workspace card in the bar overview's bay. Fixed height (cardMetrics), screen-proportioned miniature
// (live contents only on the current / hovered / keyboard-selected card, app icons elsewhere), header "NN NAME n WIN",
// current accent rule + CURRENT, and a drop highlight while a window is carried over it. Interaction is delegated to
// GridOverview.
Item {
    id: card
    required property var slot          // { id, name } from the host's workspace list
    required property int index
    required property var host          // GridOverview

    readonly property int wsId: card.slot.id
    readonly property bool current: card.wsId === card.host.activeId
    readonly property bool drop: card.host.dropWs === card.wsId
    readonly property bool ring: card.host.focusCard === card.index
    readonly property bool hovered: cardHover.hovered
    HoverHandler { id: cardHover }
    readonly property var metrics: card.host.metrics
    readonly property var wins: OM.windowsOn(card.host.clients, card.wsId)
    readonly property int count: card.wins.length
    // one label for the header and the screen reader: wsName re-filters its client list, so never call it twice
    readonly property string wsLabel: OM.wsName(card.slot, card.wins)
    readonly property real pad: card.metrics.pad || 8
    readonly property real headH: 14
    readonly property real footH: 14
    readonly property var ringRect: card.ring && card.host.focusWin >= 0 && card.host.focusWin < card.wins.length
        ? mini.rects.find(r => r.addr === String(card.wins[card.host.focusWin].address || "")) : null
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
        fill: card.drop ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.10)
            : card.current ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.95)
            : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.82)
        stroke: card.drop || card.current ? Theme.signal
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
        visible: card.count === 0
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
            font.pixelSize: Theme.sizeXl
            font.weight: Font.DemiBold
        }
        Rectangle {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 6 }
            width: instr.implicitWidth + 14; height: 18
            radius: Theme.corner(4)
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

    Item {
        id: head
        x: card.pad; y: card.pad
        width: card.width - card.pad * 2
        height: card.headH
        Row {
            width: parent.width
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            Text {
                id: num
                text: OM.pad2(card.wsId)
                color: card.current || card.drop ? Theme.signal : Theme.text
                font.family: Theme.fontMono
                font.features: Theme.fontFeatures
                font.pixelSize: Theme.sizeMd
                font.weight: Font.DemiBold
            }
            Text {
                width: parent.width - num.width - cnt.width - 12
                anchors.baseline: num.baseline
                text: card.wsLabel.toUpperCase()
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
        capture: card.host.live && card.host.shown && (card.current || card.hovered || card.ring) ? 2 : 0
        space: card.host
        onGrabbed: (r, src, x, y) => card.host.grab(card, r, src, x, y)
        onDragged: (x, y) => card.host.dragTo(x, y)
        onDropped: card.host.release()
        onCancelled: card.host.cancelDrag()
        onMiddleClicked: a => card.host.closeWindow(a)
    }

    Text {
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: card.pad; bottomMargin: 4 }
        text: card.drop ? qsTr("DROP TO MOVE") : card.current ? qsTr("CURRENT") : qsTr("SWITCH")
        color: card.drop || card.current ? Theme.signal : Theme.textSecondary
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
        radius: Theme.corner(2)
        z: 40
        Accessible.ignored: true
    }

    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Workspace %1, %2, %3").arg(card.wsId).arg(card.wsLabel)
        .arg(card.count === 1 ? qsTr("1 window") : qsTr("%1 windows").arg(card.count)) + (card.current ? qsTr(", current") : "")
    Accessible.onPressAction: card.host.pick(card.index)
}
