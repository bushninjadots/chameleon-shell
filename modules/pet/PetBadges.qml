pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// PetBadges — what floats over Cham's head: "z z" (Do Not Disturb), a sweat drop (busy CPU) and a bubble with the
// number of herdr agents waiting for you. Decorative except the bubble's text; never takes input.
Item {
    id: badges
    property bool zz: false
    property bool sweat: false
    property int waiting: 0
    property bool moving: true             // false = reduced motion: badges hold still
    width: 1; height: 1

    ChamLabel {
        id: zzText
        visible: badges.zz
        x: 16; y: -46
        text: "z z"
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeXs
        Accessible.ignored: true
        SequentialAnimation on opacity {
            running: zzText.visible && badges.moving
            loops: Animation.Infinite
            OpacityAnimator { from: 0.35; to: 1; duration: Theme.animMs(1400); easing.type: Easing.InOutSine }
            OpacityAnimator { from: 1; to: 0.35; duration: Theme.animMs(1400); easing.type: Easing.InOutSine }
        }
    }
    Rectangle {
        id: drop
        visible: badges.sweat
        x: 26; y: -20
        width: 6; height: 6
        radius: Theme.radiusSm
        rotation: 45
        color: Theme.prismSecondary
        Accessible.ignored: true
        SequentialAnimation on y {
            running: drop.visible && badges.moving
            loops: Animation.Infinite
            YAnimator { from: -20; to: -6; duration: Theme.animMs(900); easing.type: Easing.InQuad }
            PauseAnimation { duration: Theme.animMs(500) }
        }
    }
    Rectangle {
        visible: badges.waiting > 0
        x: -bubbleText.implicitWidth / 2 - 6; y: -58
        width: bubbleText.implicitWidth + 12; height: 18
        radius: 9
        color: Theme.surface
        border.width: 1
        border.color: Theme.hairline
        Accessible.role: Accessible.StaticText
        Accessible.name: qsTr("%n agent(s) waiting for you", "", badges.waiting)
        ChamLabel {
            id: bubbleText
            anchors.centerIn: parent
            text: "! " + badges.waiting
            color: Theme.text
            font.pixelSize: Theme.sizeXs
        }
    }
}
