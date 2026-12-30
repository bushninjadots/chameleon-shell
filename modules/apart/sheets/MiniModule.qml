pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.bar
import qs.modules.apart.hands
import "../../bar/ModuleCatalog.js" as Catalog
import "../ApartMath.js" as AM

// MiniModule — one bar module, small: the dots, the time, an icon, or its name.
Item {
    id: root
    property var carry: null               // hands/Carry.qml while its layer lies open
    property string key: ""
    property real room: 30                 // the height of the bar
    property bool narrow: false            // on a side bar
    property var paper: null               // PaperBar: the module itself is drawn, with its own style and text
    property string section: ""
    // modules that only read; the others keep lists of themselves, start something or fold away, so they stay an icon here
    readonly property bool itself: paper !== null && ["workspaces", "clock", "battery", "volume", "net", "weather", "launcher", "settings", "power", "notifications", "kblayout", "title", "layout", "overview", "bento"].includes(kind)
    readonly property bool drawn: itself && real.item !== null && real.item.implicitWidth > 0.5
    readonly property string kind: key.split("_")[0]
    readonly property var icons: ({ net: "wifi", volume: "vol", settings: "gear", notifications: "bell", tray: "tray", layout: "panels", herdr: "agents", updates: "download",
        shot: "camera", record: "record", bento: "bento", expander: "chevron", player: "play", stash: "stash", pinned: "apps", launcher: "lens", overview: "monitor", privacy: "shield",
        notes: "pen", lofi: "radio", weather: "partly", kblayout: "keyboard", drives: "usb", tasks: "cpu", displays: "monitor", colorpick: "eyedropper", power: "power", games: "gamepad",
        audiometer: "wave", visualizer: "wave" })
    readonly property string said: kind === "clock" ? Qt.formatDateTime(clock.date, narrow ? "HH" : (ShellState.layout.clockFormat || "hh:mm AP"))
        : kind === "volume" && !narrow ? Math.round(AudioService.volume * 100) + "%"
        : kind === "title" ? qsTr("Window title") : icons[kind] || kind === "workspaces" ? "" : AM.sentence(Catalog.label(key))
    readonly property string label: AM.sentence(Catalog.label(key.split("_")[0]))
    // its own settings, in the words
    function open() {
        const at = Catalog.locateAnywhere(ShellState.layout, key)
        Ui.settingsTab = "bar/modules"
        if (at) { Ui.settingsFocusModule = ""; Ui.settingsFocusModule = Catalog.keyOf(at.barId || "corner", at.corner || at.section || "notch" + at.bay, key) }
    }
    opacity: hold.mine ? 0.25 : 1
    Holder {
        id: hold
        anchors.fill: parent; anchors.margins: -4
        carry: root.carry; key: root.key; label: root.label
        Accessible.role: Accessible.Button
        Accessible.name: root.label
        Accessible.onPressAction: root.open()
        onPicked: root.open()
        Rectangle { anchors.fill: parent; visible: parent.containsMouse && root.carry !== null; radius: Theme.corner(6); antialiasing: true; color: Qt.alpha(Theme.text, 0.16) }
    }
    implicitWidth: drawn ? real.item.implicitWidth : row.implicitWidth; implicitHeight: drawn && narrow ? real.item.implicitHeight : room
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Loader {
        id: real
        active: root.itself
        enabled: false                     // a picture: the hand over it takes the mouse
        visible: root.drawn
        anchors.centerIn: parent
        sourceComponent: BarModuleSlot { barWin: root.paper; key: root.key; section: root.section; forceVertical: root.narrow }
    }
    Row {
        id: row
        visible: !root.drawn
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
        Repeater {
            model: root.kind === "workspaces" ? (root.narrow ? 1 : 4) : 0
            Rectangle { required property int index; anchors.verticalCenter: parent?.verticalCenter; width: index ? 7 : 18; height: 7; radius: height / 2; antialiasing: true; color: index ? Theme.textSecondary : Theme.signal }
        }
        LineIcon { visible: root.icons[root.kind] !== undefined; anchors.verticalCenter: parent.verticalCenter; name: root.icons[root.kind] || "region"; width: 14; height: 14; color: Theme.text }
        Text { visible: text !== ""; anchors.verticalCenter: parent.verticalCenter; text: root.said; color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeLg; weight: Font.DemiBold; features: Theme.fontFeatures } }
    }
}
