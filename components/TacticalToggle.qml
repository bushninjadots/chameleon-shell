import QtQuick
import QtQuick.Layouts
import qs.services
import "../services/settings/Touched.js" as Touched
import "./PlainWords.js" as Plain

// TacticalToggle — compact labeled tactical switch (height 22, switch housing 28x12).
// autoToggle defaults to false so declarative `checked: Service.prop` bindings stay intact;
// handle `onToggled: (next) => Service.setProp(next)`.
Rectangle {
    id: root

    property string label: ""
    property bool checked: false
    property string labelOn: "ON"
    property string labelOff: "OFF"
    property bool autoToggle: false
    property bool interactive: true
    property bool settingsRow: false
    property int paddingX: 6
    property int innerSpacing: 6

    signal toggled(bool nextChecked)
    signal clicked()

    property string settingFile: ""
    property string settingPath: ""
    // a switch that writes several keys as one unit supplies resetAction: the ↺ then restores the whole unit
    // instead of whichever single path the last write touched; resetOffered lets it hide the ↺ at its default
    property var resetAction: null
    property bool resetOffered: true
    readonly property bool showReset: settingsRow && resetOffered
                                       && (resetAction !== null || (settingPath.length > 0 && !ShellState.isDefault(settingFile, settingPath)))
    function resetNow() { if (root.resetAction) root.resetAction(); else if (settingPath) ShellState.resetValue(settingFile, settingPath) }
    function emitToggled(next) {
        Touched.begin(root)
        root.toggled(next)
        Touched.end()
        if (Touched.last) { root.settingFile = Touched.last.file; root.settingPath = Touched.last.path; Touched.last = null }
    }

    activeFocusOnTab: enabled && interactive
    Accessible.role: Accessible.CheckBox
    Accessible.name: label
    Accessible.checked: checked
    Accessible.checkable: true
    Accessible.onPressAction: if (enabled && interactive) activate()
    Keys.onSpacePressed: activate()
    Keys.onReturnPressed: activate()
    opacity: enabled && interactive ? 1 : 0.55
    // true when point p (in this item's coordinates) is on the visible reset glyph; for wrappers that put a tap layer on top
    function resetAt(p) {
        if (!resetText.visible) return false
        const q = resetText.mapFromItem(root, p.x, p.y)
        return q.x >= -4 && q.y >= -4 && q.x <= resetText.width + 4 && q.y <= resetText.height + 4
    }
    function activate() {
        if (!enabled || !interactive) return
        const next = !checked
        if (autoToggle) checked = next
        clicked()
        emitToggled(next)
    }

    // measured apart from the label item: its wrapped width must not feed back into implicitWidth
    TextMetrics { id: labelMetrics; font: labelText.font; text: root.label }
    readonly property real labelNatural: root.label.length > 0 ? Math.ceil(labelMetrics.advanceWidth) + 1 : 0
    readonly property real besideLabel: Math.ceil(stateText.implicitWidth) + switchHousing.width + innerSpacing
                                        + (label.length > 0 ? innerSpacing : 0) + (showReset ? Math.ceil(resetText.implicitWidth) + innerSpacing : 0)
    implicitWidth: Math.max(76, labelNatural + besideLabel + paddingX * 2)
    Component.onCompleted: if (settingsRow) Ui.registerSettingsControl(root, "toggle", label)
    Component.onDestruction: if (settingsRow) Ui.unregisterSettingsEntry(root)
    onLabelChanged: if (settingsRow && label) { Ui.unregisterSettingsEntry(root); Ui.registerSettingsControl(root, "toggle", label) }

    Layout.fillWidth: settingsRow      // every settings row reads the same: label left, state and switch at the right edge
    implicitHeight: settingsRow ? Math.max(30, Math.ceil(labelText.implicitHeight) + 10) : 22
    radius: Theme.corner(5)
    color: settingsRow && mouseArea.pressed ? Theme.elevated : mouseArea.containsMouse && interactive ? Theme.surface : settingsRow ? "transparent" : Theme.base
    border.width: !settingsRow || activeFocus ? 1 : 0
    border.color: activeFocus ? (settingsRow ? Theme.signal : Theme.text) : checked ? Theme.textSecondary : Theme.hairline

    Behavior on color { ColorAnimation { duration: Theme.animMs(100) } }
    Behavior on border.color { ColorAnimation { duration: Theme.animMs(120) } }

    Item {
        anchors.fill: parent
        anchors.leftMargin: root.paddingX
        anchors.rightMargin: root.paddingX

        Row {
            id: contentRow
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.innerSpacing

            Text {
                id: labelText
                visible: root.label.length > 0
                text: root.label
                // a settings row narrower than its label wraps it instead of pushing the switch out of the panel
                width: root.settingsRow && root.width > 0
                     ? Math.min(root.labelNatural, Math.max(40, root.width - root.besideLabel - root.paddingX * 2)) : root.labelNatural
                wrapMode: root.settingsRow ? Text.Wrap : Text.NoWrap
                color: root.checked ? Theme.text : root.settingsRow ? Theme.textSecondary : Theme.muted
                font.family: Theme.font
                font.pixelSize: root.settingsRow ? Theme.sizeText : Theme.sizeRead
                font.weight: Font.Bold
                font.features: Theme.fontFeatures
                anchors.verticalCenter: parent.verticalCenter

                Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
            }

            Text {
                id: resetText
                visible: root.showReset
                text: "↺"
                color: Theme.signal
                font.family: Theme.font
                font.features: Theme.fontFeatures
                font.pixelSize: Theme.sizeRead
                font.weight: Font.Bold
                anchors.verticalCenter: parent.verticalCenter
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Reset ") + root.label
                    onClicked: root.resetNow()
                }
            }

            Text {
                id: stateText
                visible: !root.settingsRow
                text: Plain.say(root.checked ? root.labelOn : root.labelOff)
                color: root.checked ? Theme.nominal : root.settingsRow ? Theme.textSecondary : Theme.muted
                font.family: Theme.font
                font.pixelSize: Theme.sizeRead
                font.weight: Font.Bold
                font.features: Theme.fontFeatures
                anchors.verticalCenter: parent.verticalCenter

                Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
            }

            // Reserves switch housing space inside implicitWidth
            Item {
                width: switchHousing.width
                height: switchHousing.height
            }
        }

        Text {   // settings rows keep the state beside the switch
            visible: root.settingsRow
            anchors { right: switchHousing.left; rightMargin: root.innerSpacing; verticalCenter: parent.verticalCenter }
            text: stateText.text; color: stateText.color; font: stateText.font
        }

        // Crisp 28x12 switch housing right-aligned so toggles stretch cleanly
        Rectangle {
            id: switchHousing
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 28
            height: 12
            radius: Theme.corner(6)
            color: root.checked ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.18) : Theme.base
            border.width: 1
            border.color: root.checked ? Theme.nominal : Theme.hairline

            Behavior on border.color { ColorAnimation { duration: Theme.animMs(120) } }

            // Active left vertical tick ("|")
            Rectangle {
                width: 1
                height: 6
                x: 4
                y: 3
                color: Theme.nominal
                opacity: root.checked ? 1.0 : 0.0

                Behavior on opacity { NumberAnimation { duration: Theme.animMs(100) } }
            }

            // Inactive right vertical tick ("|")
            Rectangle {
                width: 1
                height: 6
                x: parent.width - 5
                y: 3
                color: Theme.muted
                opacity: root.checked ? 0.0 : 0.65

                Behavior on opacity { NumberAnimation { duration: Theme.animMs(100) } }
            }

            // Sliding pill thumb
            Rectangle {
                id: thumb
                width: 12
                height: 8
                radius: Theme.corner(4)
                y: 2
                x: root.checked ? parent.width - width - 2 : 2
                color: root.checked ? Theme.nominal : Theme.muted
                // R6: the knob overshoots a touch on arrival and widens while pressed (scale only; instant under reduced motion)
                transform: Scale { origin.x: thumb.width / 2; origin.y: thumb.height / 2; xScale: mouseArea.pressed && root.interactive ? 1.15 : 1
                                   Behavior on xScale { NumberAnimation { duration: Theme.animMs(90); easing.type: Easing.OutCubic } } }

                Behavior on x { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: Theme.animMs(110) } }
            }
        }
    }

    MouseArea {
        id: mouseArea
        // below the content so the ↺ reset glyph (inside the content Item) wins the click
        z: -1
        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: { root.forceActiveFocus(Qt.MouseFocusReason); root.activate() }
    }
}
