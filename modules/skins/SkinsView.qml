pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "../../components/FileUrl.js" as FileUrl

// SkinsView — the desktop steps back and stands small in the middle; under it the row of your skins. Trying one on turns the
// picture into it in small scales (SkinScales) and the view takes its colours; keeping it lets the picture grow to the whole
// screen, puts the skin on behind it (SkinsService.wear), and the scales then turn away from the real desktop.
// With `ask` there is no row: the skin goes on straight away. A plain Item, so tools/skins-check.mjs mounts it offscreen.
FocusScope {
    id: root
    property var shot: null                  // { picture, windows }: the screen when it was opened
    property var ask: null                   // { skin, parts }
    signal gone()

    property string stage: "waiting"         // waiting | room | keeping | leaving | done
    property var pick: "now"                 // now | before | a skin's id
    property bool takeWall: true
    property bool takeBars: true
    readonly property var parts: ({ wall: root.takeWall, bars: root.takeBars })
    property real near: 0                    // 0 the whole screen .. 1 small, with the row
    property bool ready: false               // the picture of the screen is there: the window may come up
    readonly property bool sized: root.width > 1 && root.height > 1       // it has its size only once it is up
    onReadyChanged: root._open()
    onSizedChanged: root._open()

    // ── the row: now, what was before, the skins ──
    readonly property var rows: {
        const s = SkinsService, out = [{ id: "now", name: !s.wornSkin ? qsTr("Now, not saved") : s.changed ? qsTr("Now, changed") : qsTr("Now"), picture: root.shot ? root.shot.picture : "", gone: false, wall: { path: WallpaperService.current } }]
        if (s.before && s.now && !s.alike(s.before, s.now) && !s.skins.some(k => s.alike(k, s.before))) out.push(Object.assign({}, s.before, { name: qsTr("What you had before") }))
        return out.concat(s.skins)
    }
    readonly property int at: Math.max(0, root.rows.findIndex(r => r.id === root.pick))
    readonly property var picked: root.rows[root.at]
    readonly property bool onNow: root.pick === "now"
    readonly property var saved: root.onNow ? SkinsService.wornSkin : root.pick === "before" ? null : root.picked       // the saved skin this is about
    readonly property bool takesNothing: !root.takeWall && !root.takeBars
    readonly property bool isOn: !root.onNow && Boolean(SkinsService.now) && (!root.takeWall || SkinsService.alike(root.picked, SkinsService.now, "wall")) && (!root.takeBars || SkinsService.alike(root.picked, SkinsService.now, "bars"))

    function specOf(skin) {
        const now = { pic: root.shot ? root.shot.picture : "", wall: WallpaperService.current }
        if (skin === null || skin.id === "now" || root.ask === null && root.takesNothing) return now
        const theirs = { pic: skin.picture, wall: skin.wall.path }
        if (root.ask || root.takeWall && root.takeBars) return theirs
        return root.takeWall ? { pic: now.pic, its: now.wall, wall: theirs.wall, panels: SkinsService.panels(SkinsService.now, root.Screen) }
                             : { pic: theirs.pic, its: theirs.wall, wall: now.wall, panels: SkinsService.panels(skin, root.Screen) }
    }
    function _origin() {
        const t = row.itemAtIndex(root.at)
        if (!t || root.near < 0.5) return Qt.point(0.5, 0.5)
        const p = t.mapToItem(stageBox, t.width / 2, 0)
        return Qt.point(Math.max(0, Math.min(1, p.x / stageBox.width)), 1)
    }
    function tryOn(id) {
        if (root.stage !== "room" || id === root.pick) return
        root.pick = id
        name.text = root.nameNow()
        scales.show(root.specOf(root.picked), root._origin(), Theme.animMs(1300))
    }
    function step(by) { root.tryOn(root.rows[(root.at + by + root.rows.length) % root.rows.length].id) }
    function part(which) {
        if (which === "wall") root.takeWall = !root.takeWall; else root.takeBars = !root.takeBars
        if (!root.onNow) scales.show(root.specOf(root.picked), Qt.point(0.5, 0), Theme.animMs(1300))
    }

    // ── its colours ──
    readonly property var _ink: (root.ask || !root.onNow && root.takeWall) && root._worn && root._worn.ink ? root._worn.ink : null
    readonly property var _worn: root.ask ? root.ask.skin : root.picked
    readonly property SkinInk ink: SkinInk { from: root._ink }

    // ── keeping, leaving ──
    function keep() {
        if (root.stage !== "room") return
        if (root.onNow || root.takesNothing || root.isOn && !(root.picked.id !== SkinsService.worn && root.takeWall && root.takeBars)) return root.leave()
        root._wear(root.picked, root.parts)
    }
    function _wear(skin, parts) {
        root.stage = "keeping"
        shotItem.take(file => SkinsService.wear(skin, parts, file, Boolean(root.shot && root.shot.full) || shotItem.covered))
        root._grow(0)
    }
    function back() { if (root.stage === "room" && SkinsService.before) { root.takeWall = true; root.takeBars = true; root.pick = "before"; scales.show(root.specOf(SkinsService.before), Qt.point(0.5, 0), Theme.animMs(1300)); root._wear(SkinsService.before, root.parts) } }
    // back to how it was, and away
    function leave() {
        if (root.stage !== "room") return
        root.stage = "leaving"
        if (!root.onNow) { root.pick = "now"; scales.show(root.specOf(null), Qt.point(0.5, 0.5), Theme.animMs(700)) }
        root._grow(0)
    }
    function _grow(to) { grow.stop(); grow.to = to; grow.start() }
    NumberAnimation { id: grow; target: root; property: "near"; duration: Theme.animMs(520); easing.type: Easing.OutCubic; onFinished: root._tell() }
    // the last step: the picture turns away from the real desktop
    function _tell() {
        if (root.stage === "leaving" && root.near === 0 && !scales.turning) { root.stage = "done"; out.start() }
        else if (root.stage === "keeping" && root.near === 0 && !SkinsService.busy && root._settled && !scales.turning) {
            root.stage = "done"
            scales.show(null, Qt.point(0.5, 0.5), Theme.animMs(1100))
        }
    }
    property bool _settled: false
    Connections {
        target: SkinsService
        function onSettled(ok) { root._settled = true; if (!ok) { scales.show(root.specOf(null), Qt.point(0.5, 0.5), Theme.animMs(700)) } root._tell() }
    }
    NumberAnimation { id: out; target: root; property: "opacity"; to: 0; duration: Theme.animMs(120); onFinished: root.gone() }

    // ── saving ──
    property bool saving: false
    function nameNow() { return !root.onNow ? root.picked.name : root.saved && !SkinsService.changed ? root.saved.name : SkinsService.suggest() }
    readonly property bool canSave: root.onNow && (!root.saved || SkinsService.changed)
    readonly property bool canUpdate: root.onNow && Boolean(root.saved) && SkinsService.changed
    function save(over) {
        if (root.stage !== "room" || root.saving || !(over ? root.canUpdate : root.canSave)) return
        root.saving = true
        const called = name.text.trim(), covered = Boolean(root.shot && root.shot.full) || shotItem.covered
        shotItem.take(file => {
            const then = r => { root.saving = false; if (r.ok) { root._kept(r.id, over); root.say(over ? qsTr("Updated %1").arg(root.nameOf(r.id)) : qsTr("Saved %1").arg(root.nameOf(r.id)), null) } else root.say("[!] " + SkinsService.error, null) }
            if (over) SkinsService.update(SkinsService.worn, file, covered, then)
            else SkinsService.save(called, file, covered, then)
        })
    }
    function nameOf(id) { const s = SkinsService.skins.find(k => k.id === id); return s ? s.name : "" }
    property string landing: ""
    function _kept(id, over) {
        name.text = root.nameNow()
        scales.show(root.specOf(null), Qt.point(0.5, 0.45), Theme.animMs(760))
        if (over || Theme.reducedMotion) return
        const i = root.rows.findIndex(r => r.id === id)
        row.positionViewAtIndex(i, ListView.Contain)
        const t = row.itemAtIndex(i)
        if (t) { root.landing = id; flying.fly(t.mapToItem(root, 0, 0)) }
    }
    function rename() {
        const s = root.saved
        if (s && !root.canSave && name.text.trim() && name.text.trim() !== s.name) SkinsService.rename(s.id, name.text)
    }
    function remove() {
        const s = root.saved
        if (root.stage !== "room" || !s || root.onNow && SkinsService.changed) return
        if (!root.onNow) root.tryOn("now")
        SkinsService.remove(s.id, r => { name.text = root.nameNow(); if (r.ok) root.say(qsTr("Removed %1").arg(s.name), () => SkinsService.undoRemove(() => name.text = root.nameNow())); else root.say("[!] " + SkinsService.error, null) })
    }
    property string told: ""
    property var undo: null
    function say(text, undo) { root.told = text; root.undo = undo; hush.interval = undo ? 8000 : 3000; hush.restart() }
    Timer { id: hush; onTriggered: root.told = "" }

    // ── opening ──
    Component.onCompleted: { SkinsService.watchers++; scales.show(root.specOf(null), Qt.point(0.5, 0.5), 0) }
    Component.onDestruction: SkinsService.watchers--
    function _open() {
        if (root.stage !== "waiting" || !root.ready || !root.sized) return
        name.text = root.nameNow()
        if (root.ask) {
            root.stage = "room"
            scales.show(root.specOf(root.ask.skin), Qt.point(0.5, 0.5), Theme.animMs(1300))
            root._wear(root.ask.skin, root.ask.parts)
        } else { root.stage = "room"; root._grow(1); hands.forceActiveFocus(); heal.start() }
    }
    // a skin saved while windows hid its widgets gets a better picture as soon as it stands there without any
    Timer {
        id: heal
        interval: 900
        onTriggered: {
            const s = SkinsService.wornSkin
            if (root.stage === "room" && s && (s.covered || !s.picture) && !SkinsService.changed && shotItem.usable && !shotItem.windows.length && !root.saving)
                shotItem.take(file => { if (file) SkinsService.setPicture(s.id, file) })
        }
    }
    Connections { target: SkinsService; function onSkinsChanged() { if (!name.activeFocus) name.text = root.nameNow() } }

    Item { id: hands; focus: true }          // holds the keyboard whenever the name does not
    Keys.onPressed: e => {
        e.accepted = true
        const k = e.key
        if (root.stage !== "room") return
        if (k === Qt.Key_Escape) { if (root.onNow) root.leave(); else root.tryOn("now") }
        else if (k === Qt.Key_Return || k === Qt.Key_Enter) root.keep()
        else if (k === Qt.Key_Right || k === Qt.Key_Down || k === Qt.Key_Tab) root.step(1)
        else if (k === Qt.Key_Left || k === Qt.Key_Up || k === Qt.Key_Backtab) root.step(-1)
        else if (k === Qt.Key_Home) root.tryOn("now")
        else if (k === Qt.Key_Backspace) root.back()
        else if (k === Qt.Key_Delete) root.remove()
        else if (k === Qt.Key_S) root.save(false)
        else if (k === Qt.Key_U) root.save(true)
        else if (k === Qt.Key_N || k === Qt.Key_F2) { if (!name.readOnly) { name.forceActiveFocus(); Qt.callLater(name.selectAll) } }
        else if (k === Qt.Key_1) root.part("wall")
        else if (k === Qt.Key_2) root.part("bars")
        else if (k === Qt.Key_Z && root.undo) { root.undo(); root.undo = null; root.told = "" }
        else e.accepted = false
    }

    // ── behind everything: the wallpaper you look at, soft and dark ──
    Rectangle { anchors.fill: parent; color: root.ink.base; opacity: root.near > 0 ? 1 : 0 }
    Image {
        anchors.fill: parent
        visible: root.near > 0
        source: WallpaperService.thumbFor(String(((root.onNow || !root.takeWall ? null : root.picked.wall) || { path: WallpaperService.current }).path))
        fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(32, 18); smooth: true; asynchronous: true
        opacity: 0.22
    }

    // ── the desktop ──
    readonly property real tileW: Math.max(132, Math.min(240, Math.round(root.width * 0.105)))
    readonly property real tileH: Math.round(root.tileW * root.height / Math.max(1, root.width))
    readonly property real rowH: root.tileH + 60
    readonly property real roof: head.height + 8
    readonly property real boxH: Math.max(120, root.height - root.roof - info.height - 24 - root.rowH)
    readonly property real boxS: Math.min(root.boxH / Math.max(1, root.height), (root.width - 48) / Math.max(1, root.width))
    Item {
        id: stageBox
        width: root.width; height: root.height
        transformOrigin: Item.TopLeft
        readonly property real s: 1 + (root.boxS - 1) * root.near
        scale: s
        x: (root.width - width * s) / 2
        y: (root.roof + (root.boxH - root.height * root.boxS) / 2) * root.near
        SkinScales {
            id: scales
            anchors.fill: parent
            light: root.ink.signal
            cell: width / (root.near > 0.5 ? 74 : 96)
            onArrived: if (root.stage === "waiting") root.ready = true; else if (root.stage === "done") root.gone(); else root._tell()
        }
        MouseArea { anchors.fill: parent; enabled: root.stage === "room"; onClicked: root.keep(); Accessible.role: Accessible.Graphic; Accessible.name: root.picked.name }
    }
    SkinShot { id: shotItem; width: root.width; height: root.height; picture: root.shot ? root.shot.picture : ""; windows: root.shot ? root.shot.windows : null }
    // the copy that leaves the desktop for its place in the row
    Image {
        id: flying
        property real u: 1
        property point to
        visible: root.landing !== ""
        width: root.width; height: root.height
        source: visible ? FileUrl.of(root.shot ? root.shot.picture : "") : ""
        sourceSize.width: 1280; fillMode: Image.PreserveAspectCrop; cache: false
        transformOrigin: Item.TopLeft
        readonly property real k: Math.max(0, (u - 0.25) / 0.75)
        readonly property real lift: u < 0.25 ? u / 0.25 : 1 - k
        scale: root.boxS + (root.tileW / Math.max(1, root.width) - root.boxS) * k
        x: stageBox.x + (to.x - stageBox.x) * k
        y: stageBox.y + (to.y - stageBox.y) * k - 14 * lift
        function fly(p) { to = p; u = 0; flight.restart() }
        NumberAnimation { id: flight; target: flying; property: "u"; to: 1; duration: Theme.animMs(950); easing.type: Easing.InOutCubic; onFinished: root.landing = "" }
    }

    Item {
        id: rest
        anchors.fill: parent
        opacity: root.ask ? 0 : Math.max(0, root.near * 2 - 1)
        visible: opacity > 0
        SkinsHead { id: head; width: parent.width; view: root }
        // name, what it is, and what you can do with it
        Item {
            id: info
            x: 32; width: parent.width - 64
            y: root.roof + root.boxH + 12
            height: Math.max(words.implicitHeight, acts.implicitHeight)
            Column {
                id: words
                width: Math.max(160, parent.width - acts.width - 24)
                spacing: 4
                TextInput {
                    id: name
                    readOnly: root.pick === "before"
                    maximumLength: 40
                    color: root.ink.text; selectionColor: root.ink.signal; selectedTextColor: root.ink.base
                    font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXl; font.weight: Font.Bold
                    width: Math.min(parent.width, Math.max(120, implicitWidth + 12))
                    clip: true; selectByMouse: true
                    Accessible.role: Accessible.EditableText; Accessible.name: qsTr("Name of this skin")
                    Keys.onReturnPressed: enter()        // not onAccepted: the key would go on to the view and keep the skin
                    Keys.onEnterPressed: enter()
                    function enter() { if (root.canSave) root.save(false); else root.rename(); hands.forceActiveFocus() }
                    Keys.onEscapePressed: { text = root.nameNow(); hands.forceActiveFocus() }
                    onActiveFocusChanged: if (!activeFocus) root.rename()
                    Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; visible: !name.readOnly; color: name.activeFocus ? root.ink.signal : root.ink.muted; opacity: name.activeFocus ? 1 : 0.4 }
                }
                ChamLabel {
                    width: parent.width
                    wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                    font.pixelSize: Theme.sizeLg; font.letterSpacing: 0; font.weight: Font.Normal
                    color: root.ink.muted
                    text: {
                        if (root.picked.gone) return qsTr("[!] Its wallpaper is not there any more. The one you have now stays.")
                        if (root.onNow) return !root.saved ? qsTr("This is on now and not saved. ") + SkinsService.describe(SkinsService.now)
                            : SkinsService.changed ? qsTr("You changed something since you saved %1.").arg(root.saved.name) : SkinsService.describe(root.saved)
                        if (root.takesNothing) return qsTr("Nothing is taken from it. Switch on a part above.")
                        if (root.takeWall && root.takeBars) return SkinsService.describe(root.picked)
                        return root.takeWall ? qsTr("Your bars and widgets with its wallpaper. They take its colours when you keep it.") : qsTr("Its bars and widgets with your wallpaper. They take your colours when you keep it.")
                    }
                }
            }
            Row {
                id: acts
                anchors.right: parent.right
                spacing: 8
                SkinButton { ink: root.ink; bare: true; visible: root.saved !== null && !root.canUpdate; text: qsTr("Remove"); key: "Del"; onClicked: root.remove() }
                SkinButton { ink: root.ink; visible: root.canUpdate; text: root.saved ? qsTr("Update %1").arg(root.saved.name) : ""; key: "U"; enabled: !root.saving; onClicked: root.save(true) }
                SkinButton { ink: root.ink; visible: root.canSave; strong: true; text: root.saved ? qsTr("Save as a new skin") : qsTr("Save this skin"); key: "S"; enabled: !root.saving; onClicked: root.save(false) }
                SkinButton { ink: root.ink; visible: !root.onNow; text: qsTr("Not this one"); key: "Esc"; onClicked: root.tryOn("now") }
                SkinButton { ink: root.ink; visible: !root.onNow; strong: true; text: qsTr("Keep it"); key: "Enter"; enabled: !root.takesNothing; onClicked: root.keep() }
            }
        }
        ListView {
            id: row
            readonly property real all: root.rows.length * (root.tileW + spacing) - spacing
            width: Math.min(parent.width, all + 64)
            x: (parent.width - width) / 2
            y: parent.height - root.rowH; height: root.rowH
            orientation: ListView.Horizontal; spacing: 20
            leftMargin: 32; rightMargin: 32
            clip: all + 64 > parent.width
            model: root.rows
            currentIndex: root.at
            highlightMoveDuration: Theme.animMs(300)
            highlightRangeMode: ListView.ApplyRange; preferredHighlightBegin: width * 0.35; preferredHighlightEnd: width * 0.65
            boundsBehavior: Flickable.StopAtBounds
            Accessible.role: Accessible.List; Accessible.name: qsTr("Your skins")
            SpokenChoice { text: root.picked ? String(root.picked.name || "") : "" }
            delegate: SkinTile {
                required property var modelData
                required property int index
                y: 10
                width: root.tileW
                skin: modelData; ink: root.ink
                picHeight: root.tileH
                picked: index === root.at
                side: index < root.at ? -1 : 1
                gone: root.landing === modelData.id ? 1 : 0
                onChosen: root.tryOn(modelData.id)
                onKept: root.keep()
            }
        }
    }
}
