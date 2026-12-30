pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components
import "content"

// GitInfoWidget — Matugen-adaptive local repository telemetry (Focus hero & Multi-repo Radar).
Item {
    id: root
    property QtObject widgetVisual: null
    property QtObject widgetInk: Theme
    property bool active: true
    property var widgetData: ({})
    property color accentPrimary: Theme.prismPrimary
    property color accentSecondary: Theme.prismSecondary
    property bool isFrameless: false
    property var wallTex: null

    UsersDemand { service: GitActivityService; active: root.visible && root.active }

    readonly property string style: {
        const s = String((widgetData && widgetData.style) || "focus")
        return ["focus", "radar"].indexOf(s) >= 0 ? s : "focus"
    }
    readonly property var repos: GitActivityService.repos || []
    readonly property var repo: GitActivityService.activeRepo

    component NavBtn: Rectangle {
        id: nb
        required property string glyph
        required property string aName
        signal pressed()
        width: 18; height: 18; radius: Theme.corner(4)
        color: root.isFrameless ? "transparent" : nbMa.containsMouse ? Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.12) : "transparent"
        Text {
            anchors.centerIn: parent; text: nb.glyph
            color: nbMa.containsMouse ? root.accentPrimary : root.widgetInk.textSecondary
            font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold
        }
        WidgetAction {
            focusInk: root.widgetInk.signal
            id: nbMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            Accessible.role: Accessible.Button; Accessible.name: nb.aName
            onInvoked: nb.pressed()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            WidgetLevelCell {
                visualCtx: root.widgetVisual
                level: root.repo?.dirty ? 4 : 2
                width: 8; height: 8
                color: root.repo ? (root.repo.dirty ? root.accentSecondary : root.widgetInk.nominal) : root.widgetInk.muted
            }
            Text {
                Layout.fillWidth: true; elide: Text.ElideRight
                text: root.style === "radar"
                    ? (root.repos.length === 1 ? qsTr("1 project") : root.repos.length ? qsTr("%1 projects").arg(root.repos.length) : qsTr("Projects"))
                    : (root.repo ? root.repo.name : qsTr("Projects"))
                color: repoTitleMa.containsMouse && root.style === "focus" && !!root.repo ? root.accentPrimary : root.widgetInk.text
                font.family: Theme.fontMono; font.pixelSize: Math.round(Theme.sizeSm * (root.widgetVisual?.typeScale || 1)); font.weight: Font.Bold
                WidgetAction {
                    focusInk: root.widgetInk.signal
                    id: repoTitleMa; anchors.fill: parent; hoverEnabled: true
                    enabled: root.style === "focus" && !!root.repo?.path
                    Accessible.name: qsTr("Open repository terminal")
                    cursorShape: root.style === "focus" && !!root.repo ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onInvoked: if (root.style === "focus" && root.repo && root.repo.path) AppCatalog.terminal(root.repo.path)
                }
            }
            NavBtn {
                visible: !!root.repo && !!root.repo.path
                glyph: ">_"; aName: qsTr("Open terminal in repository")
                onPressed: if (root.repo && root.repo.path) AppCatalog.terminal(root.repo.path)
            }
            NavBtn {
                visible: root.style === "focus" && root.repos.length > 1
                glyph: "‹"; aName: qsTr("Previous repository")
                onPressed: GitActivityService.cycleRepo(-1)
            }
            NavBtn {
                visible: root.style === "focus" && root.repos.length > 1
                glyph: "›"; aName: qsTr("Next repository")
                onPressed: GitActivityService.cycleRepo(1)
            }
            NavBtn {
                glyph: GitActivityService.reposBusy ? "…" : "↻"; aName: qsTr("Refresh git repositories")
                onPressed: GitActivityService.refresh(true)
            }
        }

        // Focus single-repo view
        ColumnLayout {
            visible: root.style === "focus" && !!root.repo
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                Rectangle {
                    Layout.preferredWidth: Math.min(140, brLbl.implicitWidth + 12)
                    Layout.preferredHeight: 18; radius: Theme.corner(4)
                    color: root.isFrameless ? "transparent" : Qt.rgba(root.accentPrimary.r, root.accentPrimary.g, root.accentPrimary.b, 0.16)
                    border.width: root.isFrameless ? 0 : 1; border.color: Theme.outlineOf(root.accentPrimary, 0.45, ShellState.widgetLineless)
                    Text {
                        id: brLbl; anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                        verticalAlignment: Text.AlignVCenter; elide: Text.ElideMiddle
                        textFormat: Text.PlainText
                        text: root.repo ? ("⌥ " + root.repo.branch) : ""
                        color: root.accentPrimary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                    }
                }
                Text {
                    visible: root.repo && (root.repo.ahead > 0 || root.repo.behind > 0)
                    text: root.repo ? ((root.repo.ahead > 0 ? "↑" + root.repo.ahead + " " : "") + (root.repo.behind > 0 ? "↓" + root.repo.behind : "")).trim() : ""
                    color: root.accentSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                }
                Item { Layout.fillWidth: true }
                Text {
                    visible: root.repo && root.repo.dirty
                    text: root.repo ? [
                        root.repo.staged > 0 ? ("+" + root.repo.staged) : "",
                        root.repo.modified > 0 ? ("~" + root.repo.modified) : "",
                        root.repo.untracked > 0 ? ("?" + root.repo.untracked) : "",
                        root.repo.stashes > 0 ? ("⚑" + root.repo.stashes) : ""
                    ].filter(Boolean).join(" ") : ""
                    color: root.accentSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                }
                Text {
                    visible: root.repo && !root.repo.dirty
                    text: root.repo && root.repo.stashes > 0 ? (qsTr("All saved") + " · ⚑" + root.repo.stashes) : qsTr("All saved")
                    color: root.widgetInk.nominal; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                id: commits
                Layout.minimumHeight: 0
                Layout.preferredHeight: 0
                spacing: 4
                FontMetrics { id: metrics; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs }
                readonly property int capacity: Math.max(0, Math.min(12, Math.floor((height + spacing) / (Math.ceil(metrics.height) + spacing))))
                Repeater {
                    model: root.repo ? (root.repo.commits || []).slice(0, commits.capacity) : []
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 6
                        Text {
                            text: String(modelData.hash || "").slice(0, 7)
                            color: root.accentPrimary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                        }
                        Text {
                            Layout.fillWidth: true; elide: Text.ElideRight
                            textFormat: Text.PlainText
                            text: String(modelData.subject || "")
                            color: root.widgetInk.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
                        }
                        Text {
                            textFormat: Text.PlainText
                            text: String(modelData.age || "")
                            color: root.widgetInk.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
                        }
                    }
                }
                Item { Layout.fillHeight: true }
            }
        }

        // Radar multi-repo table
        ColumnLayout {
            visible: root.style === "radar" && root.repos.length > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 4
            Repeater {
                model: root.repos.slice(0, 5)
                delegate: Rectangle {
                    id: rRow
                    required property var modelData
                    required property int index
                    readonly property bool cur: rRow.index === GitActivityService.selectedRepoIndex
                    Layout.fillWidth: true; Layout.preferredHeight: 26; radius: Theme.corner(5)
                    color: root.isFrameless ? "transparent" : rRow.cur ? Qt.rgba(root.accentPrimary.r, root.accentPrimary.g, root.accentPrimary.b, 0.14) : (rMa.containsMouse ? Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.06) : "transparent")
                    border.width: !root.isFrameless && rRow.cur ? 1 : 0; border.color: Qt.rgba(root.accentPrimary.r, root.accentPrimary.g, root.accentPrimary.b, 0.45)

                    RowLayout {
                        anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                        spacing: 6
                        WidgetLevelCell { visualCtx: root.widgetVisual; level: rRow.modelData.dirty ? 4 : 2; width: 7; height: 7; color: rRow.modelData.dirty ? root.accentSecondary : root.widgetInk.nominal }
                        Text {
                            textFormat: Text.PlainText
                            text: String(rRow.modelData.name || "")
                            color: root.widgetInk.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                        }
                        Text {
                            Layout.fillWidth: true; elide: Text.ElideMiddle
                            textFormat: Text.PlainText
                            text: String(rRow.modelData.branch || "")
                            color: root.widgetInk.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
                        }
                        Text {
                            text: rRow.modelData.dirty
                                ? ("+" + rRow.modelData.staged + " ~" + rRow.modelData.modified + " ?" + rRow.modelData.untracked)
                                : qsTr("All saved")
                            color: rRow.modelData.dirty ? root.accentSecondary : root.widgetInk.nominal
                            font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
                        }
                    }
                    WidgetAction {
                        focusInk: root.widgetInk.signal
                        id: rMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        Accessible.role: Accessible.Button; Accessible.name: qsTr("Select repository %1").arg(rRow.modelData.name || "")
                        onInvoked: GitActivityService.selectRepo(rRow.index)
                    }
                }
            }
            Item { Layout.fillHeight: true }
        }

        Text {
            visible: root.repos.length === 0
            Layout.fillWidth: true; Layout.fillHeight: true
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            text: GitActivityService.reposBusy ? qsTr("Looking for projects…") : qsTr("No git projects found")
            color: root.widgetInk.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeText
        }
    }
}
