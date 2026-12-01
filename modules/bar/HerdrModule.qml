pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// Herdr agent monitor in the bar (herdr-notch closed notch, adapted). Three bar styles × three densities:
//   icon        reticle + [NN] (+ amber ● when a machine is offline)
//   quiet       reticle · [!] NN · wait | AGT NN · +N unseen · (full) 1h mini-trace + machine tag
//   notch-ears  left ear (needs · RUN) | reticle | right ear (+N · mini-trace · [!] offline), ears kept symmetric
//   telemetry   reticle · AGT readout · mini-trace · machine / offline tag
// With announcements off, a 4s inline event pill replaces the extras so the module width stays steady.
// Opens HerdrDrawer: 180ms hover dwell, 300ms close grace, a 12px hover bridge toward the drawer, tap pins.
Module {
    id: root

    readonly property var ov: (ShellState.layout.moduleOverrides || {})[moduleKey] || {}
    readonly property string trigger: ov.herdrTrigger || "hover-pin"          // hover-pin | hover | click
    readonly property string barStyle: ov.herdrBarStyle || "quiet"            // quiet | notch-ears | telemetry
    readonly property string drawerLayout: ov.herdrDrawerLayout || "flyout"   // flyout | split | compact | trace
    readonly property bool announceOn: ov.herdrAnnounce !== false
    readonly property string section: moduleKey.split(".")[1] || ""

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
        return (f !== "" ? f : ids.length > 1 ? "ALL" : (ids[0] || "local")).toUpperCase()
    }

    readonly property string machineLabel: offline > 0 ? "[!] " + offline + " OFF" : machineTag
    readonly property color machineInk: offline > 0 ? Theme.warning : Theme.muted
    readonly property color machineEdge: offline > 0 ? Theme.warning : Theme.hairline

    // one lap of light around the module when an agent finishes (inspiration R9); nothing at rest
    property int _seen: -1   // set in onCompleted; a plain binding would already equal the new count inside the handler
    onUnseenChanged: { if (_seen >= 0 && unseen > _seen) lapTrail.play(); _seen = unseen }
    LapTrail { id: lapTrail; anchors.fill: parent; anchors.margins: -2 }

    property bool pinned: false
    property bool hoverDrawer: false
    property bool isOpen: false
    property int requestedTab: -1
    signal tabRequested(int index)
    readonly property bool wantOpen: pinned || (trigger !== "click" && (modHover.hovered || bridgeHover.hovered || hoverDrawer))
    readonly property bool announceWanted: announceOn && !!HerdrService.announcement && !isOpen && bar !== null

    function pad2(n) { return String(n).padStart(2, "0") }
    function syncAnnounce() {
        if (announceWanted) announceLoader.setSource(Qt.resolvedUrl("../herdr/HerdrAnnounce.qml"), { module: root })
        else announceLoader.source = ""
    }

    // Host geometry in bar-window coordinates (top orientation: T = host bottom edge; bottom bars: host top edge).
    function hostInfo() {
        const b = root.bar
        if (!b || !b.contentItem) return null
        const p = root.mapToItem(b.contentItem, 0, 0)
        const kind = b.isRuler ? "ruler" : b.frameMode === "tabs" ? "island" : b.bezelMerged ? "bezel"
                   : b.shape === "notch" && root.section.indexOf("notch") === 0 ? "notch"
                   : b.shape === "pill" ? "pill" : b.shape === "full" ? "square"
                   : b.shape === "frameless" ? "frameless" : "island"
        const edgeGap = (b.isRuler || b.attach === "flush") ? 0 : b.inset
        const edge = b.isBottom ? b.height - (edgeGap + b.barH) : edgeGap + b.barH
        let x1 = b.inset, x2 = b.width - b.inset, T = edge
        if (kind === "ruler" || kind === "bezel" || (kind === "square" && b.attach === "flush")) { x1 = 0; x2 = b.width }
        if (kind === "bezel") T = b.isBottom ? b.height - Math.max(edgeGap + b.barH, ShellState.bezelRimBottom) : Math.max(edge, ShellState.bezelRimTop)
        if (kind === "notch") {
            // the notch tab's flat bottom: live depth / width / slope from the bar, centred on this module
            const n = (b.notchList || [])[Number(root.section.slice(5)) || 0] || {}
            const half = Math.max(root.width / 2 + 8, (Number(n.width) || root.width + 40) / 2 - (Number(n.slope) || 12))
            const mid = p.x + root.width / 2
            x1 = mid - half; x2 = mid + half
            const d = Number(n.depth) || 12
            T = b.isBottom ? b.height - (edgeGap + b.barH + d) : edgeGap + b.barH + d
        } else if (kind === "island" || kind === "frameless") {
            x1 = p.x - 10; x2 = p.x + root.width + 10
            for (let a = root.parent, i = 0; a && i < 8; a = a.parent, i++) {
                if (a.width >= root.width + 8 && Math.abs(a.height - b.barH) <= 4) {
                    const q = a.mapToItem(b.contentItem, 0, 0)
                    x1 = q.x; x2 = q.x + a.width
                    break
                }
            }
            if (b.frameMode === "tabs") {
                // CHAM-27: the island is a tab the bezel draws from the rim (6px wider than the island), or a float
                // island hanging one gap below the rim; join the drawer to that bottom edge, not the rim
                const floats = ((ShellState.layout.moduleOverrides || {})[root.moduleKey] || {}).frameAttach === "float"
                const d = floats ? b.frameRim + b.rawInset + b.barH : b.frameRim + Math.max(b.tabBase, b.barH)
                T = b.isBottom ? b.height - d : d
                if (!floats) { x1 -= 6; x2 += 6 }
            }
        }
        return { kind: kind, x1: x1, x2: x2, T: T, mid: p.x + root.width / 2, bottom: b.isBottom, winW: b.width,
                 inset: b.inset,
                 radius: Number(ShellState.resolve(root.barId, root.moduleKey, "cornerRadius")) || 0,
                 chamfer: Number(ShellState.resolve(root.barId, root.moduleKey, "chamferSize")) || 0,
                 bezelChamfer: ShellState.bezelInnerChamfer }
    }

    implicitWidth: content.implicitWidth
    implicitHeight: 20
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Herdr agents: %1 need you, %2 working, %3 finished").arg(needs).arg(working).arg(unseen)

    Component.onCompleted: { HerdrService.users++; HerdrService.claimIpc(root); root._seen = root.unseen }
    Component.onDestruction: { HerdrService.releaseIpc(root); HerdrService.users-- }
    onAnnounceWantedChanged: syncAnnounce()
    onWantOpenChanged: {
        if (wantOpen) { closeTimer.stop(); openTimer.restart() }
        else { openTimer.stop(); closeTimer.restart() }
    }
    onIsOpenChanged: {
        if (isOpen) HerdrService.markSeen()
        else requestedTab = -1
        if (isOpen && bar) drawerLoader.setSource(Qt.resolvedUrl("../HerdrDrawer.qml"), { module: root })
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
    Timer { id: openTimer; interval: 180; onTriggered: root.isOpen = root.wantOpen }
    Timer { id: closeTimer; interval: 300; onTriggered: if (!root.wantOpen) root.isOpen = false }

    // ── shared pieces ──
    component Tag: Rectangle {
        id: tagBox
        property string label: ""
        property color ink: Theme.muted
        property color edge: Theme.hairline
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
        Row {
            spacing: 5
            HerdrReticle { mode: root.mode; anchors.verticalCenter: parent.verticalCenter }
            BarLabel {
                text: root.faulted ? "[!]" : !root.up ? "[--]" : "[" + root.pad2(root.needs > 0 ? root.needs : root.working) + "]"
                font.pixelSize: Theme.sizeSm
                strong: true
                baseColor: root.faulted ? Theme.warning : root.needs > 0 ? Theme.signal : root.working > 0 ? Theme.nominal : Theme.muted
                ignoreTextOverride: root.needs > 0 || root.faulted
            }
            BarLabel { visible: root.offline > 0; text: "●"; font.pixelSize: Theme.sizeXs; baseColor: Theme.warning; ignoreTextOverride: true }
        }
    }
    Component {
        id: quietLayout
        Row {
            spacing: 6
            HerdrReticle { mode: root.mode; anchors.verticalCenter: parent.verticalCenter }
            BarLabel {
                text: root.faulted ? "[!] HERDR" : !root.up ? "AGT --"
                    : root.needs > 0 ? "[!] " + root.pad2(root.needs) + " · " + root.waitText
                    : "AGT " + root.pad2(root.working)
                font.pixelSize: Theme.sizeSm
                strong: true
                baseColor: root.faulted ? Theme.warning : root.needs > 0 ? Theme.signal : root.working > 0 ? Theme.nominal : Theme.muted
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
            spacing: 7
            Item {
                width: ears.earW; height: 20
                Row {
                    id: leftEar
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 6
                    BarLabel {
                        visible: root.needs > 0 || root.faulted
                        text: root.faulted ? "[!] HERDR" : "[!] " + root.pad2(root.needs) + " · " + root.waitText
                        font.pixelSize: Theme.sizeSm; strong: true
                        baseColor: root.faulted ? Theme.warning : Theme.signal
                        ignoreTextOverride: true
                    }
                    BarLabel { visible: root.up && root.working > 0; text: root.pad2(root.working) + " RUN"; font.pixelSize: Theme.sizeXs; baseColor: Theme.nominal; strong: true }
                    BarLabel { visible: !root.faulted && root.needs === 0 && root.working === 0; text: root.up ? "IDLE" : "--"; font.pixelSize: Theme.sizeXs; baseColor: Theme.muted; strong: true }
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
            BarLabel { text: "AGT"; font.pixelSize: Theme.sizeXs; baseColor: Theme.muted; strong: true }
            BarLabel {
                text: root.faulted ? "[!ERR]" : !root.up ? "[--]"
                    : root.needs > 0 ? "[!" + root.pad2(root.needs) + "·" + root.waitText + "]"
                    : root.working > 0 ? root.pad2(root.working) + " RUN"
                    : root.unseen > 0 ? "+" + root.unseen + " FIN" : "00 RUN"
                font.pixelSize: Theme.sizeSm; strong: true
                baseColor: root.faulted ? Theme.warning : root.needs > 0 ? Theme.signal : root.working > 0 ? Theme.nominal
                         : root.unseen > 0 ? Theme.textSecondary : Theme.muted
                ignoreTextOverride: root.needs > 0 || root.faulted
            }
            Rectangle { visible: !root.banner; width: 1; height: 10; color: Theme.hairline; anchors.verticalCenter: parent.verticalCenter }
            HerdrMiniTrace { visible: !root.banner; anchors.verticalCenter: parent.verticalCenter }
            Tag { label: root.machineLabel; ink: root.machineInk; edge: root.machineEdge; visible: root.up && !root.banner }
            Tag { visible: root.banner; label: HerdrService.recentEventBanner || ""; ink: Theme.signal; edge: Theme.signal }
        }
    }

    Loader {
        id: content
        anchors.verticalCenter: parent.verticalCenter
        sourceComponent: root.density === "icon" ? iconLayout
                       : root.barStyle === "notch-ears" ? earsLayout
                       : root.barStyle === "telemetry" ? telemetryLayout : quietLayout
    }

    HoverHandler { id: modHover; enabled: !Ui.editMode }
    // invisible 12px bridge toward the drawer so the pointer never slips through the gap between bar and drawer
    Item {
        id: bridge
        width: root.width
        height: 12
        y: root.bar && root.bar.isBottom ? -height : root.height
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
