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
    property bool mediaIslandOpen: false
    property var mediaAnchor: null
    property bool wallpaperOpen: false
    property bool keysOpen: false
    property bool notificationsOpen: false
    property bool launcherOpen: false
    property string launcherMode: "apps"        // apps | clip
    property bool powerOpen: false
    property bool privacyOpen: false
    property bool setupsOpen: false
    property bool radialOpen: false
    property bool radialHold: false
    signal radialHoldRelease()

    // Live preview flags (transient, never persisted)
    property bool previewBarReveal: false
    property string previewRevealBarId: ""
    property string previewExpanderKey: ""
    property bool previewNotch: false
    property string previewNotchBarId: ""
    // Live TAB islands per screen/bar ("<output>:<barId>" → [{ x0, x1, depth, shape }]), reported by DynamicBar,
    // drawn by that screen's ScreenBezelLayer as extrusions of its cutout. Runtime only, never persisted.
    property var frameTabs: ({})
    property var _tabParts: ({})            // "<output>:<barId>" → { partId: bay }
    function setFrameTab(barKey, partId, bay) {
        const parts = Object.assign({}, _tabParts[barKey] || {})
        if (bay) parts[partId] = bay; else delete parts[partId]
        _tabParts = Object.assign({}, _tabParts, { [barKey]: parts })
        const list = Object.keys(parts).map(k => parts[k])
        if (JSON.stringify(list) === JSON.stringify(frameTabs[barKey] || [])) return
        const next = Object.assign({}, frameTabs)
        if (list.length) next[barKey] = list; else delete next[barKey]
        frameTabs = next
    }

    onEditModeChanged: if (!editMode) { selected = null; addOpen = false }
    onSettingsOpenChanged: if (!settingsOpen) { previewBarReveal = false; previewExpanderKey = ""; previewNotch = false }
}
