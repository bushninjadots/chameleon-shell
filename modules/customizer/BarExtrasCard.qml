pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// BarExtrasCard — BAR › APPEARANCE cards for density, ambient bar gauges, and the audio visualiser + bar dots.
ColumnLayout {
    id: root
    required property var ctx
    Layout.fillWidth: true
    spacing: 16

    readonly property var visSample: {
        const out = []
        for (let i = 0; i < 32; i++) {
            const x = i / 31
            out.push(Math.min(1, 0.95 * Math.exp(-x * 5) + 0.45 * Math.exp(-((x - 0.42) * (x - 0.42)) / 0.01)
                               + 0.25 * Math.exp(-((x - 0.75) * (x - 0.75)) / 0.004) + 0.12 * Math.abs(Math.sin(i * 1.7))))
        }
        return out
    }

    CustomizerCard {
        title: qsTr("Bar density & widgets")
        open: false
        badge: String(root.ctx.g("density") || "compact").toUpperCase()
        description: qsTr("Module label detail level and ambient status indicators inside the bar.")

        CustomizerLabel { text: qsTr("LABEL DENSITY"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker {
            label: qsTr("Density")
            options: [ { v: "icon", t: "ICON" }, { v: "compact", t: "COMPACT" }, { v: "full", t: "FULL" } ]
            current: root.ctx.g("density")
            onChose: v => root.ctx.setG("density", v)
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            TacticalToggle { settingsRow: true; label: qsTr("Liquid gauges"); checked: root.ctx.g("liquidGauges") === true; onToggled: on => root.ctx.setG("liquidGauges", on) }
            TacticalToggle { settingsRow: true; label: qsTr("Day ribbon"); checked: root.ctx.g("dayRibbon") === true; onToggled: on => root.ctx.setG("dayRibbon", on) }
        }
        CustomizerPicker {
            visible: root.ctx.g("dayRibbon") === true
            label: qsTr("Day ribbon style")
            options: [ { v: "prism", t: "PRISM" }, { v: "rail", t: "RAIL" }, { v: "solar", t: "SOLAR" } ]
            current: root.ctx.g("dayRibbonStyle") || "prism"
            onChose: v => root.ctx.setG("dayRibbonStyle", v)
        }
        TacticalToggle {
            settingsRow: true
            label: qsTr("Focus folds the bar")
            checked: root.ctx.g("focusFold") !== false
            onToggled: on => root.ctx.setG("focusFold", on)
        }
    }

    CustomizerCard {
        id: visCard
        title: qsTr("Audio visualiser")
        open: false
        description: qsTr("Spectrum style, palette, and in-bar audio dots.")
        badge: (root.ctx.g("visStyle") || "strands").toUpperCase()
        property string dotEdge: "top"
        property bool showDots: false
        readonly property string dotPath: "dotVisualizer." + dotEdge + "."
        readonly property var dotCfg: ShellState.geometry.dotVisualizer?.[dotEdge] || ({})
        readonly property bool dotsOn: dotCfg.dotEnabled !== false
        function writeDot(key, value) { ShellState.set("geometry", dotPath + key, value) }
        onDotEdgeChanged: { dotIntensitySlider.settingFile = ""; dotIntensitySlider.settingPath = "" }

        GridLayout {
            Layout.fillWidth: true; columns: 4; rowSpacing: 4; columnSpacing: 4
            Repeater {
                model: ["waves", "bars", "mirror", "strands", "led", "spikes", "dots", "scope"]
                Rectangle {
                    id: tile; required property string modelData
                    readonly property bool on: (root.ctx.g("visStyle") || "strands") === modelData
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button; Accessible.name: tile.modelData
                    Accessible.onPressAction: root.ctx.setG("visStyle", tile.modelData)
                    Keys.onSpacePressed: root.ctx.setG("visStyle", tile.modelData)
                    Keys.onReturnPressed: root.ctx.setG("visStyle", tile.modelData)
                    Layout.fillWidth: true; implicitHeight: 40; color: Theme.base
                    border.width: 1; border.color: activeFocus ? Theme.text : on ? Theme.signal : (tm.containsMouse ? Theme.textSecondary : Theme.hairline)
                    SpectrumVis { x: 4; y: 4; width: parent.width - 8; height: 20; style: tile.modelData; preview: true; wanted: false; levels: root.visSample }
                    CustomizerLabel { x: 4; y: 27; text: tile.modelData.toUpperCase(); color: tile.on ? Theme.signal : Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.ctx.setG("visStyle", tile.modelData) }
                }
            }
        }
        CustomizerPicker {
            label: qsTr("Visualiser colour")
            options: [ { v: "gradient", t: "GRADIENT" }, { v: "accent", t: "ACCENT" }, { v: "mono", t: "MONO" } ]
            current: root.ctx.g("visColour") || "gradient"
            onChose: v => root.ctx.setG("visColour", v)
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
        Item {
            Layout.fillWidth: true; height: 22
            RowLayout {
                anchors.fill: parent; spacing: 6
                CustomizerLabel { text: visCard.showDots ? "▾" : "▸"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                CustomizerLabel { text: qsTr("BAR DOTS"); color: Theme.text; font.pixelSize: Theme.sizeSm; Layout.fillWidth: true }
                CustomizerLabel { text: visCard.dotsOn ? qsTr("ON") : qsTr("OFF"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: visCard.showDots = !visCard.showDots }
        }
        ColumnLayout {
            visible: visCard.showDots
            Layout.fillWidth: true; spacing: 6
            CustomizerPicker {
                options: [{ v: "top", t: "TOP BAR" }, { v: "bottom", t: "BOTTOM BAR" }]
                current: visCard.dotEdge
                onChose: value => visCard.dotEdge = value
            }
            TacticalToggle {
                settingsRow: true; label: qsTr("Dot visualiser")
                checked: visCard.dotsOn
                onToggled: value => visCard.writeDot("dotEnabled", value)
            }
            RowLayout {
                Layout.fillWidth: true; enabled: visCard.dotsOn
                TacticalToggle { settingsRow: true; label: qsTr("Mouse response"); checked: visCard.dotCfg.dotPointer !== false; onToggled: value => visCard.writeDot("dotPointer", value) }
                TacticalToggle { settingsRow: true; label: qsTr("Flip edge"); checked: visCard.dotCfg.dotFlip === true; onToggled: value => visCard.writeDot("dotFlip", value) }
            }
            CustomizerSlider {
                id: dotIntensitySlider; enabled: visCard.dotsOn; Layout.fillWidth: true; label: qsTr("Dot intensity")
                from: 0; to: 1; value: visCard.dotCfg.dotIntensity ?? 0.65
                onMoved: value => visCard.writeDot("dotIntensity", value)
            }
        }
    }
}
