import QtQuick
import qs.services
import qs.components
import "Inkline.js" as I

// InklineWords — news in the middle of the bar: the ink rises from the line into words, which turn into ordinary sharp text
// to read, and falls back when they have been up long enough. The modules in the middle fade while it speaks (InklineLayer.dim).
Item {
    id: root
    required property var bar
    property real cx: 0                         // where the words sit
    property real cy: 0
    property real room: 300                     // the most they may take
    property real lineY: 0
    property real outward: 1
    property real hostW: 0                      // the middle island's width; wider words bring their own plate
    property bool island: false
    readonly property bool up: root.cur !== null && !root.leaving
    readonly property bool shown: root.up || !ink.away
    readonly property string kind: root.cur ? root.cur.kind : ""
    property var cur: null
    property var next: null
    property bool leaving: false
    signal picked(string kind)

    function say(w) {
        if (!w || !w.head) return
        if (root.cur && root.up && root.cur.kind === w.kind && (I.isLevel(w.kind) || w.head === root.cur.head && w.text === root.cur.text)) { root.cur = w; return }
        if (root.cur) { root.next = w; root.leave(150); return }
        root.leaving = false
        root.cur = w
        Qt.callLater(() => ink.pourIn(I.isLevel(w.kind) ? 260 : 620))
    }
    function hush() { root.next = null; root.leave(320) }
    function leave(ms) {
        if (!root.cur) return
        root.leaving = true
        if (ink.away) root.done(); else ink.pourOut(ms)
    }
    function done() {
        if (!root.leaving) return
        root.leaving = false; root.cur = null
        const w = root.next; root.next = null
        if (w) root.say(w)
    }

    readonly property real wide: Math.min(root.room, Math.ceil(face.implicitWidth))
    readonly property bool plated: root.island && root.wide + 28 > root.hostW
    AdaptiveContainer {
        visible: root.plated && opacity > 0
        opacity: root.up ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMove } }
        barId: root.bar.barId; onBar: true
        edge: root.bar.edge
        chassisProfile: Number(inh("cornerRadius", 0)) >= 99 || root.bar.shape === "pill" ? "inherit" : "island"
        fillMode: inh("fill", "solid"); borderMode: inh("border", "hairline"); textFloor: 0
        width: Math.max(root.hostW, root.wide + 32); height: root.bar.barH
        x: Math.round(root.cx - width / 2); y: Math.round(root.cy - height / 2)
    }
    InklinePour {
        id: ink
        anchors.fill: parent
        box: Qt.rect(Math.round(root.cx - root.wide / 2), Math.round(root.cy - face.height / 2), root.wide, face.height)
        mouth: Qt.vector4d(root.cx, root.lineY, root.wide * 1.5, root.outward)
        cell: 1.05
        limit: 7000
        inkOpacity: 1 - crisp.opacity
        onGone: root.done()
        Item { anchors.fill: parent; Face { id: face; w: root.cur; limit: root.room; onImplicitWidthChanged: ink.refresh() } }
    }
    Item {
        id: crisp
        x: ink.box.x; y: ink.box.y; width: ink.box.width; height: ink.box.height
        visible: opacity > 0 && !ink.plain
        opacity: ink.settled && root.up ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: root.up ? Theme.animMove : Theme.animTap } }
        Face { w: root.cur; limit: root.room }
    }
    MouseArea {
        enabled: root.up && (root.kind === "notify" || root.kind === "music")
        visible: enabled
        x: root.cx - width / 2; y: root.cy - height / 2
        width: Math.max(root.wide + 24, 24); height: root.bar.barH
        cursorShape: Qt.PointingHandCursor
        onClicked: root.picked(root.kind)
    }
    Accessible.role: Accessible.StaticText
    Accessible.name: root.cur ? (root.cur.head + " " + root.cur.text).trim() : ""

    component Face: Row {
        id: row
        property var w: null
        property real limit: 400
        height: Math.ceil(Theme.sizeLg * 1.5)
        spacing: 8
        readonly property color tint: row.w && row.w.fault ? Theme.warning : Theme.text
        Text {
            id: head
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: row.w ? (row.w.fault ? "[!] " : "") + row.w.head : ""
            color: row.tint
            width: Math.min(implicitWidth, row.limit)
            elide: Text.ElideRight
            font { family: Theme.font; pixelSize: Theme.sizeLg; weight: Font.Bold }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: text !== "" && width > Math.min(24, implicitWidth - 1)
            textFormat: Text.PlainText
            text: row.w ? row.w.text : ""
            color: row.w && row.w.fault ? row.tint : Theme.textSecondary
            width: Math.min(implicitWidth, Math.max(0, row.limit - head.width - row.spacing))
            elide: Text.ElideRight
            font { family: Theme.font; pixelSize: Theme.sizeLg; weight: Font.Medium; features: Theme.fontFeatures }
        }
    }
}
