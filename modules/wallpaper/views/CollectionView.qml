pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "WallViewSchema.js" as WVS
import "WallViewLayout.js" as WVL

// CollectionView — fanned stack cards grouped by folder or hue, drilling cleanly into an opened stack.
Item {
    id: root
    required property var modelList
    required property int curIdx
    required property var stars
    required property real applyPulse
    property var viewCfg: ({})
    property var hslMap: ({})
    property string wallRootDir: WallpaperService.dir

    signal selected(int index, int dir)
    signal applied(int index)

    property string openedId: ""
    property int stackIdx: 0
    property int innerIdx: 0
    readonly property bool moving: false

    readonly property var groups: WVL.buildCollections(modelList, stars, (viewCfg && viewCfg.groupBy) || "folder", wallRootDir, hslMap)
    readonly property var activeGroup: openedId ? (groups.find(g => g.id === openedId) || null) : null
    readonly property real cardSz: Math.max(150, Math.min(290, Number((viewCfg && viewCfg.cardSize) || 210)))
    readonly property real stackGap: Math.max(10, Number((viewCfg && viewCfg.spacing) || 26))
    readonly property real stackTilt: Number((viewCfg && viewCfg.tilt) ?? 7)
    readonly property real cornerR: Number((viewCfg && viewCfg.cornerRadius) ?? 10)

    function handleBack() {
        if (openedId !== "") {
            openedId = ""
            return true
        }
        return false
    }

    function _syncSelectionToOuter(item) {
        if (!item || !modelList) return
        const idx = item.isRemote
            ? modelList.findIndex(x => x.isRemote && x.entry?.id === item.entry?.id)
            : modelList.findIndex(x => x.path === item.path)
        if (idx >= 0) selected(idx, 0)
    }

    function openStack(idx) {
        const g = groups[idx]
        if (!g || !g.items.length) return
        stackIdx = idx
        openedId = g.id
        const cur = _posIn(g)          // the picture you had picked stays picked when this pile holds it
        innerIdx = cur >= 0 ? cur : 0
        if (cur < 0) _syncSelectionToOuter(g.items[0])
    }

    function _posIn(g) {
        const cur = modelList && curIdx >= 0 ? modelList[curIdx] : null
        return cur && g ? g.items.findIndex(x => x === cur || x.path === cur.path) : -1
    }
    // the pick can also move from outside (Random, a new sort, a search): follow it instead of highlighting something else
    function followPick() {
        const inside = _posIn(activeGroup)
        if (inside >= 0) { innerIdx = inside; return }
        const at = groups.findIndex(g => _posIn(g) >= 0)
        if (at < 0) return
        stackIdx = at
        if (openedId !== "") { openedId = groups[at].id; innerIdx = Math.max(0, _posIn(groups[at])) }
    }
    onCurIdxChanged: followPick()
    Component.onCompleted: { followPick(); Qt.callLater(() => stackFlick.positionAt(stackIdx)) }

    function step(dx, dy) {
        if (activeGroup && innerGrid.item) {
            innerGrid.item.step(dx, dy)
            return
        }
        if (!groups.length) return
        const d = (dx || dy || 0)
        if (!d) return
        stackIdx = WVS.wrapIndex(stackIdx + d, groups.length)
        stackFlick.positionAt(stackIdx)
    }

    function activateCurrent() {
        if (activeGroup) {
            const it = activeGroup.items[innerIdx]
            if (it) { _syncSelectionToOuter(it); applied(root.curIdx) }
        } else if (groups.length > 0) {
            openStack(Math.max(0, Math.min(groups.length - 1, stackIdx)))
        }
    }

    onModelListChanged: {
        if (openedId && !groups.some(g => g.id === openedId)) openedId = ""
        if (stackIdx >= groups.length) stackIdx = Math.max(0, groups.length - 1)
        followPick()
    }

    Item {
        id: innerHeader
        visible: root.activeGroup !== null
        anchors { top: parent.top; left: parent.left; right: parent.right; margins: 12 }
        height: visible ? 28 : 0

        Rectangle {
            width: backLbl.implicitWidth + 18; height: 26; radius: Theme.corner(5)
            color: backMa.containsMouse ? Theme.elevated : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.78)
            border.width: 1; border.color: backMa.containsMouse ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
            Text {
                id: backLbl
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: qsTr("← All groups · ") + (root.activeGroup ? root.activeGroup.title + " (" + root.activeGroup.count + ")" : "")
                color: Theme.text
                font { family: Theme.font; pixelSize: Theme.sizeSm; weight: Font.DemiBold }
            }
            MouseArea { id: backMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Back to all groups"); onClicked: root.openedId = "" }
        }
    }

    Loader {
        id: innerGrid
        active: root.activeGroup !== null
        anchors { top: innerHeader.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        sourceComponent: HexWallView {
            mode: "wall"
            modelList: root.activeGroup ? root.activeGroup.items : []
            curIdx: root.innerIdx
            stars: root.stars
            applyPulse: root.applyPulse
            viewCfg: ({ cols: 5, rows: 3, gap: 12, cornerRadius: root.cornerR, cylinderBend: 0.12, flowWave: 0, selectedScale: 1.08 })
            onSelected: i => {
                root.innerIdx = i
                if (root.activeGroup && root.activeGroup.items[i]) root._syncSelectionToOuter(root.activeGroup.items[i])
            }
            onApplied: i => {
                root.innerIdx = i
                if (root.activeGroup && root.activeGroup.items[i]) {
                    root._syncSelectionToOuter(root.activeGroup.items[i])
                    root.applied(root.curIdx)
                }
            }
        }
    }

    ListView {
        id: stackFlick
        visible: root.activeGroup === null
        anchors { fill: parent; topMargin: 24; bottomMargin: 16 }
        orientation: ListView.Horizontal
        spacing: root.stackGap
        clip: true
        leftMargin: Math.max(24, (width - Math.min(width - 48, Math.max(0, root.groups.length * (root.cardSz + root.stackGap) - root.stackGap))) / 2)
        rightMargin: leftMargin
        model: root.groups
        boundsBehavior: Flickable.StopAtBounds

        function positionAt(idx) {
            positionViewAtIndex(idx, ListView.Center)
        }

        delegate: Item {
            id: stackItem
            required property var modelData
            required property int index
            readonly property bool sel: index === root.stackIdx
            width: root.cardSz
            height: Math.min(stackFlick.height, root.cardSz * 1.15)
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined

            Item {
                id: cardsBox
                anchors.centerIn: parent
                width: root.cardSz
                height: Math.round(root.cardSz * 0.72)

                Repeater {
                    model: Math.min(3, stackItem.modelData.covers.length)
                    WallCard {
                        id: coverCard
                        required property int index
                        readonly property int layerOrd: (Math.min(3, stackItem.modelData.covers.length) - 1) - index
                        readonly property real dir: layerOrd === 0 ? 0 : (layerOrd % 2 === 1 ? -1 : 1)
                        anchors.fill: parent
                        z: 10 - layerOrd
                        itemData: stackItem.modelData.covers[layerOrd]
                        selected: stackItem.sel && layerOrd === 0
                        starred: false
                        markInUse: false
                        shapeKind: 0
                        cornerRadius: root.cornerR
                        dimFactor: layerOrd * 0.16
                        applyPulse: layerOrd === 0 ? root.applyPulse : 0
                        sourceSizeW: 300; sourceSizeH: 220
                        transform: [
                            Translate { x: coverCard.dir * (stackMa.containsMouse ? 14 : 8) * coverCard.layerOrd; y: -coverCard.layerOrd * 6; Behavior on x { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } } },
                            Rotation { origin.x: cardsBox.width / 2; origin.y: cardsBox.height * 0.8; angle: coverCard.dir * (root.stackTilt + (stackMa.containsMouse ? 4 : 0)); Behavior on angle { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } } }
                        ]
                    }
                }
            }

            Rectangle {
                anchors { top: cardsBox.bottom; topMargin: 10; horizontalCenter: parent.horizontalCenter }
                width: Math.min(parent.width, infoTxt.implicitWidth + 20)
                height: 24; radius: Theme.corner(5)
                color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.82)
                border.width: 1; border.color: stackItem.sel ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                Text {
                    id: infoTxt
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: stackItem.modelData.title + " · " + stackItem.modelData.count
                    color: stackItem.sel ? Theme.signal : Theme.text
                    width: Math.min(implicitWidth, stackItem.width - 14); elide: Text.ElideRight
                    font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.DemiBold }
                }
            }

            MouseArea {
                id: stackMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button; Accessible.name: qsTr("Open group %1").arg(stackItem.modelData.title)
                onClicked: root.openStack(stackItem.index)
            }
        }
    }
}
