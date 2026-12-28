pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import ".."
import "CanvasMath.js" as CM

// CanvasCard — one live workspace card inside the spatial canvas: uses CanvasSurface for theme geometry,
// WorkspaceMini for real window rendering (live ScreencopyView on active/selected/hovered cards only),
// live drop tiling preview overlay when targeted, and an unclipped workspace label footer below.
Item {
    id: card

    required property Item host
    required property var flankSlot
    required property var editSlot
    required property int cardIndex

    readonly property var slot: host.editMode ? editSlot : flankSlot
    readonly property int wsId: flankSlot.id
    readonly property bool isNew: flankSlot.isNew === true
    readonly property bool isActive: wsId === host.activeId
    readonly property bool isSelected: cardIndex === host.selectedIdx
    readonly property bool keyboardTarget: isSelected && !host.searchActive && !host.hudOpen
    readonly property bool isHovered: host.hoverId === wsId
    readonly property bool dropTarget: host.dropWs === wsId
    readonly property int winCount: host.windowCount(wsId)
    readonly property string wsName: (!isNew && slot.name && String(slot.name) !== String(wsId)) ? String(slot.name) : ""
    readonly property real pad: 8

    readonly property real editE: CM.smooth(0, 1, host.editP)
    // the card keeps its flank-slot size and scales toward the edit pose, so WorkspaceMini (and its thumbnails and
    // ScreencopyViews) is never re-laid-out while the edit transition runs
    readonly property real editK: CM.lerp(1, editSlot.w / Math.max(1, flankSlot.w), editE)
    readonly property bool isTarget: wsId === (host.targetId > 0 ? host.targetId : host.activeId)
    readonly property var openPose: (Theme.reducedMotion || host.prog >= 0.999)
        ? ({ x: flankSlot.x + flankSlot.w * 0.5, y: flankSlot.y + flankSlot.h * 0.5, scale: 1, depth: 0, face: 0, opacity: 1 })
        : CM.openingPose(cardIndex, Math.max(1, host.wsList.length), host.prog, flankSlot, isActive, host.flankCardW, host.flankCardH)
    readonly property real faceAngle: Theme.reducedMotion ? 0 : (openPose.face * (1 - editE))
    readonly property real frontFacing: CM.clamp(Math.cos(faceAngle * Math.PI / 180) * 2.5, 0, 1)

    readonly property bool searchMatched: !host.searchActive || Boolean(host.matchedWsMap && host.matchedWsMap[wsId])
    readonly property bool searchSpotlit: host.searchActive && host.highlightedMatchWsId === wsId

    property real _hx: 0
    property real _hy: 0
    property real _tiltY: (isHovered && host.phase === "canvas" && !host.drag && !Theme.reducedMotion) ? (_hx * 5.0) : 0
    property real _tiltX: (isHovered && host.phase === "canvas" && !host.drag && !Theme.reducedMotion) ? (-_hy * 4.0) : 0
    property real _hoverScale: (isHovered && !dropTarget && !host.drag && host.phase === "canvas" && !Theme.reducedMotion) ? 1.025 : 1.0
    property real _foldAlpha: (host.folded && !isActive && !isSelected) ? 0.12 : 1.0
    property real _searchAlpha: searchMatched ? 1 : 0.32
    Behavior on _tiltY { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
    Behavior on _tiltX { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
    Behavior on _hoverScale { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
    Behavior on _foldAlpha { NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }
    Behavior on _searchAlpha { NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }

    readonly property var dropPreview: dropTarget
        ? CM.dropLayout(mini.rects, { x: mini.zone.x, y: mini.zone.y, w: mini.zone.w, h: mini.zone.h }, host.dragMode)
        : null

    function dropSlotScreenRect() {
        if (!dropPreview || !dropPreview.slot) return null
        const s = dropPreview.slot
        const p0 = mini.mapToItem(card.host, s.x, s.y)
        const p1 = mini.mapToItem(card.host, s.x + s.w, s.y + s.h)
        return { x: p0.x, y: p0.y, w: Math.max(4, p1.x - p0.x), h: Math.max(4, p1.y - p0.y) }
    }

    width: flankSlot.w
    height: flankSlot.h
    x: Math.round(CM.lerp(openPose.x, editSlot.x + editSlot.w * 0.5, editE) - width * 0.5)
    y: Math.round(CM.lerp(openPose.y, editSlot.y + editSlot.h * 0.5, editE) - height * 0.5)
    z: (isTarget && host.closeP > 0.01 ? 50 : 0) + (isHovered || searchSpotlit ? 20 : 0) + Math.round(openPose.depth * 10)
    scale: editK * openPose.scale * _hoverScale * (host.closeP > 0 ? (isTarget ? (1 + 0.015 * Math.sin(host.closeP * Math.PI)) : (1 - 0.03 * host.closeP)) : 1)
    opacity: openPose.opacity * _foldAlpha * (1 - 0.78 * host.hudP) * (host.closeP > 0 ? (1 - CM.smooth(isTarget ? 0.15 : 0.0, isTarget ? 0.95 : 0.65, host.closeP)) : 1)
    transform: [
        Rotation {
            origin.x: card.width * 0.5
            origin.y: card.height * 0.5
            axis { x: 0; y: 1; z: 0 }
            angle: card.faceAngle + card._tiltY + card.host.panBank
        },
        Rotation {
            origin.x: card.width * 0.5
            origin.y: card.height * 0.5
            axis { x: 1; y: 0; z: 0 }
            angle: card._tiltX
        }
    ]

    CanvasSurface {
        anchors.fill: parent
        opacity: card._searchAlpha
        active: card.keyboardTarget
        highlight: card.dropTarget || card.searchSpotlit
        showBrackets: card.keyboardTarget || card.dropTarget || card.searchSpotlit
        bgAlpha: card.isNew && !card.dropTarget ? 0.56 : 0.84
    }

    // Card background click switches / drops + tracks cursor for subtle hover parallax
    MouseArea {
        id: bgMa
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button
        Accessible.name: card.isNew ? qsTr("New workspace %1").arg(card.wsId)
                                    : qsTr("Workspace %1, %2 windows").arg(card.wsName || card.wsId).arg(card.winCount)
        Accessible.onPressAction: card.host.activateCard(card.slot)
        onEntered: card.host.hoverId = card.wsId
        onPositionChanged: m => {
            if (!Theme.reducedMotion && card.width > 0 && card.height > 0) {
                card._hx = CM.clamp((m.x / card.width - 0.5) * 2, -1, 1)
                card._hy = CM.clamp((m.y / card.height - 0.5) * 2, -1, 1)
            }
        }
        onExited: {
            card._hx = 0; card._hy = 0
            if (card.host.hoverId === card.wsId) card.host.hoverId = -1
        }
        onClicked: if (!card.host.drag) card.host.activateCard(card.slot)
    }

    // Empty + NEW workspace glyph
    Text {
        anchors.centerIn: parent
        visible: card.isNew && !card.dropTarget
        opacity: card.frontFacing * card._searchAlpha * (card.host.inkActive && card.host.overviewInkMode === "full" && !card.host.searchActive && !card.host.editMode && !card.host.hudOpen ? 0.22 : 1.0)
        text: "+"
        font.family: Theme.font; font.pixelSize: Theme.sizeXl * 2; font.weight: Font.Light
        color: card.isHovered || card.isSelected ? Theme.signal : Theme.textSecondary
    }

    // an existing workspace with no windows says so instead of showing a blank panel
    Text {
        anchors.centerIn: parent
        visible: !card.isNew && card.winCount === 0 && !card.dropTarget
        z: 3   // above the (blank) WorkspaceMini frame
        opacity: card.frontFacing * card._searchAlpha
        scale: 1 / card.editK   // keep the label's type size while the card scales
        width: Math.max(0, (card.width - 2 * card.pad) * card.editK)
        horizontalAlignment: Text.AlignHCenter
        // Qt chooses the longest translation that fits before eliding.
        text: qsTr("Empty · drop a window here") + "\u009c" + qsTr("Empty")
        elide: Text.ElideRight
        font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead
        color: Theme.textSecondary
    }

    // Live WorkspaceMini inside padded frame
    WorkspaceMini {
        id: mini
        visible: !card.isNew || card.dropTarget
        opacity: card.frontFacing * card._searchAlpha
        x: card.pad; y: card.pad
        width: Math.max(40, card.width - card.pad * 2)
        wsId: card.wsId
        clients: card.host.clients
        screenRect: card.host.screenRect
        reserved: card.host.reserved
        wallpaper: card.host.wallpaper
        focusedAddress: card.host.pickAddr   // the keyboard-picked window, else the active one
        liftedAddress: card.host.dragAddr
        landingAddress: card.host.landing ? card.host.landing.addr : ""
        showTitles: !card.host.editMode
        interactive: true
        capture: card.host.live && card.host.shown ? (card.host.phase === "canvas" && (card.isActive || card.isHovered || card.isSelected) ? 2 : 1) : 0
        space: card.host
        onGrabbed: (r, src, x, y) => card.host.grabWindow(r, src, x, y, card.wsId)
        onDragged: (x, y) => card.host.dragTo(x, y)
        onDropped: card.host.releaseDrag()
        onCancelled: card.host.cancelDrag()
        onPointed: (addr, on) => { if (on) card.host.hoverAddr = addr; else if (card.host.hoverAddr === addr) card.host.hoverAddr = "" }
        onMiddleClicked: addr => card.host.closeWindowRequested(addr)
    }

    // Highlight the potential landing area without drawing a speculative rearrangement.
    Item {
        visible: card.dropPreview !== null
        x: mini.x; y: mini.y; width: mini.width; height: mini.height
        z: 15
        CutShape {
            visible: card.dropPreview !== null
            x: card.dropPreview ? card.dropPreview.slot.x : 0
            y: card.dropPreview ? card.dropPreview.slot.y : 0
            width: card.dropPreview ? card.dropPreview.slot.w : 0
            height: card.dropPreview ? card.dropPreview.slot.h : 0
            dashed: true
            fill: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16)
            stroke: Theme.signal
            strokeWidth: 1.5
        }
    }

    // Label under the card (counter-scaled: the type stays one size in the one-row view); a click on it is a click on the card
    Rectangle {
        id: label
        readonly property bool lit: card.dropTarget || card.keyboardTarget || card.searchSpotlit
        x: 0; y: card.height + 7 / card.editK
        scale: 1 / card.editK
        transformOrigin: Item.TopLeft
        width: Math.min(card.width * card.editK, footerRow.implicitWidth + 16)
        height: card.host.cardLabelH - 9; radius: Theme.corner(4)
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.84)
        border.width: 1; border.color: label.lit ? Theme.signal : Theme.hairline
        opacity: card.frontFacing * card.openPose.opacity * CM.clamp(1 - card.host.closeP * 1.8, 0, 1)
        RowLayout {
            id: footerRow
            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
            spacing: 8
            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 10
                text: card.isNew ? "+" : card.wsName !== "" ? card.wsId + " · " + card.wsName : String(card.wsId)
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeLg; font.weight: Font.Bold
                color: label.lit ? Theme.signal : Theme.text
            }
            Text {
                text: card.dropTarget ? qsTr("Drop here")
                    : card.isNew ? qsTr("New workspace")
                    : card.winCount === 0 ? qsTr("Empty") : card.winCount === 1 ? qsTr("1 window") : qsTr("%1 windows").arg(card.winCount)
                font.family: Theme.font; font.pixelSize: Theme.sizeRead
                color: card.dropTarget || card.searchSpotlit ? Theme.signal : Theme.textSecondary
            }
            Text {
                visible: !card.dropTarget && (card.isActive || card.keyboardTarget)
                text: card.keyboardTarget && card.host.pickedClient ? qsTr("↵ open window")
                    : card.isActive ? qsTr("Current") : qsTr("↵ go here")
                color: card.keyboardTarget ? Theme.signal : Theme.textSecondary
                font.family: Theme.font; font.pixelSize: Theme.sizeRead; font.weight: Font.DemiBold
            }
        }
        MouseArea {
            anchors.fill: parent
            Accessible.ignored: true   // the card has the name
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: card.host.hoverId = card.wsId
            onExited: if (card.host.hoverId === card.wsId) card.host.hoverId = -1
            onClicked: if (!card.host.drag) card.host.activateCard(card.slot)
        }
    }
}
