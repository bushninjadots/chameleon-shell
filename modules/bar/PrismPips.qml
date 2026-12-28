pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// PrismPips — clickable face indicator for PrismStrip (styles: bars | dots | fraction | ticks; position: bottom | side).
// Keeps PrismStrip compact and draws no hardcoded colours (Theme.* tokens only).
Item {
    id: pips
    required property var prism
    readonly property string style: prism.pipStyle || "bars"
    readonly property bool side: (prism.pipPos || "bottom") === "side"
    readonly property bool pinned: prism.facePinned === true
    readonly property int n: prism.n
    readonly property int cur: prism.front

    visible: prism.showPips && pips.n > 1
    z: 10
    implicitWidth: style === "fraction" ? frac.implicitWidth + 6
                 : side ? 8 : pipsFlow.implicitWidth
    implicitHeight: style === "fraction" ? frac.implicitHeight + 2
                  : side ? pipsFlow.implicitHeight : 6
    width: implicitWidth
    height: implicitHeight
    anchors.bottom: side ? undefined : parent.bottom
    anchors.bottomMargin: side ? 0 : 2
    anchors.horizontalCenter: side ? undefined : parent.horizontalCenter
    anchors.right: side ? parent.right : undefined
    anchors.rightMargin: side ? 5 : 0
    anchors.verticalCenter: side ? parent.verticalCenter : undefined
    Accessible.ignored: true

    Text {
        id: frac
        visible: pips.style === "fraction"
        anchors.centerIn: parent
        text: (pips.cur + 1) + "/" + pips.n
        color: pips.pinned ? Theme.signal : fracMa.containsMouse ? Theme.text : Theme.textSecondary
        font.family: Theme.font
        font.pixelSize: Theme.sizeXs
        font.features: Theme.fontFeatures
        font.weight: Font.Medium
        MouseArea {
            id: fracMa
            Accessible.ignored: true   // the module itself is the named control
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pips.prism.roll(1)
        }
    }

    // live hint for hidden faces: "alert" (unread notifications / updates) or "playing" (active media)
    function badgeFor(idx) {
        if (idx === pips.cur) return ""
        const f = pips.prism.faces && pips.prism.faces[idx]
        if (!f || !f.keys) return ""
        const ks = f.keys
        const has = k => { for (let i = 0; i < ks.length; i++) if (ks[i] === k) return true; return false }
        if ((has("notifications") && NotificationService.notifications.length > 0) || (has("updates") && UpdatesService.total > 0)) return "alert"
        if ((has("player") || has("lofi") || has("visualizer")) && MprisService.playing) return "playing"
        return ""
    }

    Grid {
        id: pipsFlow
        visible: pips.style !== "fraction"
        anchors.centerIn: parent
        rows: pips.side ? pips.n : 1
        columns: pips.side ? 1 : pips.n
        spacing: pips.style === "ticks" ? 3 : 4
        Repeater {
            model: pips.style !== "fraction" ? pips.n : 0
            Item {
                id: dot
                required property int index
                readonly property bool active: dot.index === pips.cur
                readonly property string badge: pips.badgeFor(dot.index)
                readonly property real w: pips.style === "dots" ? (dot.active ? 4 : dot.badge ? 4 : 3)
                                      : pips.style === "ticks" ? (pips.side ? (dot.active ? 5 : 3) : (dot.active ? 2 : 1))
                                      : (pips.side ? 2 : (dot.active ? 10 : dot.badge ? 6 : 4))
                readonly property real h: pips.style === "dots" ? (dot.active ? 4 : dot.badge ? 4 : 3)
                                      : pips.style === "ticks" ? (pips.side ? (dot.active ? 2 : 1) : (dot.active ? 4 : 2))
                                      : (pips.side ? (dot.active ? 7 : dot.badge ? 5 : 3) : 2)
                width: pips.side ? 8 : Math.max(dot.w, 4)
                height: pips.side ? Math.max(dot.h, 4) : 6
                Rectangle {
                    anchors.centerIn: parent
                    width: dot.w
                    height: dot.h
                    radius: pips.style === "dots" ? dot.w / 2 : pips.style === "ticks" ? 0 : 1
                    color: dot.active ? Theme.signal
                         : dot.badge === "alert" ? Theme.warning
                         : dot.badge === "playing" ? Theme.nominal
                         : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, pipMa.containsMouse ? 0.72 : (pips.prism.isHovered ? 0.48 : 0.25))
                    border.width: dot.active && pips.pinned ? 1 : 0
                    border.color: Theme.text
                    Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
                }
                ChameleonTooltip {
                    visible: pipMa.containsMouse
                    delay: 250
                    text: String((pips.prism.faces && pips.prism.faces[dot.index] && pips.prism.faces[dot.index].name) || ("FACE " + (dot.index + 1)))
                        + (dot.badge === "alert" ? " · !" : dot.badge === "playing" ? " · ♪" : "")
                        + (dot.active && pips.pinned ? " · PIN" : "")
                }
                MouseArea {
                    id: pipMa
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Show %1").arg(String(pips.prism.faces?.[dot.index]?.name || qsTr("face %1").arg(dot.index + 1)))
                    Accessible.onPressAction: pips.prism.pickFace(dot.index)
                    anchors.fill: parent
                    anchors.margins: -3
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: pips.prism.pickFace(dot.index)
                }
            }
        }
    }
}
