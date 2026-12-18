pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components

// PetBody — draws Cham, the desk pet (look B "scaled"; Figma 13_Desk_Pet → CHAM v2, node 127:46): a round jelly body
// with turret eyes, a casque, three crest bumps, a lighter belly, sparse scale dots, a glass highlight, a spiral tail,
// toe nubs, side stripes and a tongue. headOnly draws only what shows over a window edge (PetPeek). Stateless.
// Squash & stretch scales the whole character along the motion axis (area-preserving), so the rim and parts follow.
Item {
    id: body

    property real stretchX: 1
    property real stretchY: 1
    property real angle: 0                 // motion axis, degrees
    property real eyeL: 0                  // gaze, radians
    property real eyeR: 0
    property string eyeMode: "open"        // open | closed | squint | happy
    property real mouth: 0
    property real tongue: 0                // 0..1 extension
    property real tongueAngle: 0           // radians
    readonly property int tongueSide: Math.cos(tongueAngle) >= 0 ? 1 : -1
    readonly property real tongueDir: {
        const elev = Math.max(-0.45, Math.min(0.7, Math.atan2(Math.sin(tongueAngle), Math.abs(Math.cos(tongueAngle)))))
        return tongueSide > 0 ? elev : Math.PI - elev
    }
    property real camo: 0                  // 0 awake .. 1 asleep (camouflaged)
    property real cheshire: 0              // 0 normal .. 1 Wonderland vanish (floating googly eyes + grin)
    property real alert: 0                 // 0 idle .. 1 curious/held: tints toward the accent
    property real tailCurl: 1              // 1 curled .. 0 open
    property real toeGrip: 1               // 1 resting .. 0 airborne
    property bool held: false
    property real glint: 0
    property point windowOrigin: Qt.point(0, 0)
    property bool headOnly: false          // casque, crest, eyes and the top of the body (PetPeek)
    property color skinColor: Theme.prismTertiary   // DeskPet feeds the readable wallpaper sample
    property real camoMix: 0.85            // mood: day 0.85, night 0.92
    property real camoOpacity: 0.45        // mood: day 0.45, night 0.35
    property color moodTint: Theme.prismPrimary   // PetVitals.tint: his skin leans toward this with his mood
    property real moodAmount: 0
    property string pattern: ""            // bad camouflage (PetCamoFail): "stripes" | "plaid" | "rainbow" | "zebra"
    property real patternMix: 0            // 0..1 how strongly the pattern covers his skin

    Behavior on mouth { NumberAnimation { duration: Theme.animMs(110); easing.type: Easing.OutCubic } }

    readonly property real cx: 40
    readonly property real cy: 46
    function mix(a, b, t) { return t <= 0 ? a : Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }
    readonly property color _sleepSkin: Qt.tint(Theme.surface, Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.18))   // asleep: pale, like a real one
    // re-evaluated every frame of the 900 ms skin glide (DeskPet) on each of the five bodies: a hidden one (perch, peek)
    // skips the maths and catches up when it shows
    readonly property color skin: !body.visible ? skinColor
        : mix(mix(mix(skinColor, Theme.prismPrimary, alert * 0.35), moodTint, moodAmount), _sleepSkin, camo * camoMix)
    readonly property color belly: mix(skin, Theme.text, 0.38)
    readonly property color scaleTint: mix(skin, Theme.base, 0.28)
    readonly property var dots: [[31, 33], [38, 31], [45, 33], [27, 39], [35, 37], [42, 37], [50, 38], [31, 43], [46, 43], [54, 44]]
    readonly property color ink: Theme.base
    readonly property string outline: "M 17 46 A 23 21 0 1 1 63 46 A 23 21 0 1 1 17 46 Z"
    readonly property string crestPath: "M 33 28 Q 40 14 47 28 Z M 16 39 a 3 3 0 1 0 6 0 a 3 3 0 1 0 -6 0 M 19 33 a 2.8 2.8 0 1 0 5.6 0 a 2.8 2.8 0 1 0 -5.6 0 M 24 28.5 a 2.5 2.5 0 1 0 5 0 a 2.5 2.5 0 1 0 -5 0"
    readonly property string skinPath: outline + " " + crestPath
    // the pattern layer's alpha in one property: 0 (unchanged, so no notifications) while there is no pattern, so the 16
    // gradient stops below stop re-evaluating on every sleep/wake fade of camo (5 bodies: ~100 calls/s while idle)
    readonly property real patternAlpha: body.patternMix * (1 - body.camo)
    function pc(c, a) { const k = Qt.color(c); return Qt.rgba(k.r, k.g, k.b, (a === undefined ? 1 : a) * body.patternAlpha) }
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
    opacity: (1 - camo * (1 - camoOpacity)) * (1 - cheshire) + cheshire
    Accessible.ignored: true

    Item {
        id: figure
        width: parent.width; height: body.headOnly ? 44 : parent.height
        clip: body.headOnly
        transform: [
            Rotation { origin.x: body.cx; origin.y: body.cy; angle: -body.angle },
            Scale { origin.x: body.cx; origin.y: body.cy; xScale: body.stretchX; yScale: body.stretchY },
            Rotation { origin.x: body.cx; origin.y: body.cy; angle: body.angle }
        ]

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: 1 - body.cheshire
            // spiral tail behind the body
            ShapePath {
                fillColor: "transparent"; strokeColor: body.headOnly ? "transparent" : body.skin; strokeWidth: 3.2
                capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                PathSvg { path: body.tailPath }
            }
            // toe nubs (grip the ground at rest)
            ShapePath {
                fillColor: body.headOnly ? "transparent" : Qt.rgba(body.skin.r, body.skin.g, body.skin.b, body.toeGrip); strokeColor: "transparent"
                PathSvg { path: "M 24 66 a 3.5 2.5 0 1 0 7 0 a 3.5 2.5 0 1 0 -7 0 M 33 67 a 3.5 2.5 0 1 0 7 0 a 3.5 2.5 0 1 0 -7 0 M 42 67 a 3.5 2.5 0 1 0 7 0 a 3.5 2.5 0 1 0 -7 0 M 51 66 a 3.5 2.5 0 1 0 7 0 a 3.5 2.5 0 1 0 -7 0" }
            }
            // body, casque and three crest bumps. Winding fill: they overlap, and the default odd-even rule cut the
            // overlaps out (a dark strip across the casque above his eyes)
            ShapePath {
                fillRule: ShapePath.WindingFill
                fillColor: body.skin; strokeColor: "transparent"
                PathSvg { path: body.outline }
            }
            ShapePath {   // casque and crest bumps as their own layer: no overlap with the body can cancel out
                fillRule: ShapePath.WindingFill
                fillColor: body.skin; strokeColor: "transparent"
                PathSvg { path: body.crestPath }
            }
            // bad camouflage: wrong patterns over his skin (all theme colours; alpha = patternMix)
            ShapePath {
                fillRule: ShapePath.WindingFill; strokeColor: "transparent"
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: 9; y2: 4; spread: ShapeGradient.RepeatSpread
                    GradientStop { position: 0; color: body.pc(Theme.prismPrimary) }
                    GradientStop { position: 0.5; color: body.pc(Theme.prismPrimary) }
                    GradientStop { position: 0.5; color: body.pc(Theme.base) }
                    GradientStop { position: 1; color: body.pc(Theme.base) }
                }
                PathSvg { path: body.pattern === "stripes" || body.pattern === "plaid" ? body.skinPath : "" }
            }
            ShapePath {
                fillRule: ShapePath.WindingFill; strokeColor: "transparent"
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: 0; y2: 8; spread: ShapeGradient.RepeatSpread
                    GradientStop { position: 0; color: body.pc(Theme.base, 0.55) }
                    GradientStop { position: 0.4; color: body.pc(Theme.base, 0.55) }
                    GradientStop { position: 0.4; color: "transparent" }
                    GradientStop { position: 1; color: "transparent" }
                }
                PathSvg { path: body.pattern === "plaid" ? body.skinPath : "" }
            }
            ShapePath {
                fillRule: ShapePath.WindingFill; strokeColor: "transparent"
                fillGradient: LinearGradient {
                    x1: 17; y1: 30; x2: 63; y2: 62
                    GradientStop { position: 0; color: body.pc(Theme.hueColors[0]) }
                    GradientStop { position: 0.2; color: body.pc(Theme.hueColors[1]) }
                    GradientStop { position: 0.4; color: body.pc(Theme.hueColors[2]) }
                    GradientStop { position: 0.6; color: body.pc(Theme.hueColors[3]) }
                    GradientStop { position: 0.8; color: body.pc(Theme.hueColors[4]) }
                    GradientStop { position: 1; color: body.pc(Theme.hueColors[5]) }
                }
                PathSvg { path: body.pattern === "rainbow" ? body.skinPath : "" }
            }
            ShapePath {
                fillRule: ShapePath.WindingFill; strokeColor: "transparent"
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: 5; y2: -1.5; spread: ShapeGradient.RepeatSpread
                    GradientStop { position: 0; color: body.pc(Theme.text) }
                    GradientStop { position: 0.5; color: body.pc(Theme.text) }
                    GradientStop { position: 0.5; color: body.pc(Theme.base) }
                    GradientStop { position: 1; color: body.pc(Theme.base) }
                }
                PathSvg { path: body.pattern === "zebra" ? body.skinPath : "" }
            }
            // lighter belly
            ShapePath {
                fillColor: body.belly; strokeColor: "transparent"
                PathSvg { path: "M 22 52 Q 22 42 40 42 Q 58 42 58 52 Q 58 65 40 65 Q 22 65 22 52 Z" }
            }
            // sparse scale dots on the back
            ShapePath {
                fillColor: body.scaleTint; strokeColor: "transparent"
                PathSvg { path: body.dots.map(d => "M " + (d[0] - 1.3) + " " + d[1] + " a 1.3 1.3 0 1 0 2.6 0 a 1.3 1.3 0 1 0 -2.6 0").join(" ") }
            }
            // one glass highlight on the top edge (matches the prism glass)
            ShapePath {
                fillColor: "transparent"; strokeColor: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.45); strokeWidth: 1.5
                capStyle: ShapePath.RoundCap
                PathSvg { path: "M 51 30 A 21 19 0 0 1 60 39" }
            }
            // faint side stripes
            ShapePath {
                fillColor: "transparent"; strokeColor: Qt.rgba(body.ink.r, body.ink.g, body.ink.b, 0.3); strokeWidth: 1.5
                capStyle: ShapePath.RoundCap
                PathSvg { path: "M 25 42 Q 23 49 26 56 M 30 44 Q 29 50 31 57 M 55 42 Q 57 49 54 56 M 50 44 Q 51 50 49 57" }
            }
            ShapePath {
                fillColor: body.mouth > 0 && !body.headOnly ? body.ink : "transparent"
                strokeColor: "transparent"
                PathSvg { path: "M 28 51 Q 40 " + (51 - 5 * body.mouth) + " 52 51 Q 40 " + (52 + 17 * body.mouth) + " 28 51 Z" }
            }
        }

        // floating face overlay (always stays visible while body fades into Cheshire mode)
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            // tongue: out toward the pointer and back, once per approach (works from Cheshire grin too!)
            ShapePath {
                fillColor: "transparent"; strokeColor: body.tongue > 0.01 ? Theme.prismPrimary : "transparent"; strokeWidth: 2.2
                capStyle: ShapePath.RoundCap
                // out of the mouth corner on the pointer's side, never steeper than ~26° up: a pointer above him no
                // longer sends the tongue up through his eyes and casque
                startX: body.cx + body.tongueSide * 10; startY: 53
                PathLine { x: body.cx + body.tongueSide * 10 + Math.cos(body.tongueDir) * 30 * body.tongue; y: 53 + Math.sin(body.tongueDir) * 30 * body.tongue }
            }
            // Wonderland chameleon grin crescent
            ShapePath {
                fillColor: !body.headOnly && body.cheshire > 0.01 ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, body.cheshire * 0.96) : "transparent"
                strokeColor: !body.headOnly && body.cheshire > 0.01 ? Qt.rgba(body.ink.r, body.ink.g, body.ink.b, body.cheshire * 0.92) : "transparent"
                strokeWidth: 1.5; joinStyle: ShapePath.RoundJoin
                PathSvg { path: "M 20 47 Q 40 61 60 47 Q 40 54.5 20 47 Z" }
            }
            // tooth ticks inside the Cheshire grin
            ShapePath {
                fillColor: "transparent"
                strokeColor: !body.headOnly && body.cheshire > 0.01 ? Qt.rgba(body.ink.r, body.ink.g, body.ink.b, body.cheshire * 0.85) : "transparent"
                strokeWidth: 1.1; capStyle: ShapePath.RoundCap
                PathSvg { path: "M 28 50.6 L 28 53.4 M 34 52.3 L 34 55.6 M 40 52.9 L 40 56.4 M 46 52.3 L 46 55.6 M 52 50.6 L 52 53.4" }
            }
            // cheeky upturned cheek-corner curls
            ShapePath {
                fillColor: "transparent"
                strokeColor: !body.headOnly && body.cheshire > 0.01 ? Qt.rgba(body.ink.r, body.ink.g, body.ink.b, body.cheshire * 0.9) : "transparent"
                strokeWidth: 1.3; capStyle: ShapePath.RoundCap
                PathSvg { path: "M 18.5 45.5 Q 20 48 21.5 47.5 M 61.5 45.5 Q 60 48 58.5 47.5" }
            }
        }

        // turret eyes: cone bulges with independently swivelling pupils -> floating googly eyes in Cheshire mode
        Repeater {
            model: [ { x: 29, a: 0 }, { x: 51, a: 1 } ]
            Item {
                id: turret
                required property var modelData
                readonly property real gaze: modelData.a === 0 ? body.eyeL : body.eyeR
                x: modelData.x - 8; y: 25; width: 16; height: 16
                Rectangle { anchors.fill: parent; radius: 8; opacity: 1 - body.cheshire; color: body.skin; border.width: 1; border.color: Qt.rgba(body.ink.r, body.ink.g, body.ink.b, 0.35) }
                Rectangle {
                    visible: body.eyeMode !== "closed" && body.eyeMode !== "happy"
                    opacity: 1 - body.cheshire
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
                Rectangle {
                    visible: body.cheshire > 0.01 && body.eyeMode !== "closed" && body.eyeMode !== "happy"
                    opacity: body.cheshire
                    anchors.centerIn: parent
                    width: 13; height: 13; radius: 6.5
                    color: Theme.text
                    border.width: 1.4; border.color: body.ink
                    Rectangle {
                        width: 5.8; height: 5.8; radius: 2.9
                        color: body.ink
                        x: (parent.width - width) / 2 + Math.cos(turret.gaze) * 2.9
                        y: (parent.height - height) / 2 + Math.sin(turret.gaze) * 2.9
                        Rectangle { width: 2; height: 2; radius: 1; color: Theme.text; x: 1.2; y: 0.9 }
                    }
                }
                Rectangle { visible: body.eyeMode === "closed"; anchors.centerIn: parent; width: 8; height: 1.5; radius: 1; color: body.ink }
                Shape {                                  // happy: an upturned arc
                    visible: body.eyeMode === "happy"
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: "transparent"; strokeColor: body.ink; strokeWidth: 1.6; capStyle: ShapePath.RoundCap
                        PathSvg { path: "M 4 9.5 Q 8 4.5 12 9.5" }
                    }
                }
            }
        }

        // held: prismatic rim along the body outline + one glint
        PrismRim {
            width: body.width; height: body.height
            visible: body.held
            path: body.outline
            rimWidth: 1.5
            windowOrigin: body.windowOrigin
            intensity: 0.75 + 0.25 * body.glint
        }
    }
}
