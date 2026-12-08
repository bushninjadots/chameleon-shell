pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../../services/settings/Touched.js" as Touched

RowLayout {
    id: pk
    property var options: []          // [{ v, t }]
    property var current
    signal chose(var v)

    property string settingFile: ""
    property string settingPath: ""
    readonly property bool showReset: settingPath.length > 0 && !ShellState.isDefault(settingFile, settingPath)
    function resetNow() { if (settingPath) ShellState.resetValue(settingFile, settingPath) }
    // a declared settingPath is the reset target; only an undeclared picker adopts the key its write touched last
    property bool _pathDeclared: false
    Component.onCompleted: _pathDeclared = settingPath.length > 0
    function emitChose(v) {
        Touched.begin(pk)
        pk.chose(v)
        Touched.end()
        if (Touched.last && !pk._pathDeclared) { pk.settingFile = Touched.last.file; pk.settingPath = Touched.last.path }
        Touched.last = null
    }

    Layout.fillWidth: true
    spacing: 3

    Repeater {
        model: pk.options
        CustomizerChoice {
            required property var modelData
            text: modelData.t
            hint: modelData.hint || ""
            active: pk.current === modelData.v
            onPicked: pk.emitChose(modelData.v)
        }
    }

    CustomizerChoice {
        visible: pk.showReset
        Layout.fillWidth: false
        implicitWidth: 22
        text: "↺"
        hint: qsTr("Reset this setting")
        onPicked: pk.resetNow()
    }
}
