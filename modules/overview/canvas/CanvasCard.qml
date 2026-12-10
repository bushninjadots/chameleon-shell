pragma ComponentBehavior: Bound
import QtQuick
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
    readonly property bool isHovered: host.hoverId === wsId
    readonly property bool dropTarget: host.dropWs === wsId
    readonly property int winCount: host.windowCount(wsId)
    readonly property string wsName: (!isNew && slot.name && String(slot.name) !== String(wsId)) ? String(slot.name).toUpperCase() : ""
    readonly property real frameMorph: 1.0
    readonly property real pad: Math.round(8 * frameMorph)

    readonly property real editE: CM.smooth(0, 1, host.editP)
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
    property real _searchAlpha: searchMatched ? 1.0 : 0.24
    Behavior on _tiltY { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
    Behavior on _tiltX { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
    Behavior on _hoverScale { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
    Behavior on _foldAlpha { NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }
    Behavior on _searchAlpha { NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }

    readonly property var dropPreview: dropTarget
        ? CM.dropLayout(mini.rects, { x: mini.zone.x, y: mini.zone.y, w: mini.zone.w, h: mini.zone.h }, host.dragMode, 6)
        : null

    function dropSlotScreenRect() {
        if (!dropPreview || !dropPreview.slot) return null
        const s = dropPreview.slot
        const p0 = mini.mapToItem(card.host, s.x, s.y)
        const p1 = mini.mapToItem(card.host, s.x + s.w, s.y + s.h)
        return { x: p0.x, y: p0.y, w: Math.max(4, p1.x - p0.x), h: Math.max(4, p1.y - p0.y) }
    }

    width: CM.lerp(flankSlot.w, editSlot.w, editE)
    height: CM.lerp(flankSlot.h, editSlot.h, editE)
    x: CM.lerp(openPose.x, editSlot.x + editSlot.w * 0.5, editE) - width * 0.5
    y: CM.lerp(openPose.y, editSlot.y + editSlot.h * 0.5, editE) - height * 0.5
    z: (isTarget && host.closeP > 0.01 ? 50 : 0) + (isHovered || searchSpotlit ? 20 : 0) + Math.round(openPose.depth * 10)
    scale: openPose.scale * _hoverScale * (host.closeP > 0 ? (isTarget ? (1 + 0.015 * Math.sin(host.closeP * Math.PI)) : (1 - 0.03 * host.closeP)) : 1)
    opacity: openPose.opacity * _foldAlpha * _searchAlpha * (1 - 0.78 * host.hudP) * (host.closeP > 0 ? (1 - CM.smooth(isTarget ? 0.15 : 0.0, isTarget ? 0.95 : 0.65, host.closeP)) : 1)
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
        opacity: card.frameMorph
        active: card.isActive || card.isSelected
        highlight: card.dropTarget || card.searchSpotlit
        showBrackets: card.isActive || card.isSelected || card.dropTarget || card.searchSpotlit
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
                                    : qsTr("Workspace %1, %2 windows").arg(card.wsId).arg(card.winCount)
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
        opacity: card.frontFacing * (card.host.inkActive && card.host.overviewInkMode === "full" && !card.host.searchActive && !card.host.editMode && !card.host.hudOpen ? 0.22 : 1.0)
        text: "+"
        font.family: Theme.font; font.pixelSize: Theme.sizeXl * 2; font.weight: Font.Light
        color: card.isHovered || card.isSelected ? Theme.signalInk : Theme.textSecondary
    }

    // an existing workspace with no windows says so instead of showing a blank panel
    Text {
        anchors.centerIn: parent
        visible: !card.isNew && card.winCount === 0 && !card.dropTarget
        z: 3   // above the (blank) WorkspaceMini frame
        opacity: card.frontFacing
        text: qsTr("EMPTY · DROP A WINDOW")
        font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.letterSpacing: 1.2
        color: Theme.textSecondary
    }

    // Live WorkspaceMini inside padded frame
    WorkspaceMini {
        id: mini
        visible: !card.isNew || card.dropTarget
        opacity: card.frontFacing
        x: card.pad; y: card.pad
        width: Math.max(40, card.width - card.pad * 2)
        wsId: card.wsId
        clients: card.host.clients
        screenRect: card.host.screenRect
        reserved: card.host.reserved
        wallpaper: card.host.wallpaper
        focusedAddress: card.host.focusedAddress
        liftedAddress: card.host.dragAddr
        showTitles: !card.host.editMode
        interactive: true
        capture: card.host.live && card.host.shown ? (card.host.phase === "canvas" && (card.isActive || card.isHovered || card.isSelected) ? 2 : 1) : 0
        space: card.host
        onGrabbed: (r, src, x, y) => card.host.grabWindow(r, src, x, y, card.wsId)
        onDragged: (x, y) => card.host.dragTo(x, y)
        onDropped: card.host.releaseDrag()
        onCancelled: card.host.cancelDrag()
        onMiddleClicked: addr => card.host.closeWindowRequested(addr)
    }

    // Reflow preview rectangles + dashed drop zone overlay when targeted during drag
    Item {
        visible: card.dropPreview !== null
        x: mini.x; y: mini.y; width: mini.width; height: mini.height
        z: 15

        Repeater {
            model: card.dropPreview ? card.dropPreview.rects : []
            Rectangle {
                required property var modelData
                x: modelData.x; y: modelData.y; width: modelData.w; height: modelData.h
                radius: card.host.faultline ? 0 : 3
                color: Qt.rgba(Theme.elevated.r, Theme.elevated.g, Theme.elevated.b, 0.72)
                border.width: card.host.faultline ? 0 : 1
                border.color: Theme.hairline
            }
        }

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
            Text {
                anchors.centerIn: parent
                text: qsTr("DROP: %1").arg(card.host.dragMode.toUpperCase())
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold; font.letterSpacing: 1
                color: Theme.signalInk
            }
        }
    }

    // Unclipped legible pill-backed label footer under the card
    Rectangle {
        x: 0; y: card.height + 9
        width: Math.min(card.width, footerRow.implicitWidth + 14)
        height: 20; radius: Theme.radiusMd
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.78)
        border.width: 1; border.color: (card.isActive || card.dropTarget || card.isSelected || card.searchSpotlit) ? Theme.signal : Theme.hairline
        opacity: card.frontFacing * card.openPose.opacity * CM.clamp(1 - card.host.closeP * 1.8, 0, 1)
        Row {
            id: footerRow
            anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 7 }
            spacing: 7
            Text {
                id: wsTag
                width: Math.min(implicitWidth, Math.max(36, card.width - 78))
                text: card.isNew ? "+" : (card.wsName !== "" ? (CM.pad2(card.wsId) + " · " + card.wsName) : CM.pad2(card.wsId))
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold
                color: card.isActive || card.dropTarget || card.isSelected || card.searchSpotlit ? Theme.signalInk : Theme.text
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: (card.isNew ? qsTr("NEW SPACE")
                     : card.dropTarget ? qsTr("DROP HERE")
                     : card.winCount + qsTr(" WIN"))
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.letterSpacing: 1.2
                color: card.dropTarget || card.searchSpotlit ? Theme.signalInk : Theme.textSecondary
            }
        }
    }
}
