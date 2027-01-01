import QtQuick
import qs.services
import "Plates.js" as Plates

// BarWell — 24px uniform pill/well host for bar modules.
// A quiet tint in the bar's own shape (WellShape, Module.wellRadius/wellCut/wellSkew), never a box around a box: a border
// appears only on active, focused and fault states. A module on its own island or in its own box has no
// plate at rest, but still answers the pointer. On a frameless bar it never has one: a short line underneath instead.
Item {
    id: root

    property Module mod: null
    property bool active: false
    property bool fault: false
    property bool hovered: false
    property bool pressed: false
    property bool focused: false
    property real padX: 8
    default property alias content: inner.data
    property alias underlay: bgSlot.data

    onPressedChanged: if (pressed && mod) mod.tipMuted = true

    readonly property bool vertical: root.mod ? root.mod.vertical : false
    readonly property bool frameless: root.mod?.unframed === true
    readonly property bool bare: root.mod ? root.mod.surfaceOwned === true : false
    readonly property real effectivePadX: root.mod && root.mod.surfaceOwned && !root.mod.splitIsland ? 0
        : (root.mod && !root.mod.splitIsland && root.mod.padXOverride >= 0 ? root.mod.padXOverride : root.padX)
        + (root.mod && !root.vertical && !root.bare ? (root.plateKind !== "" ? Plates.air(root.plateKind) : root.mod.wellSkew !== 0 ? 4 : root.radius >= 12 ? 2 : 0) : 0)   // slanted and round ends need air
    readonly property color accent: root.mod && root.mod.accentName ? root.mod.accentColor : Theme.signal
    readonly property Item _child: {
        for (let i = 0; i < inner.children.length; i++) {
            if (inner.children[i] && inner.children[i].visible) return inner.children[i]
        }
        return inner.children.length > 0 ? inner.children[0] : null
    }
    readonly property real contentW: _child ? Math.max(0, Number(_child.width > 0 ? _child.width : _child.implicitWidth) || 0) : 0
    readonly property real contentH: _child ? Math.max(0, Number(_child.height > 0 ? _child.height : _child.implicitHeight) || 0) : 0

    height: root.vertical ? implicitHeight : Math.max(root.mod ? root.mod.wellH : 24, root.tallFace)
    implicitHeight: root.vertical ? Math.round(root.contentH > 0 ? Math.max(root.cell ? root.cell.h : root.lowH, (root.contentH + 10) * root.zoom) : root.cell ? root.cell.h : root.lowH) : Math.max(24, root.mod ? root.mod.wellH : 24, root.tallFace)
    // in a corner piece the large face is a button all the way; in a bar it reaches past its line (over) without moving the others
    readonly property real tallFace: root.faced && !root.vertical && root.mod.bar?.isCorner ? root.contentH + 2 : 0
    readonly property alias over: shape.over
    implicitWidth: root.vertical
        ? Math.round(Math.max(root.mod ? root.mod.railW : 26, root.contentW * root.zoom + 4))
        : Math.round(root.contentW > 0 ? Math.max(root.minW, root.contentW + root.effectivePadX * 2) : root.minW)
    // a button with a style of its own is never narrower than it is high
    readonly property real lowH: !Plates.round(root.plateKind) ? 26 : Math.min(32, root.mod.railW)      // a round button in a column is a disc
    readonly property real minW: root.plateKind === "" || !root.mod ? 24 : root.mod.wellH + (root.plateKind === "blade" ? 6 : 0)
    readonly property var cell: root.mod ? root.mod.cell : null
    readonly property bool faced: root.mod ? root.mod.faced : false            // a large face stands on the piece itself: no plate at rest
    readonly property string plateKind: root.mod && !root.bare ? root.mod.plate : ""
    readonly property real zoom: root.cell && !root.faced ? 1.2 : 1                    // the icons of a corner piece are a little larger
    readonly property real radius: root.faced ? (root.plateKind === "" || Plates.round(root.plateKind) || root.plateKind === "key" ? Math.min(14, height / 2) : 4) : root.cell && root.cell.round && root.plateKind === "" ? height / 2 : root.mod ? root.mod.wellRadius : 6
    scale: root.pressed && !Theme.reducedMotion ? 0.97 : 1.0
    property color wellColor: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b,
        root.pressed ? 0.17 : (root.active || root.hovered) ? 0.12 : root.bare || root.faced ? 0 : 0.065)
    readonly property color plate: root.frameless ? "transparent" : root.wellColor     // what is drawn
    readonly property real lineWidth: !root.frameless && (root.fault || root.active || root.focused) ? 1 : 0
    // plain positions, not anchors: a module learns that it sits on a side rail only after loading, and an anchor that is
    // dropped then leaves the well where it was (a few pixels too high)
    x: root.vertical && parent ? Math.round((parent.width - width) / 2) : 0
    y: !root.vertical && parent ? Math.round((parent.height - height) / 2) : 0

    Behavior on wellColor { enabled: !root.frameless; ColorAnimation { duration: Theme.animMs(120) } }
    Behavior on scale { NumberAnimation { duration: Theme.animMs(100); easing.type: Easing.OutCubic } }

    WellShape {
        id: shape
        readonly property real grow: root.bare && root.mod && !root.mod.splitIsland ? root.mod.ownPad : 0   // fill the module's box, not only its text
        x: root.vertical ? 0 : -grow; width: root.width + (root.vertical ? 0 : 2 * grow)
        readonly property real over: root.faced && !root.vertical ? Math.max(0, Math.round((root.contentH + 2 - root.height) / 2)) : 0      // round a time with its date under it
        y: -over; height: root.height + 2 * over
        radius: root.radius; cut: root.mod ? root.mod.wellCut : 0; cutAngle: root.mod ? root.mod.wellCutAngle : 45; skew: root.mod && !root.vertical ? root.mod.wellSkew : 0
        fill: root.plate
        lineWidth: root.lineWidth
        line: root.fault ? Theme.warning : root.accent
        kind: root.frameless || root.faced ? "" : root.plateKind
        ink: root.accent; zone: root.mod?.bar?.edge || "top"
        standing: root.vertical
        first: !root.mod || root.mod.rowFirst; last: !root.mod || root.mod.rowLast
        heat: root.pressed ? 1 : root.active || root.hovered ? 0.6 : 0
        cutCorner: root.cell && root.cell.corner ? root.cell.corner : ""; cutBy: root.cell && root.cell.cut ? root.cell.cut : 0
        Behavior on heat { NumberAnimation { duration: Theme.animMs(120) } }
    }

    Item {
        id: bgSlot
        visible: !root.frameless
        anchors.fill: parent
        z: 0
        clip: true
    }

    Item {
        id: inner
        z: 1
        x: Math.round((root.width - width) / 2)
        y: Math.round((root.height - height) / 2)
        width: root.contentW
        height: root.contentH
        scale: root.zoom
        // off a corner that is cut away, and off a key's foot
        readonly property real shift: root.cell && root.cell.cut > 0 ? Math.min(3, root.cell.cut * 0.22) : 0
        transform: Translate {
            x: inner.shift === 0 ? 0 : root.cell.corner[1] === "r" ? -inner.shift : inner.shift
            y: inner.shift === 0 ? (root.plateKind === "key" && !root.faced ? -1 : 0) : root.cell.corner[0] === "b" ? -inner.shift : inner.shift
        }
    }

    Rectangle {
        visible: root.frameless && (root.focused || root.fault || root.active)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: Math.min(12, parent.width)
        height: 1
        color: root.fault ? Theme.warning : root.accent
    }
}
