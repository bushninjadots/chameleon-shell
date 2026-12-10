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
    property int selectedIndex: 0
    property var inspectedWorkspace: null
    signal jumped()

    readonly property bool split: layoutMode === "split"
    readonly property var groups: HerdrService.machineGroups || []
    readonly property bool showHeaders: groups.length > 1
    readonly property var flat: {
        const out = []
        for (const g of groups) for (const w of (g.workspaces || [])) out.push(w)
        return out.length || groups.length ? out : (HerdrService.workspaces || [])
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
    readonly property real naturalHeight: 24 + (HerdrService.errorMessage ? 20 : 0) + (offline.length ? 20 : 0)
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
        HerdrService.jumpToAgent(ws.top.rawSpaceId || ws.rawSpaceId, ws.top.address)
        view.jumped()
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
        spacing: 7
        HazardBar { variant: "warning"; Layout.preferredWidth: 22; Layout.preferredHeight: 6; stripeWidth: 3; stripeGap: 3 }
        HerdrLabel { Layout.fillWidth: true; text: "[!] " + notice.text; size: "xs"; color: Theme.warningInk }
    }
    Timer { id: dwell; interval: view.inspectedWorkspace ? 140 : 220; onTriggered: { view.selectedIndex = Math.max(0, view.indexOf(view.pendingWorkspace)); view.inspect(view.pendingWorkspace) } }

    ColumnLayout {
        width: view.listW
        height: parent.height
        spacing: 0

        RowLayout {   // summary: only the counts that ask something of you; idle is left out
            Layout.fillWidth: true
            Layout.preferredHeight: 24
            spacing: 14
            Repeater {
                model: view.counts
                delegate: Row {
                    id: cnt
                    required property var modelData
                    spacing: 5
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: Theme.radiusSm; color: cnt.modelData.c }
                    HerdrLabel { text: cnt.modelData.n; size: "sm" }
                    HerdrLabel { text: cnt.modelData.t; size: "xs"; strong: false; color: Theme.textSecondary }
                }
            }
            HerdrLabel { visible: view.counts.length === 0; text: qsTr("Nothing running"); size: "xs"; strong: false; color: Theme.textSecondary }
            Item { Layout.fillWidth: true }
        }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline }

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
            Layout.topMargin: Theme.spaceXs
            contentHeight: listCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Rectangle {   // gliding selection, behind the rows
                width: listCol.width; height: view.hlH; y: view.hlY
                visible: view.activeWorkspace !== null && view.hlH > 0
                color: Theme.elevated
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
                            leftPadding: Theme.spaceXs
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
                        : (HerdrService.idleSpacesCount || 0) > 0 ? qsTr("Everything here is idle.") : qsTr("No agents running.")
                    size: "sm"; strong: false; color: Theme.textSecondary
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
        onJumped: view.jumped()
    }
}
