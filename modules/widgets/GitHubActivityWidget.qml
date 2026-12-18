pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// GitHubActivityWidget — Matugen-adaptive GitHub contribution heatmap, weekly skyline & compact card.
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
        const s = String((widgetData && widgetData.style) || "heatmap")
        return ["heatmap", "skyline", "compact"].indexOf(s) >= 0 ? s : "heatmap"
    }
    readonly property int cols: style === "compact" ? 12 : 20
    readonly property var cellDays: {
        const all = GitActivityService.ghDays || []
        const need = cols * 7
        return all.length > need ? all.slice(all.length - need) : all
    }
    readonly property var weeksList: GitActivityService.ghWeeks || []
    readonly property int maxWeekTotal: {
        let m = 1
        for (let i = 0; i < weeksList.length; i++) {
            const t = Number(weeksList[i]?.total || 0)
            if (t > m) m = t
        }
        return m
    }
    property int hoveredIdx: -1
    readonly property var hoveredDay: hoveredIdx >= 0 && hoveredIdx < cellDays.length ? cellDays[hoveredIdx] : null
    readonly property var hoveredWeek: style === "skyline" && hoveredIdx >= 0 && hoveredIdx < weeksList.length ? weeksList[hoveredIdx] : null

    function levelColor(lvl) {
        const l = Number(lvl) || 0
        if (l <= 0) return Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.16)
        if (l === 1) return Qt.rgba(accentPrimary.r, accentPrimary.g, accentPrimary.b, 0.44)
        if (l === 2) return Qt.rgba(accentPrimary.r, accentPrimary.g, accentPrimary.b, 0.66)
        if (l === 3) return Qt.rgba((accentPrimary.r + accentSecondary.r) * 0.5, (accentPrimary.g + accentSecondary.g) * 0.5, (accentPrimary.b + accentSecondary.b) * 0.5, 0.88)
        return accentSecondary
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Rectangle {
                width: 6; height: 6; radius: 3
                color: GitActivityService.ghError && !GitActivityService.ghOk ? root.widgetInk.warning : (GitActivityService.ghBusy ? root.accentSecondary : root.accentPrimary)
            }
            Text {
                text: GitActivityService.ghLogin ? ("@" + GitActivityService.ghLogin.toUpperCase()) : "GITHUB"
                color: ghUserMa.containsMouse ? root.accentPrimary : root.widgetInk.text
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold
                MouseArea {
                    id: ghUserMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Open GitHub profile")
                    onClicked: if (GitActivityService.ghLogin) Quickshell.execDetached(["xdg-open", "https://github.com/" + GitActivityService.ghLogin])
                }
            }
            Rectangle {
                visible: GitActivityService.ghOpenPrs > 0
                Layout.preferredWidth: prTxt.implicitWidth + 10; Layout.preferredHeight: 16; radius: 4
                color: prMa.containsMouse ? Qt.rgba(root.accentSecondary.r, root.accentSecondary.g, root.accentSecondary.b, 0.28)
                    : Qt.rgba(root.accentPrimary.r, root.accentPrimary.g, root.accentPrimary.b, 0.16)
                border.width: 1; border.color: Qt.rgba(root.accentPrimary.r, root.accentPrimary.g, root.accentPrimary.b, 0.45)
                Text {
                    id: prTxt; anchors.centerIn: parent
                    text: "PR " + GitActivityService.ghOpenPrs
                    color: root.accentSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                }
                MouseArea {
                    id: prMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Open GitHub pull requests")
                    onClicked: Quickshell.execDetached(["xdg-open", "https://github.com/pulls"])
                }
            }
            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideLeft
                text: root.hoveredDay
                    ? (root.hoveredDay.date + " · " + root.hoveredDay.count + " CONTRIB")
                    : root.hoveredWeek
                        ? ("WK " + root.hoveredWeek.start + " · " + root.hoveredWeek.total)
                        : (GitActivityService.ghOk ? (GitActivityService.ghTotal + " / YR") : (GitActivityService.ghBusy ? "SYNC..." : "OFFLINE"))
                color: (root.hoveredDay || root.hoveredWeek) ? root.accentSecondary : root.widgetInk.textSecondary
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium
            }
            Rectangle {
                width: 18; height: 18; radius: 4
                color: refMa.containsMouse ? Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.10) : "transparent"
                Text {
                    anchors.centerIn: parent
                    text: GitActivityService.ghBusy ? "…" : "↻"
                    color: refMa.containsMouse ? root.accentPrimary : root.widgetInk.textSecondary
                    font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold
                }
                MouseArea {
                    id: refMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Refresh GitHub activity")
                    onClicked: GitActivityService.refresh(true)
                }
            }
        }

        Item {
            id: stage
            Layout.fillWidth: true
            Layout.fillHeight: true
            readonly property int gap: 3
            readonly property int cellSize: Math.max(4, Math.min(18, Math.floor(Math.min(
                (width - (root.cols - 1) * gap) / root.cols,
                (height - 6 * gap) / 7
            ))))

            Grid {
                visible: root.style !== "skyline" && root.cellDays.length > 0
                anchors.centerIn: parent
                flow: Grid.TopToBottom
                rows: 7
                columns: root.cols
                rowSpacing: stage.gap
                columnSpacing: stage.gap

                Repeater {
                    model: root.cellDays
                    delegate: Rectangle {
                        id: dayCell
                        required property var modelData
                        required property int index
                        width: stage.cellSize; height: stage.cellSize
                        radius: Math.max(2, Math.round(stage.cellSize * 0.24))
                        color: root.levelColor(dayCell.modelData?.level)
                        border.width: root.hoveredIdx === dayCell.index ? 1 : 0
                        border.color: root.widgetInk.text
                        HoverHandler {
                            enabled: root.visible
                            onHoveredChanged: if (hovered) root.hoveredIdx = dayCell.index; else if (root.hoveredIdx === dayCell.index) root.hoveredIdx = -1
                        }
                    }
                }
            }

            Row {
                visible: root.style === "skyline" && root.weeksList.length > 0
                anchors.centerIn: parent
                height: stage.height
                spacing: 3
                readonly property real colW: Math.max(4, Math.floor((stage.width - Math.max(0, root.weeksList.length - 1) * 3) / Math.max(1, root.weeksList.length)))

                Repeater {
                    model: root.weeksList
                    delegate: Item {
                        id: wkCol
                        required property var modelData
                        required property int index
                        readonly property int tot: Number(wkCol.modelData?.total || 0)
                        readonly property real barH: Math.max(3, Math.round((tot / root.maxWeekTotal) * (stage.height - 6)))
                        width: parent.colW; height: stage.height

                        Rectangle {
                            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                            width: parent.width; height: wkCol.barH
                            radius: Math.min(3, Math.round(width / 2))
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: root.hoveredIdx === wkCol.index ? root.widgetInk.text : root.accentSecondary }
                                GradientStop { position: 1.0; color: root.accentPrimary }
                            }
                            opacity: wkCol.tot > 0 ? 0.92 : 0.16
                            Behavior on height { enabled: Theme.animMs(120) > 0; NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
                        }
                        HoverHandler {
                            enabled: root.visible
                            onHoveredChanged: if (hovered) root.hoveredIdx = wkCol.index; else if (root.hoveredIdx === wkCol.index) root.hoveredIdx = -1
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: (root.style === "skyline" ? root.weeksList.length : root.cellDays.length) === 0
                text: GitActivityService.ghBusy ? qsTr("LOADING GITHUB...") : (GitActivityService.ghError || qsTr("NO GITHUB DATA"))
                color: root.widgetInk.muted; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text {
                text: "TODAY " + GitActivityService.ghToday + " · 7D " + GitActivityService.ghWeek
                color: root.widgetInk.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
            }
            Text {
                Layout.fillWidth: true
                text: "STREAK " + GitActivityService.ghStreak + "D (BEST " + GitActivityService.ghBestStreak + "D)"
                color: GitActivityService.ghStreak > 0 ? root.accentPrimary : root.widgetInk.muted
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium
                elide: Text.ElideRight
            }
            Row {
                visible: root.style !== "compact"
                spacing: 2
                Repeater {
                    model: 5
                    delegate: Rectangle {
                        required property int index
                        width: 7; height: 7; radius: 2
                        color: root.levelColor(index)
                    }
                }
            }
        }
    }
}
