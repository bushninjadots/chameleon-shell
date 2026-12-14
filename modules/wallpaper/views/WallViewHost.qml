pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// WallViewHost — lazy spatial switcher mounting one of the 7 skwd-style views inside InkplateStage.
Item {
    id: root
    clip: true
    required property string viewMode
    required property var modelList
    required property int curIdx
    required property var stars
    required property real applyPulse
    required property var viewCfg
    property var hslMap: ({})
    property string wallRootDir: WallpaperService.dir

    signal selected(int index, int dir)
    signal applied(int index)

    readonly property bool moving: Boolean(viewLoader.item && viewLoader.item.moving)

    function step(dx, dy) {
        if (viewLoader.item && typeof viewLoader.item.step === "function") viewLoader.item.step(dx, dy)
    }

    function handleBack() {
        if (viewLoader.item && typeof viewLoader.item.handleBack === "function") return Boolean(viewLoader.item.handleBack())
        return false
    }

    function activateCurrent() {
        if (viewLoader.item && typeof viewLoader.item.activateCurrent === "function") { viewLoader.item.activateCurrent(); return true }
        return false
    }

    Loader {
        id: viewLoader
        anchors.fill: parent
        sourceComponent: (root.viewMode === "slices" || root.viewMode === "depth") ? slicesDepthComp
                       : (root.viewMode === "hex" || root.viewMode === "wall") ? hexWallComp
                       : (root.viewMode === "sandy" || root.viewMode === "hand") ? sandyHandComp
                       : root.viewMode === "collection" ? collectionComp
                       : null
    }

    Component {
        id: slicesDepthComp
        SlicesDepthView {
            mode: root.viewMode
            modelList: root.modelList
            curIdx: root.curIdx
            stars: root.stars
            applyPulse: root.applyPulse
            viewCfg: (root.viewCfg && root.viewCfg[root.viewMode]) || ({})
            onSelected: (i, d) => root.selected(i, d)
            onApplied: i => root.applied(i)
        }
    }

    Component {
        id: hexWallComp
        HexWallView {
            mode: root.viewMode
            modelList: root.modelList
            curIdx: root.curIdx
            stars: root.stars
            applyPulse: root.applyPulse
            viewCfg: (root.viewCfg && root.viewCfg[root.viewMode]) || ({})
            onSelected: (i, d) => root.selected(i, d)
            onApplied: i => root.applied(i)
        }
    }

    Component {
        id: sandyHandComp
        SandyHandView {
            mode: root.viewMode
            modelList: root.modelList
            curIdx: root.curIdx
            stars: root.stars
            applyPulse: root.applyPulse
            viewCfg: (root.viewCfg && root.viewCfg[root.viewMode]) || ({})
            onSelected: (i, d) => root.selected(i, d)
            onApplied: i => root.applied(i)
        }
    }

    Component {
        id: collectionComp
        CollectionView {
            modelList: root.modelList
            curIdx: root.curIdx
            stars: root.stars
            applyPulse: root.applyPulse
            viewCfg: (root.viewCfg && root.viewCfg.collection) || ({})
            hslMap: root.hslMap
            wallRootDir: root.wallRootDir
            onSelected: (i, d) => root.selected(i, d)
            onApplied: i => root.applied(i)
        }
    }
}
