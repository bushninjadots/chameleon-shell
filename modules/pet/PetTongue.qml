pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.components

// PetTongue — Cham's tongue tricks.
// Crumbs: a notification you dismiss (or that closes) drops as a little crumb with its app icon from the toast corner;
// it falls beside him, his tongue zaps it, he chews and burps a bubble with the icon. "Clear all" is a feast (up to 6).
// Cursor licks: hold the pointer still on him for 2.5 s and he licks it (twice if you do it again soon), with a sparkle.
// Awake and on the floor only; nothing under reduced motion. Lives inside DeskPet's floor window (its coordinates).
Item {
    id: tg
    required property var pet              // DeskPet: phys, origin, screen, brain, pointer, lick(), chew()
    anchors.fill: parent

    readonly property bool awake: !Theme.reducedMotion && tg.pet.visible
                                  && ["wander", "curious", "petted"].indexOf(tg.pet.brain.state) >= 0
    property var known: ({})               // live notification id -> its icon
    property var queue: []
    property string icon: ""               // the crumb in flight
    property bool flying: false
    property real t: 0                     // 0..1 the fall
    property real eat: 0                   // 0..1 pulled into his mouth
    property string burpIcon: ""

    function scan() {
        const list = NotificationService.notifications || []
        const live = {}, gone = []
        for (let i = 0; i < list.length; i++) { const e = list[i]; if (e && !e.dismissed) live[e.id] = e.appIcon || e.image || "" }
        for (const k in tg.known) if (!(k in live)) gone.push(tg.known[k])
        tg.known = live
        if (gone.length && tg.awake) { tg.queue = tg.queue.concat(gone).slice(0, 6); if (!tg.flying) tg.next() }
    }
    Component.onCompleted: { const list = NotificationService.notifications || []; const m = {}; for (let i = 0; i < list.length; i++) if (list[i] && !list[i].dismissed) m[list[i].id] = list[i].appIcon || ""; tg.known = m }
    Connections { target: NotificationService; function onNotificationsChanged() { tg.scan() } }

    function next() {
        if (!tg.queue.length || !tg.awake) { tg.queue = []; tg.flying = false; return }
        tg.icon = tg.queue[0]; tg.queue = tg.queue.slice(1)
        tg.t = 0; tg.eat = 0; tg.flying = true
        meal.restart()
    }
    function src(i) {
        if (!i) return ""
        if (i.indexOf("://") > 0) return i
        if (i.charAt(0) === "/") return "file://" + i
        return Quickshell.iconPath(i, true)
    }

    // screen-local floor origin of this window, so the crumb can start from the screen's top-right corner
    readonly property real ox: tg.pet.screen ? tg.pet.origin.x - tg.pet.screen.x : 0
    readonly property real oy: tg.pet.screen ? tg.pet.origin.y - tg.pet.screen.y : 0
    readonly property real mouthX: tg.pet.phys.x
    readonly property real mouthY: tg.pet.phys.y + 5
    readonly property real side: tg.pet.phys.x < width - 120 ? 1 : -1          // lands on his right unless he is at the edge
    readonly property real landX: tg.mouthX + 46 * tg.side
    readonly property real landY: tg.mouthY + 12
    readonly property real fromX: (tg.pet.screen ? tg.pet.screen.width : 1920) - 80 - tg.ox
    readonly property real fromY: 80 - tg.oy

    SequentialAnimation {
        id: meal
        NumberAnimation { target: tg; property: "t"; to: 1; duration: Theme.animMs(950); easing.type: Easing.InQuad }
        ScriptAction { script: tg.pet.lick(Math.atan2(tg.landY - tg.mouthY, tg.landX - tg.mouthX)) }
        PauseAnimation { duration: 90 }
        NumberAnimation { target: tg; property: "eat"; to: 1; duration: Theme.animMs(150); easing.type: Easing.InCubic }
        ScriptAction { script: { tg.pet.chew(); tg.burpIcon = tg.icon; burp.restart() } }
        PauseAnimation { duration: 420 }
        ScriptAction { script: tg.next() }
    }

    // the crumb: falls from the toast corner to beside him, then is eaten. Its own click-through Top layer over the
    // whole screen (the floor strip is too short to fall through), only while one is in flight.
    LazyLoader {
        active: tg.flying
        PanelWindow {
            screen: tg.pet.screen
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            mask: Region {}
            WlrLayershell.namespace: "chameleon-pet-crumb"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            Rectangle {
                visible: tg.eat < 1
                width: 18; height: 18; radius: 5
                x: tg.ox + (tg.fromX + (tg.landX - tg.fromX) * tg.t) * (1 - tg.eat) + tg.mouthX * tg.eat - width / 2
                y: tg.oy + (tg.fromY + (tg.landY - tg.fromY) * tg.t * tg.t) * (1 - tg.eat) + tg.mouthY * tg.eat - height / 2
                scale: 1 - tg.eat * 0.6
                rotation: tg.t * 540
                color: Theme.surface; border.width: 1; border.color: Theme.hairline
                IconImage { anchors.centerIn: parent; implicitSize: 14; source: tg.src(tg.icon); visible: status === Image.Ready }
            }
        }
    }

    // burp: a bubble with what he just ate
    Rectangle {
        id: bubble
        visible: opacity > 0
        opacity: 0
        x: tg.pet.phys.x + 8; y: tg.pet.phys.y - 64
        width: burpRow.implicitWidth + 12; height: 22; radius: 11
        color: Theme.surface; border.width: 1; border.color: Theme.hairline
        Row {
            id: burpRow
            anchors.centerIn: parent; spacing: Theme.spaceXs
            IconImage { implicitSize: 14; source: tg.src(tg.burpIcon); visible: status === Image.Ready; anchors.verticalCenter: parent.verticalCenter }
            ChamLabel { text: "burp"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; anchors.verticalCenter: parent.verticalCenter }
        }
        SequentialAnimation {
            id: burp
            NumberAnimation { target: bubble; property: "opacity"; to: 1; duration: Theme.animMs(120) }
            NumberAnimation { target: bubble; property: "y"; from: tg.pet.phys.y - 56; to: tg.pet.phys.y - 66; duration: Theme.animMs(1300); easing.type: Easing.OutCubic }
            NumberAnimation { target: bubble; property: "opacity"; to: 0; duration: Theme.animMs(300) }
        }
    }

    // cursor licks
    property real lastLick: -1e12
    Timer {
        id: lickWait
        interval: 2500
        onTriggered: {
            const p = tg.pet.pointer
            if (!p || !tg.awake || tg.flying) return
            const again = Date.now() - tg.lastLick < 8000
            tg.lastLick = Date.now()
            tg.pet.lick()
            if (again) twice.restart()
            spark.x = p.x + 4; spark.y = p.y - 14; sparkle.restart()
        }
    }
    Timer { id: twice; interval: 330; onTriggered: tg.pet.lick() }
    Connections { target: tg.pet; function onPointerChanged() { if (tg.pet.pointer) lickWait.restart(); else lickWait.stop() } }
    ChamLabel {
        id: spark
        opacity: 0
        text: "✦"; color: Theme.prismPrimary; font.pixelSize: Theme.sizeSm
        Accessible.ignored: true
        SequentialAnimation {
            id: sparkle
            NumberAnimation { target: spark; property: "opacity"; to: 1; duration: Theme.animMs(80) }
            ParallelAnimation {
                NumberAnimation { target: spark; property: "opacity"; to: 0; duration: Theme.animMs(700) }
                NumberAnimation { target: spark; property: "y"; to: spark.y - 12; duration: Theme.animMs(700); easing.type: Easing.OutCubic }
            }
        }
    }
}
