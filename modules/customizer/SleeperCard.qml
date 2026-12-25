pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.components

// SleeperCard — DESKTOP › DOCK, PET & ASH: the figure of ash (lock/SleeperFigure.qml), on the desktop and on the lock screen,
// and the smoking girl who can take his place on the desktop (modules/sleeper/CybergirlFigure.qml).
CustomizerCard {
    id: card
    readonly property var sleeper: ShellState.hud.sleeper || ({})
    readonly property bool onDesk: card.sleeper.desktop !== false
    readonly property bool onLock: card.sleeper.lock !== false
    property bool installed: false
    readonly property bool wantsGirl: card.sleeper.who === "cybergirl"
    title: qsTr("Ash figure")
    badge: !card.installed && !AshFigure.girl ? qsTr("NO FIGURE YET") : card.onDesk || card.onLock ? qsTr("ON") : qsTr("OFF")
    description: qsTr("Move the pointer along the bottom of the desktop and ash gathers into a figure that comes apart where you touch it. Left alone, it sinks back.")

    FileView {
        path: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/chameleon/sleeper-figure.png.ok"
        printErrors: false; watchChanges: true
        onFileChanged: reload()
        onLoaded: card.installed = true
        onLoadFailed: card.installed = false
    }
    InkOffNote {}
    CustomizerLabel { text: qsTr("Who rises on the desktop"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    RowLayout {
        Layout.fillWidth: true; spacing: 4
        CustomizerChoice { text: qsTr("DEMON"); hint: qsTr("The Sleeper, or the figure you made from a picture"); active: !card.wantsGirl; onPicked: ShellState.set("hud", "sleeper.who", "demon") }
        CustomizerChoice { text: qsTr("CYBERGIRL"); hint: qsTr("She smokes a cigarette and blows the smoke at the screen"); active: card.wantsGirl; onPicked: ShellState.set("hud", "sleeper.who", "cybergirl") }
    }
    CustomizerLabel {
        visible: card.wantsGirl && !AshFigure.girlInstalled
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: qsTr("Her picture is not part of the shell. Download cybergirl-figure.png and run tools/cybergirl-install.sh once; until then the demon stays.")
        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
    }
    CustomizerLabel {
        visible: !card.installed && !AshFigure.girl
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: qsTr("There is no figure yet. Make one from any picture in the Wallpaper Studio. The Sleeper's own picture is not part of the shell; whoever has sleeper-figure.png puts it in place with tools/sleeper-install.sh.")
        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
    }
    CustomizerChoice {
        text: qsTr("USE YOUR OWN PICTURE")
        hint: qsTr("Opens the Wallpaper Studio: drop a picture there and it becomes the figure")
        onPicked: { Ui.wallStudioPage = "figure"; Ui.wallStudioOpen = true; Ui.settingsOpen = false }
    }
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: qsTr("Ash figure on the desktop")
        checked: card.onDesk
        onToggled: on => ShellState.set("hud", "sleeper.desktop", on)
    }
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: card.wantsGirl ? qsTr("Demon on the lock screen") : qsTr("Ash figure on the lock screen")
        checked: card.onLock
        onToggled: on => ShellState.set("hud", "sleeper.lock", on)
    }
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: qsTr("Ash figure in the wallpaper's colours")
        checked: card.wantsGirl ? card.sleeper.girlThemed === true : card.sleeper.themed !== false
        onToggled: on => ShellState.set("hud", card.wantsGirl ? "sleeper.girlThemed" : "sleeper.themed", on)
    }
    TacticalToggle {
        visible: card.wantsGirl
        settingsRow: true
        Layout.fillWidth: true
        label: qsTr("She stays when you leave her alone")
        checked: card.sleeper.stay === true
        onToggled: on => ShellState.set("hud", "sleeper.stay", on)
    }
}
