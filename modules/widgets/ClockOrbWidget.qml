pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.UPower
import qs.services

// ClockOrbWidget — Router & clockwork host for all 6 Matugen-adaptive desktop clock faces.
Item {
    id: root
    property QtObject widgetInk: Theme
    property QtObject widgetVisual: null      // WidgetVisualContext (null: Original)
    property bool active: true
    property HoverHandler framePointer: null
    property var widgetData: ({})
    property color accentPrimary: Theme.prismPrimary
    property color accentSecondary: Theme.prismSecondary
    property bool isFrameless: false
    property var wallTex: null

    readonly property string style: {
        const s = String((widgetData && widgetData.style) || "orb")
        return ["orb", "editorial", "analog", "split", "dotmatrix", "vertical", "liquid"].indexOf(s) >= 0 ? s : "orb"
    }

    readonly property var batt: UPower.displayDevice
    readonly property int battPct: root.batt && root.batt.isPresent
        ? Math.round((root.batt.percentage > 1 ? root.batt.percentage / 100 : root.batt.percentage) * 100) : -1
    readonly property bool charging: !!root.batt && root.batt.state === UPowerDeviceState.Charging
    readonly property string battText: [battPct < 0 ? "" : (charging ? qsTr("Charging ") : BatteryWatch.discharging ? qsTr("Battery ") : qsTr("Plugged in ")) + battPct + "%",
        ContextProfile.current === "off" ? "" : ContextProfile.current.charAt(0).toUpperCase() + ContextProfile.current.slice(1)].filter(t => t).join(" · ")   // "BAT 85% · OFF" read as a battery state

    readonly property bool needSeconds: (style === "analog" || style === "split") && (widgetVisual?.motionOn ?? !Theme.reducedMotion)
    SystemClock {
        id: wClock
        precision: root.needSeconds ? SystemClock.Seconds : SystemClock.Minutes
        enabled: root.visible && root.active
    }

    readonly property var nowDate: ChronoService.zoned(wClock.date)
    readonly property string fmt: ShellState.layout.clockFormat || "hh:mm AP"
    readonly property bool use24h: !/ap/i.test(fmt)
    readonly property string hoursStr: use24h ? Qt.formatDateTime(nowDate, "HH") : String(nowDate.getHours() % 12 || 12).padStart(2, "0")      // "hh" alone counts to 24
    readonly property string minsStr: Qt.formatDateTime(nowDate, "mm")
    readonly property string ampmStr: use24h ? "" : Qt.formatDateTime(nowDate, "AP")
    readonly property string timeStr: hoursStr + ":" + minsStr + (ampmStr ? " " + ampmStr : "")      // the bar's format can hold the date too, and that has its own line
    readonly property string dateStr: Qt.formatDateTime(nowDate, "ddd d MMM")
    readonly property string dayShort: Qt.formatDateTime(nowDate, "ddd")
    readonly property string dateNum: Qt.formatDateTime(nowDate, "d MMM")
    readonly property int secVal: nowDate.getSeconds()
    readonly property int minVal: nowDate.getMinutes()
    readonly property int hourVal: nowDate.getHours()
    readonly property real dayProgress: Math.max(0, Math.min(1, (hourVal * 60 + minVal) / 1440.0))

    readonly property var faceMap: ({
        orb: "clocks/ClockOrbFace.qml",
        editorial: "clocks/ClockEditorialFace.qml",
        analog: "clocks/ClockAnalogFace.qml",
        split: "clocks/ClockSplitFace.qml",
        dotmatrix: "clocks/ClockDotMatrixFace.qml",
        vertical: "clocks/ClockVerticalFace.qml",
        liquid: "clocks/ClockLiquidFace.qml"
    })

    Loader {
        id: faceLoader
        anchors.fill: parent
        active: root.visible
        source: Qt.resolvedUrl(root.faceMap[root.style] || "clocks/ClockOrbFace.qml")
        onLoaded: if (item) item.host = root
    }
}
