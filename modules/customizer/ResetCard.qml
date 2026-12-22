pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// ResetCard — SYSTEM › HISTORY: reset each domain, then everything (10 s undo).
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
        CustomizerChoice { Layout.fillWidth: false; Layout.preferredWidth: 132; text: "↺ SHAPE"; hint: "Corners, borders and notches back to defaults"; onPicked: resetCard.ctx.resetDomain("geometry", "shape") }
        CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("Corners, borders, notches, frames"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerChoice { Layout.fillWidth: false; Layout.preferredWidth: 132; text: "↺ LAYOUT"; hint: "Bar modules, bar style and presets back to defaults"; onPicked: resetCard.ctx.resetDomain("layout", "layout") }
        CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("Bar style, modules, desktop widgets"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerChoice { Layout.fillWidth: false; Layout.preferredWidth: 132; text: "↺ EVERYTHING"; hint: "Restore all shell defaults (10 s to undo)"
                           onPicked: resetCard.ctx.risky("Reset to safe defaults", () => { ShellState.resetSafe(); Hypr.refreshRuntime() }) }
        CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.WordWrap; text: qsTr("All of the above, plus Hyprland options"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    }
}
