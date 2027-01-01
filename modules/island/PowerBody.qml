pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento
import qs.modules.inkline

// PowerBody — the bar's power page (Inkline): lock and sleep at a click, log out / restart / shut down only when held down, and
// three quick switches. The ink's ring fills while one is held (InklineState.holding).
ColumnLayout {
    id: root
    property var popouts: null
    property bool active: true
    property bool cockpit: false
    property real panelW: 330
    readonly property string title: qsTr("Power")
    readonly property string meta: root.held ? qsTr("Keep holding") : ""
    readonly property color metaColor: Theme.textSecondary
    property string held: ""
    readonly property int holdMs: 1000
    spacing: 8

    function act(id) { if (root.popouts) root.popouts.close(); SessionService.leave(id) }
    function hold(id) { root.held = id; filling.restart(); if (root.popouts) root.popouts.setBusy("power", true) }
    function letGo() { filling.stop(); root.held = ""; InklineState.holding = 0; if (root.popouts) root.popouts.setBusy("power", false) }
    onActiveChanged: if (!root.active) root.letGo()
    Component.onDestruction: root.letGo()
    NumberAnimation {   // a real second, whatever the motion speed is: it guards against a slip
        id: filling
        target: InklineState; property: "holding"; from: 0; to: 1; duration: root.holdMs
        onFinished: { const id = root.held; root.letGo(); if (id) root.act(id) }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        IslandButton { text: qsTr("Lock"); Layout.fillWidth: true; onActivated: root.act("lock") }
        IslandButton { text: qsTr("Sleep"); Layout.fillWidth: true; onActivated: root.act("suspend") }
    }
    BentoLabel { Layout.fillWidth: true; text: qsTr("Hold for a second to:"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: [{ id: "logout", t: qsTr("Log out") }, { id: "reboot", t: qsTr("Restart") }, { id: "shutdown", t: qsTr("Shut down") }]
            HoldKey { required property var modelData; key: modelData.id; text: modelData.t; Layout.fillWidth: true }
        }
    }
    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline }
    TacticalToggle { settingsRow: true; resetOffered: false; Layout.fillWidth: true; label: qsTr("Do not disturb"); checked: NotificationService.dnd; onToggled: on => NotificationService.setDnd(on) }
    TacticalToggle { settingsRow: true; resetOffered: false; Layout.fillWidth: true; label: qsTr("Night light"); checked: NightLightService.enabled; onToggled: on => NightLightService.setEnabled(on) }
    TacticalToggle { settingsRow: true; resetOffered: false; Layout.fillWidth: true; label: qsTr("Keep the screen awake"); checked: CaffeineService.enabled; onToggled: on => CaffeineService.setEnabled(on) }

    component HoldKey: Rectangle {
        id: k
        required property string key
        property alias text: lbl.text
        readonly property bool on: root.held === k.key
        implicitHeight: 28; implicitWidth: lbl.implicitWidth + 16
        radius: Theme.corner(6)
        clip: true
        color: mouse.containsMouse ? Theme.surface : Theme.base
        border.width: 1
        border.color: k.activeFocus ? Theme.signal : k.on ? Theme.warning : Theme.outline
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("%1, hold to confirm").arg(k.text)
        Keys.onPressed: e => { if (e.key === Qt.Key_Space || e.key === Qt.Key_Return) { e.accepted = true; if (!e.isAutoRepeat) root.hold(k.key) } }
        Keys.onReleased: e => { if ((e.key === Qt.Key_Space || e.key === Qt.Key_Return) && !e.isAutoRepeat) { e.accepted = true; root.letGo() } }
        onActiveFocusChanged: if (!k.activeFocus && k.on) root.letGo()
        HazardBar { visible: k.on; x: 1; height: 5; y: parent.height - height - 1; width: (parent.width - 2) * InklineState.holding; variant: "warning" }
        BentoLabel { id: lbl; anchors.centerIn: parent; font.pixelSize: Theme.sizeRead }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: root.hold(k.key)
            onReleased: root.letGo()
            onCanceled: root.letGo()
            onExited: if (k.on) root.letGo()
        }
    }
}
