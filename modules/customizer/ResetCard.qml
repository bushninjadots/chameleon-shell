pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// ResetCard — SYSTEM › UNDO & RESET: reset each domain, then everything (10 s undo).
CustomizerCard {
    id: resetCard
    required property var ctx
    title: "Reset"
    badge: resetCard.ctx.changedCount > 0 ? resetCard.ctx.changedCount + " CHANGED" : "DEFAULTS"
    description: "Each reset applies at once and can be undone for 10 seconds from the toast."
    GridLayout {
        Layout.fillWidth: true; columns: 2; rowSpacing: 4; columnSpacing: 8
        CustomizerChoice { Layout.fillWidth: false; Layout.preferredWidth: 132; text: "↺ THEME"; hint: "Colours, contrast and motion back to defaults"; onPicked: resetCard.ctx.resetDomain("theme", "theme") }
        CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("Colours, contrast, motion"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerChoice { Layout.fillWidth: false; Layout.preferredWidth: 132; text: "↺ SHAPE"; hint: "Corners, borders, glass and frames back to defaults"; onPicked: resetCard.ctx.resetDomain("geometry", "shape") }
        CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("Corners, borders, glass, screen and window frames"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerChoice { Layout.fillWidth: false; Layout.preferredWidth: 132; text: "↺ LAYOUT"; hint: "Bars, launcher, ink and other panel choices back to defaults"; onPicked: resetCard.ctx.resetDomain("layout", "layout") }
        CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("Bars, modules, notches, launcher, ink"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerChoice { Layout.fillWidth: false; Layout.preferredWidth: 132; text: "↺ WINDOWS"; hint: "Hyprland gaps, blur, animations and tiling back to defaults"; onPicked: resetCard.ctx.resetDomain("hypr", "windows") }
        CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("Tiling, gaps, blur, app glass, animations"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerChoice { Layout.fillWidth: false; Layout.preferredWidth: 132; text: "↺ DESKTOP"; hint: "Removes the desktop widgets and turns the desk pet off. He remembers you."; onPicked: resetCard.ctx.resetDomain("hud", "desktop") }
        CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("Desktop widgets, desk pet, ash figure"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerChoice { Layout.fillWidth: false; Layout.preferredWidth: 132; text: "↺ EVERYTHING"; hint: "Restore all shell defaults (10 s to undo)"
                           onPicked: resetCard.ctx.risky("Reset to safe defaults", () => { ShellState.resetSafe(); Hypr.refreshRuntime() }) }
        CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("All of the above"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    }
}
