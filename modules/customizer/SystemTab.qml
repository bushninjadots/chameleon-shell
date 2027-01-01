pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.customizer.pen
import "SettingsNav.js" as Nav

// SystemTab — SYS.CFG › SYSTEM: LOCK & PRIVACY (dim / lock / screen off / suspend, what leaves the machine, recordings) ·
// START & MOUSE (apps that start with the computer, the pointer, hot corners) ·
// UNDO & RESET (edit history, resets behind the 10 s undo) · ABOUT (this window, tokens JSON, test events, the state folder).
ColumnLayout {
    id: sysTab
    required property var ctx
    readonly property string settingsTab: "system"
    Layout.fillWidth: true
    spacing: 16
    CustomizerLabel {
        visible: ShellState.safeMode
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: qsTr("[!] Safe mode: defaults are temporary. Settings writes and compositor configuration updates are disabled. Restart normally to use your saved setup.")
        color: Theme.warning; font.pixelSize: Theme.sizeText
    }

    SectionChips {
        id: chips
        ctx: sysTab.ctx
        tabId: "system"
        options: Nav.sectionsFor("system")
    }

    SettingsSection {
        ctx: sysTab.ctx; tabId: "system"; settingsSection: "screen"; chips: chips
        cards: ColumnLayout {
            spacing: 16
            IdleLockCard {}
            PrivacyCard {}
            RecordingCard {}
        }
    }

    SettingsSection {
        ctx: sysTab.ctx; tabId: "system"; settingsSection: "start"; chips: chips
        cards: ColumnLayout {
            spacing: 16
            StartAppsCard {}
            PointerCard {}
            HotCornersCard {}
        }
    }

    SettingsSection {
        ctx: sysTab.ctx; tabId: "system"; settingsSection: "history"; chips: chips
        cards: ColumnLayout {
            spacing: 16
            EditHistoryCard {}
            ResetCard { ctx: sysTab.ctx }
        }
    }

    SettingsSection {
        ctx: sysTab.ctx; tabId: "system"; settingsSection: "about"; chips: chips
        cards: ColumnLayout {
            spacing: 16
            ShortcutsCard {}
            AboutCard { ctx: sysTab.ctx }
            PenTokensCard { ctx: sysTab.ctx }
            PenEventsCard { ctx: sysTab.ctx }
            StateFolderCard {}
        }
    }
}
