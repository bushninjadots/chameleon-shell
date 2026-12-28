import QtQuick
import qs.services

// PaperCham — Cham in the picture of the Front page widget: a photo of a real chameleon on a branch, busy with what the story
// is about (PageRules.scene, one picture each in cham/). It never speaks along: while a story is read only the dots move.
// Each scene has a second picture in which the eyes look elsewhere, as a chameleon's do. For the dots the picture holds
// brightness (red), what is printed in the accent (green) and the lines light paper needs (blue); -grey is the plain one.
Item {
    id: root
    property string scene: "paper"
    property int mood: 0
    property bool alive: false             // seen, and motion is on
    property bool dots: true               // it goes through news-press.frag
    readonly property bool two: dots && !["music", "sleep"].includes(scene)       // there the eyes are closed
    readonly property bool mirrored: mood % 2 === 1 && !["paper", "code", "film"].includes(scene)
    property bool away: false

    Timer {
        interval: root.away ? 1400 : 2600 + (root.mood * 137) % 2400
        repeat: true; running: root.alive && root.two
        onTriggered: root.away = !root.away
        onRunningChanged: if (!running) root.away = false
    }
    component Photo: Image {
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        mirror: root.mirrored
        Accessible.ignored: true
    }
    Photo { id: look; visible: !root.away; source: Qt.resolvedUrl("cham/" + root.scene + (root.dots ? "" : "-grey") + ".png") }
    Photo { visible: root.away; source: root.two ? Qt.resolvedUrl("cham/" + root.scene + "2.png") : "" }
}
