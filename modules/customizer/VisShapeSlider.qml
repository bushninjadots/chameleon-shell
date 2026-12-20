import QtQuick
import QtQuick.Layouts
import qs.services
import "../../services/widgets/VisShapeFields.js" as VF

// VisShapeSlider — one visualiser shape row in SYS.CFG › Desktop widgets (bars, thickness, lean, bend): sets the field
// on every visualiser widget of the focused display; MIXED when they differ, ↺ clears it back to the style's own.
CustomizerSlider {
    id: root
    required property string key
    property var visWidgets: []
    readonly property var f: VF.field(key)
    readonly property var values: visWidgets.map(w => VF.read(key, w[key]))
    readonly property bool mixed: values.some(v => Math.abs(v - values[0]) > 1e-6)
    visible: visWidgets.length > 0
    enabled: visWidgets.some(w => VF.supports(w.style, key))
    Layout.fillWidth: true
    trackTouched: false
    from: f.from; to: f.to; step: f.step
    value: values.length ? values[0] : f.def
    valueText: mixed ? qsTr("MIXED") : VF.text(key, value)
    customized: visWidgets.some(w => VF.isSet(key, w[key]))
    resetAction: () => WidgetLayoutService.setFocusedVisShape(root.key, null)
    onMoved: v => WidgetLayoutService.setFocusedVisShape(root.key, VF.store(root.key, v))
}
