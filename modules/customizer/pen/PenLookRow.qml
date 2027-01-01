pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.customizer

// PenLookRow — one look: its name set in the preset's own display face, a one-line description and the preset's
// palette read from presets/<id>.json (looks without a palette follow the wallpaper).
Rectangle {
    radius: Theme.corner(6)
    id: row
    property string presetId: ""
    property string name: ""
    property string desc: ""
    property bool active: false
    signal activated()

    property var tokens: null
    property string displayFont: ""
    readonly property var swatchKeys: ["chassisBase", "chassisSurface", "textPrimary", "accentSignal", "accentNominal"]

    implicitHeight: col.implicitHeight + 14
    color: area.pressed ? Theme.surface : area.containsMouse ? Theme.elevated : "transparent"
    border.width: 1
    border.color: activeFocus || row.active ? Theme.signal : Theme.outline
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Preview look " + row.name + ": " + row.desc
    Accessible.onPressAction: row.activated()
    Keys.onReturnPressed: row.activated()
    Keys.onEnterPressed: row.activated()
    Keys.onSpacePressed: row.activated()

    FileView {
        path: row.presetId ? Quickshell.shellDir + "/presets/" + row.presetId + ".json" : ""
        printErrors: false
        onLoaded: {
            try {
                const p = JSON.parse(text())
                const th = p.theme || {}
                row.tokens = th.tokens || null
                row.displayFont = (th.fonts || {}).display || ""
            } catch (e) { row.tokens = null }
        }
    }

    ColumnLayout {
        id: col
        x: 10; y: 7
        width: row.width - 20
        spacing: 3
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text {
                text: row.name
                color: Theme.text
                font.family: row.displayFont || Theme.fontDisplay
                font.pixelSize: Theme.sizeText
                font.weight: Font.Bold
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }
            Row {
                spacing: 2
                visible: row.tokens !== null
                Repeater {
                    model: row.tokens ? row.swatchKeys : []
                    Rectangle {
                        required property string modelData
                        width: 10; height: 10
                        color: row.tokens[modelData] || "transparent"
                        border.width: 1
                        border.color: Theme.outline
                    }
                }
            }
            CustomizerLabel {
                visible: row.tokens === null
                text: "Wallpaper palette"
                color: Theme.textSecondary
                font.pixelSize: Theme.sizeRead
            }
        }
        CustomizerLabel {
            text: row.desc
            color: Theme.textSecondary
            font.pixelSize: Theme.sizeText
            font.weight: Font.Medium
            font.letterSpacing: 0
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: { row.forceActiveFocus(Qt.MouseFocusReason); row.activated() }
    }
}
