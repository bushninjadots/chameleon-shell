import QtQuick
import qs.services

// InklinePictureArea — the place a panel leaves for its picture, and what a pointer can do there: part the ink, drag the
// volume up and down, play or pause on the cover. The picture itself is drawn over the bar (InklineLayer).
Item {
    id: area
    required property var popouts
    required property string page
    readonly property var over: area.popouts.bar && area.popouts.bar.ink ? area.popouts.bar.ink.item : null
    readonly property bool sound: area.page === "volume"
    readonly property bool song: area.page === "player"
    function setTo(y) {
        // the vessel's floor and rim in InklineArt
        const v = Math.max(0, Math.min(1, (187 - y / area.height * 200) / 174))
        if (v > 0) AudioService.unmute()
        AudioService.setVolume(v)
    }
    Accessible.role: area.sound ? Accessible.Slider : area.song ? Accessible.Button : Accessible.Graphic
    Accessible.name: area.sound ? qsTr("Volume, %1 %").arg(Math.round(AudioService.volume * 100)) : area.song ? qsTr("Play or pause") : qsTr("Picture")
    Accessible.onIncreaseAction: if (area.sound) area.nudge(0.02)
    Accessible.onDecreaseAction: if (area.sound) area.nudge(-0.02)
    Accessible.onPressAction: if (area.song && MprisService.canToggle) MprisService.togglePlay()
    function nudge(d) { if (d > 0) AudioService.unmute(); AudioService.setVolume(Math.max(0, Math.min(1, AudioService.volume + d))) }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: area.sound ? Qt.SizeVerCursor : area.song && MprisService.canToggle ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPositionChanged: e => {
            if (area.over) { const p = area.mapToItem(area.over, e.x, e.y); area.over.stir = Qt.point(p.x, p.y) }
            if (area.sound && mouse.pressed) area.setTo(e.y)
        }
        onExited: if (area.over) area.over.stir = Qt.point(-999, -999)
        onPressed: e => { if (area.sound) { area.popouts.setBusy("inkline", true); area.setTo(e.y) } }
        onReleased: area.popouts.setBusy("inkline", false)
        onCanceled: area.popouts.setBusy("inkline", false)
        onClicked: if (area.song && MprisService.canToggle) MprisService.togglePlay()
        onWheel: w => { if (area.sound) area.nudge(w.angleDelta.y > 0 ? 0.02 : -0.02); else w.accepted = false }
    }
    onVisibleChanged: if (!area.visible && area.over) area.over.stir = Qt.point(-999, -999)
    Component.onDestruction: area.popouts.setBusy("inkline", false)
}
