pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// BarVisualiserCard — BAR › VISUALISER: spectrum style, palette and the in-bar audio dots.
CustomizerCard {
    id: visCard
    required property var ctx
    Layout.fillWidth: true
    readonly property var visSample: {
        const out = []
        for (let i = 0; i < 32; i++) {
            const x = i / 31
            out.push(Math.min(1, 0.95 * Math.exp(-x * 5) + 0.45 * Math.exp(-((x - 0.42) * (x - 0.42)) / 0.01)
                               + 0.25 * Math.exp(-((x - 0.75) * (x - 0.75)) / 0.004) + 0.12 * Math.abs(Math.sin(i * 1.7))))
        }
        return out
    }
    title: qsTr("Audio visualiser")
    open: true      // the only card in BAR › VISUALISER
    description: qsTr("Spectrum style, palette, and in-bar audio dots.")
    badge: (visCard.ctx.g("visStyle") || "strands").toUpperCase()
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
                radius: Theme.corner(5)
                id: tile; required property string modelData
                readonly property bool on: (visCard.ctx.g("visStyle") || "strands") === modelData
                activeFocusOnTab: true
                Accessible.role: Accessible.Button; Accessible.name: tile.modelData
                Accessible.onPressAction: visCard.ctx.setG("visStyle", tile.modelData)
                Keys.onSpacePressed: visCard.ctx.setG("visStyle", tile.modelData)
                Keys.onReturnPressed: visCard.ctx.setG("visStyle", tile.modelData)
                Layout.fillWidth: true; implicitHeight: 40; color: Theme.base
                border.width: 1; border.color: activeFocus ? Theme.text : on ? Theme.signal : (tm.containsMouse ? Theme.textSecondary : Theme.hairline)
                SpectrumVis { x: 4; y: 4; width: parent.width - 8; height: 20; style: tile.modelData; preview: true; wanted: false; levels: visCard.visSample }
                CustomizerLabel { x: 4; y: 27; text: tile.modelData.toUpperCase(); color: tile.on ? Theme.signal : Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: visCard.ctx.setG("visStyle", tile.modelData) }
            }
        }
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Visualiser colour")
        options: [ { v: "gradient", t: "GRADIENT" }, { v: "accent", t: "ACCENT" }, { v: "mono", t: "MONO" } ]
        current: visCard.ctx.g("visColour") || "gradient"
        onChose: v => visCard.ctx.setG("visColour", v)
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
            showLabel: true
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
