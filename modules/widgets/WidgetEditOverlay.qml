pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../../services/widgets/WidgetLayoutMath.js" as WM
import "../../services/widgets/WidgetVisuals.js" as WV

// WidgetEditOverlay — a WidgetFrame's edit chrome (only while editing): drag to move with sibling snap, corner-drag to
// resize, and chips for Layout, Visual, Shape (visualisers: VisShapePanel), tone, opacity, fill and remove. Writes go
// through WidgetLayoutService.
Item {
    id: overlay
    readonly property bool previewOpen: visPicker.open || shapePanel.open
    required property var host
    anchors.fill: parent
    visible: host.editing
    z: 10

    function restorePosition() {
        host.x = Qt.binding(() => overlay.host.widgetData.x)
        host.y = Qt.binding(() => overlay.host.widgetData.y)
        host.guidesChanged(NaN, NaN)
    }
    function restoreSize() {
        host.width = Qt.binding(() => overlay.host.widgetData.w)
        host.height = Qt.binding(() => overlay.host.widgetData.h)
    }

    function nudge(event, resizeMode) {
        const dx = Number(event.key === Qt.Key_Right) - Number(event.key === Qt.Key_Left)
        const dy = Number(event.key === Qt.Key_Down) - Number(event.key === Qt.Key_Up)
        if (!dx && !dy) return
        event.accepted = true
        const h = overlay.host
        const patch = resizeMode ? { w: h.width + dx * WM.GRID, h: h.height + dy * WM.GRID }
                                 : { x: h.x + dx * WM.GRID, y: h.y + dy * WM.GRID }
        WidgetLayoutService.update(h.outputName, h.widgetData.id, patch, h.bounds)
    }

    MouseArea {
        activeFocusOnTab: true
        Keys.onPressed: event => overlay.nudge(event, false)
        Rectangle { anchors.fill: parent; visible: parent.activeFocus; color: "transparent"; border.color: Theme.text }
        anchors.fill: parent
        cursorShape: Qt.SizeAllCursor
        Accessible.role: Accessible.Pane
        Accessible.name: qsTr("Move widget %1").arg(host.widgetData.type || "widget")
        property real startX: 0; property real startY: 0
        property real origX: 0; property real origY: 0
        onPressed: m => {
            WidgetLayoutService.selectedId = host.widgetData.id
            const pt = mapToItem(host.parent, m.x, m.y)
            startX = pt.x; startY = pt.y; origX = host.x; origY = host.y
        }
        onPositionChanged: m => {
            if (!pressed) return
            const pt = mapToItem(host.parent, m.x, m.y)
            const raw = { id: host.widgetData.id, x: origX + (pt.x - startX), y: origY + (pt.y - startY), w: host.width, h: host.height }
            const sn = WM.snapToSiblings(raw, host.siblings, 10)
            const cl = WM.clampRect({ x: sn.x, y: sn.y, w: host.width, h: host.height }, host.bounds, host.spec)
            host.x = cl.x; host.y = cl.y
            host.guidesChanged(sn.guideX, sn.guideY)
        }
        onCanceled: overlay.restorePosition()
        onReleased: {
            const patch = { x: host.x, y: host.y }
            overlay.restorePosition()
            WidgetLayoutService.update(host.outputName, host.widgetData.id, patch, host.bounds)
        }
    }

    Flow {
        id: controls
        width: parent.width - 12
        anchors { top: parent.top; right: parent.right; margins: 6 }
        spacing: 4
        Rectangle {
            id: styleChip
            readonly property var styles: WM.stylesFor(host.widgetData.type)
            readonly property string current: WM.displayStyle(host.widgetData.type, host.widgetData.style)
            visible: styles.length > 0
            width: Math.max(46, stLbl.implicitWidth + 10); height: 18; radius: 4
            color: Theme.surface; border.width: 1; border.color: host.accentPrimary
            Text {
                id: stLbl; anchors.centerIn: parent
                text: styleChip.current.toUpperCase()
                color: host.accentPrimary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
            }
            MouseArea {
                signal invoke(int button)
                activeFocusOnTab: true
                onClicked: m => invoke(m.button)
                Keys.onSpacePressed: invoke(Qt.LeftButton)
                Keys.onReturnPressed: invoke(Qt.LeftButton)
                Keys.onEnterPressed: invoke(Qt.LeftButton)
                Accessible.onPressAction: invoke(Qt.LeftButton)
                Rectangle { anchors.fill: parent; anchors.margins: -2; visible: parent.activeFocus; color: "transparent"; border.color: Theme.signal; radius: 4 }
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button; Accessible.name: qsTr("Widget layout: %1. Click for the next layout").arg(styleChip.current)
                onInvoke: {
                    const styles = styleChip.styles
                    const next = styles[(styles.indexOf(styleChip.current) + 1) % styles.length]
                    WidgetLayoutService.update(host.outputName, host.widgetData.id, { style: next }, host.bounds)
                }
            }
        }
        Rectangle {   // Visual: how the marks look; independent of the layout (WidgetVisuals.js)
            id: visChip
            readonly property string current: WV.normalize("visual", overlay.host.widgetData.visual)
            width: Math.max(54, vsLbl.implicitWidth + 10); height: 18; radius: 4
            color: Theme.surface; border.width: 1; border.color: Theme.hairline
            Text {
                id: vsLbl; anchors.centerIn: parent
                text: visChip.current.toUpperCase()
                color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
            }
            MouseArea {
                signal invoke(int button)
                activeFocusOnTab: true
                onClicked: m => invoke(m.button)
                Keys.onSpacePressed: invoke(Qt.LeftButton)
                Keys.onReturnPressed: invoke(Qt.LeftButton)
                Keys.onEnterPressed: invoke(Qt.LeftButton)
                Accessible.onPressAction: invoke(Qt.LeftButton)
                Rectangle { anchors.fill: parent; anchors.margins: -2; visible: parent.activeFocus; color: "transparent"; border.color: Theme.signal; radius: 4 }
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Widget visual: %1. Click to preview visuals, right-click for the next").arg(visChip.current)
                onInvoke: button => {
                    if (button === Qt.LeftButton) { if (visPicker.open) visPicker.discard(); else { shapePanel.close(); visPicker.show() } return }
                    const n = WV.VISUALS.length
                    const i = (WV.VISUALS.indexOf(visChip.current) + 1) % n
                    WidgetLayoutService.setVisualField(overlay.host.outputName, overlay.host.widgetData.id, "visual", WV.VISUALS[i], overlay.host.bounds)
                }
            }
        }
        Rectangle {   // Full width: span the entire usable desktop width in one click (still freely resizable)
            id: fullChip
            readonly property bool isFull: overlay.host.bounds && Math.abs(overlay.host.width - overlay.host.bounds.w) <= WM.GRID
            visible: overlay.host.widgetData.type === "visualizer"
            width: Math.max(44, flLbl.implicitWidth + 10); height: 18; radius: 4
            color: fullChip.isFull ? Theme.signal : Theme.surface; border.width: 1; border.color: fullChip.isFull ? Theme.signal : Theme.hairline
            Text { id: flLbl; anchors.centerIn: parent; text: qsTr("FULL"); color: fullChip.isFull ? Theme.base : Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs }
            MouseArea {
                activeFocusOnTab: true
                Keys.onSpacePressed: parent.toggle(); Keys.onReturnPressed: parent.toggle(); Accessible.onPressAction: parent.toggle()
                Rectangle { anchors.fill: parent; anchors.margins: -2; visible: parent.activeFocus; color: "transparent"; border.color: Theme.signal; radius: 4 }
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button; Accessible.name: fullChip.isFull ? qsTr("Restore visualiser width") : qsTr("Stretch visualiser across full desktop width")
                onClicked: parent.toggle()
            }
            function toggle() { WidgetLayoutService.setVisFullWidth(overlay.host.outputName, !fullChip.isFull, overlay.host.bounds) }
        }
        Rectangle {   // Shape: the visualiser's bars / thickness / lean / bend / caps (VisShapePanel)
            visible: overlay.host.widgetData.type === "visualizer"
            width: Math.max(50, shLbl.implicitWidth + 10); height: 18; radius: 4
            color: shapePanel.open ? Theme.signal : Theme.surface; border.width: 1; border.color: shapePanel.open ? Theme.signal : Theme.hairline
            Text { id: shLbl; anchors.centerIn: parent; text: qsTr("SHAPE"); color: shapePanel.open ? Theme.base : Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs }
            MouseArea {
                activeFocusOnTab: true
                Keys.onSpacePressed: parent.toggle(); Keys.onReturnPressed: parent.toggle(); Accessible.onPressAction: parent.toggle()
                Rectangle { anchors.fill: parent; anchors.margins: -2; visible: parent.activeFocus; color: "transparent"; border.color: Theme.signal; radius: 4 }
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button; Accessible.name: qsTr("Visualiser shape: bars, thickness, lean, bend and caps")
                onClicked: parent.toggle()
            }
            function toggle() { if (shapePanel.open) shapePanel.close(); else { visPicker.discard(); shapePanel.show() } }
        }
        Rectangle {
            width: Math.max(42, tnLbl.implicitWidth + 10); height: 18; radius: 4
            color: Theme.surface; border.width: 1; border.color: Theme.hairline
            Text { id: tnLbl; anchors.centerIn: parent; text: String(host.toneType).toUpperCase(); color: host.accentPrimary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs }
            MouseArea {
                signal invoke(int button)
                activeFocusOnTab: true
                onClicked: m => invoke(m.button)
                Keys.onSpacePressed: invoke(Qt.LeftButton)
                Keys.onReturnPressed: invoke(Qt.LeftButton)
                Keys.onEnterPressed: invoke(Qt.LeftButton)
                Accessible.onPressAction: invoke(Qt.LeftButton)
                Rectangle { anchors.fill: parent; anchors.margins: -2; visible: parent.activeFocus; color: "transparent"; border.color: Theme.signal; radius: 4 }
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button; Accessible.name: qsTr("Cycle Matugen color tone")
                onInvoke: {
                    const idx = WM.TONES.indexOf(host.toneType)
                    const next = WM.TONES[(idx + 1) % WM.TONES.length]
                    WidgetLayoutService.update(host.outputName, host.widgetData.id, { tone: next }, host.bounds)
                }
            }
        }
        Rectangle {   // opacity: kept while frameless (restored exactly on a filled mode), shown inactive
            enabled: !host.isFrameless
            opacity: host.isFrameless ? 0.45 : 1
            width: 38; height: 18; radius: 4
            color: Theme.surface; border.width: 1; border.color: Theme.hairline
            Text {
                anchors.centerIn: parent
                text: Math.round(Number(host.widgetData.opacity ?? 0.88) * 100) + "%"
                color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
            }
            MouseArea {
                signal invoke(int button)
                activeFocusOnTab: true
                onClicked: m => invoke(m.button)
                Keys.onSpacePressed: invoke(Qt.LeftButton)
                Keys.onReturnPressed: invoke(Qt.LeftButton)
                Keys.onEnterPressed: invoke(Qt.LeftButton)
                Accessible.onPressAction: invoke(Qt.LeftButton)
                Rectangle { anchors.fill: parent; anchors.margins: -2; visible: parent.activeFocus; color: "transparent"; border.color: Theme.signal; radius: 4 }
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button; Accessible.name: host.isFrameless ? qsTr("Widget opacity, inactive while frameless") : qsTr("Cycle widget opacity")
                onInvoke: {
                    const steps = [0, 0.25, 0.5, 0.72, 0.88, 0.96, 1]
                    const cur = Number(host.widgetData.opacity ?? 0.88)
                    const idx = steps.findIndex(v => v > cur + 0.001)
                    WidgetLayoutService.update(host.outputName, host.widgetData.id, { opacity: steps[Math.max(0, idx)] }, host.bounds)
                }
            }
        }
        Rectangle {
            width: 62; height: 18; radius: 4
            color: Theme.surface; border.width: 1; border.color: Theme.hairline
            Text { anchors.centerIn: parent; text: host.fillType.toUpperCase(); color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs }
            MouseArea {
                signal invoke(int button)
                activeFocusOnTab: true
                onClicked: m => invoke(m.button)
                Keys.onSpacePressed: invoke(Qt.LeftButton)
                Keys.onReturnPressed: invoke(Qt.LeftButton)
                Keys.onEnterPressed: invoke(Qt.LeftButton)
                Accessible.onPressAction: invoke(Qt.LeftButton)
                Rectangle { anchors.fill: parent; anchors.margins: -2; visible: parent.activeFocus; color: "transparent"; border.color: Theme.signal; radius: 4 }
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button; Accessible.name: qsTr("Toggle widget fill")
                onInvoke: {
                    const idx = WM.FILLS.indexOf(host.fillType)
                    const next = WM.FILLS[(idx + 1) % WM.FILLS.length]
                    WidgetLayoutService.update(host.outputName, host.widgetData.id, { fill: next }, host.bounds)
                }
            }
        }
        Rectangle {
            width: 18; height: 18; radius: 3
            color: Theme.surface; border.width: 1; border.color: Theme.textSecondary
            Text { anchors.centerIn: parent; text: "×"; color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm }
            MouseArea {
                signal invoke(int button)
                activeFocusOnTab: true
                onClicked: m => invoke(m.button)
                Keys.onSpacePressed: invoke(Qt.LeftButton)
                Keys.onReturnPressed: invoke(Qt.LeftButton)
                Keys.onEnterPressed: invoke(Qt.LeftButton)
                Accessible.onPressAction: invoke(Qt.LeftButton)
                Rectangle { anchors.fill: parent; anchors.margins: -2; visible: parent.activeFocus; color: "transparent"; border.color: Theme.signal; radius: 4 }
                anchors.fill: parent; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Remove widget"); onInvoke: WidgetLayoutService.remove(host.outputName, host.widgetData.id) }
        }
    }

    Rectangle {
        width: 14; height: 14; radius: 2
        anchors { right: parent.right; bottom: parent.bottom; margins: 4 }
        color: Theme.signal
        MouseArea {
        activeFocusOnTab: true
        Keys.onPressed: event => overlay.nudge(event, true)
        Rectangle { anchors.fill: parent; visible: parent.activeFocus; color: "transparent"; border.color: Theme.text }
            anchors.fill: parent; anchors.margins: -5; cursorShape: Qt.SizeFDiagCursor   // 24 px grab target around the 14 px mark
            Accessible.role: Accessible.Button; Accessible.name: qsTr("Resize widget")
            property real startX: 0; property real startY: 0; property real origW: 0; property real origH: 0
            onPressed: m => { const pt = mapToItem(host.parent, m.x, m.y); startX = pt.x; startY = pt.y; origW = host.width; origH = host.height }
            onPositionChanged: m => {
                if (!pressed) return
                const pt = mapToItem(host.parent, m.x, m.y)
                const cl = WM.clampRect({ x: host.x, y: host.y, w: WM.snap(origW + pt.x - startX, WM.GRID), h: WM.snap(origH + pt.y - startY, WM.GRID) }, host.bounds, host.spec)
                host.width = cl.w; host.height = cl.h
            }
            onCanceled: overlay.restoreSize()
            onReleased: {
                const patch = { w: host.width, h: host.height }
                overlay.restoreSize()
                WidgetLayoutService.update(host.outputName, host.widgetData.id, patch, host.bounds)
            }
        }
    }

    VisShapePanel {   // visualiser widgets: bars / thickness / lean / bend / caps, beside the widget like the Visual picker
        id: shapePanel
        host: overlay.host
        readonly property bool below: overlay.host.y + overlay.host.height + height + 8 <= overlay.host.bounds.y + overlay.host.bounds.h
        x: Math.max(overlay.host.bounds.x - overlay.host.x, parent.width - width)
        y: below ? Math.max(parent.height, controls.height + 6) + 6 : Math.max(overlay.host.bounds.y - overlay.host.y, -height - 6)
        z: 2
    }

    WidgetVisualPicker {
        id: visPicker
        host: overlay.host
        visualCtx: overlay.host.visualContext
        // outside the widget so the draft preview stays visible: below it, or above it near the display's bottom
        readonly property bool below: overlay.host.y + overlay.host.height + height + 8 <= overlay.host.bounds.y + overlay.host.bounds.h
        x: Math.max(overlay.host.bounds.x - overlay.host.x, parent.width - width)
        y: below ? Math.max(parent.height, controls.height + 6) + 6 : Math.max(overlay.host.bounds.y - overlay.host.y, -height - 6)
        z: 2
    }
}
