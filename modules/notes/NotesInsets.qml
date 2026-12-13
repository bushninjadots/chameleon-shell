import QtQuick
import qs.services

// NotesInsets — the free area the Notes overlays (the side panel, the quick capture) may use on `screen`: clear of the
// bezel, the bars' reserved strips and the side rails that keep their zone, plus 8 px. Shared by both windows.
QtObject {
    id: ins
    property var screen: null
    // a side rail that reserves its strip (enabled, has modules or notches, zone on, not fused into the frame)
    function railInset(id) {
        const r = ShellState.bar(id)
        const has = (r.top || []).length + (r.center || []).length + (r.bottom || []).length > 0 || (r.shape === "notch" && (r.notches || []).length > 0)
        return r.enabled !== false && r.exclusiveZone !== false && ShellState.frameModeOf(id) !== "fused" && has
            ? ShellState.barExclusiveExtent(id, ins.screen?.name ?? "") : 0
    }
    readonly property bool bezel: ShellState.bezelWidth > 0
    readonly property real left: Math.max(ShellState.bezelWidth, railInset("left")) + 8
    readonly property real right: Math.max(ShellState.bezelWidth, railInset("right")) + 8
    readonly property real top: ShellState.topBarReservedHeight + (bezel ? ShellState.bezelRimTop : 0) + 8
    readonly property real bottom: ShellState.bottomBarReservedHeight + (bezel ? ShellState.bezelRimBottom : 0) + 8
}
