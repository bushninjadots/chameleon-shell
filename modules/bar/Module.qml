import QtQuick
import qs.services

// Base for bar modules. DynamicBar sets these; a module reads them to pick its look.
Item {
    property string barId: "top"
    property string moduleKey: ""          // e.g. "top.right.net"
    property string density: "compact"     // icon | compact | full
    property var bar: null                 // the DynamicBar window (drawer state, screen, …)
    property string accentName: ""         // per-module accent override ("" | "signal" | "nominal" | "warning" | "text" | "muted" | hex token)
    property string textRole: ""           // per-module text override
    property string shapeOverride: "inherit" // inherit | pill | chamfer | square | parallelogram
    readonly property color accentColor: Theme.namedColor(accentName, Theme.signal)
    readonly property real barCr: Number(ShellState.resolve(barId, moduleKey, "cornerRadius")) || 0
    readonly property real barCh: Number(ShellState.resolve(barId, moduleKey, "chamferSize")) || 0
    readonly property real wellRadius: barCh > 0 ? 0 : barCr >= 99 ? 12 : Math.min(Math.round(barCr * 0.6), 6)
    readonly property bool compactPressure: bar ? Boolean(bar.compactPressure) : false
    property bool verticalOverride: false
    readonly property bool vertical: verticalOverride || (bar ? Boolean(bar.vertical) : false)
    readonly property bool inCorner: bar ? Boolean(bar.isCorner) : false
    implicitHeight: 20
}
