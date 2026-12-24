pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "./views"

// WallStageHeader — the switcher's top rows wired to an InkplateStage, the same for the Preview and the card views.
WallHeaderBar {
    required property var stage
    viewMode: stage.viewMode; viewCfg: stage.viewCfg; whActive: stage.whActive; showStars: stage.showStars; starCount: stage.stars.length
    searchQuery: stage.searchQuery; optionsOpen: stage.optionsOpen; settingsOpen: stage.settingsOpen; expandedPreview: stage.expandedPreview
    onShowAllClicked: { WallhavenService.active = false; stage.showStars = false }
    onShowStarsClicked: { WallhavenService.active = false; stage.showStars = true }
    onToggleWallhavenClicked: { WallhavenService.active = !WallhavenService.active; if (WallhavenService.active && !WallhavenService.items.length) WallhavenService.activate() }
    onSearchEdited: t => { if (stage.searchQuery !== t) stage.searchQuery = t }
    onSearchAccepted: stage.forceActiveFocus()
    onSearchDown: stage.forceActiveFocus()
    onViewSelected: m => stage.setViewMode(m)
    onViewSettingChanged: (m, k, v) => stage.updateViewSetting(m, k, v)
    onToggleSettingsClicked: stage.settingsOpen = !stage.settingsOpen
    onStudioClicked: { const p = stage.curItem && !stage.curItem.isRemote ? stage.curItem.path : ""; stage.dismissRequested(); WallpaperStudioService.openWith("", p) }
    onCloseClicked: stage.dismissRequested()
    onSortSelected: m => stage.setLocalSort(m)
    onOptionsClicked: stage.toggleOptions()
    onRandomClicked: stage.selectRandom()
    onImportClicked: stage.importPictures()
    onColorPicked: c => stage.chooseColor(c)
    onReturnFocusRequested: stage.forceActiveFocus()
}
