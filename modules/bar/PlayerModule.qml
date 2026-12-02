import QtQuick
import qs.services
import qs.components
import qs.modules.island

// PlayerModule — media player island: note glyph + the playing track's title (or NO MEDIA) inside BarWell; click
// opens its popup (now playing, transport, seek, player picker). Module override `vis` adds a small spectrum to the
// pill and the popup. Scroll = previous / next track, right click = play / pause.
Module {
    id: root
    readonly property var ov: (ShellState.layout.moduleOverrides || {})[root.moduleKey] || {}
    readonly property bool showVis: root.ov.vis === true
    // override pillLyrics: the pill shows the line being sung instead of the title (holds LyricsService while playing)
    readonly property bool lyricLine: root.ov.pillLyrics === true && MprisService.playing && !root.vertical
    readonly property string pillText: root.lyricLine && LyricsService.current ? LyricsService.current
                                       : MprisService.hasPlayer ? MprisService.title : "NO MEDIA"
    readonly property bool open: popupHost.open
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    property bool _lyricsHeld: false
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: MprisService.hasPlayer ? (MprisService.playing ? "Playing " : "Paused ") + MprisService.title + ", open media player" : "No media, open media player"
    Accessible.onPressAction: popupHost.toggle()
    Keys.onSpacePressed: popupHost.toggle()
    Keys.onReturnPressed: popupHost.toggle()

    function syncLyrics() {
        if (root.lyricLine === root._lyricsHeld) return
        root._lyricsHeld = root.lyricLine
        LyricsService.users = Math.max(0, LyricsService.users + (root.lyricLine ? 1 : -1))
    }
    onLyricLineChanged: root.syncLyrics()
    Component.onCompleted: root.syncLyrics()
    Component.onDestruction: if (root._lyricsHeld) LyricsService.users = Math.max(0, LyricsService.users - 1)

    IslandPopupHost { id: popupHost; module: root; pageKey: "player"; popup: Qt.resolvedUrl("../island/PlayerPopup.qml") }

    BarWell {
        id: well
        mod: root
        active: root.open
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Row {
            spacing: 6
            LineIcon {
                name: "note"
                width: 11; height: 11
                anchors.verticalCenter: parent.verticalCenter
                color: MprisService.playing ? Theme.nominal : root.open || root.activeFocus ? Theme.signal : Theme.textSecondary
            }
            SpectrumVis {
                visible: root.showVis && MprisService.playing && !root.vertical
                wanted: visible && !Ui.editMode
                width: root.density === "full" ? 56 : 36
                height: 14
                anchors.verticalCenter: parent.verticalCenter
            }
            BarLabel {
                visible: !root.vertical && root.density !== "icon"
                width: Math.min(implicitWidth, root.density === "full" && !root.compactPressure ? 180 : 110)
                elide: Text.ElideRight
                text: root.pillText
                baseColor: MprisService.playing ? Theme.text : Theme.textSecondary
                font.pixelSize: Theme.sizeSm
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !Ui.editMode
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => e.button === Qt.RightButton ? MprisService.togglePlay() : popupHost.toggle()
    }
    // one track per gesture: a touchpad swipe used to skip a track per event (chameleon-j8t)
    WheelStepper {
        enabled: !Ui.editMode && MprisService.hasPlayer
        cooldownMs: 400
        onStepped: dir => dir > 0 ? MprisService.previous() : MprisService.next()
    }
}
