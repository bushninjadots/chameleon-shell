import QtQuick
import qs.services

// BarcodeStamp — multi-style tactical stamp decal:
//   stampStyle: "code128" | "datamatrix" | "serial-tag" | "reticle" | "custom-text"
Item {
    id: root

    property string stampStyle: "code128"
    property string label: "SYS.CHECK // 45.02"
    property string customLabel: ""
    property bool showLabel: resolvedLabel.length > 0
    property color barColor: Theme.text
    property color mutedBarColor: Theme.muted
    property color accentColor: Theme.signal
    property color labelColor: Theme.muted
    property int accentIndex: 7
    property int mutedCount: 3
    property real barHeight: 12
    property int barSpacing: 1
    property var pattern: [3, 1, 2, 4, 1, 2, 1, 3, 2, 1, 4, 2, 1, 3, 1, 2, 4, 1, 2, 3, 1, 2, 4]
    property var matrixBits: [
        1,0,1,0,1,1,
        1,1,0,1,0,1,
        1,0,1,1,1,0,
        1,1,1,0,1,1,
        1,0,0,1,0,1,
        1,1,1,1,1,1
    ]

    readonly property string resolvedLabel: customLabel.length > 0 ? customLabel : label
    readonly property real patternSum: {
        let s = 0
        const p = root.pattern || []
        for (let i = 0; i < p.length; i++) s += Number(p[i]) || 1
        return Math.max(1, s)
    }

    implicitWidth: stampStyle === "serial-tag" ? Math.max(76, serialText.implicitWidth + 16)
                 : stampStyle === "custom-text" ? Math.max(72, customText.implicitWidth + 8)
                 : stampStyle === "datamatrix" ? Math.max(76, matrixRow.implicitWidth)
                 : stampStyle === "reticle" ? Math.max(76, reticleRow.implicitWidth)
                 : 76
    implicitHeight: stampStyle === "code128" ? (showLabel ? (barHeight + 2 + labelText.implicitHeight + 2) : (barHeight + 2))
                  : stampStyle === "datamatrix" ? Math.max(20, labelText.implicitHeight + 6)
                  : stampStyle === "serial-tag" ? 16
                  : stampStyle === "reticle" ? 18
                  : Math.max(14, customText.implicitHeight + 4)

    // ── 1. CODE128 (classic tactical barcode) ──
    Item {
        id: barsFrame
        visible: root.stampStyle === "code128"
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
                    height: Math.round(root.barHeight)
                    color: index === root.accentIndex ? root.accentColor
                         : index < root.mutedCount ? root.mutedBarColor
                         : root.barColor
                }
            }
        }
    }

    Text {
        id: labelText
        visible: root.stampStyle === "code128" && root.showLabel
        text: root.resolvedLabel
        color: root.labelColor
        font.family: Theme.font
        font.pixelSize: Theme.sizeXs
        font.letterSpacing: 0.4
        font.features: Theme.fontFeatures
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignLeft
        anchors.top: barsFrame.bottom
        anchors.topMargin: 2
        anchors.left: parent.left
        anchors.right: parent.right
    }

    // ── 2. DATAMATRIX (6x6 tactical matrix + caption) ──
    Row {
        id: matrixRow
        visible: root.stampStyle === "datamatrix"
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
        Grid {
            columns: 6; spacing: 1
            Repeater {
                model: root.matrixBits
                Rectangle {
                    required property int index
                    required property int modelData
                    width: 2; height: 2
                    color: modelData === 0 ? "transparent"
                         : index === 5 ? root.accentColor
                         : root.barColor
                }
            }
        }
        Text {
            visible: root.showLabel
            anchors.verticalCenter: parent.verticalCenter
            text: root.resolvedLabel
            color: root.labelColor
            font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.letterSpacing: 0.4; font.features: Theme.fontFeatures
            elide: Text.ElideRight
        }
    }

    // ── 3. SERIAL-TAG (bordered nameplate with signal pip) ──
    Rectangle {
        visible: root.stampStyle === "serial-tag"
        anchors.fill: parent
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.7)
        border.width: 1; border.color: Theme.hairline
        Row {
            anchors.centerIn: parent; spacing: 5
            Rectangle { width: 4; height: 4; color: root.accentColor; anchors.verticalCenter: parent.verticalCenter }
            Text {
                id: serialText
                text: root.resolvedLabel
                color: root.barColor
                font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 0.6; font.features: Theme.fontFeatures
            }
        }
    }

    // ── 4. RETICLE (crosshair + caption) ──
    Row {
        id: reticleRow
        visible: root.stampStyle === "reticle"
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
        Item {
            width: 14; height: 14; anchors.verticalCenter: parent.verticalCenter
            Rectangle { anchors.centerIn: parent; width: 10; height: 10; radius: 5; color: "transparent"; border.width: 1; border.color: root.barColor }
            Rectangle { anchors.centerIn: parent; width: 14; height: 1; color: root.accentColor }
            Rectangle { anchors.centerIn: parent; width: 1; height: 14; color: root.accentColor }
        }
        Text {
            visible: root.showLabel
            anchors.verticalCenter: parent.verticalCenter
            text: root.resolvedLabel
            color: root.labelColor
            font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 0.5; font.features: Theme.fontFeatures
        }
    }

    // ── 5. CUSTOM-TEXT (clean bracketed monospace stamp) ──
    Text {
        id: customText
        visible: root.stampStyle === "custom-text"
        anchors.verticalCenter: parent.verticalCenter
        text: "[ " + root.resolvedLabel + " ]"
        color: root.barColor
        font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 0.7; font.features: Theme.fontFeatures
    }
}
