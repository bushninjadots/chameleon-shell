pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components
import "../bar/ModuleCatalog.js" as Catalog

// ModuleOptions — the per-module settings (pinned apps, player, overview, workspaces, clock), shown the same in
// the live bar editor (modules/editor/ModuleInspector) and in SYS.CFG → BAR → MODULES (ModuleListCard).
// One place to add a module option; both surfaces get it. Empty (zero height) for modules without options.
ColumnLayout {
    id: opts
    required property string key    // module type: "pinned", "player", ...
    required property string mk     // module instance key: "top.right.pinned"
    required property var ov        // that instance's overrides

    readonly property bool hasOptions: Catalog.optionKeys.indexOf(opts.key) >= 0
    visible: opts.hasOptions
    spacing: 4

    // ── pinned apps: one shared list (ShellState.layout.pinnedApps); legacy per-module ov.apps still read ──
    readonly property var pins: Array.isArray(ShellState.layout.pinnedApps)
        ? Catalog.pinnedApps({ apps: ShellState.layout.pinnedApps }) : Catalog.pinnedApps(opts.ov)
    property string pinQuery: ""
    function writePins(apps) {
        const err = ShellState.set("layout", "pinnedApps", apps)
        if (err) console.warn("chameleon: pinned apps:", err)
    }
    function addPin(id) {
        const cur = opts.pins.slice()
        if (!id || cur.indexOf(id) >= 0 || cur.length >= Catalog.maxPinnedApps) return
        cur.push(id)
        opts.writePins(cur)
    }
    function movePin(id, delta) {
        const cur = opts.pins.slice(), i = cur.indexOf(id)
        const j = Math.max(0, Math.min(cur.length - 1, i + delta))
        if (i < 0 || i === j) return
        cur.splice(i, 1); cur.splice(j, 0, id)
        opts.writePins(cur)
    }
    readonly property var candidates: {
        if (opts.key !== "pinned") return []
        const q = opts.pinQuery.trim().toLowerCase()
        const out = []
        for (const e of (DesktopEntries.applications.values || [])) {
            if (!e || e.noDisplay || !e.id || !e.name || opts.pins.indexOf(e.id) >= 0) continue
            if (q && e.name.toLowerCase().indexOf(q) < 0 && e.id.toLowerCase().indexOf(q) < 0) continue
            out.push(e)
        }
        out.sort((a, b) => a.name.localeCompare(b.name))
        return out.slice(0, 30)
    }

    component Heading: CustomizerLabel { color: Theme.textSecondary; font.pixelSize: Theme.sizeText }

    // ── workspaces / clock / overview ──
    Heading { visible: opts.key === "workspaces"; text: "Workspace style" }
    CustomizerPicker {
        label: qsTr("Workspace style")
        visible: opts.key === "workspaces"
        options: [ { v: "squares", t: "SQUARES" }, { v: "pills", t: "PILLS" }, { v: "chevrons", t: "CHEVRONS" }, { v: "sectors", t: "SECTORS" } ]
        current: opts.ov.workspaceStyle || "squares"
        onChose: v => ShellState.setModule(opts.mk, "workspaceStyle", v === "squares" ? undefined : v)
    }
    Heading { visible: opts.key === "clock"; text: "Clock style" }
    CustomizerPicker {
        label: qsTr("Clock style")
        visible: opts.key === "clock"
        options: [ { v: "plain", t: "PLAIN" }, { v: "large", t: "LARGE" }, { v: "glitch", t: "GLITCH" } ]
        current: opts.ov.clockStyle || "plain"
        onChose: v => ShellState.setModule(opts.mk, "clockStyle", v === "plain" ? undefined : v)
    }
    Heading { visible: opts.key === "overview"; text: "Overview layout" }
    CustomizerPicker {
        label: qsTr("Overview layout")
        visible: opts.key === "overview"
        options: [ { v: "pins", t: "GRID" }, { v: "strip", t: "STRIP" } ]
        current: opts.ov.style === "strip" ? "strip" : "pins"
        onChose: v => ShellState.setModule(opts.mk, "style", v === "pins" ? undefined : v)
    }
    Heading { visible: opts.key === "overview"; text: "Workspaces shown as" }
    CustomizerPicker {
        label: qsTr("Workspaces shown as")
        visible: opts.key === "overview"
        options: [ { v: "cells", t: "CELLS" }, { v: "pins", t: "PILLS" } ]
        current: opts.ov.notchStyle === "pins" ? "pins" : "cells"
        onChose: v => ShellState.setModule(opts.mk, "notchStyle", v === "cells" ? undefined : v)
    }

    // ── weather: place (a city, "lat,lon", or empty = the timezone's city) + units, shared by every weather module ──
    Heading { visible: opts.key === "weather"; text: "Weather place (empty: your timezone's city)" }
    Rectangle {
        id: placeRow
        Component.onCompleted: if (opts.key === "weather") Ui.registerSettingsControl(placeRow, "text", qsTr("Weather place"))
        Component.onDestruction: Ui.unregisterSettingsEntry(placeRow)
        radius: Theme.corner(4)
        visible: opts.key === "weather"
        Layout.fillWidth: true
        implicitHeight: 22
        color: Theme.base
        border.width: 1
        border.color: placeInput.activeFocus ? Theme.signal : Theme.outline
        TextInput {
            id: placeInput
            anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
            verticalAlignment: TextInput.AlignVCenter
            text: (ShellState.layout.weather || {}).place || ""
            maximumLength: 64
            color: Theme.text
            selectionColor: Theme.signal
            selectedTextColor: Theme.base
            font.family: Theme.font
            font.features: Theme.fontFeatures
            font.pixelSize: Theme.sizeText
            clip: true
            activeFocusOnTab: true
            onEditingFinished: if (text.trim() !== ((ShellState.layout.weather || {}).place || "")) ShellState.set("layout", "weather.place", text.trim())
            Accessible.role: Accessible.EditableText
            Accessible.name: qsTr("Weather place")
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: placeInput.text.length === 0
                textFormat: Text.PlainText; text: (WeatherService.placeName || qsTr("CITY OR LAT,LON")).toUpperCase() + qsTr(" · ENTER TO SET")
                color: Theme.textSecondary
                font.family: Theme.font
                font.features: Theme.fontFeatures
                font.pixelSize: Theme.sizeText
            }
        }
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Weather units")
        visible: opts.key === "weather"
        options: [ { v: "metric", t: "°C · KM/H" }, { v: "imperial", t: "°F · MPH" } ]
        current: (ShellState.layout.weather || {}).units === "imperial" ? "imperial" : "metric"
        onChose: v => ShellState.set("layout", "weather.units", v)
    }

    // ── player ──
    TacticalToggle {
        visible: opts.key === "player"
        settingsRow: true; Layout.fillWidth: true
        label: "Visualiser"
        checked: opts.ov.vis === true
        onToggled: on => ShellState.setModule(opts.mk, "vis", on)
    }
    TacticalToggle {
        visible: opts.key === "player"
        settingsRow: true; Layout.fillWidth: true
        label: "Lyric line in pill"
        checked: opts.ov.pillLyrics === true
        onToggled: on => ShellState.setModule(opts.mk, "pillLyrics", on)
    }

    // ── pinned apps ──
    CustomizerLabel {
        id: pinHead
        Component.onCompleted: if (opts.key === "pinned") Ui.registerSettingsControl(pinHead, "text", qsTr("Pinned apps"))
        Component.onDestruction: Ui.unregisterSettingsEntry(pinHead)
        visible: opts.key === "pinned"
        text: "Pinned apps · " + opts.pins.length + " / " + Catalog.maxPinnedApps
        color: Theme.text; font.pixelSize: Theme.sizeText
    }
    Heading { visible: opts.key === "pinned" && opts.pins.length === 0; text: "No pinned apps, so the module is hidden" }
    Flow {
        visible: opts.key === "pinned"
        Layout.fillWidth: true
        spacing: 3
        Repeater {
            model: opts.key === "pinned" ? opts.pins : []
            Row {
                id: pinRow
                required property string modelData
                readonly property string label: AppCatalog.labelFor(pinRow.modelData)
                spacing: 2
                CustomizerChoice {
                    text: "←"; hint: "Move " + pinRow.label + " left"
                    implicitWidth: 20; implicitHeight: 24
                    onPicked: opts.movePin(pinRow.modelData, -1)
                }
                CustomizerChoice {
                    text: pinRow.label + "  ×"; hint: "Remove " + pinRow.label
                    implicitWidth: Math.min(opts.width - 44, Math.max(60, captionWidth + 14)); implicitHeight: 24
                    onPicked: opts.writePins(opts.pins.filter(x => x !== pinRow.modelData))
                }
                CustomizerChoice {
                    text: "→"; hint: "Move " + pinRow.label + " right"
                    implicitWidth: 20; implicitHeight: 24
                    onPicked: opts.movePin(pinRow.modelData, 1)
                }
            }
        }
    }
    Rectangle {
        radius: Theme.corner(4)
        visible: opts.key === "pinned" && opts.pins.length < Catalog.maxPinnedApps
        Layout.fillWidth: true
        implicitHeight: 22
        color: Theme.base
        border.width: 1
        border.color: pinInput.activeFocus ? Theme.signal : Theme.outline
        TextInput {
            id: pinInput
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.text
            selectionColor: Theme.signal
            selectedTextColor: Theme.base
            font.family: Theme.font
            font.features: Theme.fontFeatures
            font.pixelSize: Theme.sizeText
            clip: true
            activeFocusOnTab: true
            onTextEdited: opts.pinQuery = text
            // Enter pins the first match
            onAccepted: if (opts.candidates.length > 0) { opts.addPin(opts.candidates[0].id); opts.pinQuery = ""; text = "" }
            Accessible.role: Accessible.EditableText
            Accessible.name: qsTr("Search installed apps")
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: pinInput.text.length === 0
                text: qsTr("SEARCH APPS TO PIN…")
                color: Theme.textSecondary
                font.family: Theme.font
                font.features: Theme.fontFeatures
                font.pixelSize: Theme.sizeText
            }
        }
    }
    Heading { visible: opts.key === "pinned" && opts.pins.length >= Catalog.maxPinnedApps; text: "All places are taken. Remove one to add another" }
    Flow {
        visible: opts.key === "pinned" && opts.pins.length < Catalog.maxPinnedApps
        Layout.fillWidth: true
        spacing: 3
        Repeater {
            model: opts.pins.length < Catalog.maxPinnedApps ? opts.candidates : []
            CustomizerChoice {
                required property var modelData
                text: "+ " + modelData.name
                hint: modelData.comment || modelData.id
                implicitWidth: Math.max(60, captionWidth + 14)
                implicitHeight: 24
                onPicked: {
                    opts.addPin(modelData.id)
                    opts.pinQuery = ""
                    pinInput.text = ""
                }
            }
        }
    }
}
