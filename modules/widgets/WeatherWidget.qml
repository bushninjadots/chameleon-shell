pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "content"

// WeatherWidget — Matugen-adaptive desktop weather card (Forecast hero & Compact pill).
Item {
    id: root
    property QtObject widgetVisual: null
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
        return ["forecast", "compact", "illustration", "atmosphere", "orbit"].indexOf(s) >= 0 ? s : "forecast"
    }
    readonly property string vis: widgetVisual ? widgetVisual.visual : "original"
    readonly property bool fault: WeatherService.severe || (!WeatherService.ok && !!WeatherService.error)
    readonly property bool hasHours: WeatherService.ok && hoursList.length > 0
    readonly property bool traceMode: hasHours && !["forecast", "compact"].includes(style)
    readonly property var hoursList: (WeatherService.hourly || []).slice(0, style === "compact" ? 3 : 6)

    ColumnLayout {
        anchors.fill: parent
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            HazardBar {
                visible: root.fault
                implicitWidth: 18; implicitHeight: 6
                variant: "warning"; stripeColor: root.widgetInk.warning; intensity: 1
            }
            VisualMark {
                visible: !root.fault
                visualCtx: root.widgetVisual
                width: 8; height: 8
                color: WeatherService.severe ? root.widgetInk.warning : (WeatherService.ok ? root.accentPrimary : root.widgetInk.muted)
            }
            Text {
                Layout.fillWidth: true; elide: Text.ElideRight
                textFormat: Text.PlainText
                text: WeatherService.placeName ? WeatherService.placeName : qsTr("Weather")
                color: root.widgetInk.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold
            }
            Text {
                Layout.maximumWidth: root.width * 0.53
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: (root.fault ? "[!] " : "") + (WeatherService.ok ? WeatherService.condition : "")
                color: root.fault ? root.widgetInk.warning : root.accentSecondary
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium
            }
            Rectangle {
                width: 18; height: 18; radius: Theme.corner(4)
                color: root.isFrameless ? "transparent" : refMa.containsMouse ? Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.10) : "transparent"
                Text {
                    anchors.centerIn: parent; text: WeatherService.loading ? "…" : "↻"
                    color: refMa.containsMouse ? root.accentPrimary : root.widgetInk.textSecondary
                    font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold
                }
                WidgetAction {
                    focusInk: root.widgetInk.signal
                    id: refMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Refresh weather forecast")
                    onInvoked: WeatherService.refresh()
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            RowLayout {
                visible: WeatherService.ok       // no forecast: no cloud and dashes that look like one
                spacing: 8
                LineIcon {
                    width: root.style === "compact" ? 22 : 28
                    height: root.style === "compact" ? 22 : 28
                    name: WeatherService.icon || "cloud"
                    color: WeatherService.severe ? root.widgetInk.warning : root.accentPrimary
                }
                WidgetGlyph {
                    visualCtx: root.widgetVisual
                    text: WeatherService.tempText
                    color: root.widgetInk.text
                    family: Theme.fontMono
                    pixelSize: Math.round(Theme.sizeXl * (root.width < 260 || root.style === "compact" ? 1.35 : 1.75) * (root.widgetVisual?.typeScale || 1))
                    weight: Font.Bold
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    Layout.fillWidth: true
                    visible: WeatherService.ok
                    text: qsTr("Feels like ") + WeatherService.temp(WeatherService.current.feels)
                        + " · ↑ " + WeatherService.temp(WeatherService.today.max)
                        + " ↓ " + WeatherService.temp(WeatherService.today.min)
                    color: root.widgetInk.textSecondary; elide: Text.ElideRight
                    font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
                }
                Text {
                    Layout.fillWidth: true
                    visible: WeatherService.ok && root.style === "forecast"
                    text: qsTr("Wind ") + Math.round(Number(WeatherService.current.wind || 0)) + WeatherService.windUnit
                        + qsTr(" · humidity ") + Math.round(Number(WeatherService.current.humidity || 0)) + "%"
                    color: root.widgetInk.muted; elide: Text.ElideRight
                    font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
                }
                Text {
                    Layout.fillWidth: true
                    visible: !WeatherService.ok && !!WeatherService.error
                    textFormat: Text.PlainText
                    text: WeatherService.error
                    color: root.widgetInk.warning; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                    font.family: Theme.font; font.pixelSize: Theme.sizeText
                }
            }
        }

        Text {
            visible: !root.hasHours && (WeatherService.ok || WeatherService.loading)
            Layout.fillWidth: true
            Layout.fillHeight: true
            verticalAlignment: Text.AlignVCenter
            text: WeatherService.loading ? qsTr("Asking for the forecast…") : qsTr("No forecast by the hour")
            color: root.widgetInk.muted
            font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm
        }
        Loader {
            active: root.traceMode
            visible: active
            Layout.fillWidth: true
            Layout.fillHeight: true
            sourceComponent: WeatherTrace { host: root }
        }
        RowLayout {
            visible: root.hasHours && !root.traceMode
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 4
            Repeater {
                model: root.hoursList
                delegate: Rectangle {
                    id: hrBox
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 34; radius: root.vis === "halftone" || root.vis === "inkform" ? 12 : ["stencil", "technical", "wireframe", "brutalist"].includes(root.vis) ? 0 : 6
                    color: root.isFrameless ? "transparent" : hrBox.index === 0
                        ? Qt.rgba(root.accentPrimary.r, root.accentPrimary.g, root.accentPrimary.b, 0.14)
                        : Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.05)
                    border.width: !root.isFrameless && hrBox.index === 0 ? 1 : 0
                    border.color: Theme.outlineOf(root.accentPrimary, 0.40, ShellState.widgetLineless)

                    Column {
                        anchors.centerIn: parent
                        spacing: hrBox.height < 48 ? 0 : 3
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: hrBox.index === 0 ? qsTr("Now") : (WeatherService.hour(hrBox.modelData.time) + ":00")
                            color: hrBox.index === 0 ? root.accentPrimary : root.widgetInk.textSecondary
                            font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium
                        }
                        LineIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: hrBox.height < 44 ? 11 : hrBox.height > 70 ? 18 : 13; height: width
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
