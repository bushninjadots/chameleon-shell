pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// PrismFace — one face of the prism island (chameleon-66b): a name tag and a row of ordinary bar modules
// (BarModuleSlot, so modules, overrides, failure tags and popouts behave as in any section).
// PrismStrip places it: rel = degrees away from the front, apo = the prism's apothem. A face turned away is hidden,
// which also drops its modules from BarPopoutStage.triggerAt (it skips invisible triggers).
Item {
    id: face
    required property var barWin
    required property var spec               // { name, keys }
    property real rel: 0
    property real apo: 0
    property real tilt: 0
    // modules load while the face is near the front and unload after 30 s away (3 s at startup, once every face
    // has been measured); the last width is kept so the prism and its neighbours keep their size meanwhile
    property bool near: true
    property bool live: true
    property bool measured: false
    property real cachedW: 0
    readonly property real measuredW: (hasTag ? tag.implicitWidth + 12 : 0) + row.implicitWidth
    onMeasuredWChanged: if (live && row.implicitWidth > 0) cachedW = measuredW
    onNearChanged: if (near) { live = true; release.stop() } else release.restart()
    Timer {
        id: release
        interval: face.measured ? 30000 : 3000
        running: !face.near
        onTriggered: { face.measured = true; if (!face.near) face.live = false }
    }
    readonly property real relRad: rel * Math.PI / 180
    readonly property real facing: Math.cos(relRad)
    readonly property bool hasTag: tag.text !== ""
    readonly property real contentW: live ? measuredW : cachedW

    visible: facing > 0.02
    z: facing
    Accessible.role: Accessible.Grouping
    Accessible.name: tag.text
    transform: [
        Rotation { origin.x: face.width / 2; origin.y: face.height / 2; axis { x: 1; y: 0; z: 0 } angle: -face.rel },
        Translate { y: face.apo * Math.sin(face.relRad) },
        Rotation { origin.x: face.width / 2; origin.y: face.height / 2; axis { x: 0; y: 1; z: 0 } angle: face.tilt }
    ]

    Item {
        x: Math.round((face.width - face.contentW) / 2)
        width: face.contentW
        height: face.height
        Text {
            id: tag
            visible: face.hasTag
            anchors.verticalCenter: parent.verticalCenter
            text: String((face.spec && face.spec.name) || "")
            color: Theme.textSecondary
            font.family: Theme.font
            font.pixelSize: Theme.sizeXs
            font.weight: Font.DemiBold
            font.letterSpacing: 1.2
            Accessible.ignored: true
        }
        Row {
            id: row
            x: face.hasTag ? tag.implicitWidth + 12 : 0
            height: parent.height
            spacing: 10
            Repeater {
                model: face.live && face.spec && face.spec.keys && face.spec.keys.length > 0 ? face.spec.keys : []   // QVariantList: no Array.isArray
                BarModuleSlot {
                    required property string modelData
                    barWin: face.barWin
                    key: modelData
                    section: "center"
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                }
            }
        }
    }
    // turning away darkens the face, like light falling off a side of the prism
    Rectangle {
        anchors.fill: parent
        color: Theme.base
        opacity: (1 - Math.max(0, face.facing)) * 0.85
        visible: opacity > 0.01
    }
}
