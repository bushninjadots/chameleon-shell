pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// FrameFxSection — the part of the Screen frame card (ScreenFrameCard) with the frame's own effects (components/FrameFx.qml).
// Each has its own switch and works with or without the swell; its strength shows once it is on.
ColumnLayout {
    id: card
    Layout.fillWidth: true
    spacing: 8
    readonly property var cfg: (ShellState.geometry && ShellState.geometry.frameMusic) || ({})
    readonly property int count: ["drops", "living", "lightning", "songSpark", "coverColors", "alerts", "batteryDrain"].filter(k => cfg[k] === true).length

    component Switch: TacticalToggle {
        required property string key
        Layout.fillWidth: true
        settingsRow: true
        checked: card.cfg[key] === true
        settingFile: "geometry"
        settingPath: "frameMusic." + key
        onToggled: next => ShellState.set("geometry", "frameMusic." + key, next)
    }
    component Strength: CustomizerSlider {
        required property string key
        required property real usual
        Layout.fillWidth: true
        Layout.leftMargin: 12
        from: 0; to: 1; step: 0.05
        settingFile: "geometry"
        settingPath: "frameMusic." + key
        value: Number(card.cfg[key] ?? usual)
        onMoved: v => ShellState.set("geometry", "frameMusic." + key, v)
    }

    CustomizerLabel { text: qsTr("Frame effects"); color: Theme.text; font.pixelSize: Theme.sizeText }
    CustomizerLabel {
        visible: Theme.reducedMotion && card.count > 0
        text: qsTr("Reduced motion is on, so only colours and the battery level show.")
        color: Theme.textSecondary; font.pixelSize: Theme.sizeText; wrapMode: Text.Wrap; Layout.fillWidth: true
    }

    Switch { key: "drops"; label: qsTr("Drops break off on heavy beats") }
    Strength { visible: card.cfg.drops === true; key: "dropsAmount"; usual: 0.5; label: qsTr("How often") }
    Strength { visible: card.cfg.drops === true; key: "dropsSize"; usual: 0.5; label: qsTr("Drop size") }

    Switch { key: "living"; label: qsTr("Reach for the mouse and windows") }
    Strength { visible: card.cfg.living === true; key: "livingStrength"; usual: 0.6; label: qsTr("How far it reaches") }

    Switch { key: "lightning"; label: qsTr("Lightning when the music hits") }
    Strength { visible: card.cfg.lightning === true; key: "lightningStrength"; usual: 0.6; label: qsTr("How often and how strong") }

    Switch { key: "songSpark"; label: qsTr("A spark shows how far the song is") }
    Strength { visible: card.cfg.songSpark === true; key: "songSparkStrength"; usual: 0.7; label: qsTr("Spark brightness") }

    Switch { key: "coverColors"; label: qsTr("Colours from the album cover") }

    Switch { key: "alerts"; label: qsTr("Notifications run through the frame") }
    Strength { visible: card.cfg.alerts === true; key: "alertsStrength"; usual: 0.6; label: qsTr("How strong the wave is") }

    Switch { key: "batteryDrain"; label: qsTr("Light sinks as the battery runs low") }
    Strength { visible: card.cfg.batteryDrain === true; key: "batteryFrom"; usual: 0.3; from: 0.1; label: qsTr("Starts below this charge") }

    CustomizerPicker {
        visible: card.count > 0 || card.cfg.enabled === true
        Layout.fillWidth: true
        label: qsTr("Swell and effects are drawn")
        showLabel: true
        settingFile: "geometry"
        settingPath: "frameMusic.layer"
        options: [{ v: "bottom", t: qsTr("Below windows") }, { v: "top", t: qsTr("Above windows") }]
        current: String(card.cfg.layer || "bottom")
        onChose: v => ShellState.set("geometry", "frameMusic.layer", v)
    }
}
