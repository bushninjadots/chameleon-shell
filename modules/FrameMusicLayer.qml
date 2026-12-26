pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// FrameMusicLayer — the screen frame moving with music, one per monitor, click-through.
// With a screen frame on, this draws the frame's own fill and line (BezelContour + BezelPaint: corners, bar tabs, notches, every
// finish) at an edge the sound pushes inward, and ScreenBezelLayer leaves its line out meanwhile (Ui.frameSwell). One frame, one
// line. A bar in the frame moves with it; a floating bar is wrapped while it plays; an open panel grows out of it (PanelSwell).
// Without a frame, or with respectBars off, the edge appears and leaves with the sound.
// Listens (AudioService.spectrumUsers) only while something plays and reads ShellState.geometry.frameMusic.
PanelWindow {
    id: win

    readonly property string outputName: win.screen?.name ?? ""
    readonly property var cfg: (ShellState.geometry && ShellState.geometry.frameMusic) || ({})
    readonly property bool on: cfg.enabled === true && !ContextProfile.suspendOverlays
    readonly property bool respectBars: cfg.respectBars !== false
    readonly property bool wantAudio: on && cfg.audioReactive !== false && !Theme.reducedMotion
    readonly property bool listening: wantAudio && (AudioService.playbackStreamRunning || MprisService.playing)
    property bool _counted: false
    property bool _watching: false

    readonly property bool framed: respectBars && ShellState.bezelWidth > 0
    BezelContour { id: contour; width: win.width; height: win.height; outputName: win.outputName }
    BezelPaint { id: paint; contour: contour }
    readonly property var bays: framed && win.width > 0 && win.height > 0 ? contour.bays() : null
    readonly property var topLinks: Ui.frameLinks[outputName + ":top"] || ({})
    readonly property var bottomLinks: Ui.frameLinks[outputName + ":bottom"] || ({})
    // no frame: the screen's edge, past any bar that does not report its own box (side rails, the pen.dev bars)
    readonly property var opening: framed ? [contour.x0, contour.y0, contour.x1, contour.y1]
        : !respectBars ? [0, 0, width, height]
        : [ShellState.barExclusiveExtent("left", outputName), topLinks.bar ? 0 : ShellState.topBarReservedHeight,
           width - ShellState.barExclusiveExtent("right", outputName), height - (bottomLinks.bar ? 0 : ShellState.bottomBarReservedHeight)]
    function local(list, from) { return (list || []).map(b => Object.assign({}, b, { x0: b.x0 - from, x1: b.x1 - from })) }
    // a bar off the frame, measured from the opening's edge (rim = how far the frame already reaches)
    function barBay(links, rim) {
        const deep = links.bar ? links.bar.depth - (links.notch?.grown || 0) : 0
        return respectBars && links.bar && deep > rim ? Object.assign(local([links.bar], opening[0])[0], { depth: deep - rim }) : null
    }
    // the frame's height at what it holds: a panel's mouth; at a grown notch only a little, so the notch keeps its round
    // shoulders; none over a window. A panel opening over a notch takes it from one to the other.
    readonly property real mouthDepth: {
        const all = [topLinks, bottomLinks], notch = all.map(l => l.notch).find(Boolean)
        const rest = !notch || notch.grown !== undefined ? Ui.swellMouth : notch.still ? 0 : Math.min(3, Ui.swellMouth)
        const open = Math.max(0, ...all.map(l => Math.max(l.popout?.amount || 0, l.bento?.amount || 0)))
        return rest + (Ui.swellMouth - rest) * Math.min(1, open)
    }
    function heldSpan(links, rim) {
        const on = [links.popout, links.bento, links.notch].filter(Boolean)
        return on.length ? { x: [Math.min(...on.map(l => l.x0)) - opening[0], Math.max(...on.map(l => l.x1)) - opening[0]], amount: Math.max(...on.map(l => l.amount)), from: Math.max(0, Math.min(...on.map(l => (l.edge || rim) - rim))), reach: Math.max(...on.map(l => Math.max(0, (l.edge || rim) - rim) + l.reach * l.amount)) } : { x: [0, 0], amount: 0, from: 0, reach: 0 }
    }
    readonly property var heldTop: heldSpan(topLinks, opening[1])
    readonly property var heldBottom: heldSpan(bottomLinks, height - opening[3])
    readonly property bool drawsFrame: on && framed && swell.presence > 0.002
    onDrawsFrameChanged: Ui.setFrameSwell(outputName, drawsFrame)

    function _syncWatch() {
        if (win.wantAudio === win._watching) return
        win._watching = win.wantAudio
        AudioService.playbackStateUsers += win.wantAudio ? 1 : -1
    }
    function _syncAudio() {
        if (win.listening === win._counted) return
        win._counted = win.listening
        AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers + (win.listening ? 1 : -1))
    }
    onWantAudioChanged: _syncWatch()
    onListeningChanged: _syncAudio()
    Component.onCompleted: { _syncWatch(); _syncAudio(); Ui.setFrameSwellItem(outputName, swell) }
    Component.onDestruction: {
        Ui.setFrameSwell(win.outputName, false)
        Ui.setFrameSwellItem(win.outputName, null)
        if (win._counted) { win._counted = false; AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers - 1) }
        if (win._watching) { win._watching = false; AudioService.playbackStateUsers-- }
    }

    visible: win.on
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "chameleon-frame-music"
    WlrLayershell.layer: win.cfg.layer === "top" ? WlrLayer.Top : WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    FrameMusicSwell {
        id: swell
        anchors.fill: parent
        active: win.on
        levels: AudioService.spectrum
        audioReactive: win.cfg.audioReactive !== false
        demo: Ui.frameMusicPreview
        edges: Array.isArray(win.cfg.edges) && win.cfg.edges.length > 0 ? win.cfg.edges : ["top", "right", "bottom", "left"]
        depth: Number(win.cfg.depth ?? 142)
        span: Number(win.cfg.span ?? 1.0)
        position: Number(win.cfg.position ?? 0.5)
        taper: Number(win.cfg.taper ?? 0.0)
        framed: win.framed
        opening: win.opening
        cornerRadius: win.bays ? win.bays.corner.radius : win.respectBars ? 8 : 24
        cornerChamfer: win.bays ? win.bays.corner.chamfer : 0
        topBays: win.bays ? win.local(win.bays.top, contour.x0) : []
        bottomBays: win.bays ? win.local(win.bays.bot, contour.x0) : []
        leftBays: win.bays ? win.local(win.bays.left, contour.y0) : []
        rightBays: win.bays ? win.local(win.bays.right, contour.y0) : []
        barBeside: Math.max(0, ...[win.topLinks, win.bottomLinks].map(l => l.bar ? (l.bar.notch || 0) - (l.notch?.grown || 0) : 0))
        barTop: win.barBay(win.topLinks, win.opening[1])
        barBottom: win.barBay(win.bottomLinks, win.height - win.opening[3])
        holdTop: win.heldTop.x; holdTopAmount: win.heldTop.amount; holdTopReach: win.heldTop.reach; holdTopFrom: win.heldTop.from
        holdBottom: win.heldBottom.x; holdBottomAmount: win.heldBottom.amount; holdBottomReach: win.heldBottom.reach; holdBottomFrom: win.heldBottom.from; mouthDepth: win.mouthDepth
        lineColor: win.framed ? paint.rimColor : Theme.windowLine
        lineWidth: win.framed ? paint.finish.borderWidth : ShellState.windowLineWidth
        lineGlow: win.framed && paint.finish.border === "glow"
        keyline: win.framed ? paint.keyline : ({ width: 0, alpha: 0 })
        plateTop: win.framed ? paint.plateTop : "transparent"
        plateBottom: win.framed ? paint.plateBottom : "transparent"
        join: String(win.cfg.join || "auto")
        cornerBlend: Number(win.cfg.cornerBlend ?? 0.62)
        flow: String(win.cfg.flow || "clockwise")
        material: String(win.cfg.material || "silk")
        shape: String(win.cfg.shape || "flow")
        effect: String(win.cfg.effect || "clean")
        effectStrength: Number(win.cfg.effectStrength ?? 0.38)
        colorMode: String(win.cfg.colorMode || "flow")
        colorSpeed: Number(win.cfg.colorSpeed ?? 0.35)
        profile: String(win.cfg.profile || "flat")
        accentStrength: Number(win.cfg.accentStrength ?? 0.7)
        bodyOpacity: Number(win.cfg.bodyOpacity ?? 0.32)
        crestStrength: Number(win.cfg.crestStrength ?? 0.9)
        glow: Number(win.cfg.glow ?? 0.52)
        glowSpread: Number(win.cfg.glowSpread ?? 0.48)
        audioRange: Number(win.cfg.audioRange ?? 0.78)
        thickness: Number(win.cfg.thickness ?? 0.22)
        detail: Number(win.cfg.detail ?? 0.42)
        bassDrive: Number(win.cfg.bassDrive ?? 0.88)
        trebleDrive: Number(win.cfg.trebleDrive ?? 0.68)
        transientStrength: Number(win.cfg.transientStrength ?? 0.9)
        beatGlow: Number(win.cfg.beatGlow ?? 0.64)
        compression: Number(win.cfg.compression ?? 0.12)
        sensitivity: Number(win.cfg.sensitivity ?? 1.0)
        idleMotion: Number(win.cfg.idleMotion ?? 0.14)
        idleMode: String(win.cfg.idleMode || "ambient")
        restPresence: Number(win.cfg.restPresence ?? 0.58)
        motionSpeed: Number(win.cfg.motionSpeed ?? 1.0)
        attack: Number(win.cfg.attack ?? 1.05)
        release: Number(win.cfg.release ?? 0.82)
        smoothing: Number(win.cfg.smoothing ?? 2)
        strength: Number(win.cfg.opacity ?? 0.92)
    }
}
