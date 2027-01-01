import QtQuick
import QtQuick.Shapes
import Quickshell.Hyprland
import qs.services
import qs.components
import "../../components/MotionText.js" as MT
import "Plates.js" as Plates

// Workspace pills 1–N. Active = solid vermilion square with dark text. Click to switch, scroll to step.
Module {
    id: root
    readonly property var monitor: bar ? Hyprland.monitorFor(bar.screen) : null
    readonly property int activeId: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : 1
    // 1..max(4, highest id ≤ 10), then every existing workspace above 10 (and the active one) so 11+ still shows
    readonly property var ids: {
        let n = 4
        const extra = []
        for (const ws of Hyprland.workspaces.values) {
            if (ws.id > n && ws.id <= 10) n = ws.id
            else if (ws.id > 10) extra.push(ws.id)
        }
        if (root.activeId > 10 && extra.indexOf(root.activeId) < 0) extra.push(root.activeId)
        const out = []
        for (let i = 1; i <= n; i++) out.push(i)
        return out.concat(extra.sort((a, b) => a - b))
    }
    readonly property int count: root.ids.length
    // Inkline: ink jumps from the old workspace to the new one
    property int _was: root.activeId
    onActiveIdChanged: Qt.callLater(root.hopInk)
    function hopInk() {
        const a = rep.itemAt(root.ids.indexOf(root._was)), b = rep.itemAt(root.ids.indexOf(root.activeId))
        root._was = root.activeId
        if (root.bar?.ink && !root.sectors) root.bar.ink.hop(a, b)
    }
    // occupied = has windows (an empty workspace shown on another monitor still exists, but is not occupied)
    readonly property var busy: {
        const m = ({})
        for (const ws of Hyprland.workspaces.values) if (ws.toplevels && ws.toplevels.values.length > 0) m[ws.id] = true
        return m
    }
    readonly property string wsStyle: ShellState.resolve(barId, moduleKey, "workspaceStyle") || ""
    readonly property bool frameless: root.bar?.shape === "frameless"
    readonly property bool styled: !root.frameless && root.plate !== "" && !root.chevrons && !root.sectors && !root.cell
    readonly property bool pillStyle: !root.frameless && !root.styled && (root.wsStyle === "pills" || root.shapeOverride === "pill" || (root.barCr >= 99 && root.shapeOverride === "inherit"))
    readonly property bool invertedStyle: root.wsStyle === "inverted"
    readonly property bool chevrons: !root.frameless && root.wsStyle === "chevrons"
    readonly property bool sectors: !root.vertical && root.face === "" && !root.cell && root.wsStyle === "sectors"     // SectorTabs (from the Neon Noir rail)
    readonly property bool inNotch: root.section.indexOf("notch") === 0
    readonly property real effH: root.notchMaxH > 0 ? Math.max(14, Math.min(24, Math.floor(root.notchMaxH))) : root.vertical ? 24 : root.surfaceOwned && root._ov.border === "double-bevel" ? 20 : root.wellH
    readonly property real styledH: root.wellH
    readonly property bool tightNotch: root.inNotch && !root.vertical && !root.chevrons && !root.pillStyle && root.count > 6
    function focusInside() {
        let it = root.Window.window ? root.Window.window.activeFocusItem : null
        while (it) { if (it === root) return true; it = it.parent }
        return false
    }
    Connections {
        target: Ui
        function onEditModeChanged() { if (Ui.editMode && root.focusInside()) Qt.callLater(() => root.forceActiveFocus()) }
    }
    // a stepped border can slide its step under the active one (StepHost)
    readonly property string stepKey: root.bar && !root.bar.isCorner ? (root.bar.outputName || "") + ":" + (root.bar.barId || "") : ""
    readonly property Item stepTarget: root.visible && !root.sectors ? snap.target : null
    property Item _given: null       // a bar can hold a second, hidden workspaces module: only take back what this one gave
    function giveStep(item) {
        if (stepKey === "") return
        if (item) Ui.setStepTarget(stepKey, item)
        else if (_given && Ui.stepTargets[stepKey] === _given) Ui.setStepTarget(stepKey, null)
        _given = item
    }
    onStepTargetChanged: giveStep(stepTarget)
    onStepKeyChanged: giveStep(stepTarget)
    Component.onDestruction: giveStep(null)
    function selectWorkspace(id) {
        if (id === root.activeId && root.bar && root.bar.popouts && typeof root.bar.popouts.toggleNamed === "function")
            root.bar.popouts.toggleNamed("overview", false)
        else Hypr.focusWorkspace(id)
    }
    WindowFeedHold { when: root.sectors && root.bar !== null && root.visible }
    // a corner piece shows the number of the workspace you are on over a dot for each; a click opens the overview, scrolling moves on
    readonly property bool numbered: root.face === "hub" || root.cell !== null && root.face === ""
    BarWell {
        id: well
        visible: root.numbered
        mod: root; hovered: spot.containsMouse; pressed: spot.pressed; focused: spot.activeFocus
        Loader { active: root.numbered; sourceComponent: HubFace { kind: "workspaces"; face: root.face === "" ? "cell" : root.face; root: well.mod } }
    }
    MouseArea {
        id: spot
        anchors.fill: parent; visible: root.numbered; enabled: !Ui.editMode; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        activeFocusOnTab: root.numbered && !Ui.editMode
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Workspace %1, open the overview").arg(root.activeId)
        Accessible.onPressAction: Ui.workspaceOverviewOpen = !Ui.workspaceOverviewOpen
        Keys.onReturnPressed: Ui.workspaceOverviewOpen = !Ui.workspaceOverviewOpen
        Keys.onSpacePressed: Ui.workspaceOverviewOpen = !Ui.workspaceOverviewOpen
        onClicked: Ui.workspaceOverviewOpen = !Ui.workspaceOverviewOpen
    }
    implicitWidth: root.numbered ? well.implicitWidth : root.sectors ? sectorTabs.implicitWidth : row.implicitWidth + (root.vertical && !root.chevrons && !root.pillStyle ? 3 : 0)
    implicitHeight: root.numbered ? well.implicitHeight : root.sectors ? sectorTabs.implicitHeight : root.vertical ? row.implicitHeight : root.effH
    SectorTabs {
        id: sectorTabs
        visible: root.sectors
        anchors.verticalCenter: parent.verticalCenter
        screen: root.bar ? root.bar.screen : null
        clients: root.sectors ? Hypr.clients : []
        accentColor: root.accentColor
    }

    // R3 (inspiration round 2): a selection line (or pill capsule in pills mode) snaps to the active item —
    // the leading edge arrives first, trailing edge catches up (no overshoot: DESIGN.md zero bounce). Translate + Scale only; still at rest.
    Item {
        id: snap
        property int built: 0                 // itemAt() is null until an async loader has built the button
        readonly property Item target: built > 0 && rep.count > 0 ? rep.itemAt(root.ids.indexOf(root.activeId)) : null
        readonly property real tL: target ? (root.vertical ? row.y + target.y : row.x + target.x) : 0
        readonly property real tR: target ? tL + (root.vertical ? target.height : target.width) : 0
        property real l: 0
        property real r: 0
        visible: !root.chevrons && !root.sectors && !root.numbered
        function move() {
            const e = MT.snapEdges(l, r, tL, tR, 220)
            la.stop(); ra.stop()
            if (!target || Theme.reducedMotion || (l === 0 && r === 0)) { l = tL; r = tR; return }
            la.to = tL; la.duration = Theme.animMs(e.leftMs)
            ra.to = tR; ra.duration = Theme.animMs(e.rightMs)
            la.start(); ra.start()
        }
        onTLChanged: move()
        onTRChanged: move()
        NumberAnimation { id: la; target: snap; property: "l"; easing.type: Easing.OutCubic }
        NumberAnimation { id: ra; target: snap; property: "r"; easing.type: Easing.OutCubic }
        Rectangle {
            id: snapPill
            visible: root.pillStyle && snap.target !== null
            readonly property real restW: Math.max(1, snap.target ? snap.target.width : 1)
            readonly property real restH: Math.max(1, snap.target ? snap.target.height : 1)
            width: restW
            height: root.vertical ? restH : Math.min(20, root.effH - 2)
            radius: Math.min(width, height) / 2
            x: root.vertical && snap.target ? Math.round((root.width - width) / 2) : 0
            y: root.vertical ? 0 : (root.height - height) / 2
            color: root.accentColor
            transform: [
                Scale {
                    xScale: root.vertical ? 1 : Math.max(0.2, (snap.r - snap.l) / snapPill.restW)
                    yScale: root.vertical ? Math.max(0.2, (snap.r - snap.l) / snapPill.restH) : 1
                },
                Translate { x: root.vertical ? 0 : snap.l; y: root.vertical ? snap.l : 0 }
            ]
        }
        Rectangle {
            id: snapRect
            visible: !root.pillStyle && root.frameless && snap.target !== null
            readonly property real restW: Math.max(1, snap.target ? snap.target.width : 1)
            readonly property real restH: Math.max(1, snap.target ? snap.target.height : 1)
            width: root.vertical ? 2 : restW
            height: root.vertical ? restH : 2
            x: root.vertical && snap.target ? Math.min(root.width - 2, row.x + snap.target.x + snap.target.width + 2) : 0
            y: root.vertical ? 0 : (snap.target ? Math.min(root.height - 2, row.y + snap.target.y + snap.target.height + 1) : 0)
            color: root.invertedStyle ? Theme.text : root.accentColor
            transform: [
                Scale {
                    xScale: root.vertical ? 1 : Math.max(0.2, (snap.r - snap.l) / snapRect.restW)
                    yScale: root.vertical ? Math.max(0.2, (snap.r - snap.l) / snapRect.restH) : 1
                },
                Translate { x: root.vertical ? 0 : snap.l; y: root.vertical ? snap.l : 0 }
            ]
        }
    }

    Grid {
        id: row
        visible: !root.sectors && !root.numbered
        z: 1
        columns: root.vertical ? 1 : Math.max(1, root.count)
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        // plain places, not anchors: one that is dropped would leave the row where it was
        x: root.vertical ? Math.round((root.width - width) / 2) : 0
        y: root.vertical ? 0 : Math.round((root.height - height) / 2)
        spacing: root.styled ? Plates.gap(root.plate, 5) : (root.density === "full" || root.tightNotch) ? 3 : 4
        Repeater {
            id: rep
            onItemAdded: snap.built++
            model: root.count
            Item {
                id: pill
                required property int index
                readonly property int wsId: root.ids[pill.index] || pill.index + 1
                readonly property bool active: wsId === root.activeId
                readonly property bool occupied: root.busy[pill.wsId] === true
                readonly property bool isEmptyDot: !root.chevrons && root.pillStyle && !active && !occupied
                width: root.styled && !root.vertical ? Math.max(24, root.styledH + (root.plate === "blade" ? 6 : 0)) : root.chevrons ? 24
                     : root.vertical ? (pill.isEmptyDot ? 8 : Math.max(20, Math.min(32, root.railW - 4)))
                     : root.pillStyle ? (active ? 28 : occupied ? 20 : 8)
                     : ((root.density === "full" || root.tightNotch) ? 20 : 24)
                height: root.styled ? (!root.vertical ? root.styledH : Plates.round(root.plate) ? width : 24) : root.vertical ? (root.pillStyle ? (pill.isEmptyDot ? 8 : active ? 26 : 20) : 20)
                      : (root.pillStyle ? (pill.isEmptyDot ? 8 : Math.min(20, root.effH - 2)) : Math.min(root.density === "full" ? 18 : 20, Math.max(12, root.effH - 4)))
                WellShape {
                    id: pillBg
                    visible: !root.frameless && !root.chevrons && !(root.pillStyle && pill.active)
                    anchors.fill: parent
                    radius: root.pillStyle ? pill.height / 2
                          : root.shapeOverride !== "inherit" ? 0 : root.ownCorner ? root.wellRadius : Math.min(Math.round(root.barCr * 0.5), 6)
                    cut: root.pillStyle ? 0 : Math.min(4, root.wellCut)
                    skew: root.pillStyle || root.vertical ? 0 : root.wellSkew
                    fill: pill.active ? (root.invertedStyle ? Theme.text : root.accentColor)
                         : pill.isEmptyDot ? Theme.hairline
                         : (root.pillStyle && pill.occupied) ? (mouse.containsMouse ? Theme.surface : Theme.elevated)
                         : (mouse.containsMouse ? Theme.elevated : Theme.surface)
                    kind: root.styled ? root.plate : ""; ink: root.accentColor; zone: root.bar?.edge || "top"; standing: root.vertical; lit: pill.active && !root.invertedStyle
                    first: pill.index === 0; last: pill.index === root.count - 1
                    heat: mouse.containsMouse ? 0.7 : 0
                    lineWidth: root.styled ? (mouse.activeFocus ? 1 : 0) : mouse.activeFocus ? 1 : (pill.active || pill.isEmptyDot ? 0 : 1)
                    line: mouse.activeFocus ? (pill.active ? Theme.text : Theme.signal) : Theme.barOutline
                    Behavior on fill { ColorAnimation { duration: Theme.animMs(120) } }
                }
                Rectangle {
                    visible: !root.chevrons && root.pillStyle && pill.active && mouse.activeFocus
                    anchors.fill: parent; anchors.margins: -2; radius: height / 2
                    color: "transparent"; border.width: 1; border.color: Theme.signal
                }
                Shape {
                    visible: root.chevrons
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeWidth: pill.active && !mouse.activeFocus ? 0 : 1
                        strokeColor: mouse.activeFocus ? (pill.active ? Theme.text : Theme.signal) : pill.occupied ? Theme.textSecondary : Theme.hairline
                        fillColor: pill.active ? root.accentColor : mouse.containsMouse ? Theme.elevated : Theme.base
                        Behavior on strokeColor { ColorAnimation { duration: Theme.animMs(120) } }
                        Behavior on fillColor { ColorAnimation { duration: Theme.animMs(120) } }
                        startX: 1; startY: 0.5
                        PathLine { x: pill.width - 5; y: 0.5 }
                        PathLine { x: pill.width - 0.5; y: pill.height / 2 }
                        PathLine { x: pill.width - 5; y: pill.height - 0.5 }
                        PathLine { x: 1; y: pill.height - 0.5 }
                        PathLine { x: 5; y: pill.height / 2 }
                        PathLine { x: 1; y: 0.5 }
                    }
                }
                BarLabel {
                    visible: !pill.isEmptyDot
                    anchors.centerIn: parent
                    text: root.density === "full" && !root.pillStyle ? String(pill.wsId).padStart(2, "0") : pill.wsId
                    strong: true
                    ignoreTextOverride: pill.active
                    font.pixelSize: root.density === "full" && !root.pillStyle ? Theme.sizeSm : Theme.sizeMd
                    baseColor: pill.active ? (root.frameless ? root.accentColor : Theme.base) : (pill.occupied ? Theme.text : Theme.textSecondary)
                }
                Rectangle {
                    visible: !root.chevrons && !root.pillStyle && !pill.active && pill.occupied
                    width: 8; height: 1.5; radius: 1
                    color: Theme.textSecondary
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 2 }
                }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    anchors.margins: pill.isEmptyDot ? -6 : 0
                    hoverEnabled: true
                    activeFocusOnTab: !Ui.editMode || mouse.activeFocus
                    Accessible.role: Accessible.Button
                    Accessible.name: "Workspace " + pill.wsId + (pill.active ? ", active" : pill.occupied ? ", occupied" : ", empty")
                    Accessible.onPressAction: root.selectWorkspace(pill.wsId)
                    Keys.onReturnPressed: root.selectWorkspace(pill.wsId)
                    Keys.onEnterPressed: root.selectWorkspace(pill.wsId)
                    Keys.onSpacePressed: root.selectWorkspace(pill.wsId)
                    onClicked: root.selectWorkspace(pill.wsId)
                }
            }
        }
    }
    // one workspace per notch / 60 px of touchpad travel; up = previous, like the Super+wheel bind (chameleon-j8t)
    WheelStepper {
        enabled: !Ui.editMode && !root.sectors
        pxPerStep: 60
        onStepped: dir => Hypr.focusWorkspace(dir > 0 ? "e-1" : "e+1")
    }
}
