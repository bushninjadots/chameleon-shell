import QtQuick
import qs.services
import qs.components

// Herdr agent monitor, distilled v2 (Figma 08_Herdr_Monitor §06): as quiet as the clock until someone needs you.
// idle: reticle + AGT 0 (muted) · working: AGT + count · needs you: [!] NN · wait + running + +N unseen.
// For 4s after an event a ≤18-char tag replaces +N (width never changes). icon: reticle + [NN].
// full: + 1h mini-trace + machine pill. Opens HerdrDrawer: click, or a 180ms hover; 300ms close grace.
Module {
    id: root

    readonly property var ov: (ShellState.layout.moduleOverrides || {})[moduleKey] || {}
    readonly property string trigger: ov.herdrTrigger || "hover-pin"        // hover-pin | hover | click
    readonly property string drawerLayout: ov.herdrDrawerLayout || "split"  // split (agents + output) | trace | compact (list only)
    readonly property string section: moduleKey.split(".")[1] || ""
    readonly property int needs: HerdrService.needsYouCount
    readonly property int working: HerdrService.workingCount
    readonly property string mode: needs > 0 ? "needs" : working > 0 ? "working" : "idle"
    readonly property bool banner: HerdrService.recentEventBanner !== "" && density !== "icon"
    readonly property int unseen: HerdrService.unseenFinishedCount

    property bool pinned: false
    property bool hoverDrawer: false
    property bool isOpen: false
    readonly property bool wantOpen: pinned || (trigger !== "click" && (modHover.hovered || bridgeHover.hovered || hoverDrawer))

    function pad2(n) { return String(n).padStart(2, "0") }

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
    Timer { id: openTimer; interval: 180; onTriggered: root.isOpen = root.wantOpen }
    Timer { id: closeTimer; interval: 300; onTriggered: if (!root.wantOpen) root.isOpen = false }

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
        // icon density: one bracketed count
        BarLabel {
            visible: root.density === "icon"
            text: HerdrService.available ? "[" + root.pad2(root.needs > 0 ? root.needs : root.working) + "]" : "[--]"
            font.pixelSize: Theme.sizeSm
            baseColor: root.needs > 0 ? Theme.signal : root.working > 0 ? Theme.nominal : Theme.muted
            ignoreTextOverride: root.needs > 0
            strong: true
        }
        // compact / full: AGT n, or [!] n · wait when someone needs you
        BarLabel {
            visible: root.density !== "icon"
            text: !HerdrService.available ? "AGT --"
                : root.needs > 0 ? "[!] " + root.pad2(root.needs) + " · " + HerdrService.fmtWait(HerdrService.oldestWaitSeconds)
                : root.working > 0 ? "AGT" : "AGT 0"
            font.pixelSize: Theme.sizeSm
            baseColor: root.needs > 0 ? Theme.signal : Theme.muted
            ignoreTextOverride: root.needs > 0
            strong: true
        }
        BarLabel {
            visible: root.density !== "icon" && HerdrService.available && root.working > 0
            text: root.pad2(root.working)
            font.pixelSize: Theme.sizeSm
            baseColor: Theme.nominal
            strong: true
        }
        BarLabel {
            visible: root.density !== "icon" && root.needs > 0 && root.unseen > 0 && !root.banner
            text: "+" + root.unseen
            font.pixelSize: Theme.sizeSm
            baseColor: Theme.textSecondary
            strong: true
        }
        HerdrMiniTrace {
            visible: root.density === "full" && !root.banner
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
    HoverHandler { id: modHover; enabled: !Ui.editMode }
    // invisible 12px bridge toward the drawer so a downward move never drops the hover
    Item {
        anchors.left: parent.left; anchors.right: parent.right
        anchors.top: root.bar && root.bar.isBottom ? undefined : parent.bottom
        anchors.bottom: root.bar && root.bar.isBottom ? parent.top : undefined
        height: 12
        HoverHandler { id: bridgeHover; enabled: !Ui.editMode && root.isOpen }
    }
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
