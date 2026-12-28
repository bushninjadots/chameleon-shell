import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services
import qs.components

// LensOverlay — the selection surface behind LensService (end-4-style, but drawn in Chameleon tokens).
// The focused output is frozen to a PNG first, then this fullscreen layer draws that still and takes the drag,
// so there is no helper process to go invisible. On release the action strip picks what happens to the crop.
Scope {
    id: root

    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            visible: LensService.open && LensService.output === modelData.name
            anchors { top: true; bottom: true; left: true; right: true }
            color: "black"
            exclusiveZone: -1
            WlrLayershell.namespace: "chameleon-lens"
            WlrLayershell.layer: WlrLayer.Overlay
            // Exclusive while visible so ESC / C / E / T work from a keybind without clicking first
            WlrLayershell.keyboardFocus: win.visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            // ── state ───────────────────────────────────────────────────────────────────────────────
            property bool dragging: false
            property bool chosen: false
            property real startX: 0
            property real startY: 0
            property real curX: 0
            property real curY: 0
            property real mouseX: 0
            property real mouseY: 0

            readonly property real selX: Math.min(startX, curX)
            readonly property real selY: Math.min(startY, curY)
            readonly property real selW: Math.abs(curX - startX)
            readonly property real selH: Math.abs(curY - startY)
            readonly property bool hasRegion: chosen && selW >= 4 && selH >= 4

            readonly property var hitClient: {
                if (win.dragging || win.chosen) return null
                const ax = win.mouseX + LensService.originX, ay = win.mouseY + LensService.originY
                const monitor = Hyprland.monitors.values.find(output => output.name === win.modelData.name)
                const ws = monitor?.activeWorkspace?.id ?? Hypr.activeWorkspace?.id ?? -1
                const candidates = (Hypr.clients || []).filter(c => {
                    if (!c || c.hidden || c.mapped === false || !c.at || !c.size) return false
                    const wid = c.workspace ? c.workspace.id : -1
                    return (wid === ws || c.pinned) && ax >= c.at[0] && ax < c.at[0] + c.size[0] && ay >= c.at[1] && ay < c.at[1] + c.size[1]
                })
                candidates.sort((a, b) => Number(Boolean(Number(b.fullscreen))) - Number(Boolean(Number(a.fullscreen)))
                    || Number(!!b.floating) - Number(!!a.floating)
                    || (a.focusHistoryID ?? Number.MAX_SAFE_INTEGER) - (b.focusHistoryID ?? Number.MAX_SAFE_INTEGER))
                return candidates[0] || null
            }

            function pickWindow() {
                const c = win.hitClient
                if (!c) return false
                const x = c.at[0] - LensService.originX, y = c.at[1] - LensService.originY
                win.startX = x; win.startY = y
                win.curX = x + c.size[0]; win.curY = y + c.size[1]
                win.chosen = true
                return true
            }

            function act(action) {
                if (!win.hasRegion) return
                LensService.commit(win.selX, win.selY, win.selW, win.selH, action)
            }

            onVisibleChanged: if (visible) { canvas.forceActiveFocus(); dragging = false; chosen = false }

            // ── frozen output ───────────────────────────────────────────────────────────────────────
            Image {
                anchors.fill: parent
                source: LensService.shotFile ? "file://" + LensService.shotFile : ""
                fillMode: Image.Stretch
                sourceSize: Qt.size(width, height)
                asynchronous: false
                cache: false
            }

            // Dim everything except the region being picked (four bands, no shader needed)
            Rectangle { x: 0; y: 0; width: win.width; height: win.dragging || win.chosen ? win.selY : win.height; color: Theme.scrim }
            Rectangle { x: 0; y: win.dragging || win.chosen ? win.selY + win.selH : 0
                        width: win.width; height: win.height - y; color: Theme.scrim }
            Rectangle { visible: win.dragging || win.chosen; x: 0; y: win.selY
                        width: win.selX; height: win.selH; color: Theme.scrim }
            Rectangle { visible: win.dragging || win.chosen; x: win.selX + win.selW; y: win.selY
                        width: win.width - x; height: win.selH; color: Theme.scrim }

            // Window under the pointer (click it to select the whole window)
            Rectangle {
                visible: win.hitClient !== null
                x: win.hitClient ? win.hitClient.at[0] - LensService.originX : 0
                y: win.hitClient ? win.hitClient.at[1] - LensService.originY : 0
                width: win.hitClient ? win.hitClient.size[0] : 0
                height: win.hitClient ? win.hitClient.size[1] : 0
                color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.08)
                border.width: 1
                border.color: Theme.signal
            }

            PointerInkLayer { anchors.fill: parent; z: 15; active: win.visible && !win.chosen }

            // Region border with prism corners & frosted smoked dimension badge
            Item {
                x: win.selX; y: win.selY
                width: win.selW; height: win.selH
                visible: (win.dragging || win.chosen) && win.selW >= 4 && win.selH >= 4
                Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.72) }
                Rectangle { x: -1; y: -1; width: 10; height: 2; color: Theme.prismPrimary }
                Rectangle { x: -1; y: -1; width: 2; height: 10; color: Theme.prismPrimary }
                Rectangle { x: parent.width - 9; y: -1; width: 10; height: 2; color: Theme.prismPrimary }
                Rectangle { x: parent.width - 1; y: -1; width: 2; height: 10; color: Theme.prismPrimary }
                Rectangle { x: -1; y: parent.height - 1; width: 10; height: 2; color: Theme.prismPrimary }
                Rectangle { x: -1; y: parent.height - 9; width: 2; height: 10; color: Theme.prismPrimary }
                Rectangle { x: parent.width - 9; y: parent.height - 1; width: 10; height: 2; color: Theme.prismPrimary }
                Rectangle { x: parent.width - 1; y: parent.height - 9; width: 2; height: 10; color: Theme.prismPrimary }
                Rectangle {
                    anchors { right: parent.right; bottom: parent.bottom; margins: 6 }
                    width: dimTxt.implicitWidth + 10; height: dimTxt.implicitHeight + 4; radius: Theme.corner(5)
                    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.85)
                    border.width: 1; border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                    Text {
                        id: dimTxt; anchors.centerIn: parent
                        text: Math.round(win.selW) + " × " + Math.round(win.selH)
                        color: Theme.text; font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeXs; weight: Font.Bold }
                    }
                }
            }

            // Smoked-glass hint pill while aiming
            Rectangle {
                visible: !win.chosen
                anchors { left: parent.left; top: parent.top; margins: 12 }
                width: hintTxt.implicitWidth + 18; height: 26; radius: Theme.corner(8)
                color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(0.88, Theme.glassFloor))
                border.width: 1; border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                Rectangle { x: 8; y: 1; width: parent.width - 16; height: 1; color: Theme.glassSheenTop }
                Text {
                    id: hintTxt; anchors.centerIn: parent
                    text: "LENS // DRAG A REGION OR CLICK A WINDOW   ·   ESC CANCEL"
                    color: Theme.text
                    font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeXs; weight: Font.Bold; letterSpacing: 0.6 }
                }
            }

            // ── action strip ────────────────────────────────────────────────────────────────────────
            Rectangle {
                id: strip
                visible: win.hasRegion
                x: Math.max(8, Math.min(win.selX + win.selW - width, win.width - width - 8))
                y: (win.selY + win.selH + 8 + height <= win.height) ? win.selY + win.selH + 8 : Math.max(8, win.selY - height - 8)
                width: acts.implicitWidth + 14
                height: 30; radius: Theme.corner(8)
                color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(0.92, Theme.glassFloor))
                border.width: 1; border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.18)
                z: 20

                Rectangle { x: 8; y: 1; width: parent.width - 16; height: 1; color: Theme.glassSheenTop }

                Row {
                    id: acts
                    anchors.centerIn: parent
                    spacing: 4

                    component Act: Rectangle {
                        id: act
                        property string text: ""
                        property string hint: ""
                        property string key: ""
                        property bool primary: false
                        signal hit()
                        width: label.implicitWidth + 14; height: 22; radius: Theme.corner(5)
                        color: hitArea.containsMouse || primary ? Theme.signal : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
                        border.width: 1
                        border.color: hitArea.containsMouse || primary ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                        InkPointerReaction { radius: parent.radius; showRail: false }
                        Text {
                            id: label
                            anchors.centerIn: parent
                            text: act.text + (act.key ? "  " + act.key : "")
                            color: hitArea.containsMouse || act.primary ? Theme.base : Theme.textSecondary
                            font.family: Theme.font
                            font.features: Theme.fontFeatures
                            font.pixelSize: Theme.sizeXs
                            font.weight: Font.Bold
                            font.letterSpacing: 0.4
                        }
                        MouseArea {
                            id: hitArea
                            anchors.fill: parent; anchors.margins: -1
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            Accessible.role: Accessible.Button
                            Accessible.name: act.hint || act.text
                            onClicked: act.hit()
                        }
                        ChameleonTooltip { visible: act.hint !== "" && hitArea.containsMouse; text: act.hint }
                    }

                    Act { text: "COPY"; key: "C"; onHit: win.act("copy") }
                    Act { text: "EDIT"; key: "E"; onHit: win.act("edit") }
                    Act { text: "TEXT"; key: "T"; onHit: win.act("text") }
                    Act { text: "GOOGLE LENS"; key: "↵"; primary: true; hint: "Sends the selected picture to Google"; onHit: win.act("search") }
                }
            }

            // ── pointer ─────────────────────────────────────────────────────────────────────────────
            Item {
                id: canvas
                anchors.fill: parent
                focus: true

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) { LensService.close(); event.accepted = true; return }
                    if (!win.hasRegion) return
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { win.act("search"); event.accepted = true }
                    else if (event.key === Qt.Key_C) { win.act("copy"); event.accepted = true }
                    else if (event.key === Qt.Key_E) { win.act("edit"); event.accepted = true }
                    else if (event.key === Qt.Key_T) { win.act("text"); event.accepted = true }
                    else if (event.key === Qt.Key_G) { win.act("search"); event.accepted = true }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.CrossCursor
                    acceptedButtons: Qt.LeftButton

                    onPressed: mouse => {
                        win.chosen = false
                        win.dragging = true
                        win.mouseX = mouse.x; win.mouseY = mouse.y
                        win.startX = mouse.x; win.startY = mouse.y
                        win.curX = mouse.x; win.curY = mouse.y
                    }
                    onPositionChanged: mouse => {
                        win.mouseX = mouse.x; win.mouseY = mouse.y
                        if (!win.dragging) return
                        win.curX = mouse.x; win.curY = mouse.y
                    }
                    onReleased: mouse => {
                        win.mouseX = mouse.x; win.mouseY = mouse.y
                        win.dragging = false
                        if (win.selW < 8 || win.selH < 8) { if (!win.pickWindow()) win.chosen = false }
                        else win.chosen = true
                    }
                }
            }
        }
    }
}
