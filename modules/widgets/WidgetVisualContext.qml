import QtQuick
import qs.services
import "../../services/widgets/WidgetVisuals.js" as WV

// WidgetVisualContext — what a widget face needs to draw its marks in the chosen Visual (WidgetVisuals.js): the
// resolved fields, renderer and motion policy, a type scale, and the frameless foreground plan's contour. One per
// WidgetFrame, handed to native faces and shared Bento cards alike; changing the visual never reloads the face.
QtObject {
    id: ctx
    property var widgetData: ({})
    property var spec: ({})
    property real w: 0
    property real h: 0
    property bool gpu: false
    property var failed: []
    Component.onCompleted: WV.attach(ctx)
    Component.onDestruction: WV.detach(ctx)

    function reportFailure(id, reason) {
        if (WV.failVisual(id)) console.warn("Widget visual", id, reason, "using Original for this session")
    }
    property bool contour: false                 // mixed wall under a frameless widget: outline display glyphs
    property color contourColor: Theme.base
    // editor preview: fields drawn but not saved (WidgetVisualPicker); null = the saved widget. Never written to state.
    property var draft: null
    readonly property var effective: draft ? Object.assign({}, widgetData, draft) : widgetData

    readonly property var resolved: WV.resolve(effective, {
        reducedMotion: Theme.reducedMotion, software: !gpu, failed: failed, w: w, h: h,
        minW: Number(spec && spec.minW) || 0, minH: Number(spec && spec.minH) || 0
    })
    readonly property string visual: resolved.visual
    readonly property bool compact: resolved.compact
    readonly property bool motionOn: resolved.motionOn
    readonly property bool effects: resolved.effects
    readonly property string fallback: resolved.fallback || (!masks && WV.needsMask(visual)
        ? qsTr("Solid glyphs · renderer lacks mask support") : "")
    readonly property real typeScale: resolved.typeScale === "compact" ? 0.86 : resolved.typeScale === "prominent" ? 1.16 : 1
    // the static form is always drawable; masks need the GPU renderer (software: solid marks, same visual kept)
    readonly property bool masks: gpu
}
