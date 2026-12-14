pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../../inkfx"

// ClockOrbFace — Arrival Monolith C-ring clock wired to live Matugen wallpaper pigment.
Item {
    id: face
    property var host: null
    readonly property real orbSize: Math.max(38, Math.min(68, height - 16))

    RowLayout {
        anchors.fill: parent
        spacing: Math.max(8, Math.round(face.width * 0.04))

        Item {
            Layout.preferredWidth: face.orbSize
            Layout.preferredHeight: face.orbSize
            Layout.alignment: Qt.AlignVCenter
            InkOrb {
                cx: face.orbSize / 2
                cy: face.orbSize / 2
                orbR: face.orbSize * 0.38
                time: 2.0
                wallTex: face.host ? face.host.wallTex : null
                interactive: true
                visible: GraphicsInfo.api !== GraphicsInfo.Software
            }
            Rectangle {
                anchors.centerIn: parent
                width: Math.round(face.orbSize * 0.72)
                height: width
                radius: width / 2
                color: "transparent"
                border.width: 2
                border.color: face.host ? face.host.accentPrimary : Theme.prismPrimary
                visible: GraphicsInfo.api === GraphicsInfo.Software
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 2
            Text {
                Layout.fillWidth: true
                text: face.host ? face.host.timeStr : ""
                color: Theme.text
                font { family: Theme.fontDisplay; pixelSize: Theme.sizeXl; weight: Font.DemiBold; features: Theme.fontFeatures }
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                text: face.host ? face.host.dateStr : ""
                color: face.host ? face.host.accentPrimary : Theme.textSecondary
                font { family: Theme.fontMono; pixelSize: Theme.sizeSm; features: Theme.fontFeatures; weight: Font.Bold }
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                visible: face.height >= 92
                text: face.host ? face.host.battText : ""
                color: Theme.muted
                font { family: Theme.fontMono; pixelSize: Theme.sizeXs; features: Theme.fontFeatures }
                elide: Text.ElideRight
            }
        }
    }
}
