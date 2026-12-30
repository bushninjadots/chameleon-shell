pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../../services/settings/Corners.js" as Corners

// HotCornersCard — SYSTEM › START & MOUSE: what opens when the pointer is pushed into a corner (modules/HotCorners.qml).
CustomizerCard {
    id: card
    readonly property var cfg: (ShellState.layout || {}).hotCorners || ({})
    readonly property int count: Corners.used(cfg).length
    title: qsTr("Hot corners")
    searchWords: "corner of the screen edge mouse push trigger active corners"
    badge: count ? qsTr("%1 ON").arg(count) : qsTr("OFF")
    description: qsTr("Push the mouse into a corner of the screen to open something. Rests while Settings, a full-screen window or a game is open.")
    Repeater {
        model: Corners.PLACES
        CustomizerFlowPicker {
            required property var modelData
            label: qsTr("%1 corner").arg(modelData.t); showLabel: true
            settingFile: "layout"; settingPath: "hotCorners." + modelData.v
            options: Corners.ACTIONS
            current: Corners.action(card.cfg[modelData.v]).v
            onChose: v => ShellState.set("layout", "hotCorners." + modelData.v, v)
        }
    }
    CustomizerPicker {
        visible: card.count > 0
        Layout.fillWidth: true
        label: qsTr("How long to stay in the corner"); showLabel: true
        settingFile: "layout"; settingPath: "hotCorners.wait"
        options: [{ v: "now", t: qsTr("AT ONCE") }, { v: "short", t: qsTr("A MOMENT") }, { v: "long", t: qsTr("LONGER") }]
        current: card.cfg.wait || "short"
        onChose: v => ShellState.set("layout", "hotCorners.wait", v)
    }
}
