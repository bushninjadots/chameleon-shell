pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// GitInfoWidget — Matugen-adaptive local repository telemetry (Focus hero & Multi-repo Radar).
Item {
    id: root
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
        width: 18; height: 18; radius: 4
        color: nbMa.containsMouse ? Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.12) : "transparent"
        Text {
            anchors.centerIn: parent; text: nb.glyph
            color: nbMa.containsMouse ? root.accentPrimary : root.widgetInk.textSecondary
            font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold
        }
        MouseArea {
            id: nbMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            Accessible.role: Accessible.Button; Accessible.name: nb.aName
            onClicked: nb.pressed()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Rectangle {
                width: 6; height: 6; radius: 3
                color: root.repo ? (root.repo.dirty ? root.accentSecondary : root.widgetInk.nominal) : root.widgetInk.muted
            }
            Text {
                Layout.fillWidth: true; elide: Text.ElideRight
                text: root.style === "radar"
                    ? ("GIT // " + root.repos.length + " REPOS")
                    : (root.repo ? root.repo.name.toUpperCase() : "GIT // REPOS")
                color: repoTitleMa.containsMouse && root.style === "focus" && !!root.repo ? root.accentPrimary : root.widgetInk.text
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold
                MouseArea {
                    id: repoTitleMa; anchors.fill: parent; hoverEnabled: true
                    cursorShape: root.style === "focus" && !!root.repo ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: if (root.style === "focus" && root.repo && root.repo.path) Quickshell.execDetached(["kitty", "--directory", root.repo.path])
                }
            }
            NavBtn {
                visible: !!root.repo && !!root.repo.path
                glyph: ">_"; aName: qsTr("Open terminal in repository")
                onPressed: if (root.repo && root.repo.path) Quickshell.execDetached(["kitty", "--directory", root.repo.path])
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
                spacing: 5
                Rectangle {
                    Layout.preferredWidth: Math.min(140, brLbl.implicitWidth + 12)
                    Layout.preferredHeight: 18; radius: 4
                    color: Qt.rgba(root.accentPrimary.r, root.accentPrimary.g, root.accentPrimary.b, 0.16)
                    border.width: 1; border.color: Qt.rgba(root.accentPrimary.r, root.accentPrimary.g, root.accentPrimary.b, 0.45)
                    Text {
                        id: brLbl; anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                        verticalAlignment: Text.AlignVCenter; elide: Text.ElideMiddle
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
                    text: root.repo && root.repo.stashes > 0 ? ("CLEAN · ⚑" + root.repo.stashes) : "CLEAN"
                    color: root.widgetInk.nominal; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 4
                Repeater {
                    model: root.repo ? (root.repo.commits || []).slice(0, 3) : []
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
                            text: String(modelData.subject || "")
                            color: root.widgetInk.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
                        }
                        Text {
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
                    Layout.fillWidth: true; Layout.preferredHeight: 26; radius: 5
                    color: rRow.cur ? Qt.rgba(root.accentPrimary.r, root.accentPrimary.g, root.accentPrimary.b, 0.14) : (rMa.containsMouse ? Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.06) : "transparent")
                    border.width: rRow.cur ? 1 : 0; border.color: Qt.rgba(root.accentPrimary.r, root.accentPrimary.g, root.accentPrimary.b, 0.45)

                    RowLayout {
                        anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                        spacing: 6
                        Rectangle { width: 5; height: 5; radius: 2.5; color: rRow.modelData.dirty ? root.accentSecondary : root.widgetInk.nominal }
                        Text {
                            text: String(rRow.modelData.name || "")
                            color: root.widgetInk.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                        }
                        Text {
                            Layout.fillWidth: true; elide: Text.ElideMiddle
                            text: String(rRow.modelData.branch || "")
                            color: root.widgetInk.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
                        }
                        Text {
                            text: rRow.modelData.dirty
                                ? ("+" + rRow.modelData.staged + " ~" + rRow.modelData.modified + " ?" + rRow.modelData.untracked)
                                : "CLEAN"
                            color: rRow.modelData.dirty ? root.accentSecondary : root.widgetInk.nominal
                            font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
                        }
                    }
                    MouseArea {
                        id: rMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        Accessible.role: Accessible.Button; Accessible.name: qsTr("Select repository %1").arg(rRow.modelData.name || "")
                        onClicked: GitActivityService.selectRepo(rRow.index)
                    }
                }
            }
            Item { Layout.fillHeight: true }
        }

        Text {
            visible: root.repos.length === 0
            Layout.fillWidth: true; Layout.fillHeight: true
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            text: GitActivityService.reposBusy ? qsTr("SCANNING REPOSITORIES...") : qsTr("NO GIT REPOS FOUND")
            color: root.widgetInk.muted; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
        }
    }
}
