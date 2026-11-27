pragma Singleton
import QtQuick
import Quickshell

// Ui — transient, non-persisted UI state shared across windows.
Singleton {
    property bool settingsOpen: false
    property string settingsTab: "modules"      // modules | geometry | decals | theme | hyprland | hud
    property bool editMode: false
    // edit-mode selection: { key, section, moduleKey, barId, x, w, screen } (x/w in bar-window coords)
    property var selected: null
    property bool addOpen: false
    property bool wallpaperOpen: false
    property bool keysOpen: false
    property bool notificationsOpen: false
    property bool launcherOpen: false
    property string launcherMode: "apps"        // apps | clip
    property bool powerOpen: false
    property bool radialOpen: false
    property bool radialHold: false
    signal radialHoldRelease()
    onEditModeChanged: if (!editMode) { selected = null; addOpen = false }
}
