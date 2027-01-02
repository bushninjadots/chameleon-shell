pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// Herdr agent monitor in the bar. Three bar styles × three densities:
//   icon        reticle + [NN] (+ amber ● when a machine is offline)
//   quiet       reticle · [!] NN · wait | AGT NN · +N unseen · (full) 1h mini-trace + machine tag
//   notch-ears  left ear (needs · RUN) | reticle | right ear (+N · mini-trace · [!] offline), ears kept symmetric
//   telemetry   reticle · AGT readout · mini-trace · machine / offline tag
// With announcements off, a 4s inline event pill replaces the extras so the module width stays steady.
// Opens HerdrDrawer: Theme.hoverOpenMs dwell, Theme.hoverCloseMs close grace, a 12px hover bridge toward the drawer, tap pins.
Module {
    id: root

    readonly property var ov: (ShellState.layout.moduleOverrides || {})[moduleKey] || {}
    readonly property string trigger: ov.herdrTrigger || "hover-pin"          // hover-pin | hover | click
    readonly property string barStyle: ov.herdrBarStyle || "quiet"            // quiet | notch-ears | telemetry
    readonly property string drawerLayout: ov.herdrDrawerLayout || "flyout"   // flyout | split | compact | trace
    readonly property bool announceOn: ov.herdrAnnounce !== false

    readonly property bool up: HerdrService.available
    readonly property bool faulted: !up && (HerdrService.errorMessage || "") !== ""
    readonly property int needs: HerdrService.needsYouCount
    readonly property int working: HerdrService.workingCount
    readonly property int unseen: HerdrService.unseenFinishedCount
    readonly property int offline: (HerdrService.offlineMachines || []).length
    readonly property string waitText: HerdrService.fmtWait(HerdrService.oldestWaitSeconds)
    readonly property string mode: faulted ? "fault" : !up ? "idle" : needs > 0 ? "needs" : working > 0 ? "working" : "idle"
    readonly property bool banner: !announceOn && density !== "icon" && (HerdrService.recentEventBanner || "") !== ""
    readonly property string machineTag: {
        const f = HerdrService.machineFilter || ""
        const ids = HerdrService.machineIDs || []
        return (f === "@local" ? "local" : f !== "" ? f : ids.length > 1 ? "ALL" : (ids[0] || "local")).toUpperCase()
    }

    readonly property string machineLabel: offline > 0 ? "[!] " + offline + root.word(" off") : machineTag
    readonly property color machineInk: offline > 0 ? Theme.warning : Theme.muted
    readonly property color machineEdge: offline > 0 ? Theme.warning : Theme.hairline

    // one lap of light around the module when an agent finishes (inspiration R9); nothing at rest
    property int _seen: -1   // set in onCompleted; a plain binding would already equal the new count inside the handler
    onUnseenChanged: { if (_seen >= 0 && unseen > _seen) lapTrail.play(); _seen = unseen }
    LapTrail { id: lapTrail; anchors.fill: parent; anchors.margins: -2 }
    // the module nudges once when something new asks for attention (scale only; instant w/ reduced motion)
    Connections { target: HerdrService; function onAnnouncementChanged() { if (HerdrService.announcement && !root.isOpen) bump.restart() } }
    SequentialAnimation {
        id: bump
        ScaleAnimator { target: content; from: 1; to: 1.08; duration: Theme.animMs(110); easing.type: Easing.OutCubic }
        ScaleAnimator { target: content; from: 1.08; to: 1; duration: Theme.animMs(220); easing.type: Easing.OutCubic }
    }

    property bool pinned: false
    property bool hoverDrawer: false
    property bool isOpen: false
    property int requestedTab: -1
    signal tabRequested(int index)
    // hover yields to another popup already open on this bar (stage popout / Bento); pinning still opens it
    readonly property bool otherPopupOpen: Boolean(bar && ((bar.popouts && bar.popouts.open) || (bar.bentoView || "") !== ""))
    readonly property bool wantOpen: pinned || (trigger !== "click" && !otherPopupOpen && (modHover.hovered || bridgeHover.hovered || hoverDrawer))
    readonly property bool announceWanted: announceOn && !!HerdrService.announcement && !isOpen && placed

    function pad2(n) { return String(n).padStart(2, "0") }
    function syncAnnounce() {
        if (announceWanted) announceLoader.setSource(Qt.resolvedUrl("../herdr/HerdrAnnounce.qml"), { module: root })
        else announceLoader.source = ""
    }


    function togglePin() {
        if (Ui.editMode || root.trigger === "hover") return
        root.pinned = !root.pinned
        if (!root.pinned) root.isOpen = false
        else root.isOpen = true
    }

    // no Herdr on this computer: no button, except while the bar is edited
    readonly property bool absent: HerdrService.missing && !HerdrService.demo && !Ui.editMode
    implicitWidth: absent ? 0 : root.vertical ? Math.max(24, content.implicitWidth) : content.implicitWidth
    implicitHeight: root.vertical ? Math.max(20, content.implicitHeight) : 20
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Herdr agents: %1 need you, %2 working, %3 finished").arg(needs).arg(working).arg(unseen)
    Accessible.onPressAction: togglePin()
    Keys.onSpacePressed: togglePin()
    Keys.onReturnPressed: togglePin()

    property bool subscriptionReady: false
    readonly property bool holding: subscriptionReady && (visible || isOpen)
    onHoldingChanged: HerdrService.users += holding ? 1 : -1
    Component.onCompleted: { subscriptionReady = true; root._seen = root.unseen }
    onPlacedChanged: placed ? HerdrService.claimIpc(root) : HerdrService.releaseIpc(root)
    Component.onDestruction: { if (bar && bar.herdrOpen) bar.herdrOpen = false; if (bar && bar.herdrPinned) bar.herdrPinned = false; HerdrService.releaseIpc(root); if (holding) HerdrService.users-- }
    onPinnedChanged: if (bar && "herdrPinned" in bar) bar.herdrPinned = pinned
    onOtherPopupOpenChanged: if (otherPopupOpen) { pinned = false; isOpen = false; openTimer.stop(); closeTimer.stop() }
    Connections { target: Ui; function onEditModeChanged() { if (Ui.editMode) { root.pinned = false; root.isOpen = false; openTimer.stop(); closeTimer.stop() } } }
    onAnnounceWantedChanged: syncAnnounce()
    function drawerUnload() { if (!isOpen) drawerLoader.source = "" }
    onWantOpenChanged: {
        if (wantOpen) { closeTimer.stop(); openTimer.restart() }
        else { openTimer.stop(); closeTimer.restart() }
    }
    onIsOpenChanged: {
        if (bar && "herdrOpen" in bar) bar.herdrOpen = isOpen
        if (isOpen) HerdrService.dismissAnnouncement()   // opening the drawer alone does not acknowledge attention
        else requestedTab = -1
        if (isOpen && bar) {
            if (drawerLoader.item && drawerLoader.item.closing) drawerLoader.item.cancelClose()   // reopened mid-close
            else drawerLoader.setSource(Qt.resolvedUrl("../HerdrDrawer.qml"), { module: root })
        }
        else if (drawerLoader.item && !Theme.reducedMotion && !Ui.editMode) drawerLoader.item.playClose()
        else drawerLoader.source = ""
    }

    Connections {
        target: HerdrService
        ignoreUnknownSignals: true
        function onToggleRequested(owner) {
            if (owner !== root) return
            root.pinned = !root.isOpen
            root.isOpen = root.pinned
        }
        function onOpenTabRequested(owner, tabIndex) {
            if (owner !== root) return
            root.requestedTab = tabIndex
            root.pinned = true
            root.isOpen = true
            root.tabRequested(tabIndex)
        }
    }
    Timer { id: openTimer; interval: Theme.hoverOpenMs; onTriggered: root.isOpen = root.wantOpen }
    Timer { id: closeTimer; interval: Theme.hoverCloseMs; onTriggered: if (!root.wantOpen) root.isOpen = false }

    // ── shared pieces ──
    component Tag: Rectangle {
        id: tagBox
        property string label: ""
        property color ink: Theme.muted
        property color edge: Theme.barOutline
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: tagText.implicitWidth + 8
        height: 13
        color: "transparent"
        border { width: 1; color: tagBox.edge }
        BarLabel { id: tagText; anchors.centerIn: parent; text: tagBox.label; font.pixelSize: Theme.sizeXs; baseColor: tagBox.ink; ignoreTextOverride: true }
    }

    // ── layouts ──
    Component {
        id: iconLayout
        Grid {
            columns: root.vertical ? 1 : 3
            rowSpacing: 3
            columnSpacing: 4
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            HerdrReticle { mode: root.mode }
            BarLabel {
                text: root.faulted ? "[!]" : !root.up ? "[--]" : "[" + root.pad2(root.needs > 0 ? root.needs : root.working) + "]"
                font.pixelSize: Theme.sizeSm
                strong: true
                baseColor: root.faulted ? Theme.warningInk : root.needs > 0 ? Theme.signalInk : root.working > 0 ? Theme.nominal : Theme.textSecondary
                ignoreTextOverride: root.needs > 0 || root.faulted
            }
            BarLabel { visible: root.offline > 0; text: "[!]"; font.pixelSize: Theme.sizeXs; strong: true; baseColor: Theme.warningInk; ignoreTextOverride: true }
        }
    }
    Component {
        id: quietLayout
        Row {
            spacing: 6
            HerdrReticle { mode: root.mode; anchors.verticalCenter: parent.verticalCenter }
            BarLabel {
                text: root.faulted ? "[!] " + root.word("Herdr") : !root.up ? root.word("Agents", "AGT") + " --"
                    : root.needs > 0 ? "[!] " + root.pad2(root.needs) + " · " + root.waitText
                    : root.word("Agents", "AGT") + " " + root.pad2(root.working)
                font.pixelSize: Theme.sizeSm
                strong: true
                baseColor: root.faulted ? Theme.warningInk : root.needs > 0 ? Theme.signalInk : root.working > 0 ? Theme.nominal : Theme.textSecondary
                ignoreTextOverride: root.needs > 0 || root.faulted
            }
            BarLabel { visible: root.up && root.unseen > 0 && !root.banner; text: "+" + root.unseen; font.pixelSize: Theme.sizeXs; baseColor: Theme.textSecondary; strong: true }
            HerdrMiniTrace { visible: root.up && root.density === "full" && !root.banner; anchors.verticalCenter: parent.verticalCenter }
            Tag { label: root.machineLabel; ink: root.machineInk; edge: root.machineEdge; visible: root.up && root.density === "full" && !root.banner }
            Tag { visible: root.banner; label: HerdrService.recentEventBanner || ""; ink: Theme.signal; edge: Theme.signal }
        }
    }
    Component {
        id: earsLayout
        Row {
            id: ears
            readonly property real earW: Math.max(leftEar.implicitWidth, rightEar.implicitWidth)
            spacing: 6
            Item {
                width: ears.earW; height: 20
                Row {
                    id: leftEar
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 6
                    BarLabel {
                        visible: root.needs > 0 || root.faulted
                        text: root.faulted ? "[!] " + root.word("Herdr") : "[!] " + root.pad2(root.needs) + " · " + root.waitText
                        font.pixelSize: Theme.sizeSm; strong: true
                        baseColor: root.faulted ? Theme.warningInk : Theme.signalInk
                        ignoreTextOverride: true
                    }
                    BarLabel { visible: root.up && root.working > 0; text: root.pad2(root.working) + root.word(" running", " RUN"); font.pixelSize: Theme.sizeXs; baseColor: Theme.nominal; strong: true }
                    BarLabel { visible: !root.faulted && root.needs === 0 && root.working === 0; text: root.up ? root.word("Idle") : "--"; font.pixelSize: Theme.sizeXs; baseColor: Theme.textSecondary; strong: true }
                }
            }
            HerdrReticle { mode: root.mode; anchors.verticalCenter: parent.verticalCenter }
            Item {
                width: ears.earW; height: 20
                Row {
                    id: rightEar
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                    spacing: 6
                    BarLabel { visible: root.up && root.unseen > 0 && !root.banner; text: "+" + root.unseen; font.pixelSize: Theme.sizeXs; baseColor: Theme.textSecondary; strong: true }
                    HerdrMiniTrace { visible: !root.banner; anchors.verticalCenter: parent.verticalCenter }
                    Tag { visible: root.offline > 0 && !root.banner; label: "[!]"; ink: Theme.warning; edge: Theme.warning }
                    Tag { visible: root.banner; label: HerdrService.recentEventBanner || ""; ink: Theme.signal; edge: Theme.signal }
                }
            }
        }
    }
    Component {
        id: telemetryLayout
        Row {
            spacing: 6
            HerdrReticle { mode: root.mode; anchors.verticalCenter: parent.verticalCenter }
            BarLabel { text: root.word("Agents", "AGT"); font.pixelSize: Theme.sizeXs; baseColor: Theme.textSecondary; strong: true }
            BarLabel {
                text: root.faulted ? root.word("[!] Error", "[!ERR]") : !root.up ? "[--]"
                    : root.needs > 0 ? "[!" + root.pad2(root.needs) + "·" + root.waitText + "]"
                    : root.working > 0 ? root.pad2(root.working) + root.word(" running", " RUN")
                    : root.unseen > 0 ? "+" + root.unseen + root.word(" done", " FIN") : root.word("None running", "00 RUN")
                font.pixelSize: Theme.sizeSm; strong: true
                baseColor: root.faulted ? Theme.warningInk : root.needs > 0 ? Theme.signalInk : root.working > 0 ? Theme.nominal
                         : Theme.textSecondary
                ignoreTextOverride: root.needs > 0 || root.faulted
            }
            Rectangle { visible: !root.banner; width: 1; height: 10; color: Theme.hairline; anchors.verticalCenter: parent.verticalCenter }
            HerdrMiniTrace { visible: !root.banner; anchors.verticalCenter: parent.verticalCenter }
            Tag { label: root.machineLabel; ink: root.machineInk; edge: root.machineEdge; visible: root.up && !root.banner }
            Tag { visible: root.banner; label: HerdrService.recentEventBanner || ""; ink: Theme.signal; edge: Theme.signal }
        }
    }

    Rectangle {
        anchors.fill: parent; anchors.margins: -2; radius: root.wellRadius
        color: !root.unframed && modHover.hovered ? Theme.elevated : "transparent"
        border.width: root.activeFocus ? 1 : 0; border.color: root.accentName ? root.accentColor : Theme.signal
        Behavior on color { ColorAnimation { duration: Theme.animQuick; easing.type: Easing.OutCubic } }
    }
    Loader {
        id: content
        anchors.centerIn: parent
        sourceComponent: root.vertical || root.density === "icon" ? iconLayout
                       : root.barStyle === "notch-ears" ? earsLayout
                       : root.barStyle === "telemetry" ? telemetryLayout : quietLayout
    }

    HoverHandler { id: modHover; enabled: !Ui.editMode }
    // invisible 12px bridge toward the drawer so the pointer never slips through the gap between bar and drawer
    Item {
        id: bridge
        width: root.bar && root.bar.vertical ? 12 : root.width
        height: root.bar && root.bar.vertical ? root.height : 12
        x: root.bar && root.bar.vertical ? (root.bar.isRight ? -width : root.width) : 0
        y: root.bar && root.bar.vertical ? 0 : (root.bar && root.bar.isBottom ? -height : root.height)
        HoverHandler { id: bridgeHover; enabled: !Ui.editMode && root.trigger !== "click" && (root.isOpen || openTimer.running) }
    }
    TapHandler {
        enabled: !Ui.editMode
        onTapped: {
            if (root.trigger === "hover") return
            root.pinned = !root.pinned
            if (!root.pinned) root.isOpen = false
            else root.isOpen = true
        }
    }

    // the drawer and the announcement are PopupWindows anchored to this bar window; they only exist while shown
    Loader {
        id: drawerLoader
        onStatusChanged: if (status === Loader.Error) { console.warn("chameleon: herdr drawer failed"); root.pinned = false; root.isOpen = false }
    }
    Loader {
        id: announceLoader
        onStatusChanged: if (status === Loader.Error) console.warn("chameleon: herdr announce failed")
    }
}
