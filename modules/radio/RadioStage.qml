import QtQuick
import qs.services
import qs.components
import qs.modules.bento
import "../../services/radio/RadioLogic.js" as Logic

// RadioStage — who is on the air: the frequency, the name, and the host's face in the dark.
Rectangle {
    id: stage
    readonly property var st: RadioService.st
    readonly property var faces: RadioService.hello?.faces ?? null
    readonly property var station: (RadioService.hello?.stations ?? []).find(s => s.id === (st.station || Logic.nearest(RadioService.hello?.stations, st.f)?.id)) ?? null
    readonly property string who: st.on && st.station ? st.station : station?.id ?? "null"
    readonly property color wall: Theme.isLight ? Theme.text : Theme.base
    readonly property color paint: Theme.isLight ? Theme.base : Theme.text
    implicitHeight: 208
    radius: Theme.corner(8)
    color: wall
    border.width: 1
    border.color: Theme.hairline
    clip: true

    RadioFace {
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: 4 }
        visible: Boolean(stage.faces)
        cols: stage.faces?.w ?? 56
        frames: stage.faces?.hosts?.[stage.who] ?? []
        mouth: Logic.mouth(RadioService.level)
        opacity: stage.st.on && !stage.st.starting ? 1 : 0.3
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
    }
    Column {
        anchors { left: parent.left; top: parent.top; margins: 12 }
        width: 132
        spacing: 4
        ChamLabel { text: RadioService.freq; color: stage.paint; font.family: Theme.fontDisplay; font.pixelSize: Theme.sizeXl }
        ChamLabel {
            width: parent.width
            text: stage.who === "null" ? qsTr("Dead air. Someone is here") : Logic.title(stage.station, stage.st.met)
            color: stage.paint
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
        }
    }
    Row {
        anchors { left: parent.left; bottom: parent.bottom; margins: 12 }
        spacing: 6
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: width / 2; color: stage.st.on && !stage.st.starting ? Theme.nominal : "transparent"; border.width: stage.st.on && !stage.st.starting ? 0 : 1; border.color: stage.paint }
        ChamLabel { text: RadioService.status; color: stage.paint; font.pixelSize: Theme.sizeXs }
    }
}
