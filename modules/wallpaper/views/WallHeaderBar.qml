pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import ".."
import "WallViewSchema.js" as WVS

// WallHeaderBar — the switcher's top rows, shared by every view: what to show, which view, the order, and Options.
ColumnLayout {
    id: root
    required property string viewMode
    required property bool whActive
    required property bool showStars
    required property int starCount
    required property string searchQuery
    required property bool optionsOpen
    required property bool settingsOpen
    required property bool expandedPreview
    property var viewCfg: ({})

    readonly property alias searchField: searchField
    readonly property alias whBar: whBar
    readonly property alias optionsChip: optionsChip
    readonly property bool roomy: width >= 60 * Theme.sizeRead * 1.45      // room for the row labels
    function focusSearch() { if (root.whActive) whBar.focusSearch(); else searchField.forceActiveFocus() }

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
    signal optionsClicked()
    signal randomClicked()
    signal importClicked()
    signal viewSettingChanged(string viewKey, string propKey, var value)
    signal colorPicked(int colorIdx)
    signal returnFocusRequested()

    spacing: 6

    component Chip: Rectangle {
        id: pc
        property string text: ""; property string labelName: ""; property string hint: ""; property bool active: false; signal clicked()
        implicitWidth: pLbl.implicitWidth + 14; implicitHeight: 24; radius: Theme.corner(3); activeFocusOnTab: true
        Accessible.role: Accessible.Button; Accessible.name: pc.labelName || pc.text; Accessible.description: pc.hint; Accessible.onPressAction: pc.clicked()
        color: pc.active ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16) : (pm.containsMouse ? Theme.elevated : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72))
        border.width: 1; border.color: pc.active ? Theme.signal : (pm.containsMouse ? Theme.signal : Theme.outline)
        FocusRing { shown: pc.activeFocus; controlRadius: Theme.corner(3) }
        Text { id: pLbl; anchors.centerIn: parent; text: pc.text; color: pc.active ? Theme.signal : Theme.text; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: pc.active ? Font.DemiBold : Font.Medium } }
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pc.clicked() }
        Keys.onSpacePressed: pc.clicked(); Keys.onReturnPressed: pc.clicked(); Keys.onEnterPressed: pc.clicked()
        Loader { active: pc.hint !== "" && pm.containsMouse; sourceComponent: ChameleonTooltip { parent: pc; visible: true; text: pc.hint; width: Math.min(280, implicitWidth) } }
    }
    RowLayout {
        Layout.fillWidth: true; Layout.preferredHeight: 26; spacing: 6
        Rectangle { Layout.preferredWidth: 16; Layout.preferredHeight: 16; radius: 8; color: "transparent"; border.width: 2; border.color: Theme.signal; Rectangle { anchors.centerIn: parent; width: 5; height: 5; radius: 2.5; color: Theme.signal } }
        Text { text: qsTr("Wallpapers"); color: Theme.text; font { family: Theme.fontDisplay; pixelSize: Theme.sizeLg; weight: Font.DemiBold } }
        Chip { text: qsTr("All"); hint: qsTr("Every picture in ~/Pictures/Wallpapers"); active: !root.whActive && !root.showStars; onClicked: root.showAllClicked() }
        Chip { text: qsTr("★ Starred %1").arg(root.starCount); hint: qsTr("Only the ones you starred. F stars the picked one."); active: !root.whActive && root.showStars; onClicked: root.showStarsClicked() }
        Chip { text: qsTr("Wallhaven"); hint: qsTr("Search wallhaven.cc and download from there"); active: root.whActive; onClicked: root.toggleWallhavenClicked() }
        Item { Layout.fillWidth: true }
        Rectangle {
            visible: !root.whActive          // Wallhaven has its own search below
            Layout.preferredWidth: 184; Layout.preferredHeight: 24; radius: Theme.corner(3)
            color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.82)
            border.width: 1; border.color: searchField.activeFocus ? Theme.signal : Theme.outline
            TextInput {
                id: searchField; anchors { fill: parent; leftMargin: 8; rightMargin: 8 } verticalAlignment: TextInput.AlignVCenter; clip: true
                color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeRead }
                Component.onCompleted: text = root.searchQuery      // a new view builds a new header: keep showing the search that is on
                onTextChanged: root.searchEdited(text)
                Keys.onReturnPressed: root.searchAccepted(); Keys.onDownPressed: root.searchDown()
                Accessible.role: Accessible.EditableText; Accessible.name: qsTr("Search wallpapers")
                Text { anchors.verticalCenter: parent.verticalCenter; visible: searchField.text.length === 0; text: qsTr("Search names…"); color: Theme.muted; font: searchField.font }
            }
        }
        Chip { text: qsTr("Edit in Studio"); hint: qsTr("Opens the picked picture in the Wallpaper Studio"); onClicked: root.studioClicked() }
        Chip { text: "✕"; hint: qsTr("Close (Esc)"); labelName: qsTr("Close wallpaper switcher"); onClicked: root.closeClicked() }
    }

    RowLayout {
        visible: !root.expandedPreview
        Layout.fillWidth: true; Layout.preferredHeight: 24; spacing: 4
        WallRowLabel { visible: root.roomy; text: qsTr("View") }
        ChameleonSelect {
            id: viewPick
            Layout.preferredWidth: Math.round(11 * Theme.sizeRead); Layout.preferredHeight: 24
            model: WVS.MODES.map(m => WVS.MODE_META[m].label)
            currentIndex: WVS.MODES.indexOf(root.viewMode)
            Accessible.name: qsTr("View"); Accessible.description: WVS.MODE_META[root.viewMode]?.hint ?? ""
            onActivated: i => { root.returnFocusRequested(); root.viewSelected(WVS.MODES[i]) }
            ChameleonTooltip { visible: viewPick.hovered && !viewPick.listOpen; text: qsTr("%1. V takes the next view.").arg(viewPick.Accessible.description); width: Math.min(280, implicitWidth) }
        }
        Rectangle { visible: !root.whActive; Layout.preferredWidth: 1; Layout.preferredHeight: 14; Layout.leftMargin: 4; Layout.rightMargin: 4; color: Theme.hairline }
        WallRowLabel { visible: root.roomy && !root.whActive; text: qsTr("Order") }
        Repeater {
            model: root.whActive ? [] : [{ v: "newest", t: qsTr("Newest"), h: qsTr("Last added first") }, { v: "name", t: qsTr("Name"), h: qsTr("A to Z") }, { v: "color", t: qsTr("Color"), h: qsTr("By main color, with a row to pick one") }]
            Chip {
                id: oc
                required property var modelData
                text: modelData.t; hint: modelData.h
                active: WallpaperService.sortMode === modelData.v
                onClicked: root.sortSelected(oc.modelData.v)
            }
        }
        Item { Layout.fillWidth: true }
        Chip { visible: root.viewMode !== "darkroom"; text: qsTr("Adjust view"); hint: qsTr("Size, spacing and shape of this view (G)"); active: root.settingsOpen; onClicked: root.toggleSettingsClicked() }
        Chip { id: optionsChip; text: root.optionsOpen ? qsTr("Options ▴") : qsTr("Options ▾"); labelName: qsTr("Options"); hint: root.optionsOpen ? "" : qsTr("Change effect, trying on the desktop, and more (O)"); active: root.optionsOpen; onClicked: root.optionsClicked() }
        Chip { text: qsTr("Random"); hint: qsTr("Pick any picture (R)"); onClicked: root.randomClicked() }
        Chip { text: qsTr("+ Import"); hint: qsTr("Copy pictures into your wallpaper folder"); onClicked: root.importClicked() }
    }

    RowLayout {
        visible: !root.expandedPreview && (root.viewMode === "wall" || root.viewMode === "hex" || root.viewMode === "hand")
        Layout.fillWidth: true; Layout.preferredHeight: 22; spacing: 4
        WallRowLabel { visible: true; text: root.viewMode === "wall" ? qsTr("Layout") : root.viewMode === "hex" ? qsTr("Shape") : qsTr("Card edge") }
        Repeater {
            model: root.viewMode === "wall" ? WVS.optionsFor("wall", "gridLayout") : root.viewMode === "hex" ? WVS.optionsFor("hex", "hexShape") : WVS.optionsFor("hand", "handCut")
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
        WallRowLabel { visible: root.viewMode === "hex"; text: qsTr("Curve") }
        Repeater {
            model: root.viewMode === "hex" ? WVS.optionsFor("hex", "curve") : []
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

    RowLayout {
        visible: !root.whActive && WallpaperService.sortMode === "color" && !root.expandedPreview
        spacing: 10
        WallColorRow { onPicked: c => root.colorPicked(c); onEscapePressed: root.returnFocusRequested() }
        WallRowLabel { visible: WallpaperService.indexing; text: qsTr("Reading colors, %1 of %2").arg(WallpaperService.indexDone).arg(WallpaperService.indexTotal) }
    }
    WallhavenBar { id: whBar; roomy: true; visible: root.whActive && !root.expandedPreview; onReturnFocus: root.returnFocusRequested() }
}
