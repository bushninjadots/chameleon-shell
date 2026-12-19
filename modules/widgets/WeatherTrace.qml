pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "content"

// Daylight position at the first forecast hour, using local ISO wall times from the same feed.
Item {
    id: trace
    required property var host
    readonly property bool orbit: host.style === "orbit"
    function minutes(iso) {
        const match = /T(\d\d):(\d\d)/.exec(String(iso || ""))
        return match && Number(match[1]) < 24 && Number(match[2]) < 60 ? 60 * Number(match[1]) + Number(match[2]) : -1
    }
    Accessible.role: Accessible.Graphic
    Accessible.name: orbit && validDay
        ? qsTr("Sunrise %1, sunset %2, forecast hour %3").arg(day.sunrise.slice(11, 16)).arg(day.sunset.slice(11, 16)).arg(sample.slice(11, 16))
        : host.style === "atmosphere" ? qsTr("Hourly precipitation probability") : qsTr("Hourly conditions")
    readonly property var day: WeatherService.today || ({})
    readonly property string sample: String(host.hoursList[0]?.time || "")
    readonly property int rise: minutes(day.sunrise)
    readonly property int setTime: minutes(day.sunset)
    readonly property int time: minutes(sample)
    readonly property bool validDay: !!WeatherService.placeName && rise >= 0 && setTime > rise && time >= 0
        && sample.slice(0, 10) === String(day.sunrise).slice(0, 10)
        && sample.slice(0, 10) === String(day.sunset).slice(0, 10)
    readonly property bool daylight: validDay && time >= rise && time <= setTime
    readonly property real progress: daylight ? (time - rise) / (setTime - rise) : 0
    readonly property real span: Math.max(0, width - 80)
    readonly property real lift: Math.max(0, height - 30)
    Repeater {
        model: trace.orbit && trace.validDay ? 25 : 0
        delegate: WidgetLevelCell {
            visualCtx: trace.host.widgetVisual
            level: 4
            required property int index
            width: 3; height: 3
            x: 39 + trace.span * index / 24
            y: 7 + trace.lift * (1 - Math.sin(Math.PI * index / 24))
            color: trace.host.widgetInk.muted
        }
    }
    LineIcon {
        visible: trace.orbit && trace.daylight
        name: "sun"; width: 14; height: 14
        x: 33 + trace.span * trace.progress
        y: 1 + trace.lift * (1 - Math.sin(Math.PI * trace.progress))
        color: trace.host.accentPrimary
    }
    Row {
        visible: trace.orbit && trace.validDay
        anchors.bottom: parent.bottom
        width: parent.width
        Repeater {
            model: [String(trace.day.sunrise || "").slice(11, 16), trace.daylight ? trace.sample.slice(11, 16) : qsTr("NIGHT"), String(trace.day.sunset || "").slice(11, 16)]
            delegate: Text {
                required property int index
                required property string modelData
                width: trace.width / 3
                horizontalAlignment: index === 0 ? Text.AlignLeft : index === 1 ? Text.AlignHCenter : Text.AlignRight
                text: modelData; color: trace.host.widgetInk.text
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
            }
        }
    }
    Row {
        anchors.centerIn: parent
        width: trace.width; height: Math.min(trace.height, 52)
        visible: !trace.orbit || !trace.validDay
        Repeater {
            model: trace.host.hoursList
            delegate: Item {
                id: hour
                required property var modelData
                readonly property bool rain: trace.host.style === "atmosphere"
                width: trace.width / Math.max(1, trace.host.hoursList.length)
                height: parent.height
                VisualMark {
                    visible: trace.host.widgetVisual?.visual !== "original" && hour.width > 32
                    visualCtx: trace.host.widgetVisual
                    color: trace.host.accentSecondary
                    width: 6; height: width
                    anchors.right: parent.right
                }
                LineIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(10, Math.min(hour.width - 4, hour.height - (hour.rain ? 20 : 14), 30))
                    height: width
                    name: WeatherService.kindIcon(hour.modelData.code, hour.modelData.day !== false)
                    color: trace.host.accentPrimary
                }
                Repeater {
                    model: hour.rain ? Math.max(0, Math.min(5, Math.round(Number(hour.modelData.pop || 0) / 20))) : 0
                    delegate: Rectangle {
                        required property int index
                        x: hour.width / 2 + (index - 2) * 4
                        y: hour.height - 15
                        width: 1; height: 4; rotation: 22
                        color: trace.host.accentSecondary
                    }
                }
                Text {
                    anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter
                    text: hour.rain ? (hour.modelData.pop == null ? "—" : hour.modelData.pop + "%") : WeatherService.hour(hour.modelData.time) + "h"
                    color: trace.host.widgetInk.text
                    font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
                }
            }
        }
    }
}
