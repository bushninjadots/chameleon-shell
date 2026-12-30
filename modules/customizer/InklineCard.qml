pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../bar/ModuleCatalog.js" as Catalog

// InklineCard — BAR › STYLE: Inkline (modules/inkline), the line of ink along the bar and what it makes. Off by default;
// it works on top of whatever bar is set up, and turning it off leaves that bar as it was.
CustomizerCard {
    id: card
    required property var ctx
    readonly property var ink: (ShellState.layout || {}).inkline || ({})
    readonly property bool on: card.ink.enabled === true
    readonly property bool lined: card.ink.show !== false
    readonly property bool powerShown: Catalog.isShown(ShellState.layout, "power")
    readonly property string mainBar: ShellState.bar("top").enabled === false ? "bottom" : "top"
    function put(label, key, v) { card.ctx.risky(label, () => ShellState.set("layout", "inkline." + key, v)) }
    function setPower(on) {
        const L = ShellState.clone(ShellState.layout)
        Catalog.moveModuleAnywhere(L, "power", on ? { kind: "bar", barId: card.mainBar, section: "right" } : null)
        card.ctx.risky(on ? "Power button on" : "Power button off", () => { ShellState.set("layout", "bars", L.bars); ShellState.set("layout", "moduleOverrides", L.moduleOverrides || {}) })
    }

    title: qsTr("Ink line and pictures")
    searchWords: "ink line inkline hide show particles grains"
    open: card.on
    badge: card.on ? qsTr("ON") : qsTr("OFF")
    description: qsTr("Ink that pours from your bar into its panels to draw the clock, the volume, the weather or the album cover, and writes news on the bar. A line of it can run along the bar’s edge and show the song or the day. Your modules, their order and the bar’s shape stay as you set them.")

    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: qsTr("Ink on the bar")
        checked: card.on
        onToggled: on => card.put(on ? "Ink on the bar on" : "Ink on the bar off", "enabled", on)
    }
    InkOffNote {}
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 10
        enabled: card.on
        opacity: card.on ? 1 : 0.5
        TacticalToggle {
            settingsRow: true; Layout.fillWidth: true
            settingFile: "layout"; settingPath: "inkline.show"
            label: qsTr("Show the line along the bar")
            checked: card.lined
            onToggled: on => card.put(on ? "Ink line shown" : "Ink line hidden", "show", on)
        }
        CustomizerPicker {
            visible: card.lined
            showLabel: true
            label: qsTr("The line shows")
            settingFile: "layout"; settingPath: "inkline.line"
            options: [ { v: "song", t: qsTr("THE SONG"), hint: qsTr("How far the song has got; it rests while nothing plays") },
                       { v: "day", t: qsTr("THE DAY"), hint: qsTr("How much of today has gone") },
                       { v: "none", t: qsTr("JUST INK"), hint: qsTr("A plain lit line") } ]
            current: card.ink.line || "song"
            onChose: v => card.put("Ink line shows", "line", v)
        }
        CustomizerPicker {
            showLabel: true
            label: qsTr("Search opens")
            settingFile: "layout"; settingPath: "inkline.search"
            options: [ { v: "bar", t: qsTr("FROM THE BAR"), hint: qsTr("Your Inkform search hangs from the bar, over your windows") },
                       { v: "own", t: qsTr("FULL SCREEN"), hint: qsTr("Your Inkform search as it is without the ink line") } ]
            current: card.ink.search || "bar"
            onChose: v => card.put("Search opens", "search", v)
        }
        CustomizerLabel {
            visible: (card.ink.search || "bar") === "bar" && ((ShellState.layout || {}).launcherStyle || "inkform") !== "inkform"
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: qsTr("This needs the Inkform launcher (PANELS › LAUNCHER). The Classic one keeps its own window.")
            color: Theme.textSecondary; font.pixelSize: Theme.sizeText
        }
        TacticalToggle {
            settingsRow: true; Layout.fillWidth: true
            settingFile: "layout"; settingPath: "inkline.sound"
            visible: card.lined
            label: qsTr("The line moves with the sound")
            checked: card.ink.sound !== false
            onToggled: on => card.put("Ink moves with the sound", "sound", on)
        }
        TacticalToggle {
            settingsRow: true; Layout.fillWidth: true
            settingFile: "layout"; settingPath: "inkline.pictures"
            label: qsTr("Draw pictures in the panels")
            checked: card.ink.pictures !== false
            onToggled: on => card.put("Ink pictures", "pictures", on)
        }
        TacticalToggle {
            settingsRow: true; Layout.fillWidth: true
            settingFile: "layout"; settingPath: "inkline.news"
            label: qsTr("Write news in the middle of the bar")
            checked: card.ink.news !== false
            onToggled: on => card.put("Ink news", "news", on)
        }
        CustomizerLabel {
            visible: card.ink.news !== false && ActivityService.enabled
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: qsTr("[!] The activity pill shows the news now, so the ink stays quiet. Turn the pill off in BAR › NOTCH & PILL to let the ink write it.")
            color: Theme.warning; font.pixelSize: Theme.sizeText
        }
        CustomizerLabel {
            visible: card.ink.news !== false && !ActivityService.enabled
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: qsTr("Messages, songs, volume and brightness appear there instead of in their own windows. Urgent messages still pop up too. A bar with a prism, pill or cut-out in its middle keeps the usual windows.")
            color: Theme.textSecondary; font.pixelSize: Theme.sizeText
        }
        TacticalToggle {
            settingsRow: true; Layout.fillWidth: true
            label: qsTr("Power button on the bar")
            checked: card.powerShown
            resetAction: () => card.setPower(false); resetOffered: card.powerShown
            onToggled: on => card.setPower(on)
        }
    }
}
