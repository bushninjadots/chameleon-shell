pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.customizer.pen

// PenTab — the pen.dev sandbox inspector, ported into SYS.CFG: themed looks, the themed-shell layout keys, the
// procedural wallpaper, the spring graph, real test events and the tokens JSON. Every state write goes through
// ctx.risky (RuntimeCustomizer's 10 s auto-revert). "Pick a surface" is not ported: it needs hit testing across
// layer-shell windows.
ColumnLayout {
    id: tab
    required property var ctx

    Layout.fillWidth: true
    spacing: 16

    PenLooksCard { ctx: tab.ctx }
    PenShellCard { ctx: tab.ctx }
    PenWallCard { ctx: tab.ctx }
    PenMotionCard { ctx: tab.ctx }
    PenEventsCard { ctx: tab.ctx }
    PenTokensCard { ctx: tab.ctx }
}
