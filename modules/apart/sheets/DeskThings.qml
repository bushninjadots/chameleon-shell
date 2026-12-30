pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import qs.modules.pet
import "../../bar/ModuleCatalog.js" as Catalog

// DeskThings — the app dock and the desk pet, where they are on the desktop. A dock that hides until the pointer comes near
// lies half below the edge.
Item {
    id: root
    readonly property var dock: (ShellState.layout || {}).appDock || ({})
    readonly property int icon: Math.max(26, Math.min(54, Math.round(dock.iconSize || 38)))
    readonly property real floor: height - ShellState.bottomBarReservedHeight - ShellState.bezelRimBottom - 6
    AdaptiveContainer {
        id: card
        readonly property bool away: root.dock.autoHide !== false
        visible: root.dock.enabled === true
        width: apps.implicitWidth + 24; height: root.icon + 24
        x: (root.width - width) / 2; y: root.floor - height + (away ? height * 0.6 : 0)
        opacity: away ? 0.6 : 1
        Behavior on y { NumberAnimation { duration: Theme.animMs(170); easing.type: Easing.OutCubic } }
        barId: "top"; edge: "none"; fillMode: "glass"; borderMode: "hairline"; lineless: ShellState.lineless
        radius: Theme.corner(12); chamfer: Math.min(inh("chamferSize", 0), 8); panelOpacity: inh("opacity", 0.84)
        Row {
            id: apps
            anchors.centerIn: parent
            spacing: 16
            Repeater {
                model: card.visible ? (Array.isArray(ShellState.layout.pinnedApps) ? ShellState.layout.pinnedApps : Catalog.defaultPinnedApps) : []
                AppIcon { required property string modelData; required property int index; appId: modelData; size: root.icon - 6; scale: root.dock.magnification !== false && index === 1 ? 1.35 : 1; transformOrigin: Item.Bottom }
            }
        }
    }
    PetBody { visible: (ShellState.hud.pet || {}).enabled === true; x: root.width * 0.72; y: root.floor - 66; width: 80; height: 70 }
}
