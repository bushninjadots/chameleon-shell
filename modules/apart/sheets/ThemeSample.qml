import QtQuick
import qs.services
import qs.components
import "../../../components/Geometry.js" as G

// ThemeSample — a small panel on the Theme layer: the text sizes, the font, the colours, the corners, the border and the glass
// you have now, side by side, at twice their size.
Item {
    id: root
    width: 370; height: body.implicitHeight + 40
    scale: 1.7
    transformOrigin: Item.BottomRight
    component Line: Text { textFormat: Text.PlainText; width: body.width; wrapMode: Text.Wrap; color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeText; features: Theme.fontFeatures } }
    SoftShadow { spec: Shadows.panels.panels ?? null; of: Qt.rect(0, 0, root.width, root.height); radius: plate.effRadius; chamfer: plate.effChamfer }
    AdaptiveContainer {
        id: plate
        anchors.fill: parent
        barId: "top"; edge: "none"; shapeOverride: "inherit"; skewAngle: 0
        radius: Math.min(ShellState.barValue("top", "cornerRadius") || 0, 14); chamfer: Math.min(ShellState.barValue("top", "chamferSize") || 0, 14)
        fillMode: inh("fill", "solid") === "none" ? "glass" : inh("fill", "solid"); borderMode: G.panelBorder(inh("border", "hairline"))
    }
    Column {
        id: body
        x: 20; y: 20; width: root.width - 40; spacing: 12
        Line { text: qsTr("A panel"); font.pixelSize: Theme.sizeTitle; font.weight: Font.Bold }
        Line { text: qsTr("This is how your text, colours, corners and borders look together."); color: Theme.textSecondary }
        Row {
            spacing: 10
            Rectangle {
                width: on.implicitWidth + 28; height: on.implicitHeight + 14; radius: Theme.corner(8); antialiasing: true; color: Theme.signal
                Line { id: on; anchors.centerIn: parent; width: implicitWidth; wrapMode: Text.NoWrap; text: qsTr("Chosen"); color: Theme.base; font.weight: Font.Bold }
            }
            Rectangle {
                width: off.implicitWidth + 28; height: off.implicitHeight + 14; radius: Theme.corner(8); antialiasing: true; color: Theme.elevated; border.width: 1; border.color: Theme.outline
                Line { id: off; anchors.centerIn: parent; width: implicitWidth; wrapMode: Text.NoWrap; text: qsTr("Not chosen") }
            }
        }
        Row { spacing: 8; Repeater { model: [Theme.prismPrimary, Theme.prismSecondary, Theme.prismTertiary, Theme.nominal, Theme.warning]; Rectangle { required property color modelData; width: 26; height: 10; radius: Theme.corner(5); antialiasing: true; color: modelData } } }
    }
}
