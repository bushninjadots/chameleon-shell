pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// InkFlightHost — the layer InkFlight's pictures cross. One click-through window per screen, only while something is on its way:
// a layer mapped last lies on top, so the ink is drawn over the panel it lands on.
Scope {
    Variants {
        model: Quickshell.screens.filter(s => InkFlight.flights.some(f => f.screen === s.name))
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            mask: Region {}
            WlrLayershell.namespace: "chameleon-ink-flight"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            Item {
                id: stage
                anchors.fill: parent
                readonly property int api: GraphicsInfo.api
                function look() { if (stage.api === GraphicsInfo.Software) Qt.callLater(() => { InkFlight.plain = true }) }
                onApiChanged: stage.look()
                Component.onCompleted: stage.look()
                Repeater {
                    model: ScriptModel {
                        objectProp: "id"
                        values: InkFlight.flights.filter(f => f.screen === win.modelData.name)
                    }
                    InkFlightItem {
                        required property var modelData
                        anchors.fill: parent
                        flight: modelData
                        onLanded: InkFlight.finish(modelData.id)
                    }
                }
            }
        }
    }
}
