pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.customizer.pen

// SystemTab — SYS.CFG › SYSTEM: SCREEN (idle dim / lock / screen off / suspend, keep awake) · RESET (each domain, then everything, all behind the 10 s undo) · TOOLS (test events,
// tokens JSON, window actions, the state folder) · ABOUT (shortcuts, where state lives, the first-run tips).
ColumnLayout {
    id: sysTab
    required property var ctx
    readonly property string settingsTab: "system"
    Layout.fillWidth: true
    spacing: 16
    CustomizerLabel {
        visible: ShellState.safeMode
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: qsTr("SAFE MODE: defaults are temporary. Settings writes and compositor configuration updates are disabled. Restart normally to use your saved setup.")
        color: Theme.warning; font.pixelSize: Math.max(11, Theme.sizeRead)
    }

    SectionChips {
        id: chips
        ctx: sysTab.ctx
        tabId: "system"
        options: [ { v: "screen", t: "SCREEN" }, { v: "reset", t: "RESET" }, { v: "tools", t: "TOOLS" }, { v: "about", t: "ABOUT" } ]
    }

    SettingsSection {
        ctx: sysTab.ctx; tabId: "system"; settingsSection: "screen"; chips: chips
        IdleLockCard {}
    }

    SettingsSection {
        ctx: sysTab.ctx; tabId: "system"; settingsSection: "reset"; chips: chips
        CustomizerCard {
            title: "Reset"
            badge: sysTab.ctx.changedCount > 0 ? sysTab.ctx.changedCount + " CHANGED" : "DEFAULTS"
            description: "Each reset applies at once and can be undone for 10 seconds from the toast."
            GridLayout {
                Layout.fillWidth: true; columns: 2; rowSpacing: 4; columnSpacing: 8
                CustomizerChoice { text: "↺ THEME"; hint: "Colours, contrast and motion back to defaults"; onPicked: sysTab.ctx.resetDomain("theme", "theme") }
                CustomizerLabel { Layout.fillWidth: true; text: qsTr("Colours, contrast, motion"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                CustomizerChoice { text: "↺ SHAPE"; hint: "Corners, borders and notches back to defaults"; onPicked: sysTab.ctx.resetDomain("geometry", "shape") }
                CustomizerLabel { Layout.fillWidth: true; text: qsTr("Corners, borders, notches, frames"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                CustomizerChoice { text: "↺ LAYOUT"; hint: "Bar modules, bar style and presets back to defaults"; onPicked: sysTab.ctx.resetDomain("layout", "layout") }
                CustomizerLabel { Layout.fillWidth: true; text: qsTr("Bar style, modules, desktop widgets"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                CustomizerChoice { text: "↺ EVERYTHING"; hint: "Restore all shell defaults (10 s to undo)"
                                   onPicked: sysTab.ctx.risky("Reset to safe defaults", () => { ShellState.resetSafe(); Hypr.refreshRuntime() }) }
                CustomizerLabel { Layout.fillWidth: true; text: qsTr("All of the above, plus Hyprland options"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            }
        }
    }

    SettingsSection {
        ctx: sysTab.ctx; tabId: "system"; settingsSection: "tools"; chips: chips
        PenEventsCard { ctx: sysTab.ctx }
        PenTokensCard { ctx: sysTab.ctx }
        CustomizerCard {
            title: qsTr("Edit history")
            description: qsTr("Undo or redo an earlier settings edit. Newer conflicting values are preserved. History is kept locally and is not included in portable exports.")
            visible: !ShellState.safeMode
            RowLayout {
                Layout.fillWidth: true
                CustomizerChoice { text: qsTr("UNDO (%1)").arg(ShellState.undoCount); enabled: ShellState.undoCount > 0 && !ShellState.pendingWrites; onPicked: ShellState.stepHistory(true) }
                CustomizerChoice { text: qsTr("REDO (%1)").arg(ShellState.redoCount); enabled: ShellState.redoCount > 0 && !ShellState.pendingWrites; onPicked: ShellState.stepHistory(false) }
            }
            CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.Wrap; text: ShellState.historyStatus; visible: text.length > 0; color: Theme.textSecondary }
        }
        CustomizerCard {
            id: activityPrivacy
            title: qsTr("Activity privacy")
            description: qsTr("Estimated active minutes and coding-profile time, stored locally for up to 140 days. Older boot-log estimates are not measured active time. Turning tracking off keeps existing history. Online music lookups send the artist and title of what plays to cover-art and lyrics sites (never browser tabs or bare file names); off keeps it all on this machine.")
            CustomizerChoice { text: SystemActivityService.enabled ? qsTr("TRACKING: ON") : qsTr("TRACKING: OFF"); onPicked: ShellState.set("layout", "activityTracking", !SystemActivityService.enabled) }
            CustomizerChoice { text: SystemActivityService.trackApps ? qsTr("APP ATTRIBUTION: ON") : qsTr("APP ATTRIBUTION: OFF"); onPicked: ShellState.set("layout", "activityTrackApps", !SystemActivityService.trackApps) }
            CustomizerChoice { text: MprisService.online ? qsTr("ONLINE MUSIC LOOKUPS: ON") : qsTr("ONLINE MUSIC LOOKUPS: OFF"); hint: qsTr("Cover art and lyrics from iTunes, Deezer, MusicBrainz and LRCLIB"); onPicked: ShellState.set("layout", "mediaOnline", !MprisService.online) }
            property bool confirmErase: false
            CustomizerChoice { text: activityPrivacy.confirmErase ? qsTr("CONFIRM ERASE HISTORY") : qsTr("ERASE HISTORY"); onPicked: { if (activityPrivacy.confirmErase) { SystemActivityService.clearHistory(); activityPrivacy.confirmErase = false } else { activityPrivacy.confirmErase = true; eraseTimeout.restart() } } }
            Timer { id: eraseTimeout; interval: 6000; onTriggered: activityPrivacy.confirmErase = false }
            CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.Wrap; text: SystemActivityService.saveError; visible: text.length > 0; color: Theme.warning }
        }
        CustomizerCard {
            title: "State folder"
            badge: Object.keys(ShellState.saveErrors).length ? "WRITE FAILED" : ShellState.pendingWrites ? "SAVING" : "JSON"
            description: "Live state is written here by the shell. Read it, back it up; change values from SYS.CFG or Tokens JSON."
            CustomizerLabel { Layout.fillWidth: true; text: ShellState.dir; color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; elide: Text.ElideMiddle }
            CustomizerLabel {
                visible: Object.keys(ShellState.saveErrors).length > 0
                Layout.fillWidth: true; wrapMode: Text.Wrap
                color: Theme.warning; font.pixelSize: Theme.sizeRead
                text: qsTr("Unsaved settings: %1. Your live changes are retained; check folder permissions and free space.").arg(Object.keys(ShellState.saveErrors).join(", "))
            }
            CustomizerChoice {
                visible: Object.keys(ShellState.saveErrors).length > 0
                text: qsTr("RETRY SAVING"); hint: qsTr("Retry writing unsaved settings to disk")
                onPicked: ShellState.retryFailedSaves()
            }
            CustomizerChoice { text: "OPEN FOLDER"; hint: "Open the state folder in your file manager"; onPicked: Quickshell.execDetached(["xdg-open", ShellState.dir]) }
        }
    }

    SettingsSection {
        ctx: sysTab.ctx; tabId: "system"; settingsSection: "about"; chips: chips
        CustomizerCard {
            title: "About SYS.CFG"
            badge: "CHAMELEON"
            description: "Every change applies live. Risky ones get a 10 second undo."
            Repeater {
                model: [ qsTr("CTRL+K  search every setting and jump to it"), qsTr("ESC  close the panel"),
                         qsTr("CHIPS  switch sections; LEFT / RIGHT move between them"), qsTr("ADVANCED  expand extra options in place"),
                         qsTr("LONG PRESS  a Home quick switch opens its full control"), qsTr(":: HEADER  drag to move; double-click resets position") ]
                CustomizerLabel { required property string modelData; Layout.fillWidth: true; text: modelData; color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; wrapMode: Text.Wrap }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                CustomizerChoice { text: "RESET PANEL POSITION"; hint: "Reset the settings panel position and size"; onPicked: sysTab.ctx.resetPanelPos() }
                CustomizerChoice { text: "SHOW FIRST-RUN TIPS"; hint: "Show the tips card at the top again"; enabled: Ui.settingsTipsSeen; onPicked: Ui.settingsTipsSeen = false }
            }
        }
    }
}
