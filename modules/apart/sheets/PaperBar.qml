import QtQuick
import Quickshell
import qs.services
import "../../bar/BarGeometry.js" as BarGeometry
import "../../bar/ModuleCatalog.js" as Catalog

// PaperBar — what a real bar module asks of the bar it sits on, for the bars drawn in Settings (MiniBar, MiniRail): no window, nothing opens.
QtObject {
    readonly property bool paper: true                       // a picture: its modules sign up nowhere (Module.placed)
    required property string barId
    property string output: ""
    readonly property var screen: Quickshell.screens.find(s => s.name === output) || null
    property real barH: 30
    property real barW: 0
    readonly property var cfg: ShellState.bar(barId)
    readonly property string edge: barId
    readonly property bool vertical: barId === "left" || barId === "right"
    readonly property bool isBottom: barId === "bottom"
    readonly property bool isCorner: true                    // no step of the frame, no place among the bars you edit
    readonly property bool bezelMerged: ShellState.barInFrame(barId)
    readonly property string shape: vertical ? "islands" : BarGeometry.metrics(cfg, isBottom, {}, bezelMerged).shape
    readonly property bool roundEnds: shape === "pill"
    readonly property string attach: cfg.attach || "floating"
    readonly property real inset: 0
    readonly property real rawInset: 0
    readonly property string density: ShellState.barValue(barId, "density") || "compact"
    readonly property bool compactPressure: false
    property string bentoView: ""
    property real bentoAnchorX: 0
    signal settingsRequested()
    function toggleBento(v) {}
    function resolveModuleSource(k) { return Catalog.resolveModuleSource(k) }
}
