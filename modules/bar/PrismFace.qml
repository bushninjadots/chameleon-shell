pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../../components/PlainWords.js" as Plain
import "SideFit.js" as SideFit

// PrismFace — one face of the prism island (chameleon-66b): a name tag and a row of ordinary bar modules
// (BarModuleSlot, so modules, overrides, failure tags and popouts behave as in any section).
// PrismStrip places it: rel = degrees away from the front, apo = the prism's apothem. A face turned away is hidden,
// which also drops its modules from BarPopoutStage.triggerAt (it skips invisible triggers).
Item {
    id: face
    required property var barWin
    required property var spec               // { name, keys }
    property string section: "center"       // the bar section its modules report (a wing: "left" / "right")
    property real rel: 0
    property real apo: 0
    property real tilt: 0
    property var flash: null                 // PrismFlash, on the front face only: its module pops in beside the others
    property bool showTag: true
    property bool sheen: true
    signal nextFace()
    // a wing with less room than its modules need: those at its inner end go behind +N, like a bar section's (BarSection)
    property real budget: -1
    readonly property real tagW: hasTag ? tag.implicitWidth + 12 : 0
    property int slotsRev: 0      // as BarSection.slotsRev
    function recount() { slotsRev++ }
    readonly property var _all: {
        const widths = {}
        let w = 0, n = 0
        for (let i = 0; face.slotsRev >= 0 && i < rep.count; i++) {
            const it = rep.itemAt(i)
            if (!it) continue
            const mw = it.measuredW
            widths[it.modelData] = mw
            if (mw > 0.5) { w += mw; n++ }
        }
        return { widths: widths, full: w + Math.max(0, n - 1) * row.spacing }
    }
    property real cachedFull: 0
    readonly property real fullW: live ? tagW + _all.full : cachedFull
    onFullWChanged: if (live && _all.full > 0) cachedFull = fullW
    readonly property bool trimStart: section === "right"
    readonly property string hiddenList: budget < 0 || Ui.editMode ? "" : SideFit.hidden(keyList, _all.widths, budget - tagW, row.spacing, 28 + row.spacing, trimStart).join(",")
    readonly property var hiddenKeys: hiddenList ? hiddenList.split(",") : []
    readonly property var keyList: face.live && face.spec && face.spec.keys && face.spec.keys.length > 0 ? face.spec.keys : []   // QVariantList: no Array.isArray
    readonly property int swapAt: {
        if (!flash || flash.key === "" || keyList.length === 0) return -1
        for (let i = 0; i < keyList.length; i++) if (keyList[i] === flash.key && hiddenKeys.indexOf(flash.key) < 0) return i   // held here: that module nods
        return -1
    }
    readonly property bool adding: flash !== null && flash.key !== "" && swapAt < 0      // not here: it flips in at the end
    // modules load while the face is near the front and unload after 30 s away (3 s at startup, once every face
    // has been measured); the last width is kept so the prism and its neighbours keep their size meanwhile
    property bool near: true
    property bool live: true
    property bool measured: false
    property real cachedW: 0
    // the event's module makes its room while it turns (PrismFlash.outA), so the island widens instead of jumping
    readonly property real extraRoom: adding && extra.item ? Math.min(1, Math.abs(flash.outA) / 90) : 0
    readonly property real measuredW: (hasTag ? tag.implicitWidth + 12 : 0) + row.implicitWidth + extraRoom * (extra.width + row.spacing)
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
    readonly property bool hasTag: face.showTag && tag.text !== ""
    readonly property real contentW: live ? measuredW : cachedW

    visible: facing > 0.02
    z: facing
    Accessible.role: Accessible.Grouping
    Accessible.name: tag.text
    transform: [
        // a close eye (distanceToPlane, Qt 6.11+) so the roll reads as a solid block, like the browser lab's CSS
        // perspective; Qt's default 1024 px eye makes a bar-height face look merely squashed
        Rotation { origin.x: face.width / 2; origin.y: face.height / 2; axis { x: 1; y: 0; z: 0 } angle: -face.rel; distanceToPlane: Math.max(48, face.height * 2.6) },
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
            text: { const n = String((face.spec && face.spec.name) || ""); return ShellState.barValue(face.barWin.barId, "barWords") === "capitals" ? n : Plain.say(n) }
            color: tagMa.containsMouse ? Theme.text : Theme.textSecondary
            font.family: Theme.font
            font.pixelSize: Theme.sizeXs
            font.weight: Font.DemiBold
            font.letterSpacing: 1.2
            Accessible.ignored: true
            MouseArea {
                id: tagMa
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: face.nextFace()
            }
        }
        Row {
            id: row
            x: face.hasTag ? tag.implicitWidth + 12 : 0
            height: parent.height
            spacing: 10
            OverflowBadge {
                barWin: face.barWin; hiddenKeys: face.trimStart ? face.hiddenKeys : []; sectionPrefix: face.section; enabledTrigger: !Ui.editMode
                anchors.verticalCenter: parent.verticalCenter
            }
            Repeater {
                id: rep
                onItemAdded: Qt.callLater(face.recount)
                model: face.keyList
                Item {
                    id: cell
                    required property string modelData
                    required property int index
                    readonly property bool swapping: face.swapAt === index
                    readonly property bool cardUp: swapping && face.flash.inA < 89.5
                    width: cardUp && card.item ? card.item.width : slot.width
                    height: row.height
                    readonly property real measuredW: slot.measuredW
                    visible: !slot.overflowHidden
                    BarModuleSlot {
                        id: slot
                        overflowHidden: face.hiddenKeys.indexOf(cell.modelData) >= 0
                        barWin: face.barWin
                        key: cell.modelData
                        section: face.section
                        anchors.verticalCenter: parent.verticalCenter
                        opacity: cell.swapping && face.flash.outA >= 89.5 ? 0 : 1
                        transform: Rotation { origin.x: slot.width / 2; origin.y: slot.height / 2; axis { x: 1; y: 0; z: 0 } angle: cell.swapping ? face.flash.outA : 0; distanceToPlane: face.flash ? face.flash.eye : 120 }
                    }
                    Loader {   // the event's module, turning in where the slot's own module turned away
                        id: card
                        active: cell.swapping
                        anchors.verticalCenter: parent.verticalCenter
                        opacity: cell.cardUp ? 1 : 0
                        transform: Rotation { origin.x: card.width / 2; origin.y: card.height / 2; axis { x: 1; y: 0; z: 0 } angle: face.flash ? face.flash.inA : 90; distanceToPlane: face.flash ? face.flash.eye : 120 }
                        sourceComponent: BarModuleSlot { barWin: face.barWin; key: face.flash ? face.flash.key : ""; section: face.section }
                    }
                }
            }
            OverflowBadge {
                barWin: face.barWin; hiddenKeys: face.trimStart ? [] : face.hiddenKeys; sectionPrefix: face.section; enabledTrigger: !Ui.editMode
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        Loader {   // the event's module, added for a moment beside everything else on the face (nothing is replaced)
            id: extra
            active: face.adding
            visible: face.adding && face.flash.inA < 89.5
            x: row.x + row.implicitWidth + face.extraRoom * row.spacing
            anchors.verticalCenter: parent.verticalCenter
            transform: Rotation { origin.x: extra.width / 2; origin.y: extra.height / 2; axis { x: 1; y: 0; z: 0 } angle: face.flash ? face.flash.inA : 90; distanceToPlane: face.flash ? face.flash.eye : 120 }
            sourceComponent: BarModuleSlot { barWin: face.barWin; key: face.flash ? face.flash.key : ""; section: face.section }
        }
    }
    // directional glass sheen sweeping across the face as it rotates (machined drum feel)
    Rectangle {
        anchors.fill: parent
        visible: face.sheen && Math.abs(Math.sin(face.relRad)) > 0.04
        opacity: Math.abs(Math.sin(face.relRad)) * 0.22
        Accessible.ignored: true
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: face.rel > 0 ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.55) : "transparent" }
            GradientStop { position: 0.5; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08) }
            GradientStop { position: 1.0; color: face.rel < 0 ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.55) : "transparent" }
        }
    }
    // turning away darkens the face, like light falling off a side of the prism
    Rectangle {
        anchors.fill: parent
        color: Theme.base
        opacity: (1 - Math.max(0, face.facing)) * 0.85
        visible: opacity > 0.01
    }
    // lit edges: the edge turning toward you catches light while the face rolls (the cube's corners)
    Rectangle {
        width: face.width; height: 1
        y: face.rel > 0 ? face.height - 1 : 0
        color: Theme.text
        opacity: 0.4 * Math.abs(Math.sin(face.relRad))
        visible: opacity > 0.02
        Accessible.ignored: true
    }
}
