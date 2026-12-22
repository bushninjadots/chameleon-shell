pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// WORKSPACES tab (herdr-notch list): summary counts · fault / offline notices · urgency-sorted rows grouped by
// machine. Resting on a row for 160ms inspects it (flyout: the drawer slides the DetailCard out beside the panel;
// split: the embedded card on the right follows). compact: list only.
Item {
    id: view

    required property string layoutMode          // flyout | split | compact
    property string statusFilter: "all"          // all | needs | working | done
    property int selectedIndex: 0
    property var inspectedWorkspace: null

    readonly property bool split: layoutMode === "split"
    readonly property var rawGroups: HerdrService.machineGroups || []
    function matchesFilter(w) {
        if (statusFilter === "all") return true
        const st = (w && (w.state || (w.top && w.top.state))) || "idle"
        if (statusFilter === "needs") return st === "needs" || st === "fault"
        return st === statusFilter
    }
    readonly property var groups: {
        if (statusFilter === "all") return rawGroups
        const out = []
        for (const g of rawGroups) {
            const ws = (g.workspaces || []).filter(matchesFilter)
            if (ws.length) out.push(Object.assign({}, g, { workspaces: ws }))
        }
        return out
    }
    readonly property bool showHeaders: groups.length > 1
    readonly property var flat: {
        const out = []
        for (const g of groups) for (const w of (g.workspaces || [])) out.push(w)
        if (out.length || groups.length) return out
        return statusFilter === "all" ? (HerdrService.workspaces || []) : (HerdrService.workspaces || []).filter(matchesFilter)
    }
    // the model is rebuilt every tick: always hand out the live copy of the inspected workspace
    readonly property var activeWorkspace: {
        if (!inspectedWorkspace) return null
        for (const w of flat) if (w.id === inspectedWorkspace.id) return w
        return null
    }
    readonly property var counts: [
        { n: HerdrService.needsYouCount, t: qsTr("needs you"), c: Theme.signal },
        { n: HerdrService.workingCount, t: qsTr("working"), c: Theme.nominal },
        { n: HerdrService.doneCount || 0, t: qsTr("done"), c: Theme.muted }
    ].filter(e => e.n > 0)
    readonly property var offline: HerdrService.offlineMachines || []
    readonly property real listW: split ? 270 : width
    readonly property real naturalHeight: 48 + (HerdrService.errorMessage ? 20 : 0) + (offline.length ? 20 : 0)
                                          + Math.max(listCol.implicitHeight, 44, split ? detail.implicitHeight - 24 : 0) + 4
    property var pendingWorkspace: null
    property real hlY: 0                       // the selection glides between rows (herdr-notch matchedGeometry)
    property real hlH: 0
    function glideTo(item) {
        if (!item || !item.selected) return
        listCol.forceLayout()                   // rows are rebuilt each tick; position them before measuring
        for (let p = item.parent; p && p !== listCol; p = p.parent) if (p.forceLayout) p.forceLayout()
        const pt = item.mapToItem(listCol, 0, 0); hlY = pt.y; hlH = item.height
    }

    function indexOf(ws) { for (let i = 0; i < flat.length; i++) if (flat[i].id === ws.id) return i; return -1 }
    function inspect(ws) {
        if (!ws) return
        inspectedWorkspace = ws
        if (ws.top) HerdrService.requestTail(ws.top.address)
    }
    function move(d) {
        if (!flat.length) return
        selectedIndex = (selectedIndex + d + flat.length) % flat.length
        inspect(flat[selectedIndex])
    }
    function activate() {
        const ws = flat[Math.min(selectedIndex, flat.length - 1)]
        if (!ws || !ws.top) return
        HerdrService.jumpToAgent(ws.top.address, false)
    }
    // open straight onto the most urgent workspace: always in split, in flyout only when it is asking for you
    function seed() {
        if (inspectedWorkspace && !activeWorkspace) inspectedWorkspace = null   // it closed or was filtered out
        if (inspectedWorkspace || !flat.length || layoutMode === "compact") return
        const top = flat[0]
        if (split || top.state === "needs" || top.state === "fault") { selectedIndex = 0; inspect(top) }
    }

    onFlatChanged: seed()
    onLayoutModeChanged: { if (layoutMode === "compact") inspectedWorkspace = null; else seed() }
    Component.onCompleted: seed()
    component Notice: RowLayout {
        id: notice
        property string text: ""
        Layout.fillWidth: true
        Layout.preferredHeight: 20
        spacing: 6
        HazardBar { variant: "warning"; Layout.preferredWidth: 22; Layout.preferredHeight: 6; stripeWidth: 3; stripeGap: 3 }
        HerdrLabel { Layout.fillWidth: true; text: "[!] " + notice.text; size: "xs"; color: Theme.warning }
    }
    Timer { id: dwell; interval: view.inspectedWorkspace ? 140 : 220; onTriggered: { view.selectedIndex = Math.max(0, view.indexOf(view.pendingWorkspace)); view.inspect(view.pendingWorkspace) } }

    Item {
        width: view.listW
        height: parent.height
        clip: true
        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            RowLayout {   // summary: only the counts that ask something of you; idle is left out
                Layout.fillWidth: true
                Layout.preferredHeight: 22
                spacing: 12
                Repeater {
                    model: view.counts
                    delegate: Row {
                        id: cnt
                        required property var modelData
                        spacing: 4
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: cnt.modelData.c }
                        HerdrLabel { text: cnt.modelData.n; size: "sm" }
                        HerdrLabel { text: cnt.modelData.t; size: "xs"; strong: false; color: Theme.textSecondary }
                    }
                }
                HerdrLabel { visible: view.counts.length === 0; text: qsTr("Nothing running"); size: "xs"; strong: false; color: Theme.textSecondary }
                Item { Layout.fillWidth: true }
            }
            Row {
                Layout.fillWidth: true
                Layout.topMargin: 2
                Layout.bottomMargin: 6
                spacing: 4
                Repeater {
                    model: [
                        { id: "all", t: qsTr("ALL") },
                        { id: "needs", t: qsTr("NEEDS") },
                        { id: "working", t: qsTr("WORK") },
                        { id: "done", t: qsTr("DONE") }
                    ]
                    delegate: Rectangle {
                        id: fChip
                        required property var modelData
                        readonly property bool on: view.statusFilter === modelData.id
                        width: fLbl.implicitWidth + 12; height: 18; radius: Theme.corner(5)
                        color: on ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16)
                             : fHov.hovered ? Theme.elevated : "transparent"
                        border.width: 1
                        border.color: on ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
                        HerdrLabel {
                            id: fLbl; anchors.centerIn: parent; text: fChip.modelData.t; size: "xs"
                            color: fChip.on ? Theme.signal : Theme.textSecondary
                        }
                        HoverHandler { id: fHov; cursorShape: Qt.PointingHandCursor }
                        PanelAction {
                            anchors.fill: parent; label: qsTr("Filter %1 agents").arg(fChip.modelData.t)
                            Accessible.role: Accessible.RadioButton; Accessible.checked: fChip.on
                            onActivated: view.statusFilter = fChip.modelData.id
                        }
                    }
                }
            }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) }

        Notice { visible: (HerdrService.errorMessage || "") !== ""; text: HerdrService.errorMessage || "" }
        Notice {
            visible: view.offline.length > 0
            text: view.offline.join(", ") + qsTr(" offline — agents not counted")
        }

        Flickable {
            id: flick
            Rectangle {   // more below: the list fades out at the bottom edge (herdr-notch)
                parent: flick
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 18; z: 5
                visible: flick.contentHeight > flick.height && !flick.atYEnd
                gradient: Gradient {
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 1; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.7) }
                }
            }
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: 4
            contentHeight: listCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Rectangle {   // gliding selection, behind the rows
                width: listCol.width; height: view.hlH; y: view.hlY; radius: Theme.corner(6)
                visible: view.activeWorkspace !== null && view.hlH > 0
                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
                border.width: 1; border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12)
                Behavior on y { NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }
            }
            Column {
                id: listCol
                width: flick.width
                Repeater {
                    model: view.groups
                    delegate: Column {
                        id: sec
                        required property var modelData
                        width: listCol.width
                        HerdrLabel {
                            visible: view.showHeaders
                            height: 20
                            leftPadding: 4
                            text: String(sec.modelData.name || sec.modelData.id || "").toUpperCase()
                                  + (sec.modelData.hiddenIdleCount > 0 ? " · " + sec.modelData.hiddenIdleCount + qsTr(" idle") : "")
                            size: "xs"; color: Theme.muted
                            verticalAlignment: Text.AlignBottom
                        }
                        Repeater {
                            model: sec.modelData.workspaces || []
                            delegate: HerdrRow {
                                id: rowDel
                                required property var modelData
                                width: sec.width
                                workspace: modelData
                                compact: view.layoutMode === "compact"
                                selected: view.activeWorkspace !== null && view.activeWorkspace.id === modelData.id
                                glide: true
                                onSelectedChanged: if (selected) Qt.callLater(view.glideTo, rowDel)
                                Component.onCompleted: if (selected) Qt.callLater(view.glideTo, rowDel)
                                onHovered: ws => { view.pendingWorkspace = ws; dwell.restart() }
                                onActivated: ws => { view.selectedIndex = Math.max(0, view.indexOf(ws)); view.activate() }
                            }
                        }
                    }
                }
                HerdrLabel {
                    visible: view.flat.length === 0
                    width: listCol.width
                    height: 44
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: !HerdrService.available ? qsTr("Herdr isn't running. Start herdr-app to see your agents.")
                        : view.statusFilter !== "all" ? qsTr("No workspaces match %1.").arg(view.statusFilter)
                        : (HerdrService.idleSpacesCount || 0) > 0 ? qsTr("Everything here is idle.") : qsTr("No agents running.")
                    size: "sm"; strong: false; color: Theme.textSecondary
                }
            }
        }
        }
    }

    Rectangle {
        visible: view.split
        x: view.listW + 8
        width: 1
        height: parent.height
        color: Theme.hairline
    }
    HerdrDetailCard {
        id: detail
        visible: view.split && view.activeWorkspace !== null
        x: view.listW + 9
        width: parent.width - x
        height: parent.height
        embedded: true
        workspace: view.activeWorkspace
    }
}
