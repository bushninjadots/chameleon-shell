pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "SettingsIndex.js" as SettingsIndex

// GlassOpticsPicker — 3 visual preview tiles for Bevel / Refract / Liquid Glass.
// Shows what each optical mode draws without a prose wall; auto-registers with SettingsIndex.
RowLayout {
    id: picker
    property string label: qsTr("Glass optics")
    property string current: "refract"
    signal chose(string v)

    readonly property var options: [
        { v: "bevel",   t: qsTr("BEVEL"),   sub: qsTr("Edge shine") },
        { v: "refract", t: qsTr("REFRACT"), sub: qsTr("Wallpaper lens") },
        { v: "liquid",  t: qsTr("LIQUID"),  sub: qsTr("Live screen rim") }
    ]

    Layout.fillWidth: true
    spacing: 8

    Component.onDestruction: Ui.unregisterSettingsEntry(picker)
    Component.onCompleted: {
        let p = picker.parent, card = "", tab = "", cardItem = null
        while (p && (!card || !tab)) {
            if (!card && p.settingsCard !== undefined) { card = p.settingsCard; cardItem = p }
            if (!tab && p.settingsTab !== undefined) tab = p.settingsTab
            p = p.parent
        }
        if (!card || !tab) return
        Ui.registerSettingsEntry({
            tab: tab, section: SettingsIndex.sectionOf(picker), card: card, label: picker.label, kind: "picker",
            keywords: card + " glass optics bevel refract liquid lens shine rim", item: picker, cardItem: cardItem
        })
    }

    Repeater {
        model: picker.options
        Rectangle {
            id: tile
            required property var modelData
            readonly property bool active: picker.current === modelData.v
            readonly property bool isLiquid: modelData.v === "liquid"
            readonly property bool isRefract: modelData.v === "refract"
            Layout.fillWidth: true
            Layout.fillHeight: true
            implicitHeight: Math.max(68, swatch.height + captions.implicitHeight + 17)
            radius: Theme.corner(7)
            color: active ? Theme.elevated : Theme.base
            border.width: active ? 1.5 : 1
            border.color: active ? Theme.signal : (hov.containsMouse ? Theme.hairline : Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.45))

            activeFocusOnTab: true
            Accessible.role: Accessible.RadioButton
            Accessible.name: modelData.t + " " + modelData.sub
            Accessible.checked: active
            Accessible.onPressAction: picker.chose(modelData.v)
            Keys.onEnterPressed: picker.chose(modelData.v)
            Keys.onReturnPressed: picker.chose(modelData.v)
            Keys.onSpacePressed: picker.chose(modelData.v)

            // Mini visual mockup of the glass surface over a backdrop stripe
            Rectangle {
                id: swatch
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: 6 }
                height: 28
                radius: Theme.corner(5)
                clip: true
                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.65)

                // Diagonal wallpaper/window bar behind the miniature glass panel
                Rectangle {
                    visible: tile.isRefract || tile.isLiquid
                    width: 14; height: 56; rotation: 24
                    x: swatch.width * 0.28; y: -14
                    color: Qt.rgba(Theme.prismSecondary.r, Theme.prismSecondary.g, Theme.prismSecondary.b, tile.isLiquid ? 0.48 : 0.28)
                }
                Rectangle {
                    visible: tile.isLiquid
                    width: 10; height: 56; rotation: 24
                    x: swatch.width * 0.56; y: -14
                    color: Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.45)
                }

                // Glass inner pane + edge signature
                Rectangle {
                    anchors { fill: parent; margins: 1 }
                    radius: Theme.corner(4)
                    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, tile.isLiquid ? 0.28 : (tile.isRefract ? 0.42 : 0.55))
                    border.width: tile.isLiquid ? 2 : 1
                    border.color: tile.isLiquid ? Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.85)
                                : tile.isRefract ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.36)
                                : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.55)
                    // Specular top highlight
                    Rectangle {
                        anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 4; rightMargin: 4; topMargin: 1 }
                        height: tile.isLiquid ? 2 : 1
                        radius: 1
                        color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, tile.isLiquid ? 0.65 : 0.35)
                    }
                }
            }

            ColumnLayout {
                id: captions
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 6; rightMargin: 6; bottomMargin: 6 }
                spacing: 0
                CustomizerLabel {
                    text: tile.modelData.t
                    color: tile.active ? Theme.signal : Theme.text
                    font.pixelSize: Theme.sizeSm
                    font.weight: Font.Bold
                }
                CustomizerLabel {
                    text: tile.modelData.sub
                    color: Theme.textSecondary
                    font.pixelSize: Theme.sizeXs
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
            }

            MouseArea {
                id: hov
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: picker.chose(tile.modelData.v)
            }
        }
    }
}
