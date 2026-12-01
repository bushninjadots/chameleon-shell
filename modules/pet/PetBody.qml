pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components

// PetBody — draws Cham, the desk pet (option C "jelly"; Figma 13_Desk_Pet): a round jelly body with turret eyes,
// a casque nub, a spiral tail, toe nubs, side stripes and a tongue. Fed plain numbers by DeskPet; stateless.
// Squash & stretch scales the whole character along the motion axis (area-preserving), so the rim and parts follow.
Item {
    id: body

    property real stretchX: 1
    property real stretchY: 1
    property real angle: 0                 // motion axis, degrees
    property real eyeL: 0                  // gaze, radians
    property real eyeR: 0
    property string eyeMode: "open"        // open | closed | squint
    property real tongue: 0                // 0..1 extension
    property real tongueAngle: 0           // radians
    property real camo: 0                  // 0 awake .. 1 asleep (camouflaged)
    property real alert: 0                 // 0 idle .. 1 curious/held: tints toward the accent
    property real tailCurl: 1              // 1 curled .. 0 open
    property real toeGrip: 1               // 1 resting .. 0 airborne
    property bool held: false
    property real glint: 0
    property point windowOrigin: Qt.point(0, 0)

    readonly property real cx: 40
    readonly property real cy: 46
    function mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }
    readonly property color skin: mix(mix(Theme.prismTertiary, Theme.prismPrimary, alert * 0.35), Theme.surface, camo * 0.85)
    readonly property color ink: Theme.base
    readonly property string outline: "M 17 46 A 23 21 0 1 1 63 46 A 23 21 0 1 1 17 46 Z"
    readonly property string tailPath: {
        let x = 18, y = 52, h = Math.PI
        let p = "M " + x + " " + y
        for (let i = 1; i <= 14; i++) {
            const t = i / 14
            h -= -tailCurl * 0.62 * Math.pow(t, 1.2) - 0.02
            const step = 2.4 * (1 - t * 0.55)
            x += Math.cos(h) * step; y += Math.sin(h) * step
            p += " L " + x.toFixed(2) + " " + y.toFixed(2)
        }
        return p
    }

    width: 80; height: 80
    opacity: 1 - camo * 0.55
    Accessible.ignored: true

    Item {
        id: figure
        anchors.fill: parent
        transform: [
            Rotation { origin.x: body.cx; origin.y: body.cy; angle: -body.angle },
            Scale { origin.x: body.cx; origin.y: body.cy; xScale: body.stretchX; yScale: body.stretchY },
            Rotation { origin.x: body.cx; origin.y: body.cy; angle: body.angle }
        ]

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            // spiral tail behind the body
            ShapePath {
                fillColor: "transparent"; strokeColor: body.skin; strokeWidth: 3.2
                capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                PathSvg { path: body.tailPath }
            }
            // toe nubs (grip the ground at rest)
            ShapePath {
                fillColor: Qt.rgba(body.skin.r, body.skin.g, body.skin.b, body.toeGrip); strokeColor: "transparent"
                PathSvg { path: "M 24 66 a 3.5 2.5 0 1 0 7 0 a 3.5 2.5 0 1 0 -7 0 M 33 67 a 3.5 2.5 0 1 0 7 0 a 3.5 2.5 0 1 0 -7 0 M 42 67 a 3.5 2.5 0 1 0 7 0 a 3.5 2.5 0 1 0 -7 0 M 51 66 a 3.5 2.5 0 1 0 7 0 a 3.5 2.5 0 1 0 -7 0" }
            }
            // body and casque nub
            ShapePath {
                fillColor: body.skin; strokeColor: "transparent"
                PathSvg { path: body.outline + " M 33 28 Q 40 14 47 28 Z" }
            }
            // faint side stripes
            ShapePath {
                fillColor: "transparent"; strokeColor: Qt.rgba(body.ink.r, body.ink.g, body.ink.b, 0.3); strokeWidth: 1.5
                capStyle: ShapePath.RoundCap
                PathSvg { path: "M 25 42 Q 23 49 26 56 M 30 44 Q 29 50 31 57 M 55 42 Q 57 49 54 56 M 50 44 Q 51 50 49 57" }
            }
            // tongue: out toward the pointer and back, once per approach
            ShapePath {
                fillColor: "transparent"; strokeColor: body.tongue > 0.01 ? Theme.prismPrimary : "transparent"; strokeWidth: 2.2
                capStyle: ShapePath.RoundCap
                startX: body.cx; startY: 54
                PathLine { x: body.cx + Math.cos(body.tongueAngle) * 34 * body.tongue; y: 54 + Math.sin(body.tongueAngle) * 34 * body.tongue }
            }
        }

        // turret eyes: cone bulges with independently swivelling pupils
        Repeater {
            model: [ { x: 29, a: 0 }, { x: 51, a: 1 } ]
            Item {
                id: turret
                required property var modelData
                readonly property real gaze: modelData.a === 0 ? body.eyeL : body.eyeR
                x: modelData.x - 8; y: 25; width: 16; height: 16
                Rectangle { anchors.fill: parent; radius: 8; color: body.skin; border.width: 1; border.color: Qt.rgba(body.ink.r, body.ink.g, body.ink.b, 0.35) }
                Rectangle {
                    visible: body.eyeMode !== "closed"
                    anchors.centerIn: parent
                    width: 9; height: body.eyeMode === "squint" ? 4 : 9; radius: height / 2
                    color: body.ink
                    Rectangle {
                        width: 3.4; height: Math.min(3.4, parent.height - 1); radius: width / 2
                        color: Theme.text
                        x: (parent.width - width) / 2 + Math.cos(turret.gaze) * 2.2
                        y: (parent.height - height) / 2 + Math.sin(turret.gaze) * (body.eyeMode === "squint" ? 0.5 : 2.2)
                    }
                }
                Rectangle { visible: body.eyeMode === "closed"; anchors.centerIn: parent; width: 8; height: 1.5; radius: 1; color: body.ink }
            }
        }

        // held: prismatic rim along the body outline + one glint
        PrismRim {
            anchors.fill: parent
            visible: body.held
            path: body.outline
            rimWidth: 1.5
            windowOrigin: body.windowOrigin
            intensity: 0.75 + 0.25 * body.glint
        }
    }
}
