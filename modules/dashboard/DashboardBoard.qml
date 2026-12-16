pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import qs.services
import qs.components
import qs.modules.bento
import qs.modules.bento.cards
import "../bento/DashboardBoardMath.js" as BoardMath

// DashboardBoard — 3-column fixed/flex widget board (372/395/325) with drag-drop, hidden tray, and hero banner.
Item {
    id: root
    required property var panelBridge
    property bool active: false
    property bool editing: false
    property var colBase: [372, 395, 325]
    property int pageGap: 14
    property real cardRadius: 12
    property int cardBorder: 1
    property real surfaceAlpha: 0.92
    property bool showLegends: false
    property bool hintShown: false

    readonly property var specs: ({
        controls:  { file: "ControlsCard.qml",  fixed: 224, min: 200, delay: 60,  label: "Toggles" },
        media:     { file: "MediaCard.qml",     fixed: false, min: 210, delay: 90, label: "Player" },
        calendar:  { file: "CalendarCard.qml",  fixed: 260, min: 240, delay: 120, label: "Calendar" },
        telemetry: { file: "TelemetryCard.qml", fixed: false, min: 190, delay: 150, label: "Telemetry" },
        notes:     { file: "NotesCard.qml",     fixed: false, min: 150, delay: 180, label: "Notes" },
        timers:    { file: "", fixed: 92, min: 92, delay: 100, label: "Timers", sub: "Stopwatch & countdown pill sync" },
        workspaces:{ file: "WorkspacesCard.qml", fixed: 104, min: 96, delay: 0, label: "Workspaces", sub: "Focused monitor workspace overview" }
    })
    readonly property var allKeys: ["controls", "media", "calendar", "telemetry", "notes", "timers", "workspaces"]
    readonly property var defaultCols: [["controls", "timers", "workspaces"], ["media", "notes"], ["calendar", "telemetry"]]
    readonly property var columns: BoardMath.sanitizeColumns(Array.isArray(ShellState.layout.dashboardColumns) && ShellState.layout.dashboardColumns.length === 3 ? ShellState.layout.dashboardColumns : defaultCols, allKeys)
    readonly property var hiddenKeys: allKeys.filter(k => !columns.some(c => c.indexOf(k) >= 0))
    readonly property int minimumColumnWidth: 260
    readonly property var layoutData: BoardMath.computeSlots(columns, specs, board.width, board.height, boardViewport.width < 3 * minimumColumnWidth + 2 * pageGap ? [1, 1, 1] : colBase, pageGap)
    property real dragViewportX: 0
    property real dragViewportY: 0
    property var editBaseline: null
    property string editStatus: ""
    property string dragKey: ""
    property var dropHint: ({ visible: false, x: 0, y: 0, w: 0, h: 4 })

    onActiveChanged: if (!active) editing = false
    onEditingChanged: {
        if (editing) { editBaseline = columns.map(c => c.slice()); editStatus = ""; hintShown = true; hintTimer.restart() }
        else { editBaseline = null; hintShown = false; hintTimer.stop(); dropHint = ({ visible: false, x: 0, y: 0, w: 0, h: 4 }); dragKey = "" }
    }
    Timer { id: hintTimer; interval: 5000; onTriggered: root.hintShown = false }
    SystemClock { id: heroClock; precision: SystemClock.Minutes }

    function moveDrag(key, bx, by) {
        dragViewportX = bx - boardViewport.contentX; dragViewportY = by - boardViewport.contentY
        const ci = BoardMath.colAt(layoutData.geo, bx, pageGap)
        if (ci < 0) { dropHint = ({ visible: false, x: 0, y: 0, w: 0, h: 4 }); return }
        const ins = BoardMath.insertAt(columns, layoutData.slots, ci, by, key)
        dropHint = BoardMath.dropHintRect(layoutData.geo, layoutData.slots, columns, ci, ins.idx, key, pageGap)
    }
    function endDrag(key, bx, by) {
        dragKey = ""
        dropHint = ({ visible: false, x: 0, y: 0, w: 0, h: 4 })
        const ci = BoardMath.colAt(layoutData.geo, bx, pageGap)
        if (ci < 0) return
        const ins = BoardMath.insertAt(columns, layoutData.slots, ci, by, key)
        applyColumns(BoardMath.moveWidget(columns, key, ci, ins.idx))
    }
    function applyColumns(next) {
        const err = ShellState.set("layout", "dashboardColumns", BoardMath.sanitizeColumns(next, allKeys))
        editStatus = err || qsTr("Layout updated")
    }
    function cancelDrag() { dragKey = ""; dropHint = ({ visible: false, x: 0, y: 0, w: 0, h: 4 }) }
    function undoEdit() { if (editBaseline) applyColumns(editBaseline) }
    function moveByKey(key, dx, dy) {
        const at = layoutData.slots[key]
        if (!at || at.col < 0) return
        const target = Math.max(0, Math.min(2, at.col + dx))
        const pos = Math.max(0, Math.min(columns[target].length, at.index + dy))
        applyColumns(BoardMath.moveWidget(columns, key, target, pos))
        Qt.callLater(() => ensureVisible(key))
    }
    function ensureVisible(key) {
        const s = layoutData.slots[key]
        if (!s || s.col < 0) return
        boardViewport.contentX = Math.max(0, Math.min(boardViewport.contentWidth - boardViewport.width, Math.min(s.x, Math.max(boardViewport.contentX, s.x + s.w - boardViewport.width))))
        boardViewport.contentY = Math.max(0, Math.min(boardViewport.contentHeight - boardViewport.height, Math.min(s.y, Math.max(boardViewport.contentY, s.y + Math.min(s.h, boardViewport.height) - boardViewport.height))))
    }
    Timer {
        interval: 35; repeat: true; running: root.editing && root.dragKey !== ""
        onTriggered: {
            const edge = 32
            const dx = root.dragViewportX < edge ? -10 : root.dragViewportX > boardViewport.width - edge ? 10 : 0
            const dy = root.dragViewportY < edge ? -10 : root.dragViewportY > boardViewport.height - edge ? 10 : 0
            if (!dx && !dy) return
            boardViewport.contentX = Math.max(0, Math.min(boardViewport.contentWidth - boardViewport.width, boardViewport.contentX + dx))
            boardViewport.contentY = Math.max(0, Math.min(boardViewport.contentHeight - boardViewport.height, boardViewport.contentY + dy))
            root.moveDrag(root.dragKey, root.dragViewportX + boardViewport.contentX, root.dragViewportY + boardViewport.contentY)
        }
    }
    function removeWidget(key) { applyColumns(BoardMath.removeWidget(columns, key)) }
    function addWidget(key) { applyColumns(BoardMath.addWidget(columns, key)) }
    function resetLayout() { applyColumns(defaultCols.map(c => c.slice())) }

    ColumnLayout {
        anchors.fill: parent
        spacing: root.pageGap

        // Pinned Hero Banner (stays fixed at top; dims in edit mode)
        Rectangle {
            id: hero
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(Math.max(100, root.height * 0.38), Math.max(132, heroProfile.implicitHeight + 20))
            radius: root.cardRadius
            color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, root.surfaceAlpha)
            border.width: root.cardBorder
            border.color: Theme.hairline
            clip: true

            Flickable {
                anchors.fill: parent; anchors.margins: 10
                contentWidth: width; contentHeight: heroRow.implicitHeight
                clip: true; boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height && !root.editing
                Controls.ScrollBar.vertical: ChameleonScrollBar {}
                RowLayout {
                id: heroRow; width: parent.width; spacing: 12
                ProfileCard { id: heroProfile; panel: root.panelBridge; wide: true; Layout.fillWidth: true }
                ColumnLayout {
                    spacing: 2
                    BentoLabel {
                        Layout.alignment: Qt.AlignRight
                        text: Qt.formatTime(heroClock.date, "HH:mm")
                        font.pixelSize: Theme.sizeXl
                        color: Theme.text
                    }
                    BentoLabel {
                        Layout.alignment: Qt.AlignRight
                        text: Qt.formatDate(heroClock.date, "ddd d MMM").toUpperCase()
                        font.pixelSize: Theme.sizeSm
                        color: Theme.textSecondary
                    }
                }
                }
            }
            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.58)
                visible: root.editing
                BentoLabel { anchors.centerIn: parent; text: qsTr("PINNED HERO"); font.pixelSize: Theme.sizeSm; color: Theme.textSecondary }
            }
        }

        // 3-column board scrolls when the screen cannot fit the cards at readable heights.
        Flickable {
            id: boardViewport
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: Math.max(width, 3 * root.minimumColumnWidth + 2 * root.pageGap)
            contentHeight: Math.max(height, BoardMath.minimumHeight(root.columns, root.specs, root.pageGap))
            boundsBehavior: Flickable.StopAtBounds
            interactive: root.dragKey === "" && (contentHeight > height || contentWidth > width)
            Controls.ScrollBar.vertical: ChameleonScrollBar {}
            Controls.ScrollBar.horizontal: ChameleonScrollBar {}
            Item {
            id: board
            width: boardViewport.contentWidth
            height: boardViewport.contentHeight

            // Drop slot target line
            Rectangle {
                visible: root.dropHint.visible
                x: root.dropHint.x; y: root.dropHint.y
                width: root.dropHint.w; height: root.dropHint.h; radius: 2
                color: Theme.signal
                z: 15
            }

            Repeater {
                model: root.allKeys
                DashboardSlot {
                    required property string modelData
                    readonly property var spec: root.specs[modelData]
                    key: modelData
                    legend: spec.label
                    subtitle: spec.sub || ""
                    cardUrl: spec.file ? Qt.resolvedUrl("../bento/cards/" + spec.file) : ""
                    delay: spec.delay
                    active: root.active
                    retainCard: modelData === "notes" || modelData === "calendar" || modelData === "telemetry"
                    editing: root.editing
                    panelBridge: root.panelBridge
                    showLegend: root.showLegends
                    cardRadius: root.cardRadius
                    cardBorder: root.cardBorder
                    surfaceAlpha: root.surfaceAlpha
                    slot: root.layoutData.slots[modelData] || ({ x: 0, y: 0, w: 0, h: 0 })
                    onDragStarted: k => { root.dragKey = k; root.dragViewportX = x - boardViewport.contentX + width / 2; root.dragViewportY = y - boardViewport.contentY + 16 }
                    onDragMoved: (k, bx, by) => root.moveDrag(k, bx, by)
                    onDragDropped: (k, bx, by) => root.endDrag(k, bx, by)
                    onDeleteClicked: k => root.removeWidget(k)
                    onDragCancelled: root.cancelDrag()
                    onMoveRequested: (k, dx, dy) => root.moveByKey(k, dx, dy)
                    onEditFocused: k => root.ensureVisible(k)
                }
            }

            }
        }
        // Fixed editing toolbar; independent of board scroll position.
            Rectangle {
                id: addTray
                visible: root.editing
                Layout.fillWidth: true; Layout.preferredHeight: 42; radius: 8
                z: 16
                color: Qt.rgba(Theme.elevated.r, Theme.elevated.g, Theme.elevated.b, 0.94)
                border.width: 1; border.color: Theme.signal

                Flickable {
                    anchors.fill: parent; anchors.margins: 5
                    clip: true; contentWidth: trayRow.implicitWidth; contentHeight: height
                    boundsBehavior: Flickable.StopAtBounds
                    Controls.ScrollBar.horizontal: ChameleonScrollBar {}
                    Row {
                    id: trayRow
                    anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    BentoLabel { visible: root.hiddenKeys.length > 0; text: qsTr("ADD:"); font.pixelSize: Theme.sizeXs; color: Theme.textSecondary; anchors.verticalCenter: parent.verticalCenter }
                    Repeater {
                        model: root.hiddenKeys
                        Rectangle {
                            required property string modelData
                            readonly property var spec: root.specs[modelData]
                            width: chipLbl.implicitWidth + 18; height: 30; radius: 12
                            color: chipAct.containsMouse ? Theme.surface : Theme.base
                            border.width: 1; border.color: chipAct.activeFocus ? Theme.signal : Theme.hairline
                            BentoLabel { id: chipLbl; anchors.centerIn: parent; text: "+ " + parent.spec.label; font.pixelSize: Theme.sizeSm; color: Theme.text }
                            PanelAction { id: chipAct; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; label: qsTr("Add %1").arg(parent.spec.label); onActivated: root.addWidget(modelData) }
                        }
                    }
                    Rectangle {
                        width: 30; height: 30; radius: 12
                        color: rstAct.containsMouse ? Theme.warning : Theme.base
                        border.width: 1; border.color: Theme.hairline
                        BentoLabel { anchors.centerIn: parent; text: "↺"; font.pixelSize: Theme.sizeMd; color: rstAct.containsMouse ? Theme.base : Theme.textSecondary }
                        PanelAction { id: rstAct; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; label: qsTr("Reset board layout"); onActivated: root.resetLayout() }
                    }
                    Rectangle {
                        width: 62; height: 30; radius: 6; color: Theme.base; border.width: 1; border.color: Theme.hairline
                        BentoLabel { anchors.centerIn: parent; text: qsTr("UNDO"); font.pixelSize: Theme.sizeRead }
                        PanelAction { anchors.fill: parent; label: qsTr("Undo dashboard editing session"); onActivated: root.undoEdit() }
                    }
                    BentoLabel { anchors.verticalCenter: parent.verticalCenter; text: root.editStatus || qsTr("Focus grip + arrow keys to move"); font.pixelSize: Theme.sizeRead; color: Theme.textSecondary }
                    }
                }
            }

    }
}
