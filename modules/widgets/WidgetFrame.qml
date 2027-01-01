pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import QtQuick.Layouts
import qs.services
import qs.components
import "../bento"
import "../../services/theme/Contrast.js" as Contrast
import "../../services/theme/WallInk.js" as WallInk
import "../../services/widgets/WidgetLayoutMath.js" as WM
import "../../services/shadow/ShadowLook.js" as SL
import "../../services/shadow/ShadowLight.js" as SLi

// WidgetFrame — interactive desktop widget host with drag, grid/sibling snap, resize handle, and Bento card loader.
Item {
    id: root
    required property var widgetData
    required property string outputName
    required property var bounds
    required property var siblings
    required property bool editing
    property bool hung: false             // it hangs from the screen frame (frame/FramePanel.qml): the frame is its ground, and gives it no other
    property string edge: ""             // the edge it hangs from, when hung
    property color ground: "transparent"  // the frame's fill, when hung
    property bool buried: false           // windows lie over the desktop: its face stops listening to the music
    property var avoid: null              // { x, y, w, h } the editor's panels must not cover (its dock)
    z: editor.previewOpen ? 3 : selected ? 2 : 0
    readonly property bool selected: editing && WidgetLayoutService.isSelected(outputName, widgetData.id)
    readonly property var spec: WM.specFor(widgetData.type)

    signal guidesChanged(real gx, real gy)

    x: widgetData.x
    y: widgetData.y
    width: widgetData.w
    height: widgetData.h

    // a face can go dormant (the visualiser with nothing playing): the whole widget, frame included, fades out and takes
    // no input; it stays loaded (still listening) and comes back the moment it wakes. Edit mode always shows it.
    readonly property bool dormant: !editing && monolithLoader.item !== null && monolithLoader.item.dormant === true
    opacity: dormant ? 0 : 1
    enabled: !dormant
    Behavior on opacity { NumberAnimation { duration: root.dormant ? Theme.animScene : Theme.animMove; easing.type: root.dormant ? Easing.InCubic : Easing.OutCubic } }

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
    readonly property bool isFrameless: hung || fillType === "frameless"
    readonly property color accentPrimary: toneType === "signal" ? ink.signal : toneType === "mono" ? ink.text : ink.adapt(ink.coloured ? ink.accent : Theme.prismPrimary)
    readonly property color accentSecondary: toneType === "prism" ? ink.adapt(ink.coloured ? ink.second : Theme.prismSecondary) : ink.textSecondary

    // the wallpaper right under this widget (not the zone's average: a busy wall has bright and dark patches in one zone)
    readonly property real _sw: root.parent && root.parent.width > 0 ? root.parent.width : 1920
    readonly property real _sh: root.parent && root.parent.height > 0 ? root.parent.height : 1080
    readonly property var wallStats: WallZonesService.rectStats(root.x / _sw, root.y / _sh, root.width / _sw, root.height / _sh,
        Theme.zoneLuma(frame.contrastZone))
    // No backing is ever added for contrast (frameless = nothing but the content and the soft shade of its own letters;
    // filled = the user's own fill and opacity): only the foreground adapts to the wall seen through the real fill (Contrast.foregroundPlan).
    readonly property var plan: Contrast.foregroundPlan(root.wallStats, Theme.text, Theme.base,
        root.hung ? root.ground : root.isFrameless ? Qt.rgba(0, 0, 0, 0) : frame.fillColor)

    QtObject {
        id: ink
        // straight on the wallpaper everything takes its hue (WallInk) and is light over a soft shade
        // (TextShade), unless even its darker parts are bright: then they are
        // dark, and need none. So on one wallpaper they do not differ from widget to widget.
        readonly property bool straight: root.isFrameless && !root.hung
        readonly property var tint: straight ? root.wallTint : null
        // not the visualiser, which can be as wide as the screen and never stands still, nor what brings its own ground
        readonly property bool bare: root.widgetData.type !== "visualizer" && !(root.widgetData.type === "games" && root.widgetData.style === "picture")
            && monolithLoader.item?.printed !== true
        readonly property bool shaded: straight && bare && vctx.gpu && SL.look(root.want.shadow) !== "off" && (root.plan.contour || Math.min(root.wallStats.lo, root.wallStats.hi) < 0.35)
        readonly property bool light: shaded || Contrast.luminance(root.plan.ink) > 0.18
        readonly property var wall: WallInk.inks(tint || { h: 0, c: 0 }, light)
        readonly property bool coloured: tint !== null && tint.c > 0.02
        property color accent: Qt.rgba(wall.accent.r, wall.accent.g, wall.accent.b, 1)
        property color second: Qt.rgba(wall.second.r, wall.second.g, wall.second.b, 1)
        property color shade: Qt.rgba(wall.shade.r, wall.shade.g, wall.shade.b, 1)
        property color sourceInk: tint ? Qt.rgba(wall.text.r, wall.text.g, wall.text.b, 1) : shaded ? Qt.rgba(0.94, 0.94, 0.94, 1) : root.plan.ink
        Behavior on accent { ColorAnimation { duration: Theme.animScene } }
        Behavior on second { ColorAnimation { duration: Theme.animScene } }
        Behavior on shade { ColorAnimation { duration: Theme.animScene } }
        Behavior on sourceInk { ColorAnimation { duration: Theme.animScene } }
        readonly property var background: shaded ? wall.shade : root.plan.background
        readonly property bool contour: root.plan.contour && !shaded        // mixed wall: faces outline display glyphs in contourColor
        readonly property color contourColor: tint ? shade : root.plan.inverse ? Theme.text : Theme.base
        function adapt(c) {
            const v = Contrast.widgetInk(c, background)
            return Qt.rgba(v.r, v.g, v.b, v.a)
        }
        readonly property color text: adapt(sourceInk)
        readonly property color textSecondary: adapt(Qt.rgba(sourceInk.r, sourceInk.g, sourceInk.b, shaded ? Math.max(0.86, Theme.secondaryAlpha) : Theme.secondaryAlpha))
        readonly property color muted: tint || root.plan.inverse ? adapt(Qt.rgba(sourceInk.r, sourceInk.g, sourceInk.b, shaded ? 0.76 : 0.55)) : adapt(Theme.muted)
        readonly property color signal: adapt(Theme.signal)
        readonly property color nominal: adapt(Theme.nominal)
        readonly property color warning: adapt(Theme.warning)
    }
    // the shadow: a panel's is drawn under it by another window (WidgetShadows), or here while editing; without a panel it has
    // the shape of the letters
    readonly property var wallTint: WallZonesService.rectTint(root.x / _sw, root.y / _sh, root.width / _sw, root.height / _sh)
    readonly property var want: Shadows.wanted(root.widgetData, root.isFrameless)
    // the light (services/ShadowLight.qml): where the shadow falls, the widget rising under the mouse, the beat
    property point seat: Qt.point(0, 0)           // the display's place in the global layout
    readonly property var fall: root.hung ? null : ShadowLight.fallAt(root.seat.x + root.x + root.width / 2, root.seat.y + root.y + root.height / 2)
    readonly property real parting: root.hung ? 0 : ShadowLight.open
    readonly property real dropDial: SL.dial("drop", root.want.shadowDrop)
    property real lift: ShadowLight.rises && frameHover.hovered && !root.editing && !root.hung ? 1 : 0
    Behavior on lift { NumberAnimation { duration: Theme.animPanel; easing.type: Easing.OutCubic } }
    readonly property var still: root.hung || root.isFrameless ? null : Shadows.forWidget(root.want, root.wallStats.mean, root.wallTint)
    readonly property var shadow: SLi.live(still, fall, dropDial, lift, ShadowLight.beat)
    readonly property var letters: ink.straight && vctx.gpu && (ink.shaded || ink.bare && !ink.light || SL.look(root.want.shadow) !== "auto") ? SL.letters(root.want, ink.shade, root.wallTint, !ink.shaded) : null
    readonly property alias panel: frame

    readonly property string monolithSource: root.widgetData.type === "clock" ? Qt.resolvedUrl("ClockOrbWidget.qml")
        : root.widgetData.type === "media" ? Qt.resolvedUrl("MediaOrbWidget.qml")
        : root.widgetData.type === "lyrics" ? Qt.resolvedUrl("LyricsWidget.qml")
        : root.widgetData.type === "games" ? Qt.resolvedUrl("GamesWidget.qml")
        : root.widgetData.type === "week" ? Qt.resolvedUrl("WeekWidget.qml")
        : root.widgetData.type === "songs" ? Qt.resolvedUrl("SongsWidget.qml")
        : root.widgetData.type === "wiki" ? Qt.resolvedUrl("WikiWidget.qml")
        : root.widgetData.type === "telemetry" ? Qt.resolvedUrl("VitalsArcWidget.qml")
        : root.widgetData.type === "notes" ? Qt.resolvedUrl("NotesWidget.qml")
        : root.widgetData.type === "herdr" ? Qt.resolvedUrl(root.widgetData.style === "heart" ? "HeartMonitorWidget.qml" : "HerdrWidget.qml")
        : root.widgetData.type === "visualizer" ? Qt.resolvedUrl("VisualizerWidget.qml")
        : root.widgetData.type === "github" ? Qt.resolvedUrl("GitHubActivityWidget.qml")
        : root.widgetData.type === "sysactivity" ? Qt.resolvedUrl("SystemActivityWidget.qml")
        : root.widgetData.type === "gitinfo" ? Qt.resolvedUrl("GitInfoWidget.qml")
        : root.widgetData.type === "weather" ? Qt.resolvedUrl("WeatherWidget.qml") : ""

    WallpaperTex { id: wallTex; visible: false }
    readonly property QtObject visualContext: vctx   // for the editor's Visual picker (draft preview)
    WidgetVisualContext {
        id: vctx
        widgetData: root.widgetData
        spec: root.spec
        w: root.width; h: root.height
        gpu: root.GraphicsInfo.shaderType === GraphicsInfo.RhiShader
             && root.GraphicsInfo.api !== GraphicsInfo.Unknown && root.GraphicsInfo.api !== GraphicsInfo.Null
             && root.GraphicsInfo.api !== GraphicsInfo.Software && root.GraphicsInfo.api !== GraphicsInfo.OpenVG
        contour: ink.contour
        contourColor: ink.contourColor
    }
    // The clock face tracks the same pointer for its ring, including the frame padding.
    HoverHandler { id: frameHover; enabled: root.visible; blocking: false }

    Loader { active: root.editing && root.shadow !== null; sourceComponent: SoftShadow { spec: root.shadow; of: Qt.rect(0, 0, root.width, root.height); radius: frame.effRadius; chamfer: frame.effChamfer } }
    AdaptiveContainer {
        id: frame
        // Glass widgets follow the user's opacity even when the global HUD uses a scrim.
        Binding on fillColor {
            when: root.fillType === "glass" && !root.hung
            value: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, frame.panelOpacity)
        }
        anchors.fill: parent
        transform: Translate { y: -6 * root.lift }        // up, not larger: its words stay sharp
        contrastZone: {
            const cx = (root.x + root.width / 2 - root.bounds.x) / root.bounds.w
            const cy = (root.y + root.height / 2 - root.bounds.y) / root.bounds.h
            if (cy < 1 / 3) return cx < 1 / 3 ? "tl" : cx > 2 / 3 ? "tr" : "top"
            if (cy > 2 / 3) return cx < 1 / 3 ? "bl" : cx > 2 / 3 ? "br" : "bottom"
            return cx < 1 / 3 ? "left" : cx > 2 / 3 ? "right" : "center"
        }
        chassisProfile: "panel"; lineless: ShellState.widgetLineless
        fillMode: root.isFrameless ? "none" : root.fillType
        accentName: root.toneType === "mono" ? "text" : root.toneType
        borderColorName: root.toneType === "mono" ? "text" : root.toneType
        panelOpacity: Number(root.widgetData.opacity ?? 0.88)
        borderMode: root.isFrameless ? "none" : root.selected || root.fillType === "tinted" ? "accent" : "hairline"
        selected: !root.isFrameless && root.selected

        Rectangle {
            visible: !root.isFrameless && !ShellState.widgetLineless
            anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 10; rightMargin: 10; topMargin: 1 }
            height: 1
            color: Theme.glassSheenTop
            z: 2
        }

        BentoInkBackdrop {
            lineless: ShellState.widgetLineless
            visible: !root.isFrameless
            anchors.fill: parent
            anchors.margins: 2
            clip: true
            shown: root.visible && !root.isFrameless && (frameHover.hovered || root.editing)
            showAmbientOrb: false
            silkOpacity: 0.14
            cornerRadius: Theme.corner(8)
        }

        PointerInkLayer {
            anchors.fill: parent
            z: 5
            // frameless adds nothing outside the content, hover included
            active: root.visible && !root.isFrameless && (frameHover.hovered || root.editing)
        }

        Item {
            anchors {
                fill: parent
                margins: 10
            }
            Loader {
                active: root.letters !== null && (monolithLoader.item !== null || cardLoader.item !== null)
                sourceComponent: TextShade {
                    target: monolithLoader.item?.lettering ?? (monolithLoader.item ? monolithLoader : cardLoader)
                    readonly property var how: SLi.liveLetters(root.letters, root.fall, root.dropDial, root.lift, ShadowLight.beat)
                    parting: root.parting; seat: Qt.point(root.seat.x + root.x + 10, root.seat.y + root.y + 10)
                    pad: root.widgetData.type === "lyrics" ? 48 : Math.ceil(reach) + 2 + 12 * root.parting        // the lyrics' ink flies past the edges
                    shade: how ? Qt.rgba(how.shade.r, how.shade.g, how.shade.b, 1) : ink.shade; ink: ink.text
                    strength: how ? how.strength : 0.85; reach: how ? how.reach : 13; lift: how ? how.lift : 8; faint: 0.2
                    cast: Qt.point(how ? how.x : 0, how ? how.y : 0)
                }
            }
            Loader {
                id: monolithLoader
                anchors.fill: parent
                active: root.visible && root.monolithSource !== ""
                source: root.monolithSource
                onLoaded: {
                    if (!item) return
                    if (item.hasOwnProperty("widgetInk")) item.widgetInk = ink
                    if (item.hasOwnProperty("widgetVisual")) item.widgetVisual = vctx
                    if (item.hasOwnProperty("outputName")) item.outputName = root.outputName
                    if (item.hasOwnProperty("framePointer")) item.framePointer = frameHover
                    if (item.hasOwnProperty("widgetData")) item.widgetData = Qt.binding(() => root.widgetData)
                    if (item.hasOwnProperty("accentPrimary")) item.accentPrimary = Qt.binding(() => root.accentPrimary)
                    if (item.hasOwnProperty("accentSecondary")) item.accentSecondary = Qt.binding(() => root.accentSecondary)
                    if (item.hasOwnProperty("isFrameless")) item.isFrameless = Qt.binding(() => root.isFrameless)
                    if (item.hasOwnProperty("edge")) item.edge = Qt.binding(() => root.hung ? root.edge : "")
                    if (item.hasOwnProperty("buried")) item.buried = Qt.binding(() => root.buried)
                    if (item.hasOwnProperty("wallTex")) item.wallTex = Qt.binding(() => wallTex)
                }
            }
            Loader {
                id: cardLoader
                anchors.fill: parent
                visible: root.monolithSource === "" && root.spec.card !== ""
                active: root.visible && root.monolithSource === "" && root.spec.card !== ""
                // the shared cards declare a required panel: it must be given at creation (setting it in onLoaded
                // left every desktop Calendar / Workspaces card unbuilt, "Required property panel was not initialized")
                readonly property string want: active && root.spec.card ? Qt.resolvedUrl("../bento/cards/" + root.spec.card) : ""
                onWantChanged: _load()
                Component.onCompleted: _load()
                function _load() { if (want) setSource(want, { panel: cardBridge }); else source = "" }
                onLoaded: {
                    if (!item) return
                    // optional on shared cards: Control Center loads them without these and stays unchanged
                    if (item.hasOwnProperty("widgetInk")) item.widgetInk = ink
                    if (item.hasOwnProperty("widgetVisual")) item.widgetVisual = vctx
                    if (item.hasOwnProperty("widgetData")) item.widgetData = Qt.binding(() => root.widgetData)
                    if (item.hasOwnProperty("isFrameless")) item.isFrameless = Qt.binding(() => root.isFrameless)
                }
            }
        }
    }

    // Edit overlay: drag to move, handles to resize, and the options panel beside the selected widget
    WidgetEditOverlay { id: editor; host: root }
}
