pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.customizer.pen
import "SettingsNav.js" as Nav

// SystemTab — SYS.CFG › SYSTEM: SCREEN & LOCK (dim / lock / screen off / suspend) · PRIVACY (what leaves the machine)
// · HISTORY (edit history, resets behind the 10 s undo) · ADVANCED (test events, tokens JSON, the state folder) · ABOUT.
ColumnLayout {
    id: sysTab
    required property var ctx
    readonly property string settingsTab: "system"
    Layout.fillWidth: true
    spacing: 16
    CustomizerLabel {
        visible: ShellState.safeMode
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: qsTr("[!] SAFE MODE: defaults are temporary. Settings writes and compositor configuration updates are disabled. Restart normally to use your saved setup.")
        color: Theme.warning; font.pixelSize: Math.max(11, Theme.sizeRead)
    }

    SectionChips {
        id: chips
        ctx: sysTab.ctx
        tabId: "system"
        options: Nav.sectionsFor("system")
    }

    SettingsSection {
        ctx: sysTab.ctx; tabId: "system"; settingsSection: "screen"; chips: chips
        IdleLockCard {}
    }

    SettingsSection {
        ctx: sysTab.ctx; tabId: "system"; settingsSection: "privacy"; chips: chips
        PrivacyCard {}
    }

    SettingsSection {
        ctx: sysTab.ctx; tabId: "system"; settingsSection: "history"; chips: chips
        EditHistoryCard {}
        ResetCard { ctx: sysTab.ctx }
    }

    SettingsSection {
        ctx: sysTab.ctx; tabId: "system"; settingsSection: "advanced"; chips: chips
        PenEventsCard { ctx: sysTab.ctx }
        PenTokensCard { ctx: sysTab.ctx }
        StateFolderCard {}
    }

    SettingsSection {
        ctx: sysTab.ctx; tabId: "system"; settingsSection: "about"; chips: chips
        AboutCard { ctx: sysTab.ctx }
    }
}
