pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "./views"

// WallSpatial — every card view (all but Preview): header on top, the cards, the bar with Apply below, and the Adjust panel.
Item {
    id: root
    required property var stage
    readonly property alias hdr: spHdr
    readonly property alias viewHost: viewHost
    opacity: stage.openT
    Rectangle {
        anchors { top: parent.top; left: parent.left; right: parent.right; margins: 12 }
        height: spHdr.implicitHeight + 16; radius: Theme.corner(8); color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(0.84, Theme.glassFloor)); border.width: 1; border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16); z: 10
        MouseArea { anchors.fill: parent }
        WallStageHeader { id: spHdr; stage: root.stage; anchors { fill: parent; margins: 10; topMargin: 8; bottomMargin: 8 } }
    }
    WallViewHost { id: viewHost; viewMode: root.stage.viewMode; modelList: root.stage.filteredList; curIdx: root.stage.curIdx; stars: root.stage.stars; applyPulse: root.stage.applyPulse; viewCfg: root.stage.viewCfg; hslMap: WallpaperService.hsl
        anchors { top: parent.top; topMargin: spHdr.implicitHeight + 36; bottom: dock.top; bottomMargin: 10; left: parent.left; right: drawer.visible ? drawer.left : parent.right; leftMargin: 12; rightMargin: 12 }
        onSelected: (i, d) => { root.stage.forceActiveFocus(); if (i !== root.stage.curIdx && root.stage.filteredList[i]) root.stage._syncSelection(i, d) }
        onApplied: i => { root.stage.forceActiveFocus(); if (root.stage.filteredList[i]) { root.stage._syncSelection(i, 0); root.stage.applyCurrent() } }
    }
    Text { anchors.centerIn: viewHost; text: root.stage.emptyText; textFormat: Text.PlainText; color: Theme.textSecondary; font { family: Theme.font; pixelSize: Theme.sizeLg } }
    WallViewSettings { id: drawer; z: 12; viewMode: root.stage.viewMode; viewCfg: root.stage.viewCfg; open: root.stage.settingsOpen; height: Math.min(implicitHeight, viewHost.height)
        anchors { right: parent.right; rightMargin: 12; verticalCenter: viewHost.verticalCenter }
        onSettingChanged: (m, k, v) => root.stage.updateViewSetting(m, k, v); onResetRequested: m => root.stage.resetViewSetting(m); onPremadeSelected: p => root.stage.applyPremade(p)
        onImportedSkwd: (cfg, am) => { root.stage.viewCfg = cfg; root.stage.savePrefs(); if (am && am !== "darkroom") root.stage.setViewMode(am) }
        onCloseRequested: root.stage.settingsOpen = false
    }
    WallSpatialDock { id: dock; z: 10; currentNumber: root.stage.curIdx + 1; totalCount: root.stage.filteredList.length; titleText: root.stage.curItem ? root.stage.curItem.title : ""; dimensionsText: root.stage.sizeText; paletteColors: root.stage.curItem ? root.stage.activePalette : []; canStar: !root.stage.whActive && root.stage.curItem !== null; starred: !root.stage.whActive && root.stage.curItem !== null && root.stage.stars.indexOf(root.stage.curItem.path) >= 0; outputTarget: root.stage.targetOutput; fitMode: root.stage.fitMode; hasSelection: root.stage.curItem !== null; statusText: root.stage.statusLine; onStarToggled: root.stage.toggleStar()
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 12 }
        onOutputChangedTo: o => root.stage.setOutput(o)
        onFitChangedTo: f => root.stage.setFit(f)
        onApplyRequested: root.stage.applyCurrent()
    }
}
