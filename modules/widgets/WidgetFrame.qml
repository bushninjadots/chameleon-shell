pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import QtQuick.Layouts
import QtQuick.Effects
import qs.services
import qs.components
import "../bento"
import "../../services/theme/Contrast.js" as Contrast
import "../../services/widgets/WidgetLayoutMath.js" as WM

// WidgetFrame — interactive desktop widget host with drag, grid/sibling snap, resize handle, and Bento card loader.
Item {
    id: root
    required property var widgetData
    required property string outputName
    required property var bounds
    required property var siblings
    required property bool editing
    readonly property bool selected: editing && WidgetLayoutService.selectedId === widgetData.id
    readonly property var spec: WM.specFor(widgetData.type)

    signal guidesChanged(real gx, real gy)

    x: widgetData.x
    y: widgetData.y
    width: widgetData.w
    height: widgetData.h

    QtObject {
        id: cardBridge
        readonly property bool visible: root.visible
        readonly property bool editLayout: false
        readonly property bool cockpit: (ShellState.bar("top").shape || "") === "notch"
        readonly property var bar: ({ barId: "top" })
        function openSubView(v, o) {
            if (v === "audio") Ui.openDeck("TOOLS", "")
            else if (v === "power") Ui.powerOpen = true
        }
        function openAgenda(d, o) { Ui.notesOpen = true }
        function changed() {}
        function registerTextFocus(on) {}
    }

    readonly property string fillType: root.widgetData.fill || "tinted"
    readonly property string toneType: root.widgetData.tone || "prism"
    readonly property bool isFrameless: fillType === "frameless"
    readonly property color accentPrimary: toneType === "signal" ? ink.signal : toneType === "mono" ? ink.text : ink.adapt(Theme.prismPrimary)
    readonly property color accentSecondary: toneType === "prism" ? ink.adapt(Theme.prismSecondary) : ink.textSecondary

    // the wallpaper right under this widget (not the zone's average: a busy wall has bright and dark patches in one zone)
    readonly property real _sw: root.parent && root.parent.width > 0 ? root.parent.width : 1920
    readonly property real _sh: root.parent && root.parent.height > 0 ? root.parent.height : 1080
    readonly property var wallStats: WallZonesService.rectStats(root.x / _sw, root.y / _sh, root.width / _sw, root.height / _sh,
        Theme.zoneLuma(frame.contrastZone))
    // frameless: ink and, only where the wall needs it, a feathered veil so the worst patch still reads (Contrast.framelessPlan)
    readonly property var plan: root.isFrameless ? Contrast.framelessPlan(root.wallStats, Theme.text, Theme.base) : null

    QtObject {
        id: ink
        readonly property var background: root.plan ? root.plan.background : Contrast.widgetBackground(root.wallStats.mean, frame.fillColor)
        function adapt(c) {
            const v = Contrast.widgetInk(c, background)
            return Qt.rgba(v.r, v.g, v.b, v.a)
        }
        readonly property color text: adapt(Theme.text)
        readonly property color textSecondary: adapt(Theme.textSecondary)
        readonly property color muted: adapt(Theme.muted)
        readonly property color signal: adapt(Theme.signal)
        readonly property color nominal: adapt(Theme.nominal)
        readonly property color warning: adapt(Theme.warning)
    }
    readonly property string monolithSource: root.widgetData.type === "clock" ? Qt.resolvedUrl("ClockOrbWidget.qml")
        : root.widgetData.type === "media" ? Qt.resolvedUrl("MediaOrbWidget.qml")
        : root.widgetData.type === "telemetry" ? Qt.resolvedUrl("VitalsArcWidget.qml")
        : root.widgetData.type === "notes" ? Qt.resolvedUrl("NotesWidget.qml")
        : root.widgetData.type === "herdr" ? Qt.resolvedUrl("HerdrWidget.qml")
        : root.widgetData.type === "visualizer" ? Qt.resolvedUrl("VisualizerWidget.qml")
        : root.widgetData.type === "github" ? Qt.resolvedUrl("GitHubActivityWidget.qml")
        : root.widgetData.type === "sysactivity" ? Qt.resolvedUrl("SystemActivityWidget.qml")
        : root.widgetData.type === "gitinfo" ? Qt.resolvedUrl("GitInfoWidget.qml")
        : root.widgetData.type === "weather" ? Qt.resolvedUrl("WeatherWidget.qml") : ""

    WallpaperTex { id: wallTex; visible: false }
    // The clock face tracks the same pointer for its ring, including the frame padding.
    HoverHandler { id: frameHover; enabled: root.visible; blocking: false }

    AdaptiveContainer {
        id: frame
        // Glass widgets follow the user's opacity even when the global HUD uses a scrim.
        Binding on fillColor {
            when: root.fillType === "glass"
            value: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, frame.panelOpacity)
        }
        anchors.fill: parent
        contrastZone: {
            const cx = (root.x + root.width / 2 - root.bounds.x) / root.bounds.w
            const cy = (root.y + root.height / 2 - root.bounds.y) / root.bounds.h
            if (cy < 1 / 3) return cx < 1 / 3 ? "tl" : cx > 2 / 3 ? "tr" : "top"
            if (cy > 2 / 3) return cx < 1 / 3 ? "bl" : cx > 2 / 3 ? "br" : "bottom"
            return cx < 1 / 3 ? "left" : cx > 2 / 3 ? "right" : "center"
        }
        chassisProfile: "panel"
        fillMode: root.isFrameless ? "none" : root.fillType
        accentName: root.toneType === "mono" ? "text" : root.toneType
        borderColorName: root.toneType === "mono" ? "text" : root.toneType
        panelOpacity: Number(root.widgetData.opacity ?? 0.88)
        borderMode: root.selected ? "accent" : (root.isFrameless ? "none" : (root.fillType === "tinted" ? "accent" : "hairline"))
        selected: root.selected

        RectangularShadow {
            id: veil
            readonly property real alpha: root.plan ? root.plan.alpha : 0
            visible: root.isFrameless && alpha > 0.01
            anchors.fill: parent
            anchors.margins: 4
            radius: 18; blur: 26; spread: 2
            cached: true
            color: root.plan ? Qt.rgba(root.plan.veil.r, root.plan.veil.g, root.plan.veil.b, alpha) : "transparent"
            Behavior on color { ColorAnimation { duration: Theme.animMs(420); easing.type: Easing.OutCubic } }
            Accessible.ignored: true
        }

        Rectangle {
            visible: !root.isFrameless
            anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 10; rightMargin: 10; topMargin: 1 }
            height: 1
            color: Theme.glassSheenTop
            z: 2
        }

        BentoInkBackdrop {
            visible: !root.isFrameless
            anchors.fill: parent
            anchors.margins: 2
            clip: true
            shown: root.visible && !root.isFrameless && (frameHover.hovered || root.editing)
            showAmbientOrb: false
            silkOpacity: 0.14
            cornerRadius: 8
        }

        PointerInkLayer {
            anchors.fill: parent
            z: 5
            active: root.visible && (frameHover.hovered || root.editing)
        }

        Item {
            anchors {
                fill: parent
                leftMargin: 10; rightMargin: 10; bottomMargin: 10
                topMargin: root.editing ? 26 : 10
            }
            Loader {
                id: monolithLoader
                anchors.fill: parent
                active: root.visible && root.monolithSource !== ""
                source: root.monolithSource
                onLoaded: {
                    if (!item) return
                    if (item.hasOwnProperty("widgetInk")) item.widgetInk = ink
                    if (item.hasOwnProperty("framePointer")) item.framePointer = frameHover
                    if (item.hasOwnProperty("widgetData")) item.widgetData = Qt.binding(() => root.widgetData)
                    if (item.hasOwnProperty("accentPrimary")) item.accentPrimary = Qt.binding(() => root.accentPrimary)
                    if (item.hasOwnProperty("accentSecondary")) item.accentSecondary = Qt.binding(() => root.accentSecondary)
                    if (item.hasOwnProperty("isFrameless")) item.isFrameless = Qt.binding(() => root.isFrameless)
                    if (item.hasOwnProperty("wallTex")) item.wallTex = Qt.binding(() => wallTex)
                }
            }
            Loader {
                id: cardLoader
                anchors.fill: parent
                visible: root.monolithSource === "" && root.spec.card !== ""
                active: root.visible && root.monolithSource === "" && root.spec.card !== ""
                source: root.spec.card ? Qt.resolvedUrl("../bento/cards/" + root.spec.card) : ""
                onLoaded: if (item && item.hasOwnProperty("panel")) item.panel = cardBridge
            }
        }
    }

    // Edit overlay: drag to move, toggle glass/solid, remove, or corner-drag to resize
    Item {
        anchors.fill: parent
        visible: root.editing
        z: 10

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.SizeAllCursor
            Accessible.role: Accessible.Pane
            Accessible.name: qsTr("Move widget %1").arg(root.widgetData.kind || "widget")
            property real startX: 0; property real startY: 0
            property real origX: 0; property real origY: 0
            onPressed: m => {
                WidgetLayoutService.selectedId = root.widgetData.id
                const pt = mapToItem(root.parent, m.x, m.y)
                startX = pt.x; startY = pt.y; origX = root.x; origY = root.y
            }
            onPositionChanged: m => {
                if (!pressed) return
                const pt = mapToItem(root.parent, m.x, m.y)
                const raw = { id: root.widgetData.id, x: origX + (pt.x - startX), y: origY + (pt.y - startY), w: root.width, h: root.height }
                const sn = WM.snapToSiblings(raw, root.siblings, 10)
                const cl = WM.clampRect({ x: sn.x, y: sn.y, w: root.width, h: root.height }, root.bounds, root.spec)
                root.x = cl.x; root.y = cl.y
                root.guidesChanged(sn.guideX, sn.guideY)
            }
            onReleased: {
                root.guidesChanged(NaN, NaN)
                WidgetLayoutService.update(root.outputName, root.widgetData.id, { x: root.x, y: root.y }, root.bounds)
            }
        }

        Row {
            anchors { top: parent.top; right: parent.right; margins: 6 }
            spacing: 4
            Rectangle {
                id: styleChip
                readonly property var styles: WM.stylesFor(root.widgetData.type)
                readonly property string current: root.widgetData.style || WM.defaultStyle(root.widgetData.type)
                visible: styles.length > 0
                width: Math.max(46, stLbl.implicitWidth + 10); height: 18; radius: 4
                color: Theme.surface; border.width: 1; border.color: root.accentPrimary
                Text {
                    id: stLbl; anchors.centerIn: parent
                    text: styleChip.current.toUpperCase()
                    color: root.accentPrimary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Cycle widget layout style")
                    onClicked: {
                        const styles = styleChip.styles
                        const next = styles[(styles.indexOf(styleChip.current) + 1) % styles.length]
                        const sz = WM.suggestedSizeFor(root.widgetData.type, next)
                        WidgetLayoutService.update(root.outputName, root.widgetData.id, { style: next, w: sz.w, h: sz.h }, root.bounds)
                    }
                }
            }
            Rectangle {
                width: Math.max(42, tnLbl.implicitWidth + 10); height: 18; radius: 4
                color: Theme.surface; border.width: 1; border.color: Theme.hairline
                Text { id: tnLbl; anchors.centerIn: parent; text: String(root.toneType).toUpperCase(); color: root.accentPrimary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Cycle Matugen color tone")
                    onClicked: {
                        const idx = WM.TONES.indexOf(root.toneType)
                        const next = WM.TONES[(idx + 1) % WM.TONES.length]
                        WidgetLayoutService.update(root.outputName, root.widgetData.id, { tone: next }, root.bounds)
                    }
                }
            }
            Rectangle {
                width: 38; height: 18; radius: 4
                color: Theme.surface; border.width: 1; border.color: Theme.hairline
                Text {
                    anchors.centerIn: parent
                    text: Math.round(Number(root.widgetData.opacity ?? 0.88) * 100) + "%"
                    color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
                }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Cycle widget opacity")
                    onClicked: {
                        const steps = [0.88, 0.72, 0.96]
                        const cur = Number(root.widgetData.opacity ?? 0.88)
                        const idx = steps.findIndex(v => Math.abs(v - cur) < 0.04)
                        WidgetLayoutService.update(root.outputName, root.widgetData.id, { opacity: steps[(idx + 1) % steps.length] }, root.bounds)
                    }
                }
            }
            Rectangle {
                width: 62; height: 18; radius: 4
                color: Theme.surface; border.width: 1; border.color: Theme.hairline
                Text { anchors.centerIn: parent; text: root.fillType.toUpperCase(); color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Toggle widget fill")
                    onClicked: {
                        const idx = WM.FILLS.indexOf(root.fillType)
                        const next = WM.FILLS[(idx + 1) % WM.FILLS.length]
                        WidgetLayoutService.update(root.outputName, root.widgetData.id, { fill: next }, root.bounds)
                    }
                }
            }
            Rectangle {
                width: 18; height: 18; radius: 3
                color: Theme.surface; border.width: 1; border.color: Theme.warning
                Text { anchors.centerIn: parent; text: "×"; color: Theme.warning; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Remove widget"); onClicked: WidgetLayoutService.remove(root.outputName, root.widgetData.id) }
            }
        }

        Rectangle {
            width: 14; height: 14; radius: 2
            anchors { right: parent.right; bottom: parent.bottom; margins: 4 }
            color: Theme.signal
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.SizeFDiagCursor
                Accessible.role: Accessible.Button; Accessible.name: qsTr("Resize widget")
                property real startX: 0; property real startY: 0; property real origW: 0; property real origH: 0
                onPressed: m => { const pt = mapToItem(root.parent, m.x, m.y); startX = pt.x; startY = pt.y; origW = root.width; origH = root.height }
                onPositionChanged: m => {
                    if (!pressed) return
                    const pt = mapToItem(root.parent, m.x, m.y)
                    const cl = WM.clampRect({ x: root.x, y: root.y, w: WM.snap(origW + pt.x - startX, WM.GRID), h: WM.snap(origH + pt.y - startY, WM.GRID) }, root.bounds, root.spec)
                    root.width = cl.w; root.height = cl.h
                }
                onReleased: WidgetLayoutService.update(root.outputName, root.widgetData.id, { w: root.width, h: root.height }, root.bounds)
            }
        }
    }
}
