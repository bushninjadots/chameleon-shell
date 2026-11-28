pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components
import "../media"

Module {
    id: media
    readonly property var override: (ShellState.layout.moduleOverrides || {})[moduleKey] || {}
    readonly property string mode: ["rotor", "wave", "ring", "deck"].includes(override.mediaLayout) ? override.mediaLayout : "rotor"
    readonly property bool open: Ui.mediaIslandOpen && Ui.mediaAnchor === media
    readonly property bool compact: density === "icon"
    readonly property real labelWidth: density === "full" ? 152 : 108
    readonly property string playerName: MprisService.activePlayer?.identity || ""
    property bool holdsPosition: false
    property bool showDeck: false
    onOpenChanged: {
        if (open) { deckExit.stop(); showDeck = true }
        else if (showDeck) deckExit.restart()
    }
    Timer { id: deckExit; interval: Math.max(1, Theme.animMs(170)); onTriggered: media.showDeck = false }

    implicitWidth: mode === "ring" ? 24 : mode === "wave" ? 108 : layoutRow.implicitWidth
    implicitHeight: 24
    activeFocusOnTab: bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: MprisService.title + (open ? ", close media player" : ", open media player")
    Accessible.onPressAction: toggle()
    Keys.onReturnPressed: toggle()
    Keys.onSpacePressed: toggle()
    onVisibleChanged: {
        if (visible && !holdsPosition) { MprisService.users++; holdsPosition = true }
        else if (!visible && holdsPosition) { MprisService.users--; holdsPosition = false }
        if (!visible) close()
    }
    Component.onCompleted: if (visible && !holdsPosition) { MprisService.users++; holdsPosition = true }
    Component.onDestruction: {
        if (holdsPosition) MprisService.users--
        if (Ui.mediaAnchor === media) { Ui.mediaIslandOpen = false; Ui.mediaAnchor = null }
    }

    function toggle() {
        if (!bar || Ui.editMode) return
        if (open) close()
        else { Ui.mediaAnchor = media; Ui.mediaIslandOpen = true }
    }
    function close() {
        if (Ui.mediaAnchor !== media) return
        Ui.mediaIslandOpen = false
        Ui.mediaAnchor = null
    }
    function dockRect(deckWidth) {
        if (!bar?.contentItem) return Qt.rect(0, 0, deckWidth, 0)
        const hostRoot = bar.contentItem
        const p = mapToItem(hostRoot, width / 2, bar.isBottom ? 0 : height)
        let edge = p.y
        for (let item = parent; item && item !== hostRoot; item = item.parent) {
            if (item.bodyHeight === undefined) continue
            if (bar.frameMode === "tabs" && item.frameY >= 0) {
                const top = item.mapToItem(hostRoot, 0, 0).y
                const extension = Math.max(item.height, item.tabRest || 0)
                edge = bar.isBottom ? top - (extension - item.height) : top + extension
            } else {
                edge = item.mapToItem(hostRoot, 0, bar.isBottom ? 0 : item.height).y
            }
            break
        }
        const margin = ShellState.bezelWidth + 6
        return Qt.rect(Math.max(margin, Math.min(bar.width - margin - deckWidth, p.x - deckWidth / 2)), edge, deckWidth, 0)
    }

    MouseArea {
        anchors.fill: parent
        enabled: !Ui.editMode
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: event => event.button === Qt.MiddleButton ? MprisService.togglePlay() : media.toggle()
        onWheel: event => {
            const step = Math.sign(event.angleDelta.y)
            if (!step) return
            if (event.modifiers & Qt.ShiftModifier) MprisService.changeVolume(step * 0.05)
            else if (MprisService.canSeek) MprisService.seek(step * 5)
            else event.accepted = false
        }
    }

    Row {
        id: layoutRow
        visible: media.mode === "rotor" || media.mode === "deck"
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
        MediaRotor {
            visible: media.mode === "rotor"
            anchors.verticalCenter: parent.verticalCenter
            width: implicitWidth; height: implicitHeight
            playing: MprisService.playing
        }
        MediaArtwork {
            visible: media.mode === "deck"
            anchors.verticalCenter: parent.verticalCenter
            width: implicitWidth; height: implicitHeight
            source: MprisService.artUrl
            playerName: media.playerName
        }
        Column {
            visible: !media.compact
            anchors.verticalCenter: parent.verticalCenter
            width: media.labelWidth
            BarLabel {
                width: parent.width
                elide: Text.ElideRight
                text: media.mode === "deck" || !MprisService.artist ? MprisService.title : MprisService.artist + " · " + MprisService.title
                font.pixelSize: Theme.sizeSm
                strong: true
            }
            BarLabel {
                width: parent.width
                elide: Text.ElideRight
                text: media.mode === "deck" ? MprisService.artist : MprisService.hasPlayer ? MprisService.clock(MprisService.position) : ""
                baseColor: Theme.textSecondary; font.pixelSize: Theme.sizeXs
            }
            SegmentedMeter {
                visible: media.mode === "deck" && MprisService.length > 0
                width: parent.width; height: 3; padding: 0
                segments: 18; value: MprisService.progress
            }
        }
    }

    Shape {
        visible: media.mode === "ring"
        anchors.centerIn: parent
        width: 22; height: 22
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"; strokeColor: Theme.hairline; strokeWidth: 1
            PathAngleArc { centerX: 11; centerY: 11; radiusX: 9; radiusY: 9; startAngle: -90; sweepAngle: 360 }
        }
        ShapePath {
            fillColor: "transparent"; strokeColor: MprisService.playing ? Theme.nominal : Theme.textSecondary; strokeWidth: 2
            PathAngleArc { centerX: 11; centerY: 11; radiusX: 9; radiusY: 9; startAngle: -90; sweepAngle: 360 * MprisService.progress }
        }
        Rectangle {
            anchors.centerIn: parent
            width: 5; height: 5; radius: 2.5
            color: MprisService.playing ? Theme.nominal : Theme.muted
        }
    }

    Row {
        visible: media.mode === "wave"
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3
        SpectrumVis {
            width: 43; height: 16; wanted: visible && MprisService.playing && !Ui.editMode && !Theme.reducedMotion
            anchors.verticalCenter: parent.verticalCenter
        }
        MediaButton { width: 18; height: 19; label: "‹"; hint: "Previous track"; enabled: !Ui.editMode && Boolean(MprisService.activePlayer?.canGoPrevious); onActivated: MprisService.previous() }
        MediaButton { width: 18; height: 19; label: MprisService.playing ? "Ⅱ" : "▶"; hint: MprisService.playing ? "Pause" : "Play"; enabled: !Ui.editMode && Boolean(MprisService.activePlayer?.canTogglePlaying); onActivated: MprisService.togglePlay() }
        MediaButton { width: 18; height: 19; label: "›"; hint: "Next track"; enabled: !Ui.editMode && Boolean(MprisService.activePlayer?.canGoNext); onActivated: MprisService.next() }
    }

    Loader {
        id: deck
        active: media.showDeck
        sourceComponent: Component { MediaIsland { owner: media } }
        onStatusChanged: if (status === Loader.Error) { media.close(); media.showDeck = false }
    }
}
