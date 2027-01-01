pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import qs.modules.customizer

// PrismEditPanel — the prism's settings inside Edit Mode: the same PrismCard as SYS.CFG › BAR › NOTCH & PILL (on/off,
// layout, faces and their modules, home face, feel, back-home delay, tilt, react), floating beside the editor.
// Opened by the PRISM chip on the editor dock or the ◈ on the prism itself. Risky changes (on/off, layout) still
// take effect at once; Edit Mode's UNDO and SYS.CFG's history cover them.
PanelWindow {
    id: panel
    required property var editor

    // what PrismCard expects from the settings window
    QtObject {
        id: ctx
        readonly property string barId: "top"
        readonly property var screenNow: panel.screen
        function bar() { return ShellState.bar("top") }
        function setBar(key, v) { ShellState.set("layout", "bars.top." + key, v) }
        function risky(text, apply) { apply() }
    }

    visible: Ui.editMode && Ui.prismEditOpen && Ui.drag === null
    screen: panel.editor.screenNow
    anchors { top: true; right: true }
    margins.top: Math.max(56, ShellState.topBarReservedHeight + 12)
    margins.right: 16
    implicitWidth: 420
    implicitHeight: Math.min(body.implicitHeight + 16, (screen ? screen.height : 1080) - margins.top - 140)
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-prism-editor"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: panel.editor.keyOwner === "prism" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

    AdaptiveContainer {
        barId: "top"
        anchors.fill: parent
        panelOpacity: Math.max(0.94, inh("opacity", 0.94))
        fillMode: inh("fill", "glass") === "none" ? "glass" : inh("fill", "glass")
        radius: Theme.corner(10)
        chamfer: Math.min(inh("chamferSize", 0), 8)
        focus: panel.visible
        Keys.onPressed: e => panel.editor.handleKey(e)
        Rectangle { anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12 } height: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10); Accessible.ignored: true }   // glass sheen
        PointerInkLayer { anchors.fill: parent; z: 55; active: panel.visible }   // pointer ink wake (layout.pointerInk)

        Flickable {
            anchors.fill: parent
            anchors.margins: 8
            contentHeight: body.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: body
                width: parent.width
                spacing: 6
                Row {
                    width: parent.width
                    spacing: 6
                    EditorLabel { text: qsTr("Prism"); color: Theme.signal; font.pixelSize: Theme.sizeRead; anchors.verticalCenter: parent.verticalCenter }
                    EditorLabel { text: qsTr("Scroll the prism to see each face"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 100; elide: Text.ElideRight }
                    EditorChip { text: "✕"; hint: qsTr("Close the prism panel"); width: 22; onPicked: Ui.prismEditOpen = false }
                }
                PrismCard { width: parent.width; ctx: ctx }
            }
        }
    }
}
