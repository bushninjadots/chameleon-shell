pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.services

// CanvasSpine — dual-mode spatial workspace spine:
// - Canvas mode: vertical graduated hairline with live clock, rotated diamond workspace nodes, pips & spectrum.
// - Edit mode: flat horizontal workspace rail with diamond nodes & DONE trigger.
Item {
    id: spine

    required property Item host
    property bool editMode: false
    property real spineLength: 420
    property real railWidth: 1040
    property real reveal: 1
    property real flipAngle: 0

    function wsAtScreen(px, py) {
        const rep = editMode ? (horiz.visible ? horizNodeRep : null) : (vert.visible ? vertNodeRep : null)
        if (!rep) return -1
        for (let i = 0; i < rep.count; i++) {
            const it = rep.itemAt(i)
            if (!it || !it.modelData) continue
            const p = it.mapFromItem(spine.host, px, py)
            if (p.x >= 0 && p.x <= it.width && p.y >= 0 && p.y <= it.height) return it.modelData.id
        }
        return -1
    }

    function nodeScreenPos(wsId) {
        const rep = editMode ? (horiz.visible ? horizNodeRep : null) : (vert.visible ? vertNodeRep : null)
        if (!rep) return null
        for (let i = 0; i < rep.count; i++) {
            const it = rep.itemAt(i); if (!it || !it.modelData || it.modelData.id !== wsId) continue
            const p = it.mapToItem(spine.host, editMode ? (it.width * 0.5) : railBox.cx, editMode ? 27 : (it.height * 0.5))
            return { x: p.x, y: p.y }
        }
        return null
    }

    function nodeScreenPositions() {
        const out = {}
        const rep = editMode ? (horiz.visible ? horizNodeRep : null) : (vert.visible ? vertNodeRep : null)
        if (!rep) return out
        for (let i = 0; i < rep.count; i++) {
            const it = rep.itemAt(i); if (!it || !it.modelData) continue
            const p = it.mapToItem(spine.host, editMode ? (it.width * 0.5) : railBox.cx, editMode ? 27 : (it.height * 0.5))
            out[it.modelData.id] = { x: p.x, y: p.y }
        }
        return out
    }

    function spineSpanScreenRect() {
        if (!editMode && vert.visible) {
            const p0 = railBox.mapToItem(spine.host, railBox.cx, 0), p1 = railBox.mapToItem(spine.host, railBox.cx, railBox.height)
            return { x0: p0.x, y0: p0.y, x1: p1.x, y1: p1.y, horiz: false }
        }
        if (editMode && horiz.visible) {
            const p0 = horiz.mapToItem(spine.host, horiz.trackLeft, 27), p1 = horiz.mapToItem(spine.host, horiz.trackRight, 27)
            return { x0: p0.x, y0: p0.y, x1: p1.x, y1: p1.y, horiz: true }
        }
        return null
    }

    readonly property var slots: host.wsList || []
    readonly property string timeStr: Qt.formatDateTime(ChronoService.zoned(clock.date), ChronoService.timeFormat(true))
    readonly property string dateStr: Qt.formatDateTime(ChronoService.zoned(clock.date), "ddd d MMM")

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
        enabled: !spine.editMode && spine.host.shown && spine.visible
    }

    // ── Vertical Spine (Canvas mode) ───────────────────────────────────────────
    Item {
        id: vert
        visible: !spine.editMode
        anchors.fill: parent
        transform: [
            Translate { y: Theme.reducedMotion ? 0 : 8 * (1 - spine.reveal) },
            Rotation {
                origin.x: vert.width * 0.5
                origin.y: vert.height * 0.5
                axis { x: 0; y: 1; z: 0 }
                angle: spine.flipAngle
            }
        ]

        Rectangle {
            visible: clkCol.visible
            anchors.centerIn: clkCol
            width: Math.max(84, clkCol.implicitWidth + 16)
            height: clkCol.implicitHeight + 8
            radius: Theme.corner(4)
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72)
            border.width: 1; border.color: Theme.hairline
        }
        Column {
            id: clkCol
            anchors.horizontalCenter: parent.horizontalCenter
            y: 0
            spacing: 2
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: spine.timeStr
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeLg; font.weight: Font.Bold; font.letterSpacing: 2
                color: Theme.text
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: spine.dateStr
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead
                color: Theme.textSecondary
            }
        }

        Item {
            id: railBox
            x: 0; y: clkCol.height + 10
            width: parent.width
            height: Math.max(220, spine.spineLength)

            readonly property real cx: Math.round(width / 2)

            Rectangle {
                x: railBox.cx; y: 0; width: 1; height: parent.height
                opacity: spine.host.inkActive ? 0.16 : 1.0
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.textSecondary }
                    GradientStop { position: 0.12; color: Theme.hairline }
                    GradientStop { position: 0.88; color: Theme.hairline }
                    GradientStop { position: 1.0; color: Theme.textSecondary }
                }
            }
            Rectangle { x: railBox.cx - 6; y: 0; width: 13; height: 1; color: Theme.textSecondary }
            Rectangle { x: railBox.cx - 6; y: parent.height - 1; width: 13; height: 1; color: Theme.textSecondary }

            Repeater {
                model: Math.max(4, Math.floor(railBox.height / 16))
                Rectangle {
                    required property int index
                    readonly property bool maj: index % 4 === 0
                    x: railBox.cx + 6
                    y: 8 + index * 16
                    width: maj ? 7 : 3
                    height: 1
                    color: Theme.text
                    opacity: (maj ? 0.30 : 0.14) * (spine.host.inkActive ? 0.50 : 1.0)
                }
            }

            Repeater {
                id: vertNodeRep
                model: spine.slots
                Item {
                    id: node
                    required property var modelData
                    required property int index
                    readonly property bool isAct: modelData.id === spine.host.activeId
                    readonly property bool isSel: index === spine.host.selectedIdx
                    readonly property int wins: spine.host.windowCount(modelData.id)
                    readonly property real stepY: Math.min(38, Math.max(24, (railBox.height - 96) / Math.max(1, spine.slots.length)))
                    x: 0
                    y: 22 + index * stepY - height / 2
                    width: railBox.width
                    height: Math.max(24, Math.min(30, stepY))   // hit row: at least 24 px, never past the next node

                    Rectangle {
                        anchors.centerIn: spineNumLbl
                        width: Math.max(20, spineNumLbl.implicitWidth + 8); height: spineNumLbl.implicitHeight + 2; radius: Theme.corner(3)
                        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72)
                        border.width: node.isAct ? 1 : 0; border.color: Theme.signal
                    }
                    Text {
                        id: spineNumLbl
                        x: railBox.cx - 38; width: 22
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: node.modelData.isNew ? "+" : String(node.modelData.id)
                        font.family: Theme.fontMono; font.pixelSize: Theme.sizeLg
                        font.weight: node.isAct ? Font.Bold : Font.Normal
                        color: node.isAct ? Theme.signal : (nodeMa.containsMouse || node.isSel ? Theme.text : Theme.textSecondary)
                    }

                    Rectangle {
                        x: railBox.cx - 4; y: parent.height / 2 - 4; width: 9; height: 9
                        rotation: 45
                        color: node.isAct ? Theme.signal : Theme.base
                        border.width: 1
                        border.color: node.isAct || node.isSel || nodeMa.containsMouse ? Theme.signal : Theme.hairline
                    }

                    Rectangle {
                        visible: node.isAct
                        x: railBox.cx - 8; y: parent.height / 2 - 8; width: 17; height: 17
                        rotation: 45
                        color: "transparent"
                        border.width: 1
                        border.color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.45)
                    }

                    Row {
                        x: railBox.cx + 18
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3
                        Repeater {
                            model: Math.min(4, node.wins)
                            Rectangle { width: 3; height: 3; color: node.isAct ? Theme.signal : Theme.textSecondary }
                        }
                    }

                    MouseArea {
                        id: nodeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        Accessible.role: Accessible.Button
                        Accessible.name: qsTr("Workspace %1").arg(node.modelData.id)
                        Accessible.onPressAction: spine.host.activateCard(node.modelData)
                        onClicked: spine.host.activateCard(node.modelData)
                    }
                }
            }

            // Horizontal spectrum hairlines at bottom of vertical rail
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                spacing: 3
                Repeater {
                    model: 8
                    Rectangle {
                        id: specBar
                        required property int index
                        readonly property real amp: spine.visible && !Theme.reducedMotion && AudioService.spectrum && AudioService.spectrum.length
                            ? Number(AudioService.spectrum[index % AudioService.spectrum.length]) || 0 : 0
                        anchors.horizontalCenter: parent.horizontalCenter
                        // fixed width scaled about its centre: a level change never re-lays-out the column
                        width: 34
                        height: 1.5
                        transform: Scale { origin.x: specBar.width / 2; xScale: (6 + 28 * Math.max(0.12, specBar.amp)) / specBar.width }
                        color: Theme.signal
                        opacity: index % 2 === 0 ? 0.85 : 0.45
                    }
                }
            }
        }
    }

    // ── Horizontal Edit Rail (Edit mode) ───────────────────────────────────────
    Item {
        id: horiz
        visible: spine.editMode && spine.reveal > 0.01
        opacity: spine.reveal
        width: spine.railWidth
        height: 54
        anchors.horizontalCenter: parent.horizontalCenter
        transform: [
            Scale {
                origin.x: horiz.width * 0.5
                origin.y: horiz.height * 0.5
                xScale: Theme.reducedMotion ? 1 : (0.72 + 0.28 * spine.reveal)
                yScale: 1
            },
            Rotation {
                origin.x: horiz.width * 0.5
                origin.y: horiz.height * 0.5
                axis { x: 1; y: 0; z: 0 }
                angle: Theme.reducedMotion ? 0 : (1 - spine.reveal) * -75
            }
        ]

        CanvasSurface { anchors.fill: parent; bgAlpha: spine.host.inkActive ? 0.74 : 0.88 }
        MouseArea { anchors.fill: parent; z: -1 }

        readonly property real trackLeft: 28
        readonly property real trackRight: width - 98
        readonly property real trackSpan: Math.max(80, trackRight - trackLeft)

        Rectangle {
            x: horiz.trackLeft; y: 27; width: horiz.trackSpan; height: 1
            opacity: spine.host.inkActive ? 0.16 : 1.0
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Theme.textSecondary }
                GradientStop { position: 0.1; color: Theme.hairline }
                GradientStop { position: 0.9; color: Theme.hairline }
                GradientStop { position: 1.0; color: Theme.textSecondary }
            }
        }

        Repeater {
            id: horizNodeRep
            model: spine.slots
            Item {
                id: hNode
                required property var modelData
                required property int index
                readonly property bool isAct: modelData.id === spine.host.activeId
                readonly property bool isOver: modelData.id === spine.host.dropWs
                readonly property int wins: spine.host.windowCount(modelData.id)
                readonly property real cx: horiz.trackLeft + 26 + (horiz.trackSpan - 52) * (spine.slots.length > 1 ? index / (spine.slots.length - 1) : 0.5)
                x: cx - 34; y: 0; width: 68; height: 54

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 5
                    text: hNode.modelData.isNew ? qsTr("New") : String(hNode.modelData.id)
                    font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold
                    color: hNode.isAct || hNode.isOver ? Theme.signal : Theme.text
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 23; width: 9; height: 9; rotation: 45
                    color: hNode.isAct || hNode.isOver ? Theme.signal : Theme.base
                    border.width: 1
                    border.color: hNode.isAct || hNode.isOver ? Theme.signal : Theme.hairline
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 38
                    visible: !hNode.modelData.isNew
                    text: hNode.wins === 0 ? qsTr("Empty") : hNode.wins === 1 ? qsTr("1 window") : qsTr("%1 windows").arg(hNode.wins)
                    font.family: Theme.font; font.pixelSize: Theme.sizeSm
                    color: hNode.isAct || hNode.isOver ? Theme.signal : Theme.textSecondary
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button
                    Accessible.name: hNode.modelData.isNew ? qsTr("New workspace %1").arg(hNode.modelData.id)
                                                           : qsTr("Workspace %1, %2 windows").arg(hNode.modelData.id).arg(hNode.wins)
                    Accessible.onPressAction: spine.host.activateCard(hNode.modelData)
                    onClicked: spine.host.activateCard(hNode.modelData)
                }
            }
        }

        CanvasDoneButton { x: horiz.width - 84; y: 14; host: spine.host; focusable: spine.editMode }
    }
}
