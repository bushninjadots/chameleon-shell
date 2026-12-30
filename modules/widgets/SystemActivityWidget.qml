pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// SystemActivityWidget — Matugen-adaptive local machine + coding profile heatmap & 24h rhythm.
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
        const s = String((widgetData && widgetData.style) || "heatmap")
        return ["heatmap", "coding", "rhythm", "contours", "radial", "landscape"].indexOf(s) >= 0 ? s : "heatmap"
    }
    readonly property var cellDays: (style === "coding" ? SystemActivityService.codingDays : SystemActivityService.days) || []
    readonly property var hoursList: SystemActivityService.todayHours || []
    readonly property bool hasSamples: style === "rhythm" ? hoursList.length > 0 : cellDays.length > 0
    readonly property bool hasActivity: style === "rhythm" ? hoursList.some(v => Number(v) > 0)
        : cellDays.some(d => Number(d?.level) > 0 || Number(style === "coding" ? d?.codingMin : d?.activeMin) > 0)
    readonly property int maxHourVal: {
        let m = 5
        for (let i = 0; i < hoursList.length; i++) {
            const v = Number(hoursList[i] || 0)
            if (v > m) m = v
        }
        return m
    }
    // re-read whenever the hours update (each active minute), not once at start: the highlight used to stay on the start hour
    readonly property int currentHour: (hoursList, (new Date()).getHours())
    property int hoveredIdx: -1
    onStyleChanged: hoveredIdx = -1
    readonly property bool plotted: ["contours", "radial", "landscape"].includes(style)
    readonly property var hoveredDay: hoveredIdx >= 0 && hoveredIdx < cellDays.length ? cellDays[hoveredIdx] : null

    readonly property var profileSegments: {
        const p = SystemActivityService.todayProfiles || ({})
        const defs = [
            { k: "coding", l: qsTr("Code"), c: root.accentSecondary },
            { k: "focus", l: qsTr("Focus"), c: root.widgetInk.nominal },
            { k: "music", l: qsTr("Music"), c: root.accentPrimary },
            { k: "normal", l: qsTr("Normal"), c: root.widgetInk.textSecondary },
            { k: "gaming", l: qsTr("Games"), c: root.widgetInk.muted },
            { k: "battery", l: qsTr("Battery"), c: root.widgetInk.muted },
            { k: "presentation", l: qsTr("Slides"), c: root.widgetInk.muted }
        ]
        const out = []
        let total = 0
        for (let i = 0; i < defs.length; i++) total += Number(p[defs[i].k] || 0)
        for (let i = 0; i < defs.length; i++) {
            const val = Number(p[defs[i].k] || 0)
            if (val > 0) out.push({ label: defs[i].l, val: val, frac: total > 0 ? val / total : 0, color: defs[i].c })
        }
        return out
    }

    function levelColor(lvl) {
        const l = Number(lvl) || 0
        if (l <= 0) return Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.16)
        if (l === 1) return Qt.rgba(accentPrimary.r, accentPrimary.g, accentPrimary.b, 0.44)
        if (l === 2) return Qt.rgba(accentPrimary.r, accentPrimary.g, accentPrimary.b, 0.62)
        if (l === 3) return Qt.rgba((accentPrimary.r + accentSecondary.r) * 0.5, (accentPrimary.g + accentSecondary.g) * 0.5, (accentPrimary.b + accentSecondary.b) * 0.5, 0.86)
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
                color: !root.hasActivity ? root.widgetInk.muted : ContextProfile.current === "coding" ? root.accentSecondary : root.accentPrimary
            }
            Text {
                text: root.style === "coding" ? qsTr("Your coding days") : root.style === "rhythm" ? qsTr("Your day") : qsTr("Your days here")
                color: root.widgetInk.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold
            }
            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideLeft
                text: root.hoveredDay
                    ? (Qt.formatDate(new Date(root.hoveredDay.date + "T12:00:00"), "ddd d MMM") + " · "
                        + SystemActivityService.formatMinutes(root.style === "coding" ? root.hoveredDay.codingMin : root.hoveredDay.activeMin)
                        + (root.hoveredDay.commits > 0 ? (" · " + (root.hoveredDay.commits === 1 ? qsTr("1 commit") : qsTr("%1 commits").arg(root.hoveredDay.commits))) : ""))
                    : (ContextProfile.current !== "off" ? qsTr("Mode: %1").arg(ContextProfile.current) : root.style === "rhythm" ? qsTr("Today") : qsTr("20 weeks"))
                color: root.hoveredDay ? root.accentSecondary : root.widgetInk.textSecondary
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium
            }
        }

        Item {
            id: stage
            Layout.fillWidth: true
            Layout.fillHeight: true
            readonly property int gap: 3
            readonly property int cellSize: Math.max(4, Math.min(18, Math.floor(Math.min(
                (width - 19 * gap) / 20,
                (height - 6 * gap) / 7
            ))))

            Text {
                anchors.centerIn: parent; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                visible: !root.hasActivity
                text: !root.hasSamples ? qsTr("Nothing measured yet") : root.style === "coding" ? qsTr("No coding time yet. It counts while the Coding mode is on.") : qsTr("Nothing measured yet")
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm
                color: root.widgetInk.muted
            }
            ActivityPlot { anchors.fill: parent; host: root; visible: root.hasActivity && root.plotted }
            Grid {
                visible: root.hasActivity && !root.plotted && root.style !== "rhythm" && root.cellDays.length > 0
                anchors.centerIn: parent
                flow: Grid.TopToBottom
                rows: 7
                columns: 20
                rowSpacing: stage.gap
                columnSpacing: Math.max(stage.gap, Math.min(7, Math.floor((stage.width - 20 * stage.cellSize) / 19)))

                // a count, not the array: cellDays is a new array every active minute, and as a model it destroyed and
                // rebuilt all 140 cells (and their HoverHandlers) each time. Cells stay; only their values rebind.
                Repeater {
                    model: root.plotted || !root.hasActivity || root.style === "rhythm" ? 0 : root.cellDays.length
                    delegate: WidgetLevelCell {
                        id: sysCell
                        required property int index
                        readonly property var modelData: root.cellDays[sysCell.index]
                        width: stage.cellSize; height: stage.cellSize
                        visualCtx: root.widgetVisual
                        level: Number(sysCell.modelData?.level || 0)
                        color: root.levelColor(sysCell.modelData?.level)
                        hovered: root.hoveredIdx === sysCell.index
                        ringColor: root.widgetInk.text
                        HoverHandler {
                            enabled: root.visible
                            onHoveredChanged: if (hovered) root.hoveredIdx = sysCell.index; else if (root.hoveredIdx === sysCell.index) root.hoveredIdx = -1
                        }
                    }
                }
            }

            ColumnLayout {
                visible: root.hasActivity && root.style === "rhythm"
                anchors.fill: parent
                spacing: 6

                Row {
                    id: hourRow
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 2
                    readonly property real colW: Math.max(3, Math.floor((width - 23 * 2) / 24))

                    Repeater {
                        model: 24
                        delegate: Item {
                            id: hCol
                            required property int index
                            readonly property int mins: hCol.index < root.hoursList.length ? Number(root.hoursList[hCol.index] || 0) : 0
                            readonly property real barH: Math.max(2, Math.round((mins / root.maxHourVal) * Math.max(12, hourRow.height - 4)))
                            width: hourRow.colW; height: hourRow.height

                            WidgetBar {
                                anchors.fill: parent
                                visualCtx: root.widgetVisual; corner: 2; shine: root.widgetInk.text
                                seed: hCol.index
                                value: hCol.barH / Math.max(1, height)
                                color: hCol.index === root.currentHour ? root.accentSecondary : (hCol.mins > 0 ? root.accentPrimary : Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.10))
                                opacity: hCol.mins > 0 || hCol.index === root.currentHour ? 0.92 : 0.45
                            }
                        }
                    }
                }

                Item {     // the hours the columns stand on
                    visible: root.height >= 140
                    Layout.fillWidth: true
                    Layout.preferredHeight: hourLbl.height
                    Text { id: hourLbl; visible: false; text: "00"; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs }
                    Repeater {
                        model: [0, 6, 12, 18]
                        Text {
                            required property int modelData
                            x: modelData * (hourRow.colW + 2)
                            text: String(modelData).padStart(2, "0")
                            color: root.widgetInk.muted; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
                        }
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 6
                    radius: 3
                    color: Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.08)
                    clip: true
                    Row {
                        anchors.fill: parent
                        Repeater {
                            model: root.profileSegments
                            delegate: Rectangle {
                                required property var modelData
                                width: Math.max(4, parent.width * modelData.frac)
                                height: parent.height
                                color: modelData.color
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Repeater {
                        model: (SystemActivityService.topApps || []).slice(0, 3)
                        delegate: Rectangle {
                            required property var modelData
                            Layout.preferredWidth: appTxt.implicitWidth + 10
                            Layout.preferredHeight: 16; radius: Theme.corner(4)
                            color: root.isFrameless ? "transparent" : Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.08)
                            Text {
                                id: appTxt; anchors.centerIn: parent
                                textFormat: Text.PlainText
                                text: String(modelData.name || "app") + " " + SystemActivityService.formatMinutes(modelData.minutes)
                                color: root.widgetInk.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
                            }
                        }
                    }
                    Item { Layout.fillWidth: true }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text {
                text: qsTr("Active ") + SystemActivityService.formatMinutes(SystemActivityService.todayActiveMin)
                    + qsTr(" · code ") + SystemActivityService.formatMinutes(SystemActivityService.todayCodingMin)
                color: root.widgetInk.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
            }
            Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText; text: (SystemActivityService.todayCommits > 0 ? ((SystemActivityService.todayCommits === 1 ? qsTr("1 commit") : qsTr("%1 commits").arg(SystemActivityService.todayCommits)) + (streakDays > 0 ? " · " : "")) : "")
                    + (streakDays < 1 ? "" : streakDays === 1 ? qsTr("1 day in a row") : qsTr("%1 days in a row").arg(streakDays))
                readonly property int streakDays: root.style === "coding" ? SystemActivityService.codingStreak : SystemActivityService.streak
                color: root.accentPrimary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium
                elide: Text.ElideRight
            }
            Row {
                visible: root.style !== "rhythm"
                spacing: 2
                Repeater {
                    model: 5
                    delegate: WidgetLevelCell {
                        required property int index
                        visualCtx: root.widgetVisual
                        level: index
                        width: 7; height: 7
                        color: root.levelColor(index)
                    }
                }
            }
        }
    }
}
