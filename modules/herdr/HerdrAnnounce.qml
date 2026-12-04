import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.services
import "HerdrGeom.js" as Geom

// HerdrAnnounce — a short chamfered note that drops out of the bar when an agent needs you, faults or finishes
// (herdr-notch announcement, wide-ear variant). Click: dismiss and open the drawer. Hosted by HerdrModule only
// while the drawer is closed and HerdrService.announcement is set.
PopupWindow {
    id: ann

    required property var module
    readonly property var host: module.hostInfo() || ({ mid: 120, T: 30, bottom: false, winW: 480, chamfer: 0, bezelChamfer: 6 })
    readonly property var note: HerdrService.announcement
    readonly property string st: note ? (note.state || "") : ""
    readonly property bool loud: st === "needs" || st === "fault"
    readonly property color ink: st === "fault" ? Theme.warning : st === "needs" ? Theme.signal : st === "working" ? Theme.nominal : Theme.muted
    readonly property real ch: Math.min(6, host.chamfer || host.bezelChamfer || 6)
    readonly property var fillSpec: Theme.barPopoutFill(module.bar, host.T, module)
    readonly property var line: Theme.barPopoutStroke(module.bar, module)
    readonly property real maxW: Math.min(360, host.winW - 16)
    readonly property real pw: Math.round(Math.min(maxW, label.implicitWidth + 32))
    readonly property real ph: 22

    implicitWidth: pw
    implicitHeight: ph
    color: "transparent"
    visible: true
    anchor.window: module.bar
    anchor.rect.x: Math.round(Math.max(8, Math.min(host.mid - pw / 2, host.winW - pw - 8)))
    anchor.rect.y: Math.round(host.bottom ? host.T - ph - 4 : host.T + 4)

    Item {
        id: body
        width: ann.pw
        height: ann.ph
        Accessible.role: Accessible.Button
        Accessible.name: label.text

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            LinearGradient { id: annGrad; x1: 0; y1: 0; x2: 0; y2: ann.ph; GradientStop { position: 0; color: ann.fillSpec.start } GradientStop { position: 1; color: ann.fillSpec.end } }
            ShapePath {
                fillColor: ann.fillSpec.gradient ? "transparent" : ann.fillSpec.start
                fillGradient: ann.fillSpec.gradient ? annGrad : null
                strokeColor: ann.st === "fault" ? Theme.warning : ann.loud ? Theme.signal : ann.line.color
                strokeWidth: (ann.st === "fault" || ann.loud) ? Math.max(1, ann.line.width) : (ann.line.on ? ann.line.width : 0)
                strokeStyle: ann.line.dashed && !ann.loud && ann.st !== "fault" ? ShapePath.DashLine : ShapePath.SolidLine
                PathSvg { path: Geom.panel(0.5, 0.5, ann.pw - 1, ann.ph - 1, ann.ch) }
            }
        }
        Rectangle {
            id: dot
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 5; height: 5
            radius: ann.st === "done" ? 2.5 : 0
            color: ann.ink
        }
        HerdrLabel {
            id: label
            anchors { left: dot.right; leftMargin: 7; verticalCenter: parent.verticalCenter }
            width: Math.min(implicitWidth, ann.maxW - 32)
            text: !ann.note ? "" : (ann.st === "fault" ? "[!] " : "") + (ann.note.text || ann.note.shortText || "")
            size: "sm"
            color: Theme.text
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler {
            onTapped: {
                HerdrService.dismissAnnouncement()
                ann.module.pinned = true
                ann.module.isOpen = true
            }
        }
    }

    // 160ms OutCubic drop out of the bar (render thread); none with reduced motion
    YAnimator {
        target: body
        from: ann.host.bottom ? 4 : -4
        to: 0
        duration: Theme.animMs(160)
        easing.type: Easing.OutCubic
        running: !Theme.reducedMotion
    }
    OpacityAnimator {
        target: body
        from: 0
        to: 1
        duration: Theme.animMs(160)
        easing.type: Easing.OutCubic
        running: !Theme.reducedMotion
    }
}
