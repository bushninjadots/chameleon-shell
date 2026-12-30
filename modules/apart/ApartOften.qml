pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.customizer
import "ApartMath.js" as AM
import "../customizer/SettingsCommon.js" as Common

// ApartOften — over the words of a layer: what people change most there, by the names they use. One press goes to the setting.
ColumnLayout {
    id: root
    property var stage: null
    required property var panel
    readonly property var list: stage && stage.cur >= 0 ? Common.doors(AM.LAYERS[stage.cur].v).filter(d => !d.place).concat(Common.of(AM.LAYERS[stage.cur].v, true)) : []
    readonly property int count: list.length
    Layout.fillWidth: true
    spacing: 6
    CustomizerLabel { text: qsTr("Changed most often"); color: Theme.textSecondary; font.pixelSize: Theme.sizeText }
    Flow {
        Layout.fillWidth: true
        spacing: 4
        Repeater {
            model: root.list
            ApartWord {
                required property var modelData
                framed: true
                text: modelData.n
                onPicked: root.panel.jumpCommon(modelData)
            }
        }
    }
}
