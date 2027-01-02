import QtQuick
import qs.services
import qs.components
import qs.modules.island

// WeatherModule — condition icon + temperature inside BarWell; click / Enter / Space opens the Weather popout
// (modules/island/WeatherBody: now, next 12 h, 7 days). Full density adds the condition word. Thunderstorms are the
// only fault tone: amber icon + [!]. Fetches only while shown (UsersDemand on WeatherService); right-click refreshes.
// Stacks icon over temperature on the left / right rails.
Module {
    id: root
    readonly property bool open: popupHost.open
    readonly property bool severe: WeatherService.severe
    readonly property color tint: root.severe ? Theme.warning : Theme.text
    function openPanel() { popupHost.toggle() }

    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: WeatherService.ok
        ? qsTr("%1, %2 in %3, open the forecast").arg(WeatherService.tempText).arg(WeatherService.condition).arg(WeatherService.placeName)
        : qsTr("Weather unavailable, open the forecast")
    Accessible.onPressAction: root.openPanel()
    Keys.onSpacePressed: root.openPanel()
    Keys.onReturnPressed: root.openPanel()

    tip: bar && bar.popouts ? "" : !WeatherService.ok ? qsTr("No weather yet · right-click to try again")
        : qsTr("%1, %2 in %3 · click for the forecast").arg(WeatherService.tempText).arg(WeatherService.condition).arg(WeatherService.placeName)

    UsersDemand { service: WeatherService; active: root.effectiveVisible }
    IslandPopupHost { id: popupHost; module: root; pageKey: "weather"; popup: Qt.resolvedUrl("../island/WeatherPopup.qml") }

    BarWell {
        id: well
        mod: root
        active: root.open
        fault: root.severe
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Loader {
            active: root.face !== ""; visible: active
            sourceComponent: HubFace { kind: "weather"; face: root.face; root: well.mod }
        }
        Grid {
            visible: root.face === ""
            columns: root.vertical ? 1 : (root.severe ? 1 : 0) + 1 + (root.density !== "icon" && WeatherService.ok ? 1 : 0) + (root.density === "full" && WeatherService.ok ? 1 : 0)
            rowSpacing: 3
            columnSpacing: 4
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            BarLabel {
                visible: root.severe
                text: "[!]"
                baseColor: Theme.warningInk
                font.pixelSize: Theme.sizeSm
            }
            LineIcon {
                width: 14; height: 14   // explicit: LineIcon's path scale binds to its width
                name: WeatherService.ok ? WeatherService.icon : "cloud"
                color: WeatherService.ok ? root.tint : Theme.textSecondary
                opacity: WeatherService.loading && !WeatherService.ok ? 0.5 : 1
            }
            BarLabel {
                visible: root.density !== "icon" && WeatherService.ok
                text: WeatherService.tempText
                baseColor: WeatherService.ok ? Theme.text : Theme.textSecondary
                font.pixelSize: Theme.sizeSm
            }
            BarLabel {
                visible: !root.vertical && root.density === "full" && WeatherService.ok
                text: root.word(WeatherService.condition)
                baseColor: Theme.textSecondary
                font.pixelSize: Theme.sizeXs
            }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        enabled: !Ui.editMode
        onClicked: e => e.button === Qt.RightButton ? WeatherService.refresh() : root.openPanel()
    }
}
