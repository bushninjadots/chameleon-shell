pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.UPower
import qs.services

// HubQuick — quick settings (sandbox .hub-quick): battery readout, a 2-column grid of toggles and the volume /
// brightness sliders. Same service calls as modules/bento/cards/ControlsCard.qml. Airplane mode has no rfkill tool
// in the shell yet: it reads as "both radios off" and toggles Wi-Fi + Bluetooth through NetworkService. The
// sandbox's fake "charge simulator" is replaced by Caffeine (CaffeineService: no idle sleep).
HubSection {
    id: quick
    required property var host

    faultline: quick.host.faultline
    title: qsTr("Quick settings")

    readonly property bool batteryPresent: BatteryWatch.present
    readonly property bool charging: quick.batteryPresent && BatteryWatch.device.state === UPowerDeviceState.Charging
    readonly property bool airplane: !NetworkService.wifiOn && (!NetworkService.btAvailable || !NetworkService.btOn)

    function state(key) {
        switch (key) {
        case "wifi": return NetworkService.wifiOn
        case "bt": return NetworkService.btOn
        case "dnd": return NotificationService.dnd
        case "night": return NightLightService.enabled
        case "airplane": return quick.airplane
        case "caffeine": return CaffeineService.enabled
        default: return false
        }
    }
    function subtitle(key) {
        if (key === "bt" && !NetworkService.btAvailable) return qsTr("Unavailable")
        if (key === "wifi" && NetworkService.wifiRadioError) return "[!] " + qsTr("Radio error")
        if (key === "bt" && NetworkService.btRadioError) return "[!] " + qsTr("Radio error")
        if (key === "wifi" && NetworkService.wifiOn) return NetworkService.ssid || qsTr("On · not linked")
        if (key === "bt" && NetworkService.btOn) return qsTr("On · %1 connected").arg(NetworkService.btDevices.filter(d => d.connected).length)
        if (key === "night" && NightLightService.error) return "[!] " + qsTr("No hyprsunset")
        if (key === "night" && NightLightService.enabled) return NightLightService.temperature + " K"
        if (key === "caffeine" && CaffeineService.enabled) return qsTr("No sleep")
        return quick.state(key) ? qsTr("On") : qsTr("Off")
    }
    function busy(key) {
        if (key === "wifi") return NetworkService.wifiRadioBusy
        if (key === "bt") return NetworkService.btRadioBusy
        if (key === "airplane") return NetworkService.wifiRadioBusy || NetworkService.btRadioBusy
        return false
    }
    // the chevron / long press on the Wi-Fi and Bluetooth tiles: put their panel in front (HubPanelLayer)
    function openPanel(key) { Ui.controlHubView = key }
    function activate(key) {
        if (quick.busy(key)) return
        switch (key) {
        case "wifi": NetworkService.setWifi(!NetworkService.wifiOn); break
        case "bt": if (NetworkService.btAvailable) NetworkService.setBt(!NetworkService.btOn); break
        case "dnd": NotificationService.setDnd(!NotificationService.dnd); break
        case "night": NightLightService.setEnabled(!NightLightService.enabled); break
        case "caffeine": CaffeineService.setEnabled(!CaffeineService.enabled); break
        case "airplane":
            if (quick.airplane) NetworkService.setWifi(true)
            else {
                if (NetworkService.wifiOn) NetworkService.setWifi(false)
                if (NetworkService.btAvailable && NetworkService.btOn) NetworkService.setBt(false)
            }
            break
        }
    }

    headerRight: HubText {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        readonly property bool low: quick.batteryPresent && BatteryWatch.pct < 0.15 && !quick.charging
        text: !quick.batteryPresent ? qsTr("AC power")
            : (low ? "[!] " : "") + qsTr("%1% battery").arg(Math.round(BatteryWatch.pct * 100)) + (quick.charging ? qsTr(" · charging") : "")
        color: low ? Theme.warning : Theme.textSecondary
        font.family: Theme.fontMono
        font.pixelSize: Theme.sizeSm
    }

    Item { width: 1; height: 8 }
    Grid {
        id: toggles
        width: parent.width
        columns: 2
        columnSpacing: 14
        rowSpacing: 3
        Repeater {
            model: [
                { key: "wifi", title: qsTr("Wi-Fi"), icon: "wifi", more: qsTr("Wi-Fi networks") },
                { key: "bt", title: qsTr("Bluetooth"), icon: "bt", more: qsTr("Bluetooth devices") },
                { key: "dnd", title: qsTr("Focus"), icon: "bellOff" },
                { key: "night", title: qsTr("Night light"), icon: "moon" },
                { key: "airplane", title: qsTr("Airplane mode"), icon: "plane" },
                { key: "caffeine", title: qsTr("Caffeine"), icon: "cup" }
            ]
            HubToggle {
                required property var modelData
                width: (toggles.width - toggles.columnSpacing) / 2
                icon: modelData.icon
                title: modelData.title
                on: quick.state(modelData.key)
                sub: quick.subtitle(modelData.key)
                enabled: !quick.busy(modelData.key) && (modelData.key !== "bt" || NetworkService.btAvailable)
                more: modelData.more || ""
                onToggled: quick.activate(modelData.key)
                onOpened: quick.openPanel(modelData.key)
            }
        }
    }
    Item { width: 1; height: 16 }
    HubLevel {
        width: parent.width
        icon: AudioService.muted ? "volMute" : "vol"
        title: qsTr("Volume")
        value: AudioService.volume
        enabled: !!AudioService.sink
        onMoved: v => AudioService.setVolume(v)
    }
    Item { width: 1; height: 9; visible: BrightnessService.available }
    HubLevel {
        width: parent.width
        visible: BrightnessService.available
        icon: "sun"
        title: qsTr("Brightness")
        value: BrightnessService.brightness
        floor: 0.2
        onMoved: v => BrightnessService.set(v)
    }
}
