import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// PrivacyModule — what is using the mic, camera or screen (PrivacyWatch). In use: a signal dot and the tags
// ("MIC CAM SCR"); nothing in use: a muted "PRIVACY". The prism pins it beside its face while anything is in use
// (PrismFlash), so it needs no face of its own. Click / Enter / Space opens the Privacy panel (Super+O).
Module {
    id: root

    readonly property bool live: PrivacyWatch.active
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: root.live ? qsTr("In use: %1. Open the Privacy panel").arg(PrivacyWatch.summary) : qsTr("Nothing is using the mic, camera or screen. Open the Privacy panel")
    Accessible.onPressAction: root.open()
    Keys.onSpacePressed: root.open()
    Keys.onReturnPressed: root.open()

    tip: (root.live ? qsTr("In use: %1").arg(PrivacyWatch.summary) : qsTr("Nothing is using the mic, camera or screen")) + qsTr(" · click for details")

    function open() { Ui.privacyOpen = !Ui.privacyOpen }

    function said(tag) { return root.capitals ? tag : ({ MIC: "Mic", CAM: "Camera", SCR: "Screen" })[tag] || tag }
    BarWell {
        id: well
        mod: root
        active: root.live || Ui.privacyOpen
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Grid {
            columns: root.vertical || (root.density === "icon" && !root.live) ? 1 : 2
            rowSpacing: 3
            columnSpacing: 4
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            Rectangle {
                width: 6; height: 6; radius: 3
                color: root.live ? Theme.signal : Theme.muted
            }
            BarLabel {
                text: root.live ? (root.density === "icon" ? root.said(PrivacyWatch.tags[0]) : root.vertical || root.capitals ? PrivacyWatch.tags.join(root.vertical ? "\n" : " ") : PrivacyWatch.tags.map(root.said).join(", ")) : (root.density === "icon" ? "" : root.vertical ? root.word("Priv") : root.word("Privacy"))
                visible: text !== ""
                baseColor: root.live ? Theme.text : Theme.textSecondary
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeSm
                strong: true
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !Ui.editMode
        cursorShape: Qt.PointingHandCursor
        onClicked: root.open()
    }
}
