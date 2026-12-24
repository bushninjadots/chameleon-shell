import QtQuick
import qs.services

// GroupPlate — the one plate a single bar draws behind its centre modules: the same shape a module on its own gets
// (Module.wellRadius / wellCut / wellH).
WellShape {
    id: plate
    required property var barWin
    required property var chassis          // the bar's AdaptiveContainer: resolves the bar's own style
    required property Item target          // the centre section
    readonly property real cr: plate.barWin.roundEnds ? 999 : Number(plate.chassis.inh("cornerRadius", 8)) || 0
    readonly property real ch: Number(plate.chassis.inh("chamferSize", 0)) || 0
    readonly property bool innerLine: ["double-bevel", "stepped"].indexOf(plate.chassis.inh("border", "")) >= 0
    x: plate.target.x; y: plate.target.y + Math.round((plate.target.height - height) / 2)
    width: plate.target.width; height: Math.max(18, Math.min(24, plate.barWin.barH - (plate.innerLine ? 8 : 6)))
    opacity: plate.target.opacity
    radius: cr >= 99 ? 12 : cr <= 0 ? 0 : Math.max(2, Math.min(14, cr) - 3)
    cut: ch <= 0 ? 0 : Math.max(3, Math.min(6, Math.round(ch * 0.6)))
    fill: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.065)
}
