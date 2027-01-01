pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.bento
import "../../widgets/content"

// WorkspacesCard — focused-monitor workspace overview: one tile per workspace, the apps on it drawn with the
// same real .desktop icons as the pinned bar module. Click a tile to switch workspace.
ColumnLayout {
    id: root
    required property var panel
    // set by a desktop WidgetFrame (foreground ink, chosen Visual and frameless fill); Control Center keeps the
    // defaults, so the card there is unchanged
    property QtObject widgetInk: Theme
    property QtObject widgetVisual: null
    property bool isFrameless: false
    readonly property string vis: widgetVisual ? widgetVisual.visual : "original"
    readonly property real ts: widgetVisual ? widgetVisual.typeScale : 1
    readonly property bool squared: root.vis === "stencil" || root.vis === "brutalist"
        || root.vis === "technical" || root.vis === "wireframe"

    spacing: 4

    readonly property var monitor: Hyprland.focusedMonitor
    readonly property int activeId: {
        const m = Hyprland.focusedMonitor
        if (m && m.activeWorkspace) return m.activeWorkspace.id
        return Hypr.activeWorkspace ? Hypr.activeWorkspace.id : -1
    }
    readonly property var clients: Hypr.clients || []
    readonly property var wsList: {
        const all = (Hyprland.workspaces.values || []).filter(w => w && w.id > 0)
        const mon = Hyprland.focusedMonitor
        const mid = mon ? mon.id : -1
        const onMon = mid < 0 ? all : all.filter(w => {
            const wid = w.monitor && typeof w.monitor === "object" ? w.monitor.id : w.monitor
            return wid === undefined || wid === mid
        })
        const list = (onMon.length ? onMon : all).slice().sort((a, b) => a.id - b.id)
        if (!list.length) return [1, 2, 3, 4].map(id => ({ id: id, name: String(id) }))
        return list.slice(0, 8)
    }

    // Hypr.clients is demand-driven; hold the window feed only while this card is on screen.
    WindowFeedHold { when: root.visible }

    // unique apps on one workspace: one icon per application, not one per window
    function appsOn(id) {
        const seen = ({})
        const out = []
        for (const c of root.clients) {
            const ws = c && c.workspace ? c.workspace.id : -1
            if (ws !== id) continue
            const e = AppCatalog.entryForClass(c.class)
            const key = e ? e.id : ("class:" + (c.class || "?"))
            if (seen[key]) continue
            seen[key] = true
            out.push({ id: e ? e.id : "", entry: e, cls: c.class || "" })
        }
        return out
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        BentoLabel { text: qsTr("Workspaces"); font.pixelSize: Math.round(Theme.sizeRead * root.ts); color: root.widgetInk.textSecondary }
        Item { Layout.fillWidth: true }
        BentoLabel {
            text: root.wsList.length + " · " + (root.monitor ? String(root.monitor.name || "") : "—")
            font.pixelSize: Math.round(Theme.sizeRead * root.ts)
            color: root.widgetInk.muted
        }
    }

    Flickable {
        Layout.fillWidth: true
        Layout.preferredHeight: 54
        contentWidth: row.implicitWidth
        contentHeight: height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.HorizontalFlick

        Row {
            id: row
            spacing: 6

            Repeater {
                model: root.wsList

                Rectangle {
                    id: tile
                    required property var modelData
                    readonly property int wsId: modelData.id
                    readonly property var apps: root.appsOn(tile.wsId)
                    readonly property bool active: tile.wsId === root.activeId

                    // desktop widget: the tiles share the width, so the last one is never chopped; past 44 px they scroll
                    width: root.widgetVisual ? Math.max(44, Math.floor((root.width - (root.wsList.length - 1) * row.spacing) / Math.max(1, root.wsList.length))) : 72
                    height: 52
                    radius: root.vis === "halftone" ? 12 : root.squared ? 0 : Theme.corner(3)
                    // frameless: no plate or resting border, only the foreground active mark
                    color: root.isFrameless ? "transparent"
                         : tile.active ? Qt.rgba(root.widgetInk.signal.r, root.widgetInk.signal.g, root.widgetInk.signal.b, 0.12)
                         : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.35)
                    border.width: !root.isFrameless && !tile.active ? 1 : 0
                    border.color: root.isFrameless ? "transparent" : Theme.outline
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Workspace %1%2, %3 apps").arg(tile.wsId).arg(tile.active ? qsTr(", active") : "").arg(tile.apps.length)
                    Accessible.onPressAction: Hypr.focusWorkspace(tile.wsId)
                    Keys.onReturnPressed: Hypr.focusWorkspace(tile.wsId)
                    Keys.onEnterPressed: Hypr.focusWorkspace(tile.wsId)
                    Keys.onSpacePressed: Hypr.focusWorkspace(tile.wsId)

                    FocusRing { shown: tile.activeFocus; controlRadius: tile.radius; ringWidth: 1 }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 4
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 3
                            WidgetGlyph {
                                visualCtx: root.widgetVisual
                                text: String(tile.wsId).padStart(2, "0")
                                family: Theme.font
                                pixelSize: Math.round(Theme.sizeMd * root.ts)
                                weight: Font.Bold
                                color: tile.active ? root.widgetInk.signal : root.widgetInk.text
                            }
                            Item { Layout.fillWidth: true }
                            WidgetGlyph {
                                visible: tile.apps.length > 0
                                visualCtx: root.widgetVisual
                                text: String(tile.apps.length)
                                family: Theme.font
                                pixelSize: Math.round(Theme.sizeRead * root.ts)
                                weight: Font.Bold
                                color: root.widgetInk.textSecondary
                            }
                        }

                        Row {
                            spacing: 2
                            Repeater {
                                model: tile.apps.slice(0, Math.max(1, Math.min(4, Math.floor((tile.width - 8) / 15))))
                                AppIcon {
                                    required property var modelData
                                    appId: modelData.id
                                    entry: modelData.entry
                                    size: 13
                                }
                            }
                            BentoLabel {
                                visible: tile.apps.length > 4 && tile.width >= 72
                                text: "+" + (tile.apps.length - 4)
                                font.pixelSize: Math.round(Theme.sizeRead * root.ts)
                                color: root.widgetInk.textSecondary
                            }
                        }

                        BentoLabel {
                            visible: tile.apps.length === 0
                            text: qsTr("Empty")
                            font.pixelSize: Math.round(Theme.sizeRead * root.ts)
                            color: root.widgetInk.muted
                        }
                    }

                    VisualSelection {
                        anchors.fill: parent
                        visible: tile.active
                        visualCtx: root.widgetVisual
                        color: root.widgetInk.signal
                        secondary: root.widgetVisual ? root.widgetInk.nominal : Theme.prismSecondary
                        tertiary: root.widgetVisual ? root.widgetInk.text : Theme.prismTertiary
                        bare: root.isFrameless
                        cornerRadius: tile.radius
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Hypr.focusWorkspace(tile.wsId)
                    }
                }
            }
        }
    }
}
