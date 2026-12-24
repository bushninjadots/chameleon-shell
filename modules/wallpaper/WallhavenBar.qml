pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// WallhavenBar — compact search, sort, purity (SFW/SKETCHY/NSFW), and masked API-key bar for Wallhaven mode.
Column {
    id: root
    signal returnFocus()
    readonly property bool textFocused: searchIn.activeFocus || keyIn.activeFocus
    property bool showKey: false
    property bool roomy: false                 // the big switcher has room for normal-sized controls; the bottom strip has not
    readonly property int rowH: roomy ? 24 : 18
    readonly property int textSize: roomy ? Theme.sizeRead : Theme.sizeXs
    function focusSearch() { searchIn.forceActiveFocus() }
    spacing: 4

    component Chip: Rectangle {
        radius: Theme.corner(4)
        id: chip
        property alias text: chipT.text
        property bool on: false
        property color accent: Theme.signal
        signal clicked()
        width: chipT.implicitWidth + (root.roomy ? 14 : 10); height: root.rowH
        color: chip.on ? chip.accent : (cm.containsMouse ? Theme.elevated : "transparent")
        border.width: chip.on ? 0 : 1
        border.color: cm.containsMouse ? chip.accent : Theme.hairline
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: chip.text
        Keys.onReturnPressed: chip.clicked()
        Keys.onSpacePressed: chip.clicked()
        Text {
            id: chipT; anchors.centerIn: parent
            color: chip.on ? Theme.base : (cm.containsMouse ? Theme.text : Theme.muted)
            font.family: Theme.font; font.pixelSize: root.textSize; font.weight: Font.Bold
        }
        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: chip.clicked() }
    }

    component Status: Text {
        text: WallhavenService.downloadingId !== "" ? qsTr("Downloading %1…").arg(WallhavenService.downloadingId)
            : WallhavenService.loading ? qsTr("Searching…") : WallhavenService.error !== "" ? "[!] " + WallhavenService.error : ""
        color: WallhavenService.error !== "" ? Theme.warning : Theme.signal
        textFormat: Text.PlainText; elide: Text.ElideRight
        font.family: Theme.font; font.pixelSize: root.textSize; font.weight: Font.Bold
    }

    Row {
        id: topRow
        spacing: 4
        height: root.rowH + 2

        Rectangle {
            radius: Theme.corner(4)
            width: 170; height: root.rowH
            color: Theme.base
            border.width: 1
            border.color: searchIn.activeFocus ? Theme.signal : Theme.hairline
            clip: true
            TextInput {
                id: searchIn
                anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.text; selectionColor: Theme.signal; selectedTextColor: Theme.base
                font.family: Theme.font; font.pixelSize: root.textSize
                Accessible.role: Accessible.EditableText
                Accessible.name: "Wallhaven search query"
                Component.onCompleted: text = WallhavenService.query
                onAccepted: { WallhavenService.setQuery(text); root.returnFocus() }
                Keys.onEscapePressed: e => { e.accepted = true; root.returnFocus() }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter; leftPadding: 6
                visible: searchIn.text.length === 0 && !searchIn.activeFocus
                text: qsTr("Search Wallhaven…")
                color: Theme.muted; font.family: Theme.font; font.pixelSize: root.textSize
            }
        }
        Chip { text: qsTr("Go"); on: false; onClicked: { WallhavenService.setQuery(searchIn.text); root.returnFocus() } }
        Chip { text: qsTr("Top"); on: WallhavenService.sorting === "toplist"; onClicked: WallhavenService.setSorting("toplist") }
        Chip { text: qsTr("New"); on: WallhavenService.sorting === "date_added"; onClicked: WallhavenService.setSorting("date_added") }
        Chip { text: qsTr("Random"); on: WallhavenService.sorting === "random"; onClicked: WallhavenService.setSorting("random") }

        Rectangle { width: 1; height: 12; anchors.verticalCenter: parent.verticalCenter; color: Theme.hairline }

        Chip { text: "SFW"; on: WallhavenService.sfw; onClicked: WallhavenService.togglePurity(0) }
        Chip { text: qsTr("Sketchy"); on: WallhavenService.sketchy; accent: Theme.decor; onClicked: WallhavenService.togglePurity(1) }
        Chip {
            text: WallhavenService.hasApiKey ? "NSFW" : qsTr("NSFW, needs a key")
            on: WallhavenService.nsfw
            accent: Theme.warning
            onClicked: WallhavenService.togglePurity(2)
        }
        Chip {
            text: WallhavenService.hasApiKey ? qsTr("Key saved") : qsTr("Add key")
            on: WallhavenService.keyPanelOpen
            accent: WallhavenService.hasApiKey ? Theme.nominal : Theme.signal
            onClicked: WallhavenService.keyPanelOpen = !WallhavenService.keyPanelOpen
        }
        Chip {
            visible: WallhavenService.hasMore && !WallhavenService.loading
            text: qsTr("More, page %1 of %2").arg(WallhavenService.page).arg(WallhavenService.lastPage)
            on: false
            onClicked: WallhavenService.loadMore()
        }
        Status { visible: !root.roomy && text !== ""; anchors.verticalCenter: parent.verticalCenter; leftPadding: 4; width: Math.min(implicitWidth, 420) }
    }
    // a long error must not push the whole switcher wider: its own line, cut at the row's width
    Status { visible: root.roomy && text !== ""; width: Math.min(implicitWidth, topRow.width) }

    Row {
        visible: WallhavenService.keyPanelOpen
        spacing: 4
        height: root.rowH + 2

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: qsTr("Wallhaven key")
            color: Theme.muted; font.family: Theme.font; font.pixelSize: root.textSize; font.weight: Font.Bold
        }
        Rectangle {
            radius: Theme.corner(4)
            width: root.roomy ? 330 : 240; height: root.rowH
            color: Theme.base
            border.width: 1
            border.color: keyIn.activeFocus ? Theme.signal : Theme.hairline
            clip: true
            TextInput {
                id: keyIn
                anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6
                verticalAlignment: TextInput.AlignVCenter
                echoMode: root.showKey ? TextInput.Normal : TextInput.Password
                color: Theme.text; selectionColor: Theme.signal; selectedTextColor: Theme.base
                font.family: Theme.font; font.pixelSize: root.textSize
                Accessible.role: Accessible.EditableText
                Accessible.name: "Wallhaven API key"
                onAccepted: { WallhavenService.saveApiKey(text); text = ""; root.returnFocus() }
                Keys.onEscapePressed: e => { e.accepted = true; root.returnFocus() }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter; leftPadding: 6
                visible: keyIn.text.length === 0 && !keyIn.activeFocus
                text: WallhavenService.hasApiKey ? qsTr("Saved. Paste a new one to replace it") : qsTr("Paste it from wallhaven.cc/settings/account")
                color: Theme.muted; font.family: Theme.font; font.pixelSize: root.textSize
            }
        }
        Chip { text: root.showKey ? qsTr("Hide") : qsTr("Show"); on: root.showKey; onClicked: root.showKey = !root.showKey }
        Chip { text: qsTr("Save"); on: keyIn.text.trim().length > 0; onClicked: { WallhavenService.saveApiKey(keyIn.text); keyIn.text = ""; root.returnFocus() } }
        Chip { visible: WallhavenService.hasApiKey; text: qsTr("Remove"); accent: Theme.warning; onClicked: { WallhavenService.clearApiKey(); keyIn.text = "" } }
        Chip { text: qsTr("Close"); onClicked: { WallhavenService.keyPanelOpen = false; root.returnFocus() } }
    }
}
