pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services
import qs.components

// MiniWindow — one real window drawn inside a workspace miniature: cut-corner outline (sandbox .mw), app icon, title
// on large stage windows. Focused = signal stroke, hidden = dashed + faded, lifted (being dragged) = ghosted.
// Press/move/release are reported to the overview in its coordinates so a window can be carried to another workspace.
Item {
    id: mw
    required property var rect          // one OverviewMath.miniRects() entry
    property bool focused: false
    property bool lifted: false
    property bool showTitle: false
    property bool interactive: true
    property bool hoverLift: false
    property int capture: 0             // window contents: 0 none, 1 one frame (strip thumbs), 2 live (stage)
    property Item space: null           // the overview item that drag coordinates are reported in
    signal grabbed(var rect, Item source, real x, real y)
    signal dragged(real x, real y)
    signal dropped()
    signal cancelled()
    signal middleClicked(string addr)

    readonly property var entry: AppCatalog.entryForClass(mw.rect.cls)
    readonly property bool hot: mouse.containsMouse && mw.hoverLift
    // Hypr.clients addresses carry "0x"; HyprlandToplevel.address may not
    readonly property var toplevel: mw.capture > 0 && mw.rect.addr
        ? Hyprland.toplevels.values.find(t => t.address === mw.rect.addr || "0x" + t.address === mw.rect.addr) || null : null
    readonly property bool hasContent: Boolean(shot.item && shot.item.hasContent)
    x: mw.rect.x
    y: mw.rect.y
    z: mw.rect.z
    width: mw.rect.w
    height: mw.rect.h
    opacity: mw.lifted ? 0.15 : mw.rect.hidden ? 0.35 : 1
    Behavior on opacity { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
    transform: Translate { y: mw.hot ? -2 : 0; Behavior on y { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } } }

    CutShape {
        anchors.fill: parent
        tr: mw.rect.tr
        bl: mw.rect.bl
        dashed: mw.rect.hidden
        fill: mw.rect.hidden ? "transparent"
            : mw.hot ? Qt.rgba(Theme.elevated.r * 0.8 + Theme.signal.r * 0.2, Theme.elevated.g * 0.8 + Theme.signal.g * 0.2,
                               Theme.elevated.b * 0.8 + Theme.signal.b * 0.2, 0.96)
            : Qt.rgba(Theme.elevated.r, Theme.elevated.g, Theme.elevated.b, 0.92)
        stroke: mw.focused ? Theme.signal : mw.hot ? Theme.text : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.22)
    }
    Loader {
        id: shot
        anchors.fill: parent; anchors.margins: 1
        active: mw.capture > 0 && !mw.rect.hidden && mw.width > 16 && mw.height > 12 && Boolean(mw.toplevel && mw.toplevel.wayland)
        sourceComponent: ScreencopyView {
            captureSource: mw.toplevel ? mw.toplevel.wayland : null
            live: mw.capture === 2
            constraintSize: Qt.size(shot.width, shot.height)
            opacity: hasContent ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }
        }
    }
    AppIcon {
        visible: mw.height > 14 && !mw.hasContent
        anchors.centerIn: parent
        entry: mw.entry
        appId: mw.entry ? mw.entry.id : mw.rect.cls
        size: Math.round(Math.max(9, Math.min(22, Math.min(mw.width, mw.height) * 0.3)))
        fallbackColor: mw.focused ? Theme.signal : Theme.muted
    }
    Rectangle {                         // title plate over live contents
        visible: mw.hasContent && titleText.visible
        x: 1; y: 1; width: mw.width - 2; height: titleText.height + 10
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72)
    }
    Text {
        id: titleText
        visible: mw.showTitle && mw.width > 120 && mw.height > 50
        x: 8; y: 5
        width: mw.width - 16 - mw.rect.tr
        text: mw.rect.title
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Theme.textSecondary
        font.family: Theme.font
        font.pixelSize: Theme.sizeSm
        font.letterSpacing: 0.4
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: mw.interactive
        hoverEnabled: mw.interactive
        preventStealing: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        function at(m) { return mw.space ? mw.mapToItem(mw.space, m.x, m.y) : Qt.point(m.x, m.y) }
        onPressed: m => {
            if (m.button !== Qt.LeftButton) return
            const p = at(m)
            mw.grabbed(mw.rect, mw, p.x, p.y)
        }
        onPositionChanged: m => { if (pressed) { const p = at(m); mw.dragged(p.x, p.y) } }
        onReleased: m => { if (m.button === Qt.LeftButton) mw.dropped() }
        onCanceled: mw.cancelled()
        onClicked: m => { if (m.button === Qt.MiddleButton) mw.middleClicked(mw.rect.addr) }
    }
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Window ") + mw.rect.title + (mw.focused ? qsTr(", focused") : "")
}
