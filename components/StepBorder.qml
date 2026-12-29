import QtQuick
import qs.services
import "Geometry.js" as G
import "StepShape.js" as S

// StepBorder — the stepped border of one AdaptiveContainer. On a bar or an island the step has shapes and can do things
// (StepHost, built only while the border is stepped); a panel or a window keeps the original one.
Item {
    id: root
    required property Item box
    readonly property bool on: box.borderMode === "stepped" && box.borderSize > 0 && box.effSkew === 0
    readonly property bool bar: on && box.barId !== "" && box.chassisProfile !== "panel" && Math.min(width, height) < 100
    readonly property StepHost host: loader.item as StepHost
    readonly property var corners: host ? host.corners : on ? S.sides(S.plain(G.stepSpec(width, height))) : null
    Loader {
        id: loader
        anchors.fill: parent
        active: root.bar
        sourceComponent: StepHost {
            edge: root.box.edge; notches: root.box.notches; holder: root.box; barKey: root.box.stepKey; screen: root.box.effectiveScreen
            shape: root.box.inh("stepShape", "original") || "original"; show: root.box.inh("stepShow", "line") || "line"
            lineColor: root.box.lineColor
            margin: Math.max(root.box.effChamfer, Math.min(root.box.effRadius, Math.min(root.width, root.height) / 2)) + 2
            groups: root.box.stepGroups; first: root.box.stepFirst; quiet: root.box.stepQuiet || root.box.cut !== null
            insists: Boolean(root.box.moduleKey && (ShellState.layout.moduleOverrides || {})[root.box.moduleKey]?.stepShow) || Boolean((ShellState.geometry.bars || {})[root.box.barId]?.stepShow)
            blocked: root.box.cutout ? [{ a: root.box.cutout.cx - root.box.cutout.w / 2 - 40, b: root.box.cutout.cx + root.box.cutout.w / 2 + 40 }] : []
            mouth: root.box.cut ? { a: root.box.cut.x1, b: root.box.cut.x2 } : null
        }
    }
}
