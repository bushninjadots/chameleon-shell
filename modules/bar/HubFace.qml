import QtQuick
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.inkwell

// HubFace — the large face of a module, for the main place of a corner piece (CornerDock) and the middle of a bar:
// the time over the date, the weather, the song's cover, the workspace number over its dots. It only draws; the module it
// sits in keeps its clicks, its keys and its panel. face: "hub" (nearly square) | "wide" (lies down) | "bar" (one line high) | "cell" (a workspace number in a small button)
Item {
    id: hub
    required property string kind          // clock | weather | player | workspaces
    required property string face
    property var root: null                // the module
    readonly property bool wide: face !== "hub"
    readonly property real big: face === "bar" ? Theme.sizeHero : face === "wide" ? Theme.sizeHero : Theme.sizeXl
    implicitWidth: Math.ceil(item.implicitWidth); implicitHeight: Math.ceil(item.implicitHeight)
    width: implicitWidth; height: implicitHeight
    readonly property Item item: box.item ?? box
    Loader { id: box; anchors.centerIn: parent; sourceComponent: hub.kind === "clock" ? time : hub.kind === "weather" ? sky : hub.kind === "player" ? song : spaces }

    Component {
        id: time
        Item {
            id: clock
            readonly property var now: ChronoService.zoned(hub.root.now)
            readonly property bool twelve: /ap/i.test(hub.root.format)
            readonly property string hours: clock.twelve ? Qt.formatDateTime(clock.now, "h AP").split(" ")[0] : Qt.formatDateTime(clock.now, "HH")
            readonly property string minutes: Qt.formatDateTime(clock.now, "mm")
            // a low bar has room for the time only
            readonly property bool dated: hub.face !== "bar" || !hub.root || hub.root.tall >= 48
            implicitWidth: Math.max(top.implicitWidth, dated ? under.implicitWidth : 0); implicitHeight: top.implicitHeight + (dated ? under.implicitHeight - (hub.wide ? 6 : 5) : 0)
            BarLabel {
                id: top
                anchors.horizontalCenter: parent.horizontalCenter
                text: hub.wide ? clock.hours + ":" + clock.minutes : clock.hours.padStart(2, "0")
                strong: true; font.pixelSize: hub.wide ? hub.big : Theme.sizeXl
            }
            BarLabel {
                id: under
                visible: clock.dated
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                text: hub.wide ? (hub.root.activity ? hub.root.word(hub.root.activity.text) : Qt.formatDateTime(clock.now, "ddd d MMM") + (clock.twelve ? " · " + Qt.formatDateTime(clock.now, "AP") : "")) : clock.minutes
                strong: !hub.wide; font.pixelSize: hub.wide ? Theme.sizeSm : Theme.sizeXl
                baseColor: hub.wide && hub.root.activity && hub.root.activity.tone === "live" ? Theme.text : Theme.textSecondary
            }
        }
    }
    Component {
        id: sky
        Grid {
            columns: hub.wide ? 2 : 1
            columnSpacing: 8; rowSpacing: 1
            horizontalItemAlignment: Grid.AlignHCenter; verticalItemAlignment: Grid.AlignVCenter
            LineIcon {
                width: hub.wide ? 26 : 20; height: width
                name: WeatherService.ok ? WeatherService.icon : "cloud"
                color: WeatherService.severe ? Theme.warning : WeatherService.ok ? Theme.text : Theme.textSecondary
            }
            BarLabel {
                text: (WeatherService.severe ? "[!] " : "") + WeatherService.tempText
                strong: true; font.pixelSize: hub.wide ? Theme.sizeXl : Theme.sizeTitle
                baseColor: WeatherService.severe ? Theme.warningInk : WeatherService.ok ? Theme.text : Theme.textSecondary
            }
        }
    }
    Component {
        id: song
        Row {
            spacing: 8
            Item {
                width: 40; height: 40
                anchors.verticalCenter: parent.verticalCenter
                readonly property bool has: MprisService.hasPlayer && String(MprisService.artUrl) !== ""
                InkwellCover { anchors.fill: parent; visible: parent.has; url: parent.has ? MprisService.artUrl : "" }
                Rectangle {
                    anchors.fill: parent; radius: height / 2
                    visible: !parent.has
                    color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08)
                    LineIcon { anchors.centerIn: parent; name: "note"; width: 18; height: 18; color: MprisService.playing ? Theme.text : Theme.textSecondary }
                }
            }
            Column {
                visible: hub.wide
                anchors.verticalCenter: parent.verticalCenter
                BarLabel { width: Math.min(implicitWidth, 64); elide: Text.ElideRight; text: MprisService.hasPlayer ? MprisService.title : qsTr("No music"); font.pixelSize: Theme.sizeMd; strong: true; baseColor: MprisService.hasPlayer ? Theme.text : Theme.textSecondary }
                BarLabel { width: Math.min(implicitWidth, 64); elide: Text.ElideRight; visible: MprisService.hasPlayer; text: MprisService.artist; font.pixelSize: Theme.sizeSm; baseColor: Theme.textSecondary }
            }
        }
    }
    Component {
        id: spaces
        Column {
            spacing: hub.face === "cell" ? 2 : 4
            BarLabel { anchors.horizontalCenter: parent.horizontalCenter; text: hub.root.activeId; strong: true; font.pixelSize: hub.face === "cell" ? Theme.sizeLg : Theme.sizeHero; height: font.pixelSize; verticalAlignment: Text.AlignVCenter }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 3
                Repeater {
                    model: hub.root.ids.slice(0, hub.face === "cell" ? 4 : 8)
                    Rectangle {
                        required property var modelData
                        width: hub.face === "cell" ? 3 : modelData === hub.root.activeId ? 10 : 6; height: 3; radius: height / 2
                        color: modelData === hub.root.activeId ? hub.root.accentColor : hub.root.busy[modelData] ? Theme.textSecondary : Theme.hairline
                        Behavior on width { NumberAnimation { duration: Theme.animMove; easing.type: Easing.OutCubic } }
                    }
                }
            }
        }
    }
}
