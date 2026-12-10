pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// WallhavenBar — compact search, sort, purity (SFW/SKETCHY/NSFW), and masked API-key bar for Wallhaven mode.
Column {
    id: root
    signal returnFocus()
    readonly property bool textFocused: searchIn.activeFocus || keyIn.activeFocus
    property bool showKey: false
    spacing: Theme.spaceXs

    component Chip: Rectangle {
        id: chip
        property alias text: chipT.text
        property bool on: false
        property color accent: Theme.signal
        signal clicked()
        width: chipT.implicitWidth + 10; height: 18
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
            font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
        }
        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: chip.clicked() }
    }

    Row {
        spacing: Theme.spaceXs
        height: 20

        Rectangle {
            width: 170; height: 18
            color: Theme.base
            border.width: 1
            border.color: searchIn.activeFocus ? Theme.signal : Theme.hairline
            clip: true
            TextInput {
                id: searchIn
                anchors.fill: parent; anchors.leftMargin: Theme.spaceSm; anchors.rightMargin: Theme.spaceSm
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.text; selectionColor: Theme.signal; selectedTextColor: Theme.base
                font.family: Theme.font; font.pixelSize: Theme.sizeXs
                Accessible.role: Accessible.EditableText
                Accessible.name: "Wallhaven search query"
                Component.onCompleted: text = WallhavenService.query
                onAccepted: { WallhavenService.setQuery(text); root.returnFocus() }
                Keys.onEscapePressed: e => { e.accepted = true; root.returnFocus() }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter; leftPadding: Theme.spaceSm
                visible: searchIn.text.length === 0 && !searchIn.activeFocus
                text: "SEARCH // TAG OR QUERY"
                color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sizeXs
            }
        }
        Chip { text: "GO"; on: false; onClicked: { WallhavenService.setQuery(searchIn.text); root.returnFocus() } }
        Chip { text: "TOP"; on: WallhavenService.sorting === "toplist"; onClicked: WallhavenService.setSorting("toplist") }
        Chip { text: "NEW"; on: WallhavenService.sorting === "date_added"; onClicked: WallhavenService.setSorting("date_added") }
        Chip { text: "RND"; on: WallhavenService.sorting === "random"; onClicked: WallhavenService.setSorting("random") }

        Rectangle { width: 1; height: 12; anchors.verticalCenter: parent.verticalCenter; color: Theme.hairline }

        Chip { text: "SFW"; on: WallhavenService.sfw; onClicked: WallhavenService.togglePurity(0) }
        Chip { text: "SKETCHY"; on: WallhavenService.sketchy; accent: Theme.decor; onClicked: WallhavenService.togglePurity(1) }
        Chip {
            text: WallhavenService.hasApiKey ? "NSFW" : "NSFW · KEY"
            on: WallhavenService.nsfw
            accent: Theme.warning
            onClicked: WallhavenService.togglePurity(2)
        }
        Chip {
            text: WallhavenService.hasApiKey ? "KEY ✓" : "API KEY"
            on: WallhavenService.keyPanelOpen
            accent: WallhavenService.hasApiKey ? Theme.nominal : Theme.signal
            onClicked: WallhavenService.keyPanelOpen = !WallhavenService.keyPanelOpen
        }
        Chip {
            visible: WallhavenService.hasMore && !WallhavenService.loading
            text: "+ MORE (" + WallhavenService.page + "/" + WallhavenService.lastPage + ")"
            on: false
            onClicked: WallhavenService.loadMore()
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter; leftPadding: Theme.spaceXs
            visible: WallhavenService.loading || WallhavenService.downloadingId !== "" || WallhavenService.error !== ""
            text: WallhavenService.downloadingId !== "" ? ("DOWNLOADING WH-" + WallhavenService.downloadingId.toUpperCase() + "…")
                : WallhavenService.loading ? "FETCHING…" : WallhavenService.error
            color: WallhavenService.error !== "" ? Theme.warningInk : Theme.signalInk
            font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
        }
    }

    Row {
        visible: WallhavenService.keyPanelOpen
        spacing: Theme.spaceXs
        height: 20

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "NSFW API KEY //"
            color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
        }
        Rectangle {
            width: 240; height: 18
            color: Theme.base
            border.width: 1
            border.color: keyIn.activeFocus ? Theme.signal : Theme.hairline
            clip: true
            TextInput {
                id: keyIn
                anchors.fill: parent; anchors.leftMargin: Theme.spaceSm; anchors.rightMargin: Theme.spaceSm
                verticalAlignment: TextInput.AlignVCenter
                echoMode: root.showKey ? TextInput.Normal : TextInput.Password
                color: Theme.text; selectionColor: Theme.signal; selectedTextColor: Theme.base
                font.family: Theme.font; font.pixelSize: Theme.sizeXs
                Accessible.role: Accessible.EditableText
                Accessible.name: "Wallhaven API key"
                onAccepted: { WallhavenService.saveApiKey(text); text = ""; root.returnFocus() }
                Keys.onEscapePressed: e => { e.accepted = true; root.returnFocus() }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter; leftPadding: Theme.spaceSm
                visible: keyIn.text.length === 0 && !keyIn.activeFocus
                text: WallhavenService.hasApiKey ? "•••••••• (saved — paste new to replace)" : "Paste API key from wallhaven.cc/settings/account"
                color: Theme.muted; font.family: Theme.font; font.pixelSize: Theme.sizeXs
            }
        }
        Chip { text: root.showKey ? "HIDE" : "SHOW"; on: root.showKey; onClicked: root.showKey = !root.showKey }
        Chip { text: "SAVE"; on: keyIn.text.trim().length > 0; onClicked: { WallhavenService.saveApiKey(keyIn.text); keyIn.text = ""; root.returnFocus() } }
        Chip { visible: WallhavenService.hasApiKey; text: "CLEAR"; accent: Theme.warning; onClicked: { WallhavenService.clearApiKey(); keyIn.text = "" } }
        Chip { text: "CLOSE"; onClicked: { WallhavenService.keyPanelOpen = false; root.returnFocus() } }
    }
}
