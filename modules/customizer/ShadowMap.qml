pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "../../services/shadow/ShadowLook.js" as SL

// ShadowMap — a small desktop on your wallpaper, each part with the shadow it has now. Click a part to choose it; the wallpaper
// around them is all of them (ShadowCard.qml).
Rectangle {
    id: map
    property string part: ""             // one of ShadowLook.PARTS, or "" for all
    signal chose(string part)
    readonly property real k: 0.5        // the shadows are drawn this much smaller
    readonly property bool bright: Shadows.wallLuma > SL.BRIGHT
    readonly property var spots: [
        { id: "windows", t: qsTr("Windows"), x: 0.04, y: 0.19, w: 0.32, h: 0.38 },
        { id: "widgets", t: qsTr("Widgets"), x: 0.04, y: 0.68, w: 0.17, h: 0.21 },
        { id: "words", t: qsTr("Words"), x: 0.24, y: 0.68, w: 0.13, h: 0.21 },
        { id: "launcher", t: qsTr("Launcher"), x: 0.41, y: 0.5, w: 0.2, h: 0.29 },
        { id: "panels", t: qsTr("Panels"), x: 0.66, y: 0.64, w: 0.3, h: 0.25 },
        { id: "popups", t: qsTr("Pop-ups"), x: 0.41, y: 0.125, w: 0.14, h: 0.26 },
        { id: "control", t: qsTr("Control center"), x: 0.59, y: 0.125, w: 0.16, h: 0.33 },
        { id: "notes", t: qsTr("Notifications"), x: 0.8, y: 0.19, w: 0.16, h: 0.15 },
        { id: "dock", t: qsTr("Dock"), x: 0.42, y: 0.88, w: 0.18, h: 0.09 },
        { id: "bar", t: qsTr("Bar"), x: 0.02, y: 0.03, w: 0.96, h: 0.095 } ]
    function specOf(id) {
        const s = id === "windows" ? (Shadows.windowsOn ? Shadows.windows : null)
            : id === "widgets" ? Shadows.forWidget(Shadows.wanted({}, false), Shadows.wallLuma, Shadows.wallTint) : Shadows.panels[id] ?? null
        return s ? Object.assign({}, s, { range: s.range * k, x: s.x * k, y: s.y * k }) : null
    }
    implicitHeight: 250
    radius: Theme.corner(8)
    color: Theme.base
    clip: true
    activeFocusOnTab: true
    border.width: 0
    Accessible.role: Accessible.RadioButton
    Accessible.name: qsTr("Everything")
    Accessible.checked: part === ""
    Accessible.onPressAction: map.chose("")
    Keys.onReturnPressed: map.chose("")
    Keys.onSpacePressed: map.chose("")

    WallpaperTex { anchors.fill: parent; visible: true }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: map.chose("") }

    Repeater {
        model: map.spots
        Item {
            id: spot
            required property var modelData
            readonly property string part: modelData.id
            readonly property bool picked: map.part === part
            readonly property bool words: part === "words"
            readonly property bool own: Object.keys(Shadows.own(part)).length > 0
            x: Math.round(modelData.x * map.width); y: Math.round(modelData.y * map.height)
            width: Math.round(modelData.w * map.width); height: Math.round(modelData.h * map.height)
            activeFocusOnTab: true
            Accessible.role: Accessible.RadioButton
            Accessible.name: modelData.t
            Accessible.checked: picked
            Accessible.onPressAction: map.chose(part)
            Keys.onReturnPressed: map.chose(part)
            Keys.onSpacePressed: map.chose(part)

            Loader {
                readonly property var spec: !spot.words ? map.specOf(spot.part) : null
                active: spec !== null
                sourceComponent: SoftShadow {
                    readonly property var specData: parent?.spec ?? null
                    spec: specData
                    of: Qt.rect(0, 0, spot.width, spot.height)
                    radius: box.radius
                }
            }
            Loader {
                // dark letters on a bright wallpaper have a pale ground, and the other way round
                readonly property var how: spot.words ? SL.letters(Shadows.wanted({}, true), map.bright ? { r: 1, g: 1, b: 1 } : { r: 0, g: 0, b: 0 }, Shadows.wallTint, true) : null
                active: how !== null
                sourceComponent: TextShade {
                    readonly property var how: parent?.how ?? null
                    target: caption
                    shade: how ? Qt.rgba(how.shade.r, how.shade.g, how.shade.b, 1) : Theme.base
                    strength: how ? how.strength : 0; reach: how ? how.reach : 1; lift: how ? how.lift : 1
                    cast: Qt.point(how ? how.x : 0, how ? how.y : 0)
                }
            }
            Rectangle {
                id: box
                anchors.fill: parent
                radius: Theme.corner(spot.part === "bar" || spot.part === "dock" ? 5 : 6)
                color: spot.words ? "transparent" : Theme.elevated
                // the one chosen, or the one the keyboard is on
                border.width: spot.picked || spot.activeFocus ? 2 : 0
                border.color: Theme.signal
            }
            Text {
                id: caption
                anchors.centerIn: parent
                width: Math.min(implicitWidth, spot.width - 4)
                text: spot.modelData.t
                elide: Text.ElideRight
                color: !spot.words ? (hov.containsMouse || spot.picked ? Theme.text : Theme.textSecondary) : map.bright ? Theme.base : Theme.text
                font { family: Theme.fontMono; pixelSize: spot.words ? Theme.sizeMd : Theme.sizeRead; weight: spot.words ? Font.Bold : Font.Medium }
            }
            // it has something of its own
            Rectangle { visible: spot.own; anchors { right: parent.right; top: parent.top; margins: 6 } width: 6; height: 6; radius: width / 2; color: Theme.text }
            MouseArea { id: hov; anchors { fill: parent; margins: -1 } hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: map.chose(spot.part) }
        }
    }
    Rectangle { anchors.fill: parent; radius: map.radius; color: "transparent"; border.width: map.part === "" || map.activeFocus ? 2 : 0; border.color: Theme.signal }
}
