pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// FramesTab — WINDOWS › FRAMES host: the frame mode both cards read, then Window frames, Lit window edge and Screen frame.
ColumnLayout {
    id: framesTab
    required property var ctx
    readonly property string settingsTab: "windows"
    // the mode the shell actually draws (same fallback as ShellState.windowFocusStroke / WindowFocusOverlay)
    readonly property string frameMode: {
        const fc = (ShellState.geometry || {}).frame || {}, wf = (ShellState.geometry || {}).windowFocus || {}
        const m = fc.activeFrameMode || wf.mode || "hairline"
        return m === "brackets" || m === "clamps" ? "hairline" : m
    }
    Layout.fillWidth: true
    spacing: 16

    WindowFramesCard { frameMode: framesTab.frameMode }
    LitEdgeCard {}
    ScreenFrameCard { ctx: framesTab.ctx; frameMode: framesTab.frameMode }
    FrameMusicCard {}
}
