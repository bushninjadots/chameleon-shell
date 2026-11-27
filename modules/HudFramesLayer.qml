pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import qs.modules.hud

// HudFramesLayer — draggable desktop HUD cards on WlrLayer.Bottom (CHAM-13).
// State lives in ShellState.hud.frames.<id> = { visible, x, y, style }.
// Input mask exposes ONLY visible frames' header drag bars (plus WorkspaceMatrix map when visible)
// so the rest of the desktop stays completely click-through.
PanelWindow {
    id: win

    readonly property bool anyVisible: fSysDiag.shown || fNetLink.shown || fAudioSpec.shown || fOpticalGauge.shown || fWsMatrix.shown

    visible: anyVisible
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "chameleon-hudframes"
    WlrLayershell.layer: WlrLayer.Bottom

    mask: Region {
        Region { item: fSysDiag.shown ? fSysDiag.dragHandle : null }
        Region { item: fNetLink.shown ? fNetLink.dragHandle : null }
        Region { item: fAudioSpec.shown ? fAudioSpec.dragHandle : null }
        Region { item: fOpticalGauge.shown ? fOpticalGauge.dragHandle : null }
        Region { item: fWsMatrix.shown ? fWsMatrix.dragHandle : null }
        Region { item: fWsMatrix.shown ? wsWidget.mapHitItem : null }
    }

    component DraggableHudFrame: Item {
        id: df
        required property string frameId
        property string tagText: ""
        property bool isAlert: false
        default property alias content: frame.content

        readonly property var cfg: ((ShellState.hud && ShellState.hud.frames) || {})[frameId] || {}
        readonly property bool shown: cfg.visible === true
        readonly property alias dragHandle: headerDrag

        property bool dragging: false
        property real dragX: 0
        property real dragY: 0
        property real pressStartX: 0
        property real pressStartY: 0
        property real pressWinX: 0
        property real pressWinY: 0

        function clampX(v) { return Math.max(8, Math.min(Math.max(8, win.width - df.width - 8), v)) }
        function clampY(v) { return Math.max(8, Math.min(Math.max(8, win.height - df.height - 8), v)) }

        visible: shown
        width: frame.implicitWidth
        height: frame.implicitHeight
        x: dragging ? dragX : clampX(Number(cfg.x) || 0)
        y: dragging ? dragY : clampY(Number(cfg.y) || 0)
        z: dragging ? 10 : 1

        HudFrame {
            id: frame
            tagText: df.tagText
            frameStyle: df.cfg.style || "cockpit"
            showFooter: frameStyle !== "frameless"
            footerText: "XP " + Math.round(df.x) + " / Y " + Math.round(df.y)
            isAlert: df.isAlert
        }

        // Sibling header drag strip sitting flush at y=0 (outside HudFrame's bodySlot)
        Item {
            id: headerDrag
            x: 0
            y: 0
            width: frame.width
            height: Math.max(24, frame.headerH + 8)
            z: 20

            Text {
                visible: (dragMouse.containsMouse || df.dragging) && !df.isAlert
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                text: ":: DRAG"
                color: df.dragging ? Theme.signal : Theme.muted
                font.family: Theme.font
                font.pixelSize: Theme.sizeXs
                font.weight: Font.Bold
                font.letterSpacing: 0.8
            }

            MouseArea {
                id: dragMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: df.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                onPressed: (e) => {
                    const pt = mapToItem(win.contentItem, e.x, e.y)
                    df.pressWinX = pt.x
                    df.pressWinY = pt.y
                    df.pressStartX = df.x
                    df.pressStartY = df.y
                    df.dragX = df.x
                    df.dragY = df.y
                    df.dragging = true
                }

                onPositionChanged: (e) => {
                    if (!df.dragging) return
                    const pt = mapToItem(win.contentItem, e.x, e.y)
                    df.dragX = df.clampX(df.pressStartX + (pt.x - df.pressWinX))
                    df.dragY = df.clampY(df.pressStartY + (pt.y - df.pressWinY))
                }

                onReleased: {
                    if (!df.dragging) return
                    const nx = Math.round(df.dragX)
                    const ny = Math.round(df.dragY)
                    ShellState.set("hud", "frames." + df.frameId + ".x", nx)
                    ShellState.set("hud", "frames." + df.frameId + ".y", ny)
                    df.dragging = false
                }

                onCanceled: df.dragging = false
            }
        }
    }

    // ── HUD.01 // SYSTEM_DIAGNOSTICS ────────────────────────────────────────────────────────────────
    DraggableHudFrame {
        id: fSysDiag
        frameId: "sys_diag"
        tagText: "HUD.01 // SYSTEM_DIAGNOSTICS"
        isAlert: sysDiagWidget.isAlert

        SysDiagWidget {
            id: sysDiagWidget
            active: fSysDiag.shown
        }
    }

    // ── HUD.02 // NET_&_SIGNAL ──────────────────────────────────────────────────────────────────────
    DraggableHudFrame {
        id: fNetLink
        frameId: "net_link"
        tagText: "HUD.02 // NET_&_SIGNAL"
        isAlert: netLinkWidget.isAlert

        NetLinkWidget {
            id: netLinkWidget
            active: fNetLink.shown
        }
    }

    // ── HUD.03 // SPECTRUM_ANALYZER ─────────────────────────────────────────────────────────────────
    DraggableHudFrame {
        id: fAudioSpec
        frameId: "audio_spec"
        tagText: "HUD.03 // SPECTRUM_ANALYZER"
        isAlert: audioSpecWidget.isAlert

        AudioSpecWidget {
            id: audioSpecWidget
            active: fAudioSpec.shown
        }
    }

    // ── HUD.04 // TELEMETRY_DIAL ────────────────────────────────────────────────────────────────────
    DraggableHudFrame {
        id: fOpticalGauge
        frameId: "optical_gauge"
        tagText: "HUD.04 // TELEMETRY_DIAL"
        isAlert: opticalGaugeWidget.isAlert

        OpticalGaugeWidget {
            id: opticalGaugeWidget
            active: fOpticalGauge.shown
        }
    }

    // ── HUD.05 // HYPR_TOPOLOGY ─────────────────────────────────────────────────────────────────────
    DraggableHudFrame {
        id: fWsMatrix
        frameId: "workspace_matrix"
        tagText: "HUD.05 // HYPR_TOPOLOGY"
        isAlert: wsWidget.isAlert

        WorkspaceMatrixWidget {
            id: wsWidget
            active: fWsMatrix.shown
            screen: win.screen
        }
    }
}
