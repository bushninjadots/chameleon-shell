pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// WeatherWidget — Matugen-adaptive desktop weather card (Forecast hero & Compact pill).
Item {
    id: root
    property QtObject widgetInk: Theme
    property bool active: true
    property var widgetData: ({})
    property color accentPrimary: Theme.prismPrimary
    property color accentSecondary: Theme.prismSecondary
    property bool isFrameless: false
    property var wallTex: null

    UsersDemand { service: WeatherService; active: root.visible && root.active }

    readonly property string style: {
        const s = String((widgetData && widgetData.style) || "forecast")
        return ["forecast", "compact"].indexOf(s) >= 0 ? s : "forecast"
    }
    readonly property var hoursList: (WeatherService.hourly || []).slice(0, style === "compact" ? 3 : 6)

    ColumnLayout {
        anchors.fill: parent
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Rectangle {
                width: 6; height: 6; radius: 3
                color: WeatherService.severe ? root.widgetInk.warning : (WeatherService.ok ? root.accentPrimary : root.widgetInk.muted)
            }
            Text {
                Layout.fillWidth: true; elide: Text.ElideRight
                text: WeatherService.placeName ? WeatherService.placeName.toUpperCase() : "WEATHER"
                color: root.widgetInk.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold
            }
            Text {
                text: WeatherService.ok ? WeatherService.condition.toUpperCase() : (WeatherService.loading ? "SYNC..." : "OFFLINE")
                color: WeatherService.severe ? root.widgetInk.warning : root.accentSecondary
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium
            }
            Rectangle {
                width: 18; height: 18; radius: 4
                color: refMa.containsMouse ? Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.10) : "transparent"
                Text {
                    anchors.centerIn: parent; text: WeatherService.loading ? "…" : "↻"
                    color: refMa.containsMouse ? root.accentPrimary : root.widgetInk.textSecondary
                    font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold
                }
                MouseArea {
                    id: refMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Refresh weather forecast")
                    onClicked: WeatherService.refresh()
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            RowLayout {
                spacing: 8
                LineIcon {
                    width: root.style === "compact" ? 22 : 28
                    height: root.style === "compact" ? 22 : 28
                    name: WeatherService.icon || "cloud"
                    color: WeatherService.severe ? root.widgetInk.warning : root.accentPrimary
                }
                Text {
                    text: WeatherService.tempText
                    color: root.widgetInk.text
                    font.family: Theme.fontMono
                    font.pixelSize: Math.round(Theme.sizeXl * (root.style === "compact" ? 1.35 : 1.75))
                    font.weight: Font.Bold
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    visible: WeatherService.ok
                    text: "FEELS " + WeatherService.temp(WeatherService.current.feels)
                        + " · H " + WeatherService.temp(WeatherService.today.max)
                        + " L " + WeatherService.temp(WeatherService.today.min)
                    color: root.widgetInk.textSecondary; elide: Text.ElideRight
                    font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
                }
                Text {
                    visible: WeatherService.ok && root.style === "forecast"
                    text: "WIND " + Math.round(Number(WeatherService.current.wind || 0)) + WeatherService.windUnit
                        + " · HUM " + Math.round(Number(WeatherService.current.humidity || 0)) + "%"
                    color: root.widgetInk.muted; elide: Text.ElideRight
                    font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
                }
                Text {
                    visible: !WeatherService.ok && !!WeatherService.error
                    text: WeatherService.error
                    color: root.widgetInk.warning; elide: Text.ElideRight
                    font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 4
            Repeater {
                model: root.hoursList
                delegate: Rectangle {
                    id: hrBox
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 38; radius: 6
                    color: hrBox.index === 0
                        ? Qt.rgba(root.accentPrimary.r, root.accentPrimary.g, root.accentPrimary.b, 0.14)
                        : Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.05)
                    border.width: hrBox.index === 0 ? 1 : 0
                    border.color: Qt.rgba(root.accentPrimary.r, root.accentPrimary.g, root.accentPrimary.b, 0.40)

                    Column {
                        anchors.centerIn: parent
                        spacing: 3
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: hrBox.index === 0 ? "NOW" : (WeatherService.hour(hrBox.modelData.time) + "H")
                            color: hrBox.index === 0 ? root.accentPrimary : root.widgetInk.textSecondary
                            font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium
                        }
                        LineIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 13; height: 13
                            name: WeatherService.kindIcon(hrBox.modelData.code, hrBox.modelData.day !== false)
                            color: hrBox.index === 0 ? root.accentSecondary : root.widgetInk.textSecondary
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: WeatherService.temp(hrBox.modelData.temp)
                            color: root.widgetInk.text
                            font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                        }
                    }
                }
            }
        }
    }
}
