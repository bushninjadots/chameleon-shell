import QtQuick
import qs.services

// BarcodeStamp — tactical barcode decal + optional caption (Figma: Decal/Barcode_Stamp 96x31, bars 96x18).
Item {
    id: root

    property string label: "SYS.CHECK // 45.02"
    property bool showLabel: label.length > 0
    property color barColor: Theme.text
    property color mutedBarColor: Theme.muted
    property color accentColor: Theme.signal
    property color labelColor: Theme.muted
    property int accentIndex: 7                // vermilion accent bar (-1 disables)
    property int mutedCount: 3                 // leading muted bars matching Figma
    property real barHeight: 16
    property int barSpacing: 2
    // Exact 23-bar widths from Figma Decal/Barcode_Stamp (Bar_0..Bar_22, total = 50px + 22*2px = 94px)
    property var pattern: [3, 1, 2, 4, 1, 2, 1, 3, 2, 1, 4, 2, 1, 3, 1, 2, 4, 1, 2, 3, 1, 2, 4]

    implicitWidth: 96
    implicitHeight: showLabel ? (barHeight + 2 + labelText.implicitHeight + 3) : (barHeight + 2)

    readonly property real patternSum: {
        let s = 0
        const p = root.pattern || []
        for (let i = 0; i < p.length; i++) s += Number(p[i]) || 1
        return Math.max(1, s)
    }

    Item {
        id: barsFrame
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.barHeight + 2

        Row {
            id: barsRow
            anchors.centerIn: parent
            spacing: root.barSpacing

            readonly property int count: (root.pattern || []).length
            readonly property real availW: Math.max(1, barsFrame.width - 2 - Math.max(0, count - 1) * spacing)
            readonly property real scale: availW / root.patternSum

            Repeater {
                model: root.pattern

                Rectangle {
                    required property int index
                    required property var modelData
                    width: Math.max(1, Math.round((Number(modelData) || 1) * barsRow.scale))
                    height: root.barHeight
                    color: index === root.accentIndex ? root.accentColor
                         : index < root.mutedCount ? root.mutedBarColor
                         : root.barColor
                }
            }
        }
    }

    Text {
        id: labelText
        visible: root.showLabel
        text: root.label
        color: root.labelColor
        font.family: Theme.font
        font.pixelSize: Theme.sizeXs
        font.letterSpacing: 0.4
        font.features: Theme.fontFeatures
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignLeft
        anchors.top: barsFrame.bottom
        anchors.topMargin: 3
        anchors.left: parent.left
        anchors.right: parent.right
    }
}
