import QtQuick
import qs.services

// InklineMount — loads Inkline (modules/inkline) over a bar while layout.inkline is on. Off, nothing of it exists.
Loader {
    id: mount
    required property var bar
    anchors.fill: parent
    z: 45
    readonly property var cfg: ShellState.layout.inkline || {}
    readonly property bool on: mount.cfg.enabled === true && !InkLevel.off && mount.bar.activeBar && !mount.bar.isRuler
    readonly property bool pictures: mount.on && mount.cfg.pictures !== false && mount.item !== null
    readonly property bool lined: mount.on && mount.cfg.show !== false      // the line itself is there, not only what comes from it
    readonly property bool sounds: mount.on && mount.cfg.sound !== false   // the ink shows the music; the dot line rests (BarDotState)
    readonly property int pictureSize: 140
    // how much room a panel page keeps on its left for the ink's picture
    function room(page) { return mount.pictures && mount.pages.indexOf(page) >= 0 ? mount.pictureSize + 14 : 0 }
    readonly property var pages: ["time", "volume", "net", "player", "battery", "weather", "notifications", "power"]
    readonly property real dim: (mount.item ? mount.item.dim : 1) * (mount.bar.news ? mount.bar.news.dim : 1)
    function hop(a, b) { if (mount.item) mount.item.hop(a, b) }
    onOnChanged: mount.sync()
    Component.onCompleted: mount.sync()
    function sync() { if (mount.on) mount.setSource("../inkline/InklineLayer.qml", { bar: mount.bar }); else mount.source = "" }
}
