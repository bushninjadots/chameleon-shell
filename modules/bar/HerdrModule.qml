import QtQuick
import qs.services
import qs.components

// Herdr agent monitor (Figma 08_Herdr_Monitor §01). icon: reticle + [NN] · compact: + RUN / +FIN / 1h mini-trace ·
// full: + machine tag + wait-ratio hairline. For 4s after an agent needs you or finishes, a ≤18-char event pill
// replaces +FIN and the trace, so the module never changes width. Opens HerdrDrawer (hover + pin by default).
Module {
    id: root

    readonly property var ov: (ShellState.layout.moduleOverrides || {})[moduleKey] || {}
    readonly property string trigger: ov.herdrTrigger || "hover-pin"        // hover-pin | hover | click
    readonly property string drawerLayout: ov.herdrDrawerLayout || "split"  // split | trace | compact
    readonly property string section: moduleKey.split(".")[1] || ""
    readonly property int needs: HerdrService.needsYouCount
    readonly property int working: HerdrService.workingCount
    readonly property string mode: needs > 0 ? "needs" : working > 0 ? "working" : "idle"
    readonly property bool banner: HerdrService.recentEventBanner !== "" && density !== "icon"
    readonly property real waitRatio: HerdrService.miniTraceBuckets.filter(b => b === "needs").length / 12

    property bool pinned: false
    property bool hoverDrawer: false
    property bool isOpen: false
    readonly property bool wantOpen: pinned || (trigger !== "click" && (modHover.hovered || hoverDrawer))

    function pad2(n) { return String(n).padStart(2, "0") }
    readonly property string counter: {
        if (!HerdrService.available) return "[--]"
        if (density === "icon") return "[" + pad2(needs > 0 ? needs : working) + "]"
        if (needs > 0) return "[!" + pad2(needs) + "·" + HerdrService.fmtWait(HerdrService.oldestWaitSeconds) + "]"
        return "[--]"
    }

    implicitWidth: row.implicitWidth
    implicitHeight: 20
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Herdr agents: %1 need you, %2 working").arg(needs).arg(working)

    Component.onCompleted: { HerdrService.users++; HerdrService.claimIpc(root) }
    Component.onDestruction: { HerdrService.releaseIpc(root); HerdrService.users-- }
    Connections {
        target: HerdrService
        function onToggleRequested(owner) {
            if (owner !== root) return
            root.pinned = !root.isOpen
            root.isOpen = root.pinned
        }
    }

    onWantOpenChanged: {
        if (wantOpen) { closeTimer.stop(); openTimer.restart() }
        else { openTimer.stop(); closeTimer.restart() }
    }
    Timer { id: openTimer; interval: 60; onTriggered: root.isOpen = root.wantOpen }
    Timer { id: closeTimer; interval: 250; onTriggered: if (!root.wantOpen) root.isOpen = false }

    // Host geometry in bar-window coordinates (top orientation: T = host bottom edge; bottom bars: host top edge).
    function hostInfo() {
        const b = root.bar
        if (!b || !b.contentItem) return null
        const p = root.mapToItem(b.contentItem, 0, 0)
        const kind = b.isRuler ? "ruler" : b.bezelMerged ? "bezel"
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
        }
        return { kind: kind, x1: x1, x2: x2, T: T, mid: p.x + root.width / 2, bottom: b.isBottom, winW: b.width,
                 inset: b.inset,
                 radius: Number(ShellState.resolve(root.barId, root.moduleKey, "cornerRadius")) || 0,
                 chamfer: Number(ShellState.resolve(root.barId, root.moduleKey, "chamferSize")) || 0,
                 bezelChamfer: ShellState.bezelInnerChamfer }
    }

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
        HerdrReticle { mode: root.mode; anchors.verticalCenter: parent.verticalCenter }
        BarLabel {
            text: root.counter
            font.pixelSize: Theme.sizeSm
            baseColor: root.needs > 0 ? Theme.signal : Theme.muted
            ignoreTextOverride: root.needs > 0
            strong: true
        }
        BarLabel {
            visible: root.density !== "icon" && HerdrService.available
            text: root.pad2(root.working) + " RUN"
            font.pixelSize: Theme.sizeXs
            baseColor: root.working > 0 ? Theme.nominal : Theme.muted
            strong: true
        }
        BarLabel {
            visible: root.density !== "icon" && HerdrService.available && !root.banner
            text: "+" + HerdrService.unseenFinishedCount + " FIN"
            font.pixelSize: Theme.sizeXs
            baseColor: HerdrService.unseenFinishedCount > 0 ? Theme.textSecondary : Theme.muted
            strong: true
        }
        HerdrMiniTrace {
            visible: root.density !== "icon" && !root.banner
            buckets: HerdrService.miniTraceBuckets
            anchors.verticalCenter: parent.verticalCenter
        }
        Rectangle {
            visible: root.banner
            anchors.verticalCenter: parent.verticalCenter
            width: bannerText.implicitWidth + 8; height: 13
            color: "transparent"
            border.width: 1; border.color: Theme.signal
            BarLabel { id: bannerText; anchors.centerIn: parent; text: HerdrService.recentEventBanner; font.pixelSize: Theme.sizeXs; baseColor: Theme.signal; ignoreTextOverride: true }
        }
        Rectangle {
            visible: root.density === "full"
            anchors.verticalCenter: parent.verticalCenter
            width: tag.implicitWidth + 8; height: 13
            color: "transparent"
            border.width: 1; border.color: Theme.hairline
            BarLabel {
                id: tag
                anchors.centerIn: parent
                text: HerdrService.machines.length > 1 ? "ALL" : (HerdrService.machines[0] || "local").toUpperCase()
                font.pixelSize: Theme.sizeXs
                baseColor: Theme.muted
            }
        }
    }
    // full density: share of the last hour that someone was waiting on you
    Rectangle {
        visible: root.density === "full"
        anchors.left: row.left; anchors.right: row.right; anchors.top: row.bottom; anchors.topMargin: 1
        height: 2
        color: Theme.elevated
        Rectangle { width: parent.width * root.waitRatio; height: 2; color: Theme.signal }
    }

    HoverHandler { id: modHover; enabled: !Ui.editMode }
    TapHandler {
        enabled: !Ui.editMode
        onTapped: {
            if (root.trigger === "hover") return
            root.pinned = !root.pinned
            if (!root.pinned) root.isOpen = false
        }
    }

    // the drawer is a PopupWindow anchored to this bar window; it only exists while open
    Loader {
        id: drawerLoader
        onStatusChanged: if (status === Loader.Error) { console.warn("chameleon: herdr drawer failed"); root.pinned = false; root.isOpen = false }
    }
    onIsOpenChanged: {
        if (isOpen) HerdrService.markSeen()
        if (isOpen && bar) drawerLoader.setSource(Qt.resolvedUrl("../HerdrDrawer.qml"), { module: root })
        else drawerLoader.source = ""
    }
}
