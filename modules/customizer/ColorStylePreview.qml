pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services
import "../../services/theme/Contrast.js" as Contrast
import "../../components/FileUrl.js" as FileUrl

// Both samples use the same material and wallpaper coordinates. Only the edge changes.
Item {
    id: preview
    property string styleName: Theme.colorStyle
    property string optics: ShellState.theme.glassOptics || "refract"
    readonly property var plan: Theme.stylePlan(styleName)
    readonly property var ramp: plan.ramp || Theme.chassis
    readonly property var accents: plan.accents || ({})
    readonly property color baseInk: Theme.q(ramp[0])
    readonly property color typeInk: Theme.q(Contrast.floorColor(Theme._text, ramp, 4.5))
    readonly property color focusInk: Theme.q(Contrast.floorColor(accents.signal || Theme.signal, ramp, 4.5))
    readonly property color first: accents.primary ? Theme.q(accents.primary) : Theme.prismPrimary
    readonly property color second: accents.secondary ? Theme.q(accents.secondary) : Theme.prismSecondary
    readonly property color third: accents.tertiary ? Theme.q(accents.tertiary) : Theme.prismTertiary
    Layout.fillWidth: true
    implicitHeight: 104
    clip: true
    Rectangle { anchors.fill: parent; color: Theme.elevated }
    Image {
        anchors.fill: parent
        sourceSize: Qt.size(preview.width, preview.height)
        source: preview.visible ? FileUrl.of(WallpaperService.current) : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    Repeater {
        model: 2
        AdaptiveContainer {
            id: sample
            required property int index
            width: Math.max(0, Math.floor((preview.width - 30) / 2))
            height: preview.height - 24
            x: 10 + index * (width + 10); y: 12
            radius: Theme.corner(12)
            borderMode: index === 0 ? "hairline" : "none"
            borderSize: 1
            strokeColor: Qt.rgba(preview.first.r, preview.first.g, preview.first.b, 0.76)
            fillMode: "glass"
            fillColor: Qt.rgba(preview.baseInk.r, preview.baseInk.g, preview.baseInk.b, 0.8)
            finishStyle: preview.styleName
            optics: preview.optics
            sheenA: preview.first; sheenB: preview.second; sheenC: preview.third
            prismBevel: true
            glassRefract: true
            refractScreen: Qt.size(preview.width, preview.height)
            prismWindowOrigin: {
                const p = preview.mapToItem(null, 0, 0)
                return Qt.point(-p.x, -p.y)
            }
            Column {
                anchors.centerIn: parent
                spacing: 6
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: sample.index === 0 ? qsTr("BORDER") : qsTr("BORDERLESS")
                    font { family: Theme.fontMono; pixelSize: Theme.sizeRead; weight: Font.Bold; letterSpacing: 0.8 }
                    color: preview.typeInk
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4
                    Repeater {
                        model: [preview.focusInk, preview.first, preview.second, preview.third]
                        Rectangle {
                            required property color modelData
                            width: Math.max(4, Math.min(20, (sample.width - 36) / 4))
                            height: 12; radius: Theme.corner(3)
                            color: modelData
                        }
                    }
                }
            }
        }
    }
}
