import QtQuick
import qs.services

// ShadowCaster — says that a bar or a panel casts a shadow: the rounded box `radius` / `chamfer` as big as this item.
// PanelShadows of the same window draws it. Put it into the panel; it moves and fades with everything it lies in.
Item {
    id: root
    property bool on: true
    property string part: ""             // whose shadow it has (ShadowLook.PANELS); empty: that of its window
    property real radius: 0
    property real chamfer: 0
    property real slantLeft: 0           // the sides lean in towards the bottom by so many px (a prism wing), under 0 towards the top
    property real slantRight: 0
    readonly property bool casts: on && Shadows.panelsOn
    anchors.fill: parent
    Component.onCompleted: Shadows.addCaster(root)
    Component.onDestruction: Shadows.dropCaster(root)
    Accessible.ignored: true
}
