pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// CanvasChrome — the overview's screen-space search bar, now-playing plate, edit rail and telemetry strip.
// Extracted from CanvasOverview (ceiling trim); ov is the CanvasOverview root.
Item {
    id: chrome
    required property var ov
    z: 22

    readonly property alias searchBar: searchBar
    readonly property alias editRail: editRail

    CanvasSearchBar {
        id: searchBar
        visible: chrome.ov.shown && chrome.ov.unfold > 0.01
        opacity: chrome.ov.unfold * (Theme.reducedMotion ? chrome.ov.backdrop : 1)
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(18 - (Theme.reducedMotion ? 0 : 8 * (1 - chrome.ov.unfold)))
        host: chrome.ov
    }

    // Compact Now Playing plate directly below SearchBar (auto-hides when nothing playing, search, edit, fold, or HUD)
    Item {
        id: mediaPlate
        visible: chrome.ov.shown && chrome.ov.unfold > 0.01 && MprisService.hasPlayer && chrome.ov.editP < 0.95
                 && chrome.ov.hudP < 0.95 && !chrome.ov.folded && !searchBar.resultsOpen
        opacity: chrome.ov.unfold * (Theme.reducedMotion ? chrome.ov.backdrop : 1) * Math.max(0, 1 - chrome.ov.editP) * Math.max(0, 1 - chrome.ov.hudP)
        anchors.horizontalCenter: parent.horizontalCenter
        y: searchBar.y + searchBar.height + 10
        width: 460; height: 50

        CanvasSurface { anchors.fill: parent; bgAlpha: 0.90 }
        MouseArea { anchors.fill: parent; z: -1 }
        Rectangle { x: 0; y: 0; width: 2; height: parent.height; color: Theme.hairline }

        Column {
            x: 14; y: 7; width: parent.width - 120
            spacing: 1
            Text { text: qsTr("NOW PLAYING"); font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.letterSpacing: 1.8; color: Theme.textSecondary }
            Text {
                width: parent.width
                text: MprisService.hasPlayer ? MprisService.title : qsTr("Nothing playing")
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.DemiBold
                color: Theme.text
            }
        }

        Row {
            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            spacing: 3
            Repeater {
                model: 12
                Rectangle {
                    id: plateBar
                    required property int index
                    readonly property real amp: !Theme.reducedMotion && AudioService.spectrum && AudioService.spectrum.length
                        ? Number(AudioService.spectrum[index % AudioService.spectrum.length]) || 0 : 0
                    // fixed geometry scaled about its centre: a level change never re-lays-out the row
                    width: 2.5
                    height: 27
                    transform: Scale { origin.y: plateBar.height / 2; yScale: (5 + 22 * Math.max(0.14, plateBar.amp)) / plateBar.height }
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                    color: Theme.prismPrimary
                    opacity: index % 3 === 0 ? 0.95 : 0.6
                }
            }
        }
    }

    // Horizontal Edit Rail (screen-space directly below SearchBar)
    CanvasSpine {
        id: editRail
        visible: chrome.ov.shown && chrome.ov.wsRailIn > 0.01 && !searchBar.resultsOpen
        anchors.horizontalCenter: parent.horizontalCenter
        y: searchBar.y + searchBar.height + 12
        width: Math.min(1140, Math.max(540, chrome.ov.width - 72))
        height: 54
        railWidth: width
        reveal: chrome.ov.wsRailIn
        host: chrome.ov
        editMode: true
    }

    // Bottom System Telemetry Strip (auto-hidden when HUD or Fold is active)
    Item {
        id: sysPlate
        visible: chrome.ov.shown && chrome.ov.unfold > 0.01 && chrome.ov.hudP < 0.95 && !chrome.ov.folded
        opacity: chrome.ov.unfold * (Theme.reducedMotion ? chrome.ov.backdrop : 1) * Math.max(0, 1 - chrome.ov.hudP)
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(chrome.ov.height - height - 22 + (Theme.reducedMotion ? 0 : 8 * (1 - chrome.ov.unfold)))
        width: Math.min(680, chrome.ov.width - 48)
        height: 52

        CanvasSurface { anchors.fill: parent; bgAlpha: 0.92 }
        MouseArea { anchors.fill: parent; z: -1 }
        Rectangle { x: parent.width - 2; y: 0; width: 2; height: parent.height; color: Theme.hairline }

        SystemClock { id: minClock; precision: SystemClock.Minutes; enabled: chrome.ov.shown && !chrome.ov.hudOpen && !chrome.ov.folded }

        RowLayout {
            anchors.fill: parent
            spacing: 0

            Repeater {
                // fixed keys: rows built once (an inline array of live values rebuilt them on every SystemStats tick,
                // overview closed or not); values only while the overview shows
                model: ["cpu", "mem", "power", "signal"]
                Item {
                    id: sCell
                    required property string modelData
                    required property int index
                    readonly property var r: {
                        if (!chrome.ov.shown) return { k: "", v: "", hot: false }
                        const k = sCell.modelData
                        if (k === "cpu") return { k: qsTr("CPU"), v: Math.round((SystemStats.cpu || 0) * 100) + "%", hot: (SystemStats.cpu || 0) > 0.8 }
                        if (k === "mem") return { k: qsTr("MEM"), v: Math.round((SystemStats.mem || 0) * 100) + "%", hot: (SystemStats.mem || 0) > 0.85 }
                        if (k === "power") return { k: qsTr("POWER"), v: BatteryWatch.present ? Math.round(Math.max(0, BatteryWatch.pct) * 100) + "%" : "AC", hot: false }
                        return { k: qsTr("SIGNAL"), v: NotificationService.unreadCount > 0 ? qsTr("%1 UNREAD").arg(NotificationService.unreadCount) : qsTr("QUIET"), hot: false }
                    }
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Rectangle { visible: sCell.index > 0; x: 0; y: 12; width: 1; height: 28; color: Theme.hairline }
                    Column {
                        anchors.centerIn: parent
                        spacing: 1
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: sCell.r.k; font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.letterSpacing: 1.6; color: Theme.textSecondary }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: sCell.r.v; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold; color: sCell.r.hot ? Theme.warning : Theme.text }
                    }
                    // pressure is a fault: warning colour only with the [!] tag and stripes
                    Text { visible: sCell.r.hot; anchors { right: parent.right; rightMargin: 8; top: parent.top; topMargin: 6 } text: "[!]"; font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold; color: Theme.warning }
                    HazardBar { visible: sCell.r.hot; variant: "warning"; anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 10; rightMargin: 10; bottomMargin: 4 } height: 3 }
                }
            }
        }
    }
}
