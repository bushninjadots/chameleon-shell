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
    implicitHeight: 20
}
