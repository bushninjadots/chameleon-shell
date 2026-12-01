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
    function emitChose(v) {
        Touched.begin(pk)
        pk.chose(v)
        Touched.end()
        if (Touched.last) { pk.settingFile = Touched.last.file; pk.settingPath = Touched.last.path; Touched.last = null }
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

    Text {
        visible: pk.showReset
        Layout.fillWidth: false
        Layout.preferredWidth: implicitWidth
        text: "↺"
        color: Theme.signal
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeXs
        font.weight: Font.Bold
        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            cursorShape: Qt.PointingHandCursor
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Reset this setting")
            onClicked: pk.resetNow()
        }
    }
}
