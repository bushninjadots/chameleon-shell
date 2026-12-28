pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import qs.modules.pet
import "../../../services/news/PageRules.js" as Rules

// PaperCham — Cham, the desk pet, in the picture of the Front page widget: another scene for each kind of story
// (PageRules.scene), and small differences from story to story. It is only ever seen through PressPicture's dots, so
// everything is drawn big and plain. fg prints as ink, bg stays paper.
Item {
    id: root
    property string scene: "paper"
    property int mood: 0
    property bool alive: false             // seen, and motion is on
    property bool saying: false
    property real loud: 0
    property color fg: Theme.text
    property color bg: Theme.base
    property color skin: Theme.prismPrimary
    readonly property bool mirrored: mood % 2 === 1
    property real gazeL: 0
    property real gazeR: 0
    property bool blink: false
    property real beat: 0                  // small moves: goes to 1 and back
    readonly property bool aside: scene === "film" || scene === "talk" || scene === "tools" || scene === "idea"

    Timer {
        interval: 1900 + (root.mood * 137) % 900; repeat: true; running: root.alive && root.scene !== "sleep"
        onTriggered: { root.blink = true; opens.restart(); if (Math.random() < 0.6) root.look() }
    }
    Timer { id: opens; interval: 130; onTriggered: root.blink = false }
    function look() { gazeL = rest + (Math.random() - 0.5) * 1.6; gazeR = Math.random() < 0.35 ? rest + (Math.random() - 0.5) * 3 : gazeL }
    readonly property real rest: ({ paper: 1.57, code: 1.57, game: 1.57, film: 0, idea: -0.9, talk: -0.5, tools: 0.4, music: -1.2 })[scene] ?? 1.57
    onRestChanged: { gazeL = rest; gazeR = rest }
    Component.onCompleted: { gazeL = rest; gazeR = rest }
    Behavior on gazeL { enabled: root.alive; NumberAnimation { duration: Theme.animMs(320); easing.type: Easing.OutCubic } }
    Behavior on gazeR { enabled: root.alive; NumberAnimation { duration: Theme.animMs(420); easing.type: Easing.OutCubic } }
    SequentialAnimation on beat {
        running: root.alive && Theme.animMs(900) > 0; loops: Animation.Infinite
        NumberAnimation { to: 1; duration: Math.max(1, Theme.animMs(1100)); easing.type: Easing.InOutSine }
        NumberAnimation { to: 0; duration: Math.max(1, Theme.animMs(1100)); easing.type: Easing.InOutSine }
    }

    component Line: ShapePath { strokeColor: root.fg; strokeWidth: 5; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin }
    component Part: ShapePath { fillColor: root.fg; strokeColor: "transparent"; fillRule: ShapePath.WindingFill }
    component Prop: Shape { width: 160; height: 96; preferredRendererType: Shape.CurveRenderer }

    Item {                                 // 160 x 96, the ground at 88
        id: stage
        width: 160; height: 96
        anchors.centerIn: parent
        scale: Math.min(root.width / (root.width > root.height * 1.2 ? 150 : 112), root.height / 92)
        transform: Scale { origin.x: 80; xScale: root.mirrored ? -1 : 1 }

        Prop {                             // behind him
            visible: root.scene === "film"
            Part { PathSvg { path: "M 90 24 h 58 q 6 0 6 6 v 40 q 0 6 -6 6 h -58 q -6 0 -6 -6 v -40 q 0 -6 6 -6 Z M 104 76 h 6 l -4 10 h -6 Z M 134 76 h 6 l 4 10 h -6 Z" } }
            Part { fillColor: root.bg; PathSvg { path: "M 90 31 h 57 v 38 h -57 Z" } }
            Part { fillColor: root.skin; PathSvg { path: "M 110 " + (38 - root.beat * 1.5) + " l 22 12 l -22 12 Z" } }
        }
        Prop {
            visible: root.scene === "tools"
            rotation: root.beat * 40
            transformOrigin: Item.TopLeft
            transform: Translate { x: 128 - 0; y: 40 }
            Line { strokeWidth: 9; PathSvg { path: "M 14 0 A 14 14 0 1 1 -14 0 A 14 14 0 1 1 14 0" } }
            Line { strokeWidth: 8; capStyle: ShapePath.FlatCap; PathSvg { path: [0, 45, 90, 135, 180, 225, 270, 315].map(a => "M " + (17 * Math.cos(a * Math.PI / 180)).toFixed(1) + " " + (17 * Math.sin(a * Math.PI / 180)).toFixed(1) + " L " + (24 * Math.cos(a * Math.PI / 180)).toFixed(1) + " " + (24 * Math.sin(a * Math.PI / 180)).toFixed(1)).join(" ") } }
        }
        Prop {
            visible: root.scene === "code"
            Line { PathSvg { path: "M 30 26 q -9 0 -9 9 v 8 q 0 8 -8 8 q 8 0 8 8 v 8 q 0 9 9 9" } }
            Line { PathSvg { path: "M 130 26 q 9 0 9 9 v 8 q 0 8 8 8 q -8 0 -8 8 v 8 q 0 9 -9 9" } }
        }
        Prop {
            visible: root.scene === "music"
            Line { strokeWidth: 6; PathSvg { path: "M 49 56 C 46 4 114 4 111 56" } }
        }

        PetBody {
            id: cham
            x: root.aside ? 8 : 32; y: 7 - (root.scene === "music" || root.scene === "talk" ? root.beat * 3 : 0)
            transformOrigin: Item.TopLeft
            scale: 1.2
            skinColor: root.skin
            eyeL: root.gazeL; eyeR: root.gazeR
            eyeMode: root.scene === "sleep" || root.blink ? "closed" : root.scene === "music" && !root.saying || root.scene === "idea" && root.mood % 3 === 0 ? "happy" : "open"
            mouth: root.saying ? Math.min(1, root.loud * 1.7) : root.scene === "talk" ? 0.5 : root.scene === "idea" ? 0.35 : 0
            stretchY: 1 + (root.scene === "sleep" ? 0.05 * root.beat : 0.025 * root.beat); stretchX: 2 - stretchY
            tailCurl: root.mood % 3 === 1 ? 0.55 : 1
            angle: root.scene === "idea" ? -8 : 0
        }

        Prop {                             // in front of him
            visible: root.scene === "music"
            Part { PathSvg { path: "M 43 44 h 8 q 5 0 5 5 v 14 q 0 5 -5 5 h -8 q -5 0 -5 -5 v -14 q 0 -5 5 -5 Z M 109 44 h 8 q 5 0 5 5 v 14 q 0 5 -5 5 h -8 q -5 0 -5 -5 v -14 q 0 -5 5 -5 Z" } }
            Line { strokeWidth: 4; PathSvg { path: "M 20 " + (44 - root.beat * 6) + " v -20 l 14 -4 v 20" } }
            Part { PathSvg { path: "M 10 " + (45 - root.beat * 6) + " a 5.5 4.5 0 1 0 11 0 a 5.5 4.5 0 1 0 -11 0 M 24 " + (41 - root.beat * 6) + " a 5.5 4.5 0 1 0 11 0 a 5.5 4.5 0 1 0 -11 0" } }
            Line { strokeWidth: 4; strokeColor: root.skin; PathSvg { path: "M 142 " + (26 + root.beat * 6) + " v -18 q 2 7 9 8" } }
            Part { fillColor: root.skin; PathSvg { path: "M 131 " + (27 + root.beat * 6) + " a 6 5 0 1 0 12 0 a 6 5 0 1 0 -12 0" } }
        }
        Prop {
            visible: root.scene === "game"
            Part { PathSvg { path: "M 58 66 h 44 q 12 0 15 13 q 3 14 -7 14 q -6 0 -11 -8 h -38 q -5 8 -11 8 q -10 0 -7 -14 q 3 -13 15 -13 Z" } }
            Part { fillColor: root.bg; PathSvg { path: "M 58 70 h 5 v 4 h 4 v 5 h -4 v 4 h -5 v -4 h -4 v -5 h 4 Z M 93 79 a 3 3 0 1 0 6 0 a 3 3 0 1 0 -6 0 M 99 73 a 3 3 0 1 0 6 0 a 3 3 0 1 0 -6 0" } }
            Part { fillColor: root.skin; PathSvg { path: "M 14 " + (58 - 8 * Math.round(root.beat * 3) / 3) + " h 8 v 8 h 8 v 8 h -24 v -8 h 8 Z M 130 " + (20 + 8 * Math.round(root.beat * 3) / 3) + " h 8 v 24 h -8 Z M 138 " + (36 + 8 * Math.round(root.beat * 3) / 3) + " h 8 v 8 h -8 Z" } }
        }
        Prop {
            visible: root.scene === "code"
            Part { PathSvg { path: "M 54 62 h 52 q 4 0 4 4 v 22 h -60 v -22 q 0 -4 4 -4 Z M 40 88 h 80 v 6 h -80 Z" } }
            Part { fillColor: root.bg; PathSvg { path: "M 76 75 a 4 4 0 1 0 8 0 a 4 4 0 1 0 -8 0" } }
        }
        Prop {
            visible: root.scene === "paper"
            transform: Translate { y: -2 * root.beat }
            Part { PathSvg { path: "M 40 62 L 80 66 L 120 62 V 94 L 80 98 L 40 94 Z" } }
            Line { strokeColor: root.bg; strokeWidth: 3; capStyle: ShapePath.FlatCap; PathSvg { path: "M 80 66 V 98 M 46 70 L 74 73 M 46 78 L 74 81 M 46 86 L 74 89 M 114 86 L 86 89" } }
            Part { fillColor: root.skin; PathSvg { path: "M 87 72 L 114 69.500 V 80 L 87 82.500 Z" } }
        }
        Prop {
            visible: root.scene === "idea"
            Part { fillColor: root.skin; PathSvg { path: "M 113 42 a 17 17 0 1 1 26 0 q -4 5 -4 10 h -18 q 0 -5 -4 -10 Z" } }
            Line { strokeWidth: 4; PathSvg { path: "M 118 58 h 16 M 121 65 h 10" } }
            Line { strokeWidth: 4; strokeColor: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.35 + 0.65 * root.beat); PathSvg { path: "M 126 6 v -1 M 100 20 l -5 -3 M 152 20 l 5 -3 M 98 42 h -5 M 154 42 h 5" } }
        }
        Prop {
            visible: root.scene === "talk"
            Part { PathSvg { path: "M 102 10 h 44 q 9 0 9 9 v 18 q 0 9 -9 9 h -26 l -14 12 v -12 h -4 q -9 0 -9 -9 v -18 q 0 -9 9 -9 Z" } }
            Part { fillColor: root.bg; PathSvg { path: [108, 124, 140].map((x, i) => "M " + (x - 4) + " " + (28 - 3 * Math.max(0, Math.sin(root.beat * 3.14 + i))) + " a 4 4 0 1 0 8 0 a 4 4 0 1 0 -8 0").join(" ") } }
        }
        Prop {
            visible: root.scene === "tools"
            Line { strokeWidth: 8; PathSvg { path: "M 92 88 L 108 66" } }
            Line { strokeWidth: 6; PathSvg { path: "M 104 56 q 0 10 6 11 q 9 1 11 -7" } }
        }
        Prop {
            visible: root.scene === "sleep"
            opacity: 0.55 + 0.45 * root.beat
            Line { PathSvg { path: "M 112 " + (40 - 4 * root.beat) + " h 12 l -12 13 h 12" } }
            Line { strokeWidth: 4; PathSvg { path: "M 131 " + (18 - 6 * root.beat) + " h 9 l -9 10 h 9" } }
        }
    }
}
