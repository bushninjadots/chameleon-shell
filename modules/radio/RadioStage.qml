pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento
import qs.modules.island
import "../../services/radio/RadioLogic.js" as Logic
import "../../services/theme/Contrast.js" as Contrast

// RadioStage — who is on the air: the frequency large, the host's face in the dark, and under it the name and the words being
// said. The words grow upward over the shoulders, so nothing below them moves.
Rectangle {
    id: stage
    readonly property var st: RadioService.st
    readonly property var hello: RadioService.hello
    readonly property var station: (hello?.stations ?? []).find(s => s.id === (st.station || Logic.nearest(hello?.stations, st.f)?.id)) ?? null
    readonly property string who: st.on && st.station ? st.station : station?.id ?? "null"
    readonly property bool live: st.on && !st.starting
    readonly property bool lost: live && !st.station
    readonly property color wall: Theme.isLight ? Theme.text : Theme.base
    readonly property color paint: Theme.isLight ? Theme.base : Theme.text
    readonly property color soft: Qt.rgba(paint.r, paint.g, paint.b, 0.72)
    readonly property color accent: { const c = Contrast.floorColor(Theme.prismPrimary, [wall], 4.5); return Qt.rgba(c.r, c.g, c.b, 1) }   // the second ink, light enough for a dark wall in light themes too
    readonly property bool plain: InkLevel.plain || GraphicsInfo.api === GraphicsInfo.Software
    readonly property url sheet: Qt.resolvedUrl("hosts/" + Logic.portrait(who) + ".png")
    readonly property real span: Math.min((height - 64) * 1.08, width - 84)          // as large as the words below allow
    implicitHeight: 364
    radius: Theme.corner(8)
    color: wall
    clip: true

    Loader {
        anchors { right: parent.right; top: parent.top }
        active: Boolean(stage.hello)
        opacity: !stage.live ? 0.3 : 1
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(320); easing.type: Easing.OutCubic } }
        sourceComponent: stage.plain ? printed : inked
        Component {
            id: printed
            RadioFace { width: stage.span; height: stage.span / 1.08; sheet: stage.sheet; mouth: Logic.mouth(RadioService.level); opacity: 1 - 0.75 * RadioService.adrift }
        }
        Component {
            id: inked
            RadioHost { width: stage.span; height: stage.span / 1.08; sheet: stage.sheet; level: RadioService.level; loose: stage.st.starting ? 0.8 : RadioService.adrift; ink: stage.paint; glow: stage.accent }
        }
    }
    Rectangle {   // the words stay readable on any face
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: Math.min(parent.height, foot.height + 58)
        radius: stage.radius
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(stage.wall.r, stage.wall.g, stage.wall.b, 0) }
            GradientStop { position: 0.4; color: Qt.rgba(stage.wall.r, stage.wall.g, stage.wall.b, 0.92) }
            GradientStop { position: 1; color: Qt.rgba(stage.wall.r, stage.wall.g, stage.wall.b, 0.96) }
        }
    }

    Column {
        id: head
        anchors { left: parent.left; top: parent.top; margins: 12 }
        spacing: 4
        visible: foot.y > y + height          // a long warning on a short screen takes its place; the dial still says it
        ChamLabel { text: RadioService.freq; color: stage.paint; font.family: Theme.fontDisplay; font.pixelSize: Theme.sizeXl * 2; font.letterSpacing: 0 }
        Row {
            spacing: 6
            Rectangle {
                readonly property bool lit: stage.live && RadioService.adrift === 0
                anchors.verticalCenter: parent.verticalCenter
                width: 7; height: 7; radius: width / 2
                color: lit ? Theme.nominal : "transparent"
                border.width: lit && !Theme.isLight ? 0 : 1
                border.color: stage.paint
            }
            ChamLabel { text: RadioService.status.toUpperCase(); color: stage.paint; font.pixelSize: Theme.sizeSm }
        }
    }

    ColumnLayout {
        id: foot
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12 }
        spacing: 4
        ChamLabel {
            Layout.fillWidth: true
            text: stage.st.alert ? stage.st.alert.title : stage.st.flash ? qsTr("Breaking news") : stage.lost ? qsTr("Between stations") : stage.who === "null" ? qsTr("Dead air. Someone is here") : Logic.title(stage.station, stage.st.met)
            color: stage.paint
            font.pixelSize: Theme.sizeXl
            font.letterSpacing: 0
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }
        ChamLabel {
            Layout.fillWidth: true
            visible: text !== ""
            text: stage.st.alert ? stage.st.alert.more : stage.st.error ? "[!] " + stage.st.error : stage.st.on ? stage.st.line : qsTr("Turn it on. Keep it down.")
            color: stage.paint
            wrapMode: Text.Wrap
            maximumLineCount: Math.max(2, Math.min(5, Math.floor((stage.height - 100) / (Theme.sizeMd * 1.5))))
            elide: Text.ElideRight
            font.pixelSize: Theme.sizeMd
            font.weight: Font.Medium
            lineHeight: 1.15
        }
        ChamLabel { Layout.fillWidth: true; visible: !stage.st.alert && text !== ""; text: stage.st.on ? stage.st.fact : ""; color: stage.soft; font.pixelSize: Theme.sizeSm; font.weight: Font.Medium; elide: Text.ElideRight }
        RowLayout {
            visible: Boolean(stage.st.alert)
            Layout.topMargin: 4
            spacing: 6
            IslandButton { implicitHeight: 28; text: qsTr("GOT IT"); onActivated: RadioService.send({ do: "ok" }) }
            IslandButton { implicitHeight: 28; text: qsTr("SAY IT AGAIN"); onActivated: RadioService.send({ do: "again" }) }
        }
    }
}
