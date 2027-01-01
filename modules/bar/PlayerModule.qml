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
    // override pillStyle "eq" (pen.dev sandbox island): bouncing bars + title + elapsed time; the pill leans toward the pointer
    readonly property bool eqPill: root.ov.pillStyle === "eq"
    readonly property bool showTime: root.eqPill && MprisService.hasPlayer && MprisService.length > 0 && !root.vertical && root.density !== "icon"
    property bool _mprisHeld: false
    function syncMpris() {
        if (root.showTime === root._mprisHeld) return
        root._mprisHeld = root.showTime
        MprisService.users = Math.max(0, MprisService.users + (root.showTime ? 1 : -1))
    }
    onShowTimeChanged: root.syncMpris()
    function fmt(s) { const t = Math.max(0, Math.floor(s)); return Math.floor(t / 60) + ":" + String(t % 60).padStart(2, "0") }
    // override pillLyrics: the pill shows the line being sung instead of the title (holds LyricsService while playing)
    readonly property bool lyricLine: root.ov.pillLyrics === true && MprisService.playing && !root.vertical
    readonly property string pillText: root.lyricLine && LyricsService.current ? LyricsService.current
                                       : MprisService.hasPlayer ? MprisService.title : root.word("No media")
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

    tip: bar && bar.popouts ? "" : MprisService.hasPlayer ? qsTr("%1 · right-click to play or pause, scroll to change song").arg(MprisService.title) : qsTr("Nothing is playing")

    function syncLyrics() {
        if (root.lyricLine === root._lyricsHeld) return
        root._lyricsHeld = root.lyricLine
        LyricsService.users = Math.max(0, LyricsService.users + (root.lyricLine ? 1 : -1))
    }
    onLyricLineChanged: root.syncLyrics()
    Component.onCompleted: { root.syncLyrics(); root.syncMpris() }
    Component.onDestruction: {
        if (root._lyricsHeld) LyricsService.users = Math.max(0, LyricsService.users - 1)
        if (root._mprisHeld) MprisService.users = Math.max(0, MprisService.users - 1)
    }

    IslandPopupHost { id: popupHost; module: root; pageKey: "player"; popup: Qt.resolvedUrl("../island/PlayerPopup.qml") }

    BarWell {
        id: well
        mod: root
        active: root.open
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus
        transform: Translate {
            x: lean.hovered && root.eqPill && !Theme.reducedMotion && !root.vertical ? Math.max(-3, Math.min(3, (lean.point.position.x - well.width / 2) * 0.05)) : 0
            Behavior on x { NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }
        }

        Loader {
            active: root.face !== ""; visible: active
            sourceComponent: HubFace { kind: "player"; face: root.face; root: well.mod }
        }
        Row {
            visible: root.face === ""
            spacing: 6
            EqBars {
                visible: root.eqPill && MprisService.playing
                playing: MprisService.playing
                anchors.verticalCenter: parent.verticalCenter
            }
            LineIcon {
                visible: !(root.eqPill && MprisService.playing)
                name: "note"
                width: 13; height: 13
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
                width: Math.min(implicitWidth, root.density === "full" && !root.compactPressure ? 180 : 145)
                elide: Text.ElideRight
                text: root.pillText
                baseColor: MprisService.playing ? Theme.text : Theme.textSecondary
                anchors.verticalCenter: parent.verticalCenter
            }
            BarLabel {
                visible: root.showTime
                text: root.fmt(MprisService.position)
                baseColor: Theme.textSecondary
                font.pixelSize: Theme.sizeSm
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
    HoverHandler { id: lean; enabled: root.eqPill }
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
