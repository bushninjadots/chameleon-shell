pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento

// WeatherBody — shared body for the Weather popout (BarPopoutStage & standalone WeatherPopup): now, the next
// 12 hours, 7 days with range bars over the week's span, and four reading tiles. Smoked wells like BatteryBody.
// Range bars use the wallpaper colour (Theme.rim); thunderstorms are the only amber.
ColumnLayout {
    id: root
    property var popouts: null
    property bool active: true
    property bool cockpit: false
    property real panelW: 360

    readonly property var cur: WeatherService.current
    readonly property var today: WeatherService.today
    readonly property var span: WeatherService.weekSpan()
    readonly property color wellFill: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.54)
    readonly property color wellLine: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12)

    readonly property string title: qsTr("WEATHER")
    readonly property string meta: WeatherService.ok ? WeatherService.placeName.toUpperCase()
        : WeatherService.loading ? qsTr("FETCHING") : qsTr("OFFLINE")
    readonly property color metaColor: Theme.textSecondary

    spacing: 8
    onActiveChanged: if (active && WeatherService.lastMs > 0 && Date.now() - WeatherService.lastMs > 10 * 60 * 1000) WeatherService.refresh()

    component Well: Rectangle {
        Layout.fillWidth: true
        radius: Theme.corner(6)
        color: root.wellFill
        border.width: 1
        border.color: root.wellLine
    }
    component Small: BentoLabel { color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }

    BentoLabel {
        visible: !WeatherService.ok && !WeatherService.error
        text: qsTr("Fetching the forecast…")
        color: Theme.textSecondary
        Layout.fillWidth: true
    }
    BentoFault { message: WeatherService.error }

    // ── now ──
    Well {
        visible: WeatherService.ok
        implicitHeight: 64
        RowLayout {
            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
            spacing: 12
            WeatherGlyph {
                size: 30
                name: WeatherService.icon
                color: WeatherService.severe ? Theme.warning : Theme.text
            }
            BentoLabel {
                text: WeatherService.tempText
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeXl
            }
            ColumnLayout {
                spacing: 2
                Layout.fillWidth: true
                BentoLabel {
                    text: (WeatherService.severe ? "[!] " : "") + WeatherService.condition
                    color: WeatherService.severe ? Theme.warning : Theme.text
                    font.pixelSize: Theme.sizeMd
                    Layout.fillWidth: true
                }
                Small {
                    text: qsTr("FEELS %1 · H %2 · L %3").arg(WeatherService.temp(root.cur.feels))
                        .arg(WeatherService.temp(root.today.max)).arg(WeatherService.temp(root.today.min))
                    Layout.fillWidth: true
                }
            }
        }
    }

    // ── next 12 hours ──
    Well {
        visible: WeatherService.ok && WeatherService.hourly.length > 0
        implicitHeight: hours.implicitHeight + 14
        RowLayout {
            id: hours
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 6; rightMargin: 6 }
            spacing: 0
            Repeater {
                model: WeatherService.hourly
                ColumnLayout {
                    id: hourCol
                    required property var modelData
                    required property int index
                    spacing: 4
                    Layout.fillWidth: true
                    Small { text: (WeatherService.isSevere(hourCol.modelData.code) ? "[!] " : "") + (hourCol.index === 0 ? qsTr("NOW") : WeatherService.hour(hourCol.modelData.time)); color: WeatherService.isSevere(hourCol.modelData.code) ? Theme.warning : Theme.textSecondary; Layout.alignment: Qt.AlignHCenter }
                    WeatherGlyph {
                        name: WeatherService.kindIcon(hourCol.modelData.code, hourCol.modelData.day)
                        color: WeatherService.isSevere(hourCol.modelData.code) ? Theme.warning : Theme.text
                        Layout.alignment: Qt.AlignHCenter
                    }
                    BentoLabel { text: WeatherService.temp(hourCol.modelData.temp); font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; Layout.alignment: Qt.AlignHCenter }
                    Small {
                        text: Number(hourCol.modelData.pop) >= 20 ? hourCol.modelData.pop + "%" : " "
                        Layout.alignment: Qt.AlignHCenter
                    }
                }
            }
        }
    }

    // ── 7 days ──
    Well {
        visible: WeatherService.ok && WeatherService.daily.length > 0
        implicitHeight: days.implicitHeight + 12
        ColumnLayout {
            id: days
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 10; rightMargin: 10 }
            spacing: 4
            Repeater {
                model: WeatherService.daily
                RowLayout {
                    id: dayRow
                    required property var modelData
                    required property int index
                    readonly property var bar: WeatherService.rangeBar(dayRow.modelData, root.span)
                    spacing: 8
                    Layout.fillWidth: true
                    BentoLabel {
                        text: (WeatherService.isSevere(dayRow.modelData.code) ? "[!] " : "") + WeatherService.dayName(dayRow.modelData.date, dayRow.index)
                        color: WeatherService.isSevere(dayRow.modelData.code) ? Theme.warning : dayRow.index === 0 ? Theme.text : Theme.textSecondary
                        font.pixelSize: Theme.sizeSm
                        Layout.preferredWidth: 44
                    }
                    WeatherGlyph {
                        name: WeatherService.kindIcon(dayRow.modelData.code, true)
                        color: WeatherService.isSevere(dayRow.modelData.code) ? Theme.warning : Theme.text
                    }
                    Small {
                        text: Number(dayRow.modelData.pop) >= 20 ? dayRow.modelData.pop + "%" : ""
                        horizontalAlignment: Text.AlignRight
                        Layout.preferredWidth: 28
                    }
                    BentoLabel {
                        text: WeatherService.temp(dayRow.modelData.min)
                        color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm
                        horizontalAlignment: Text.AlignRight
                        Layout.preferredWidth: 30
                    }
                    Rectangle {   // the week's span; this day's min→max as a wallpaper-coloured bar
                        Layout.fillWidth: true
                        implicitHeight: 4
                        radius: 2
                        color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10)
                        Rectangle {
                            x: parent.width * dayRow.bar.x
                            width: Math.max(4, parent.width * dayRow.bar.w)
                            height: parent.height
                            radius: 2
                            color: Theme.rim
                        }
                    }
                    BentoLabel {
                        text: WeatherService.temp(dayRow.modelData.max)
                        font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm
                        Layout.preferredWidth: 30
                    }
                }
            }
        }
    }

    // ── readings ──
    GridLayout {
        visible: WeatherService.ok
        Layout.fillWidth: true
        columns: 4
        columnSpacing: 6
        component Tile: Well {
            id: tile
            property string label: ""
            property string value: "--"
            implicitHeight: 42
            Column {
                spacing: 2
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 8; rightMargin: 6 }
                Small { text: tile.label }
                BentoLabel { text: tile.value; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; elide: Text.ElideRight; width: parent.width }
            }
        }
        Tile { label: qsTr("WIND"); value: root.cur.wind === undefined ? "--" : Math.round(root.cur.wind) + " " + WeatherService.windUnit }
        Tile { label: qsTr("HUMIDITY"); value: root.cur.humidity === undefined ? "--" : root.cur.humidity + "%" }
        Tile { label: qsTr("UV"); value: WeatherService.uvWord(root.today.uv) }
        Tile { label: qsTr("SUN"); value: WeatherService.clock(root.today.sunrise) + "–" + WeatherService.clock(root.today.sunset) }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Small {
            text: WeatherService.lastMs > 0
                ? qsTr("UPDATED %1 · OPEN-METEO").arg(Qt.formatTime(new Date(WeatherService.lastMs), "HH:mm"))
                : qsTr("OPEN-METEO")
            Layout.fillWidth: true
        }
        IslandButton {
            text: WeatherService.loading ? qsTr("…") : qsTr("REFRESH")
            label: qsTr("Refresh the forecast")
            enabled: !WeatherService.loading
            onActivated: WeatherService.refresh()
        }
    }
}
