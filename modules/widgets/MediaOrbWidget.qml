pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Effects
import qs.services
import qs.components
import "../inkfx"
import "content"

// MediaOrbWidget — Arrival Monolith circular album orb + morphing InkOrb halo + radial scrub + transport.
Item {
    id: root
    property QtObject widgetInk: Theme
    property QtObject widgetVisual: null          // WidgetVisualContext (null: Original)
    property var widgetData: ({})
    property color accentPrimary: Theme.prismPrimary
    property color accentSecondary: Theme.prismSecondary
    property bool isFrameless: false
    property bool buried: false                   // windows lie over it (WidgetFrame)
    UsersDemand { service: MprisService; active: root.visible }

    // layouts: orb (the original monolith), vinyl, tape, spectrum, liquid; artwork, metadata, transport and seeking stay
    readonly property string style: {
        const s = String((widgetData && widgetData.style) || "orb")
        return ["orb", "vinyl", "tape", "spectrum", "liquid"].indexOf(s) >= 0 ? s : "orb"
    }
    readonly property bool motionOn: widgetVisual ? widgetVisual.motionOn : !Theme.reducedMotion
    // one AudioService.spectrum refcount, only for the layouts that draw it and only while shown
    readonly property bool wantsSpectrum: (style === "spectrum" || style === "liquid") && root.visible && !root.buried && !ContextProfile.lowMotion && root.width > 0
    property bool _holdingSpectrum: false
    function _syncSpectrum() {
        if (wantsSpectrum === _holdingSpectrum) return
        AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers + (wantsSpectrum ? 1 : -1))
        _holdingSpectrum = wantsSpectrum
    }
    onWantsSpectrumChanged: _syncSpectrum()
    Component.onCompleted: _syncSpectrum()
    Component.onDestruction: if (_holdingSpectrum) AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers - 1)
    readonly property var spectrum: _holdingSpectrum ? (AudioService.spectrum || []) : []

    readonly property bool loaded: MprisService.hasPlayer
    readonly property bool playing: MprisService.playing
    property bool scrubbing: false
    property real scrubFrac: 0
    readonly property real liveProgress: root.loaded && MprisService.length > 0
        ? Math.max(0, Math.min(1, MprisService.position / MprisService.length)) : 0
    readonly property real progress: root.scrubbing ? root.scrubFrac : root.liveProgress
    readonly property string artSrc: root.loaded ? String(MprisService.artUrl) : ""      // with the looked-up cover, where a lookup is allowed
    readonly property real orbPx: Math.max(56, Math.min(132, root.height - 24, root.width * 0.34))

    component CtrlBtn: Rectangle {
        id: cbtn
        required property string iconName
        required property string label
        property bool accent: false
        signal activated()
        implicitWidth: 26; implicitHeight: 26; radius: 13
        color: root.isFrameless ? "transparent" : cbtn.accent ? root.widgetInk.signal : (ma.containsMouse ? Theme.elevated : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72))
        border.width: ma.activeFocus ? 1 : 0; border.color: root.widgetInk.text
        LineIcon {
            anchors.centerIn: parent; width: 12; height: 12; name: cbtn.iconName
            color: root.isFrameless ? (ma.containsMouse || cbtn.accent ? root.widgetInk.signal : root.widgetInk.text)
                : cbtn.accent ? Theme.base : (ma.containsMouse ? Theme.text : Theme.textSecondary)
        }
        MouseArea {
            id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            activeFocusOnTab: true
            Accessible.role: Accessible.Button; Accessible.name: cbtn.label; Accessible.onPressAction: cbtn.activated()
            Keys.onSpacePressed: cbtn.activated()
            Keys.onReturnPressed: cbtn.activated()
            onClicked: cbtn.activated()
        }
    }

    LiquidWave {   // liquid layout: the waveform pools along the bottom, under the art and metadata
        id: liquid
        visible: root.style === "liquid"
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: Math.round(parent.height * 0.42)
        levels: root.spectrum
        fallbackLevel: root.loaded ? root.progress : -1
        color: root.accentPrimary
        fillAlpha: 0.32
        gain: 1.1
    }
    Text {
        visible: root.style === "liquid" && root.loaded && !liquid.live   // no live levels: the pool is track progress
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: 16 }
        text: qsTr("Progress")
        color: root.widgetInk.muted
        font { family: Theme.fontMono; pixelSize: Theme.sizeXs; weight: Font.Bold; letterSpacing: 1 }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 12

        Loader {   // vinyl / tape / spectrum heroes in place of the orb
            active: root.style === "vinyl" || root.style === "tape" || root.style === "spectrum"
            visible: active
            Layout.preferredWidth: root.style === "tape" ? Math.round(Math.min(root.orbPx * 1.5, root.width * 0.42)) : root.orbPx
            Layout.preferredHeight: root.orbPx
            Layout.alignment: Qt.AlignVCenter
            source: root.style === "vinyl" ? Qt.resolvedUrl("media/MediaVinylHero.qml")
                  : root.style === "tape" ? Qt.resolvedUrl("media/MediaTapeHero.qml")
                  : root.style === "spectrum" ? Qt.resolvedUrl("media/MediaSpectrumHero.qml") : ""
            onLoaded: if (item) item.host = root
        }

        Item {
            id: orbBox
            visible: root.style === "orb" || root.style === "liquid"
            Layout.preferredWidth: root.orbPx
            Layout.preferredHeight: root.orbPx
            Layout.alignment: Qt.AlignVCenter

            HoverHandler { id: orbHover; enabled: root.visible && root.motionOn; blocking: false }

            InkOrb {
                coveredCenter: true
                haloFloor: 0                       // desktop widget: no halo square behind the ring (zero backing)
                cx: root.orbPx / 2
                cy: root.orbPx / 2
                orbR: root.orbPx * 0.44
                time: 2.4
                interactive: root.motionOn
                useExternalPointer: orbHover.hovered
                extMousePos: Qt.vector2d(48 + (orbHover.point.position.x - root.orbPx / 2) / Math.max(0.2, orbR / 36.0),
                                         48 + (orbHover.point.position.y - root.orbPx / 2) / Math.max(0.2, orbR / 36.0))
                extMouseStrength: orbHover.hovered ? 0.9 : 0.0
                visible: GraphicsInfo.api !== GraphicsInfo.Software
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"; strokeColor: scrubMa.activeFocus ? root.widgetInk.text : Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.32); strokeWidth: 1.5
                    PathAngleArc {
                        centerX: root.orbPx / 2; centerY: root.orbPx / 2
                        radiusX: root.orbPx / 2 - 2; radiusY: root.orbPx / 2 - 2
                        startAngle: -90; sweepAngle: 360
                    }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: root.loaded ? root.widgetInk.signal : "transparent"
                    strokeWidth: root.scrubbing || scrubMa.ringHovered ? 3.0 : 2.2
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: root.orbPx / 2; centerY: root.orbPx / 2
                        radiusX: root.orbPx / 2 - 2; radiusY: root.orbPx / 2 - 2
                        startAngle: -90; sweepAngle: Math.round(root.progress * 360)
                    }
                }
            }

            MouseArea {
                id: scrubMa
                anchors.fill: parent
                z: 4
                hoverEnabled: true
                enabled: root.loaded && MprisService.canSeek && MprisService.length > 0 && !WidgetLayoutService.editMode
                property bool ringHovered: false
                cursorShape: ringHovered || root.scrubbing ? Qt.PointingHandCursor : Qt.ArrowCursor
                Accessible.role: Accessible.Slider
                Accessible.name: qsTr("Scrub track position, %1 percent").arg(Math.round(root.progress * 100))
                activeFocusOnTab: enabled
                Keys.onLeftPressed: MprisService.seekTo(Math.max(0, MprisService.position - 5))
                Keys.onRightPressed: MprisService.seekTo(Math.min(MprisService.length, MprisService.position + 5))
                Rectangle {
                    anchors.fill: parent; radius: width / 2
                    visible: scrubMa.activeFocus
                    color: "transparent"; border.color: root.widgetInk.text
                }
                function hitAt(mx, my) {
                    const dx = mx - root.orbPx / 2, dy = my - root.orbPx / 2, r = Math.hypot(dx, dy)
                    const deg = ((Math.atan2(dy, dx) * 180 / Math.PI) + 90 + 360) % 360
                    return { inRing: r >= root.orbPx * 0.34, frac: deg / 360 }
                }
                onExited: ringHovered = false
                onPressed: m => {
                    const p = hitAt(m.x, m.y)
                    if (!p.inRing) { m.accepted = false; return }
                    root.scrubbing = true; root.scrubFrac = p.frac
                }
                onPositionChanged: m => {
                    const p = hitAt(m.x, m.y)
                    ringHovered = p.inRing
                    if (root.scrubbing) root.scrubFrac = p.frac
                }
                onReleased: { if (root.scrubbing) { root.scrubbing = false; MprisService.seekTo(root.scrubFrac * MprisService.length) } }
                onCanceled: root.scrubbing = false
            }

            Item {
                id: maskHolder
                anchors.centerIn: parent
                width: Math.round(root.orbPx * 0.64); height: width
                Rectangle {
                    id: orbMask; anchors.fill: parent; radius: width / 2; visible: false
                    layer.enabled: true
                }
                Rectangle {
                    anchors.fill: parent; radius: width / 2; color: root.isFrameless ? "transparent" : Theme.surface
                    visible: cover.status !== Image.Ready
                    LineIcon { anchors.centerIn: parent; width: 20; height: 20; name: "note"; color: root.widgetInk.textSecondary }
                }
                Image {
                    id: cover; anchors.fill: parent; source: root.artSrc; asynchronous: true
                    sourceSize: Qt.size(160, 160); fillMode: Image.PreserveAspectCrop
                    visible: status === Image.Ready
                    layer.enabled: true
                    layer.effect: MultiEffect { maskEnabled: true; maskSource: orbMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 4
            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                text: root.loaded ? (MprisService.title || qsTr("Unknown Track")) : qsTr("No Active Player")
                color: root.widgetInk.text; font.family: Theme.fontDisplay; font.pixelSize: Math.round(Theme.sizeMd * (root.widgetVisual ? root.widgetVisual.typeScale : 1)); font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                text: root.loaded ? (MprisService.artist || qsTr("Unknown artist")) : qsTr("Start a song in any player")
                color: root.widgetInk.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeSm
                elide: Text.ElideRight
            }
            VisualDivider {
                Layout.fillWidth: true
                Layout.preferredHeight: visible ? 6 : 2
                visible: root.widgetVisual && root.widgetVisual.visual !== "original" && !seek.visible     // the seek bar already draws the visual
                visualCtx: root.widgetVisual
                color: root.widgetInk.textSecondary
                accent: root.accentPrimary
                tertiary: root.accentSecondary
            }
            Item {   // seek bar for the layouts without the orb's radial scrub
                id: seek
                visible: root.style !== "orb" && root.style !== "liquid" && root.loaded
                Layout.fillWidth: true
                Layout.preferredHeight: 10
                readonly property bool canSeek: root.loaded && MprisService.canSeek && MprisService.length > 0 && !WidgetLayoutService.editMode
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 2; radius: 1; color: Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.25) }
                WidgetBar {
                    anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: !root.widgetVisual || root.widgetVisual.visual === "original" ? 2 : 6
                    horizontal: true; corner: 1; visualCtx: root.widgetVisual; value: root.progress; color: root.accentPrimary; shine: root.widgetInk.text
                }
                Rectangle { x: parent.width * root.progress - 4; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: root.accentPrimary; visible: seekMa.containsMouse || root.scrubbing || seekMa.activeFocus }
                MouseArea {
                    id: seekMa
                    anchors.fill: parent; hoverEnabled: true; enabled: seek.canSeek
                    cursorShape: Qt.PointingHandCursor
                    activeFocusOnTab: seek.canSeek
                    Accessible.role: Accessible.Slider
                    Accessible.name: qsTr("Track position, %1 percent").arg(Math.round(root.progress * 100))
                    onPressed: m => { root.scrubbing = true; root.scrubFrac = Math.max(0, Math.min(1, m.x / width)) }
                    onPositionChanged: m => { if (root.scrubbing) root.scrubFrac = Math.max(0, Math.min(1, m.x / width)) }
                    onReleased: { if (root.scrubbing) { root.scrubbing = false; MprisService.seekTo(root.scrubFrac * MprisService.length) } }
                    onCanceled: root.scrubbing = false
                    Keys.onLeftPressed: MprisService.seekTo(Math.max(0, MprisService.position - 5))
                    Keys.onRightPressed: MprisService.seekTo(Math.min(MprisService.length, MprisService.position + 5))
                }
            }
            RowLayout {
                spacing: 6
                visible: root.loaded
                CtrlBtn { iconName: "prev"; label: qsTr("Previous track"); onActivated: MprisService.previous() }
                CtrlBtn { iconName: root.playing ? "pause" : "play"; label: root.playing ? qsTr("Pause") : qsTr("Play"); accent: true; onActivated: MprisService.togglePlay() }
                CtrlBtn { iconName: "next"; label: qsTr("Next track"); onActivated: MprisService.next() }
            }
        }
    }
}
