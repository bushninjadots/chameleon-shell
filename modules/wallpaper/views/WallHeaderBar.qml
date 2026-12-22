pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import ".."
import "../../../services/wallpaper/WallTransition.js" as WT
import "WallViewSchema.js" as WVS

// WallHeaderBar — shared top chrome for Darkroom and all 7 skwd spatial views.
ColumnLayout {
    id: root
    required property string viewMode
    required property bool whActive
    required property bool showStars
    required property int starCount
    required property string searchQuery
    required property bool livePreview
    required property bool settingsOpen
    required property bool expandedPreview
    property var viewCfg: ({})

    readonly property alias searchField: searchField
    readonly property alias whBar: whBar
    readonly property alias fxBar: fxBar
    readonly property bool backdropOn: String((ShellState.layout || {}).wallBackdrop || "backdrop") !== "transparent"
    function toggleBackdrop() { ShellState.set("layout", "wallBackdrop", root.backdropOn ? "transparent" : "backdrop") }

    signal showAllClicked()
    signal showStarsClicked()
    signal toggleWallhavenClicked()
    signal searchEdited(string text)
    signal searchAccepted()
    signal searchDown()
    signal viewSelected(string mode)
    signal toggleSettingsClicked()
    signal studioClicked()
    signal closeClicked()
    signal sortSelected(string sortMode)
    signal refreshClicked()
    signal toggleLiveClicked()
    signal randomClicked()
    signal importClicked()
    signal viewSettingChanged(string viewKey, string propKey, var value)
    signal colorPicked(int colorIdx)
    signal returnFocusRequested()

    spacing: 6

    component Chip: Rectangle {
        id: pc
        property string text: ""; property string labelName: ""; property bool active: false; signal clicked()
        implicitWidth: pLbl.implicitWidth + 14; implicitHeight: 24; radius: Theme.corner(3); activeFocusOnTab: true
        Accessible.role: Accessible.Button; Accessible.name: pc.labelName || pc.text; Accessible.onPressAction: pc.clicked()
        color: pc.active ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16) : (pm.containsMouse ? Theme.elevated : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72))
        border.width: 1; border.color: pc.active ? Theme.signal : (pm.containsMouse ? Theme.signal : Theme.hairline)
        FocusRing { shown: pc.activeFocus; controlRadius: Theme.corner(3) }
        Text { id: pLbl; anchors.centerIn: parent; text: pc.text; color: pc.active ? Theme.signal : Theme.text; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: pc.active ? Font.DemiBold : Font.Medium } }
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pc.clicked() }
        Keys.onSpacePressed: pc.clicked(); Keys.onReturnPressed: pc.clicked(); Keys.onEnterPressed: pc.clicked()
    }

    RowLayout {
        Layout.fillWidth: true; Layout.preferredHeight: 26; spacing: 6
        Rectangle { Layout.preferredWidth: 16; Layout.preferredHeight: 16; radius: 8; color: "transparent"; border.width: 2; border.color: Theme.signal; Rectangle { anchors.centerIn: parent; width: 5; height: 5; radius: 2.5; color: Theme.signal } }
        Text { text: qsTr("INKPLATE"); color: Theme.text; font { family: Theme.fontDisplay; pixelSize: Theme.sizeLg; weight: Font.DemiBold } }
        Chip { text: qsTr("All"); active: !root.whActive && !root.showStars; onClicked: root.showAllClicked() }
        Chip { text: qsTr("★ %1").arg(root.starCount); active: !root.whActive && root.showStars; onClicked: root.showStarsClicked() }
        Chip { text: qsTr("Wallhaven"); active: root.whActive; onClicked: root.toggleWallhavenClicked() }
        Chip { text: root.backdropOn ? qsTr("BG: BACKGROUND") : qsTr("BG: TRANSPARENT"); labelName: qsTr("Wallpaper switcher background"); active: root.backdropOn; onClicked: root.toggleBackdrop() }
        Item { Layout.fillWidth: true }
        Rectangle {
            Layout.preferredWidth: 184; Layout.preferredHeight: 24; radius: Theme.corner(3)
            color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.82)
            border.width: 1; border.color: searchField.activeFocus ? Theme.signal : Theme.hairline
            TextInput {
                id: searchField; anchors { fill: parent; leftMargin: 8; rightMargin: 8 } verticalAlignment: TextInput.AlignVCenter; clip: true
                color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeRead }
                onTextChanged: root.searchEdited(text)
                Keys.onReturnPressed: root.searchAccepted(); Keys.onDownPressed: root.searchDown()
                Accessible.role: Accessible.EditableText; Accessible.name: qsTr("Search wallpapers")
                Text { anchors.verticalCenter: parent.verticalCenter; visible: searchField.text.length === 0; text: qsTr("Search…"); color: Theme.muted; font: searchField.font }
            }
        }
        Chip { visible: root.viewMode !== "darkroom"; text: qsTr("⚙ VIEW"); active: root.settingsOpen; onClicked: root.toggleSettingsClicked() }
        Chip { text: qsTr("Studio"); onClicked: root.studioClicked() }
        Chip { text: "✕"; labelName: qsTr("Close wallpaper switcher"); onClicked: root.closeClicked() }
    }

    RowLayout {
        visible: !root.expandedPreview
        Layout.fillWidth: true; Layout.preferredHeight: 24; spacing: 4
        Repeater {
            model: WVS.MODES
            Chip {
                id: vc
                required property string modelData
                readonly property var m: WVS.MODE_META[modelData]
                text: m ? m.shortLabel : modelData.toUpperCase()
                active: root.viewMode === modelData
                onClicked: root.viewSelected(vc.modelData)
            }
        }
        Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 14; color: Theme.hairline; opacity: 0.65 }
        Chip { visible: !root.whActive; text: qsTr("Newest"); active: WallpaperService.sortMode === "newest"; onClicked: root.sortSelected("newest") }
        Chip { visible: !root.whActive; text: qsTr("Name"); active: WallpaperService.sortMode === "name"; onClicked: root.sortSelected("name") }
        Chip { visible: !root.whActive; text: qsTr("Color"); active: WallpaperService.sortMode === "color"; onClicked: root.sortSelected("color") }
        Rectangle { visible: !root.whActive; Layout.preferredWidth: 1; Layout.preferredHeight: 14; color: Theme.hairline; opacity: 0.65 }
        Chip { visible: !root.whActive; text: WallpaperService.scanning ? qsTr("SYNCING…") : qsTr("REFRESH"); active: WallpaperService.scanning; onClicked: root.refreshClicked() }
        Chip { text: qsTr("Live"); active: root.livePreview; onClicked: root.toggleLiveClicked() }
        WallEffectBar { id: fxBar; inlineDrawer: false; chipHeight: 24; chipRadius: Theme.corner(3); Layout.preferredWidth: implicitWidth; Layout.alignment: Qt.AlignVCenter }
        Item { Layout.fillWidth: true }
        Chip { text: qsTr("↝ Random"); onClicked: root.randomClicked() }
        Chip { text: qsTr("+ Import"); onClicked: root.importClicked() }
    }

    RowLayout {
        visible: !root.expandedPreview && (root.viewMode === "wall" || root.viewMode === "hex" || root.viewMode === "hand")
        Layout.fillWidth: true; Layout.preferredHeight: 22; spacing: 4
        Text {
            text: root.viewMode === "wall" ? "GRID:" : root.viewMode === "hex" ? "TILE:" : "CUT:"
            color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeXs; weight: Font.Bold }
        }
        Repeater {
            model: root.viewMode === "wall"
                 ? [{ v: "uniform", t: "UNIFORM" }, { v: "brick", t: "BRICK" }, { v: "masonry", t: "MASONRY" }, { v: "justified", t: "JUSTIFIED" }, { v: "editorial", t: "EDITORIAL" }, { v: "cylinder", t: "CYLINDER" }]
                 : root.viewMode === "hex"
                 ? [{ v: "hexagon", t: "HEX" }, { v: "diamond", t: "DIAMOND" }, { v: "rhombus", t: "RHOMBUS" }, { v: "triangle", t: "TRIANGLE" }]
                 : [{ v: "straight", t: "STRAIGHT" }, { v: "slant", t: "SLANT" }, { v: "steep", t: "STEEP" }]
            Chip {
                id: sc
                required property var modelData
                readonly property string propName: root.viewMode === "wall" ? "gridLayout" : root.viewMode === "hex" ? "hexShape" : "handCut"
                readonly property string curVal: String((root.viewCfg && root.viewCfg[root.viewMode] && root.viewCfg[root.viewMode][propName]) || (root.viewMode === "wall" ? "uniform" : root.viewMode === "hex" ? "hexagon" : "straight"))
                text: modelData.t
                active: curVal === modelData.v
                onClicked: root.viewSettingChanged(root.viewMode, propName, modelData.v)
            }
        }
        Rectangle { visible: root.viewMode === "hex"; Layout.preferredWidth: 1; Layout.preferredHeight: 14; color: Theme.hairline; opacity: 0.65 }
        Text { visible: root.viewMode === "hex"; text: "CURVE:"; color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeXs; weight: Font.Bold } }
        Repeater {
            model: root.viewMode === "hex" ? [{ v: "flat", t: "FLAT" }, { v: "arc", t: "ARC" }, { v: "wave", t: "WAVE" }, { v: "s", t: "S" }, { v: "cylinder", t: "CYL" }] : []
            Chip {
                id: cc
                required property var modelData
                readonly property string curVal: String((root.viewCfg && root.viewCfg.hex && root.viewCfg.hex.curve) || "flat")
                text: modelData.t
                active: curVal === modelData.v
                onClicked: root.viewSettingChanged("hex", "curve", modelData.v)
            }
        }
        Item { Layout.fillWidth: true }
    }

    Flow {
        visible: fxBar.open && !root.expandedPreview
        Layout.fillWidth: true; spacing: 4
        Repeater { model: WT.ALL; Chip { required property string modelData; text: WT.LABELS[modelData]; active: WallpaperService.transition === modelData; onClicked: fxBar.choose(modelData) } }
    }
    WallColorRow { visible: !root.whActive && WallpaperService.sortMode === "color" && !root.expandedPreview; onPicked: c => root.colorPicked(c); onEscapePressed: root.returnFocusRequested() }
    WallhavenBar { id: whBar; visible: root.whActive && !root.expandedPreview; onReturnFocus: root.returnFocusRequested() }
}
