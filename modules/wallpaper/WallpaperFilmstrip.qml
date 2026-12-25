pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import qs.modules.wallpaper
import "./InkplateEngine.js" as IE
import "../../components/FileUrl.js" as FileUrl

Item {
    id: root
    required property var items
    required property int currentIndex
    readonly property real skew: Math.tan(-16 * Math.PI / 180)
    readonly property real dynSkew: skew + filmstripWheel.bend
    readonly property int cardWidth: 150
    readonly property int cardHeight: 84
    readonly property bool moving: filmstripWheel.moving
    property int selectedIndex: -1
    signal selected(int index)
    signal applied(int index)
    signal shortcutRequested(int key, int modifiers)
    signal colorPicked(int index)

    function focusStrip() { strip.forceActiveFocus() }

    function isRemote(entry) { return typeof entry === "object" && entry !== null }
    function nameOf(entry) {
        if (isRemote(entry)) return qsTr("Wallhaven %1").arg(entry.id || "")
        return entry === "horizon" ? qsTr("Horizon") : IE.displayName(entry || "")
    }
    function select(index) {
        selectedIndex = Math.max(-1, Math.min(root.items.length - 1, index))
    }

    onCurrentIndexChanged: if (currentIndex !== selectedIndex) select(currentIndex)
    onItemsChanged: select(currentIndex)
    onSelectedIndexChanged: {
        strip.currentIndex = Qt.binding(() => root.selectedIndex)
        // keys, clicks and the ruler land here first (strip.currentIndex then follows the binding, so its own handler sees no
        // change): tell the picker host, which keeps the counter, the kept selection, the swatch and Wallhaven paging
        if (root.selectedIndex >= 0 && root.selectedIndex !== root.currentIndex) root.selected(root.selectedIndex)
    }

    ListView {
        id: strip
        x: 0
        y: colorRow.visible ? 52 : WallhavenService.active ? (WallhavenService.keyPanelOpen ? 70 : 44) : 18
        width: parent.width
        height: root.cardHeight + 8
        orientation: ListView.Horizontal
        spacing: -14
        leftMargin: (width - root.cardWidth) / 2
        rightMargin: leftMargin
        highlightRangeMode: ListView.NoHighlightRange
        preferredHighlightBegin: (width - root.cardWidth) / 2
        preferredHighlightEnd: preferredHighlightBegin + root.cardWidth
        interactive: false
        cacheBuffer: 2400
        reuseItems: true
        model: root.items
        currentIndex: root.selectedIndex
        focus: true
        onCurrentIndexChanged: if (root.selectedIndex !== currentIndex) root.selectedIndex = currentIndex   // the wheel path; selected() fires from onSelectedIndexChanged
        Keys.onPressed: event => {
            if (whBar.textFocused) return
            filmstripWheel.finish()
            const step = (event.modifiers & Qt.ShiftModifier) ? 10 : 1
            if (event.key === Qt.Key_L || event.key === Qt.Key_Right) root.select(Math.min(count - 1, currentIndex + step))
            else if (event.key === Qt.Key_H || event.key === Qt.Key_Left) root.select(Math.max(0, currentIndex - step))
            else if (event.key === Qt.Key_Home) root.select(0)
            else if (event.key === Qt.Key_End) root.select(count - 1)
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.applied(currentIndex)
            else if ([Qt.Key_Escape, Qt.Key_1, Qt.Key_2, Qt.Key_3, Qt.Key_4, Qt.Key_5, Qt.Key_E, Qt.Key_R].includes(event.key)) root.shortcutRequested(event.key, event.modifiers)
            else return
            event.accepted = true
        }
        delegate: Item {
            id: card
            required property var modelData
            required property int index
            readonly property bool selected: ListView.isCurrentItem
            readonly property bool remote: root.isRemote(modelData)
            readonly property bool applied: remote ? (Boolean(modelData.localPath) && modelData.localPath === WallpaperService.current) : modelData === WallpaperService.current
            readonly property real relative: strip.width > 0 ? (x + width * 0.5 - (strip.contentX + strip.width * 0.5)) / (strip.width * 0.5) : 0
            readonly property real focusAmount: Math.max(0, 1 - Math.abs(relative) * 5.2)
            property bool thumbMissing: false
            readonly property int thumbsRevision: WallpaperService.thumbsRev
            onThumbsRevisionChanged: thumbMissing = false
            onModelDataChanged: thumbMissing = false
            ListView.onReused: thumbMissing = false
            width: root.cardWidth
            height: root.cardHeight
            y: 4
            z: focusAmount > 0.35 || selected ? 2 : 0
            scale: 1 + 0.06 * focusAmount
            opacity: Math.max(0.18, Math.min(1, 1 - Math.max(0, Math.abs(relative) - 0.68) / 0.38))

            Item {
                id: para
                anchors.fill: parent
                clip: true
                transform: Matrix4x4 { matrix: Qt.matrix4x4(1, root.dynSkew, 0, -root.dynSkew * card.height / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                Rectangle { anchors.fill: parent; color: Theme.base }
                Image {
                    visible: card.modelData !== "horizon"
                    x: -20 - Math.max(-1, Math.min(1, card.relative)) * 12
                    width: parent.width + 40
                    height: parent.height
                    transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -root.dynSkew, 0, root.dynSkew * card.height / 2, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                    source: card.modelData === "horizon" ? "" : card.remote ? (card.modelData.thumb || "") : card.thumbMissing ? FileUrl.of(card.modelData) : WallpaperService.thumbFor(card.modelData)
                    sourceSize.width: card.remote ? 320 : (card.thumbMissing ? 192 : 0)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    onStatusChanged: if (status === Image.Error && !card.remote && !card.thumbMissing) card.thumbMissing = true
                }
                Text {
                    visible: card.modelData === "horizon"
                    anchors.centerIn: parent
                    text: qsTr("Horizon")
                    color: Theme.textSecondary
                    font.family: Theme.font
                    font.pixelSize: Theme.sizeSm
                    font.weight: Font.Bold
                }
                Rectangle { anchors.fill: parent; color: Theme.base; opacity: 0.42 * (1 - card.focusAmount) }
                Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: card.selected ? Theme.signal : Theme.hairline }
            }
            MouseArea {
                anchors.fill: parent
                function act() {
                    filmstripWheel.finish()
                    if (card.selected) root.applied(card.index)
                    else root.select(card.index)
                }
                Accessible.role: Accessible.Button
                Accessible.name: card.modelData === "horizon" ? qsTr("Horizon wallpaper")
                    : String(card.remote ? (card.modelData.title || card.modelData.thumb || "") : card.modelData).split("/").pop()
                Accessible.description: card.selected ? qsTr("Selected. Activate to apply") : qsTr("Activate to select")
                Accessible.onPressAction: act()
                onClicked: act()
            }
            Rectangle { visible: card.applied; x: 10; y: card.height - 6; width: 18; height: 2; color: Theme.nominal }
        }
    }

    WallhavenBar { id: whBar; visible: WallhavenService.active; x: 10; y: 21; onReturnFocus: strip.forceActiveFocus() }
    WallColorRow {
        id: colorRow
        anchors.horizontalCenter: parent.horizontalCenter
        y: 20
        visible: !WallhavenService.active && WallpaperService.sortMode === "color"
        onPicked: choice => root.colorPicked(choice)
        onEscapePressed: root.shortcutRequested(Qt.Key_Escape, 0)
    }
    FilmstripWheel { id: filmstripWheel; anchors.fill: parent; view: strip; cardWidth: root.cardWidth }

    Item {
        readonly property var currentCard: strip.currentItem
        visible: !!currentCard && !filmstripWheel.scrolling
        x: (strip.width - root.cardWidth) / 2
        y: strip.y + 4
        width: root.cardWidth
        height: root.cardHeight
        CornerBrackets { anchors.fill: parent; anchors.margins: -6; bracketSize: 10; strokeWidth: 2; chamfer: 0; color: Theme.signal }
        Rectangle {
            y: -14; x: -4; height: 12; width: Math.min(tag.implicitWidth, 340) + 8; clip: true; color: Theme.signal
            Text { id: tag; anchors.centerIn: parent; textFormat: Text.PlainText; text: qsTr("%1 of %2 · %3").arg(Math.max(0, root.selectedIndex) + 1).arg(root.items.length).arg(root.nameOf(root.items[root.selectedIndex] || "")); color: Theme.base; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; elide: Text.ElideRight; width: Math.min(implicitWidth, 340) }
        }
    }
    Item {
        x: 10; width: parent.width - 20; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; height: 10
        Repeater {
            model: 101
            Rectangle { required property int index; x: Math.round(index / 100 * (parent.width - 1)); width: 1; height: index % 10 === 0 ? 8 : index % 5 === 0 ? 5 : 3; anchors.bottom: parent.bottom; color: Theme.hairline }
        }
        Rectangle {
            readonly property real fraction: strip.count > 1 ? Math.max(0, Math.min(1, (strip.contentX - filmstripWheel.startX) / ((strip.count - 1) * filmstripWheel.pitch))) : 0
            x: Math.round(fraction * (parent.width - 2)); width: 2; height: 10; anchors.bottom: parent.bottom; color: Theme.signal
        }
        MouseArea {
            anchors.fill: parent; anchors.topMargin: -4
            onPressed: event => { filmstripWheel.finish(); root.select(Math.round(event.x / width * (strip.count - 1))) }
            onPositionChanged: event => { if (pressed) root.select(Math.max(0, Math.min(strip.count - 1, Math.round(event.x / width * (strip.count - 1))))) }
        }
    }
}
