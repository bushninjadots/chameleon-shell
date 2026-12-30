pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import qs.modules.apart.hands
import "../../../components/Geometry.js" as G
import "../../music/InkMath.js" as IM

// PanelsSheet — what opens over your windows, each in the look it has now: a notification, search, the control centre and
// the full-screen player.
Item {
    id: root
    property var sheet: null
    readonly property real k: width / 1000
    readonly property string launcher: (ShellState.layout || {}).launcherStyle || "inkform"
    readonly property string centre: ControlCenterService.style
    readonly property string player: IM.look((ShellState.layout.player || {}).look)
    readonly property string song: MprisService.title || qsTr("Your music")
    component Line: Rectangle { height: 14 * root.k; radius: height / 2; antialiasing: true }
    component Words: Text { textFormat: Text.PlainText; property real size: Theme.sizeXl; color: Theme.text; elide: Text.ElideRight; font { family: Theme.font; pixelSize: Math.max(6, Math.round(size * root.k)) } }
    component Pane: Turn {
        id: pane
        sheet: root.sheet
        property string part: "panels"
        property real round: -1                                      // in its own pixels; -1: the shell's corners
        property real solid: -1                                      // how solid it always is; -1: as Shell glass says
        property bool dark: false
        readonly property real scaled: 1.3 * root.k
        SoftShadow { spec: Shadows.panels[pane.part] ?? null; of: Qt.rect(0, 0, pane.width, pane.height); radius: plate.effRadius * pane.scaled }
        // the plate itself, larger: its fill, how solid it is, its corners and its line are the shell's own
        AdaptiveContainer {
            id: plate
            width: pane.width / pane.scaled; height: pane.height / pane.scaled
            scale: pane.scaled; transformOrigin: Item.TopLeft
            barId: "top"; edge: "none"; shapeOverride: "inherit"; skewAngle: 0
            radius: pane.round >= 0 ? pane.round : Math.min(ShellState.barValue("top", "cornerRadius") || 0, 14)
            chamfer: pane.round >= 0 ? 0 : Math.min(ShellState.barValue("top", "chamferSize") || 0, 14)
            fillMode: inh("fill", "solid") === "none" ? "glass" : inh("fill", "solid")
            borderMode: G.panelBorder(inh("border", "hairline"))
            panelOpacity: pane.solid >= 0 ? pane.solid : inh("opacity", 0.92)
            fillColor: pane.dark ? Qt.darker(Theme.base, 1.3) : surfaceColor
        }
    }

    Pane {
        part: "notes"
        name: qsTr("Messages"); now: NotificationService.dnd ? qsTr("quiet") : qsTr("shown"); onTurned: NotificationService.setDnd(!NotificationService.dnd)
        x: 30 * root.k; y: 100 * root.k; width: 246 * root.k; height: 104 * root.k
        opacity: NotificationService.dnd ? 0.6 : 1
        Rectangle { x: 18 * root.k; y: 22 * root.k; width: 60 * root.k; height: width; radius: 10 * root.k; antialiasing: true; color: Theme.elevated; LineIcon { anchors.centerIn: parent; name: NotificationService.dnd ? "bellOff" : "bell"; width: 26 * root.k; height: width; color: Theme.signal } }
        Words { x: 92 * root.k; y: 22 * root.k; width: 140 * root.k; text: NotificationService.dnd ? qsTr("Quiet") : qsTr("A message"); font.weight: Font.Bold }
        Words { x: 92 * root.k; y: 54 * root.k; width: 140 * root.k; size: Theme.sizeTitle; color: Theme.textSecondary; text: NotificationService.dnd ? qsTr("It waits in the list") : qsTr("See you at eight?") }
    }
    Pane {
        part: "launcher"
        name: qsTr("Search"); now: ink ? qsTr("in ink") : qsTr("a list"); onTurned: ShellState.set("layout", "launcherStyle", ink ? "classic" : "inkform")
        readonly property bool ink: root.launcher === "inkform"
        x: 330 * root.k; y: 100 * root.k; width: 340 * root.k; height: (ink ? 76 : 250) * root.k
        round: ink ? 60 : -1; solid: 0.98
        Words { x: (parent.ink ? 32 : 22) * root.k; y: 24 * root.k; size: Theme.sizeXl * 1.2; text: "fire|" }
        Repeater {
            model: parent.ink ? 0 : 4
            Rectangle {
                required property int index
                x: 12 * root.k; y: (64 + index * 44) * root.k; width: 316 * root.k; height: 40 * root.k; radius: 8 * root.k; antialiasing: true
                color: index ? "transparent" : Theme.signal
                Words { x: 14 * root.k; anchors.verticalCenter: parent.verticalCenter; size: Theme.sizeTitle; text: ["Firefox", "Files", "Firewall", "Fireworks"][parent.index]; color: parent.index ? Theme.textSecondary : Theme.base }
            }
        }
    }
    Pane {
        part: "control"
        name: qsTr("Control centre"); now: root.centre === "monolith" ? qsTr("one tall panel") : qsTr("cards"); onTurned: ControlCenterService.setStyle(root.centre === "monolith" ? "grid" : "monolith")
        x: 724 * root.k; y: 100 * root.k; width: 246 * root.k; height: 300 * root.k
        Rectangle { visible: root.centre === "monolith"; x: 43 * root.k; y: 26 * root.k; width: 160 * root.k; height: width; radius: width / 2; color: "transparent"; border.width: 16 * root.k; border.color: Theme.signal; antialiasing: true; Words { anchors.centerIn: parent; size: Theme.sizeXl * 1.5; text: Math.round(AudioService.volume * 100) } }
        Repeater {
            model: root.centre === "monolith" ? 0 : 4
            Rectangle { required property int index; x: (18 + index % 2 * 108) * root.k; y: (20 + (index >> 1) * 90) * root.k; width: 100 * root.k; height: 80 * root.k; radius: 10 * root.k; antialiasing: true; color: index % 3 ? Theme.elevated : Theme.signal }
        }
        Repeater {
            model: 2
            Item { required property int index; x: 22 * root.k; y: (222 + index * 36) * root.k; Line { width: 200 * root.k; color: Theme.elevated } Line { width: (parent.index ? 80 : 200 * Math.min(1, AudioService.volume)) * root.k; color: Theme.signal } }
        }
    }
    Pane {
        name: qsTr("Music"); now: ({ record: qsTr("a record"), water: qsTr("over water"), glass: qsTr("behind glass") })[root.player]; onTurned: ShellState.set("layout", "player.look", IM.after(root.player))
        x: 30 * root.k; y: Math.min(372 * root.k, root.height - 222 * root.k); width: 420 * root.k; height: 196 * root.k
        dark: true; round: 10
        Item {
            x: 26 * root.k; y: 22 * root.k; width: 150 * root.k; height: width
            Rectangle { id: disc; anchors.fill: parent; radius: root.player === "record" ? width / 2 : 6 * root.k; antialiasing: true; color: root.player === "record" ? Qt.darker(Theme.base, 1.6) : Theme.elevated
                Repeater { model: root.player === "record" ? 7 : 0; Rectangle { required property int index; anchors.centerIn: parent; width: disc.width * (0.92 - index * 0.08); height: width; radius: width / 2; color: "transparent"; border.width: 1; border.color: Qt.alpha(Theme.text, 0.16); antialiasing: true } } }
            Image { anchors.centerIn: parent; width: parent.width * (root.player === "record" ? 0.34 : root.player === "water" ? 0.8 : 1); height: width; source: MprisService.artUrl || ""; sourceSize: Qt.size(256, 256); fillMode: Image.PreserveAspectCrop; asynchronous: true; antialiasing: true; Accessible.ignored: true }
            Repeater { model: root.player === "glass" ? 9 : 0; Rectangle { required property int index; x: index * parent.width / 9; width: 3 * root.k; height: parent.height; color: Qt.alpha(Theme.text, 0.25) } }
            Rectangle { visible: root.player === "water"; y: parent.height * 0.72; width: parent.width; height: parent.height * 0.28; gradient: Gradient { GradientStop { position: 0; color: Qt.alpha(Theme.prismPrimary, 0.5) } GradientStop { position: 1; color: Qt.alpha(Theme.base, 0.9) } } }
        }
        Words { x: 206 * root.k; y: 30 * root.k; width: 196 * root.k; size: Theme.sizeXl * 1.1; text: root.song }
        Words { x: 206 * root.k; y: 62 * root.k; width: 196 * root.k; size: Theme.sizeTitle; color: Theme.textSecondary; text: MprisService.artist || qsTr("Full-screen player") }
        Line { x: 206 * root.k; y: 120 * root.k; width: 190 * root.k; height: 5 * root.k; color: Theme.elevated }
        Line { x: 206 * root.k; y: 120 * root.k; width: 84 * root.k; height: 5 * root.k; color: Theme.signal }
    }
}
