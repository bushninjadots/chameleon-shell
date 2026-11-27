import QtQuick

// Base for bar modules. DynamicBar sets these; a module reads them to pick its look.
Item {
    property string barId: "top"
    property string moduleKey: ""          // e.g. "top.right.net"
    property string density: "compact"     // icon | compact | full
    property var bar: null                 // the DynamicBar window (drawer state, screen, …)
    implicitHeight: 32
}
