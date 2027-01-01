pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// DeckList — grouped 34px rows: the program's icon or a line icon (dim = not installed; those sit last), the name with the
// query's letters in ink colour, the blurb after it, and on the right key combos as caps or a kind tag. Selected row:
// 12% signal tint + 1px signal outline. selY is the selected row's centre in list coordinates (-1 when out of view):
// DeckInk lands its tendril there.
ListView {
    id: list
    required property var deckWin
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    model: list.deckWin.rows
    currentIndex: list.deckWin.sel
    // one shared selection plate that slides between rows (Antigravity review, 2026-12-10)
    highlightFollowsCurrentItem: true
    highlightMoveDuration: Theme.animMs(120)
    highlightMoveVelocity: -1
    highlightResizeDuration: 0
    highlight: Item {
        z: 0
        Rectangle {
            x: 30; width: parent.width - x; height: parent.height - 2; radius: Theme.corner(6)
            color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.12)
            border.width: 1; border.color: Theme.signal
        }
    }
    // tab switch: the first 8 rows cascade in over ~120ms
    property int cascade: 0
    Connections {
        target: Ui
        function onDeckTabChanged() { if (!Theme.reducedMotion) list.cascade++ }
    }
    onCurrentIndexChanged: {
        if (currentIndex < 0) return
        positionViewAtIndex(currentIndex, ListView.Contain)
        // keep ~2 rows of look-ahead above and below the selection
        const ci = currentItem, pad = 68
        if (ci) {
            if (ci.y + ci.height + pad > contentY + height) contentY = Math.min(Math.max(originY, contentHeight + originY - height), ci.y + ci.height + pad - height)
            else if (ci.y - pad < contentY) contentY = Math.max(originY, ci.y - pad)
        }
        // the first row of a group: keep its 30px section header in view too
        if (list.deckWin.anchorsList.some(a => a.index === currentIndex) && currentItem && currentItem.y - contentY < 30)
            contentY = Math.max(originY, currentItem.y - 30)
    }
    reuseItems: true
    readonly property var tokens: String(list.deckWin.query).toLowerCase().split(/\s+/).filter(w => w.length > 0)
    readonly property real selY: {
        const it = list.highlightItem          // the sliding plate, so the ink tendril moves with it
        if (!it || list.deckWin.rows.length === 0) return -1
        const y = it.y - list.contentY + it.height / 2
        return y < 0 || y > list.height ? -1 : y
    }

    // the centre of one row in list coordinates, or -1 when it is out of view
    function centreOf(id) {
        const i = list.deckWin.rows.findIndex(r => r.item.id === id), it = i < 0 ? null : list.itemAtIndex(i)
        const y = it ? it.y - list.contentY + it.height / 2 - 1 : -1
        return y < 0 || y > list.height ? -1 : y
    }

    // name with the matched letters in prism ink; plain text otherwise (names can hold < and &)
    function esc(t) { return String(t).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;") }
    function marked(name) {
        if (!list.tokens.length) return esc(name)
        const low = String(name).toLowerCase(), on = new Array(low.length).fill(false)
        list.tokens.forEach(tok => { const at = low.indexOf(tok); if (at >= 0) for (let i = at; i < at + tok.length; i++) on[i] = true })
        const ink = Theme.prismPrimary.toString()
        let out = "", open = false
        for (let i = 0; i < low.length; i++) {
            if (on[i] !== open) { out += on[i] ? "<font color=\"" + ink + "\">" : "</font>"; open = on[i] }
            out += esc(String(name).charAt(i))
        }
        return out + (open ? "</font>" : "")
    }

    component Mono: ChamLabel { font.letterSpacing: 0.4 }

    section.property: "sect"
    section.criteria: ViewSection.FullString
    section.delegate: Item {
        id: hdr
        required property string section
        width: list.width; height: 30
        readonly property int count: {
            const a = list.deckWin.anchorsList, i = a.findIndex(x => x.sect === hdr.section)
            return i < 0 ? 0 : (i + 1 < a.length ? a[i + 1].index : list.deckWin.rows.length) - a[i].index
        }
        Mono {
            id: hdrT
            x: 40; y: 12
            text: DeckService.sectLabel(hdr.section, list.deckWin.query !== "")
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; font.letterSpacing: 1.2
        }
        Mono {
            id: hdrN
            x: hdrT.x + hdrT.implicitWidth + 8; anchors.baseline: hdrT.baseline
            text: hdr.count; color: Theme.muted; font.pixelSize: Theme.sizeRead
        }
        Rectangle { x: hdrN.x + hdrN.implicitWidth + 10; y: Math.round(hdrT.y + hdrT.height / 2); width: Math.max(0, parent.width - x - 10); height: 1; color: Theme.hairline }
    }

    // the shell's own scripts are left out of the list: say so, and how to reach them
    footer: Item {
        readonly property int aside: list.deckWin.query === "" && !DeckService.scanning ? DeckService.asideCount(Ui.deckTab) : 0
        width: list.width; height: aside > 0 ? asideT.implicitHeight + 24 : 0
        Mono {
            id: asideT
            visible: parent.aside > 0
            x: 40; y: 14; width: parent.width - x - 12; wrapMode: Text.WordWrap
            text: qsTr("%1 of Chameleon's own helpers are not listed. Search to find them.").arg(parent.aside)
            color: Theme.muted; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium
        }
    }

    delegate: Item {
        id: row
        required property var modelData
        required property int index
        readonly property var it: modelData.item
        readonly property bool on: index === list.deckWin.sel
        readonly property string sect: modelData.sect
        readonly property bool isKey: it.kind === "key"
        readonly property string own: DeckService.ownKeys[it.id] || ""      // keys given to it in the deck
        readonly property var caps: isKey || own ? String(isKey ? it.keys[0] || "" : own).split("+").map(k => k.trim()).filter(k => k) : []
        width: list.width; height: 34

        Rectangle {
            x: 30; width: parent.width - x; height: parent.height - 2; radius: Theme.corner(6)
            visible: hover.hovered && !row.on
            color: Theme.surface
        }
        InkPointerReaction { anchors.leftMargin: 30; active: hover.hovered; selected: row.on; radius: Theme.corner(6) }
        Connections {
            target: list
            function onCascadeChanged() { if (row.index < 8) { row.opacity = 0; cascadeIn.restart() } }
        }
        SequentialAnimation {
            id: cascadeIn
            PauseAnimation { duration: Theme.animMs(row.index * 12) }
            OpacityAnimator { target: row; from: 0; to: 1; duration: Theme.animMs(80); easing.type: Easing.OutCubic }
            onStopped: row.opacity = 1          // stopped early (pooled, tab switched again): never leave a row hidden
        }
        ListView.onPooled: { cascadeIn.stop(); row.opacity = 1 }
        ListView.onReused: row.opacity = 1
        DeckRowIcon { x: 40; y: 8; it: row.it; on: row.on }
        Row {
            x: 66
            transform: Translate { x: row.on ? 2 : 0; Behavior on x { NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } } }
            width: Math.max(0, parent.width - x - right.width - 16)
            anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: -1
            spacing: 10
            Text {
                id: nameT
                width: Math.min(implicitWidth, parent.width)
                text: list.marked(row.it.name)
                textFormat: Text.StyledText
                elide: Text.ElideRight
                color: row.it.installed ? Theme.text : Theme.muted
                font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeMd
                font.weight: row.on ? Font.Bold : Font.Medium
            }
            Mono {
                visible: !row.isKey && width > 30
                width: Math.max(0, parent.width - nameT.width - parent.spacing)
                anchors.baseline: nameT.baseline
                text: list.marked(row.it.blurb || "")
                textFormat: Text.StyledText
                elide: Text.ElideRight
                color: Theme.textSecondary; font.weight: Font.Medium; font.pixelSize: Theme.sizeRead
            }
        }
        Row {
            id: right
            anchors.right: parent.right; anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Mono {
                visible: DeckService.isPinned(row.it.id)
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("Pinned"); color: Theme.prismPrimary; font.pixelSize: Theme.sizeRead
            }
            Repeater {
                model: row.caps
                Rectangle {
                    id: cap
                    required property string modelData
                    width: Math.max(22, capT.implicitWidth + 10); height: 22; radius: Theme.corner(4)
                    color: row.on ? Theme.signal : Theme.surface; border.width: 1; border.color: row.on ? Theme.signal : Theme.outline
                    Mono { id: capT; anchors.centerIn: parent; text: cap.modelData; font.pixelSize: Theme.sizeRead; color: row.on ? Theme.base : Theme.text }
                }
            }
            Mono {   // a second combo (up / down pairs): the full set is in the inspector
                readonly property int more: row.isKey ? (row.it.keys || []).length - 1 : 0
                visible: more > 0
                anchors.verticalCenter: parent.verticalCenter
                text: "+" + more; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
            }
            Mono {
                visible: text !== "" && row.own === ""
                anchors.verticalCenter: parent.verticalCenter
                text: DeckService.tag(row.it)
                color: text === "✓" ? Theme.nominal : text.startsWith("[!]") ? Theme.warning : Theme.textSecondary; font.pixelSize: Theme.sizeRead
            }
        }
        HoverHandler { id: hover }
        Accessible.role: Accessible.ListItem
        Accessible.name: row.isKey ? qsTr("%1, %2").arg(row.it.name).arg(row.it.keys.join(", ")) : row.it.name + (row.own ? ", " + row.own : "")
        Accessible.selected: row.on
        Accessible.onPressAction: list.deckWin.select(row.index)
        TapHandler {
            onTapped: list.deckWin.select(row.index)
            onDoubleTapped: { list.deckWin.select(row.index); if (!row.isKey) list.deckWin.runCurrent(false) }
        }
    }
}
