pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento
import "../ControlCenterLayout.js" as LayoutMath
import "../../widgets/content"

// CalendarCard — live tabular clock + Monday-first interactive month calendar. Clicking a day points the Notes card at
// it (Ui.noteDay: notes typed there save to that day); a dot marks days that hold notes. AGENDA › opens the chosen day.
ColumnLayout {
    id: root
    required property var panel
    // set by a desktop WidgetFrame (foreground ink for the wall under it, and the chosen Visual); Control Center keeps
    // the defaults, so the card there is unchanged
    property QtObject widgetInk: Theme
    property QtObject widgetVisual: null
    property bool isFrameless: false
    readonly property string vis: widgetVisual ? widgetVisual.visual : "original"
    readonly property real ts: widgetVisual ? widgetVisual.typeScale : 1
    readonly property bool squared: root.vis === "stencil" || root.vis === "brutalist"
        || root.vis === "technical" || root.vis === "wireframe"
    readonly property int dayRadius: root.vis === "halftone" ? 10 : root.squared ? 0 : Theme.corner(root.vis === "inkform" ? 7 : 5)
    readonly property bool outlineToday: root.vis === "technical" || root.vis === "wireframe" || root.vis === "editorial"
    readonly property int dayWeight: root.vis === "editorial" ? Font.Light
        : root.vis === "stencil" || root.vis === "brutalist" ? Font.DemiBold : Font.Medium
    // BentoLabel keeps 0.5 tracking for Original; the Visuals vary it
    readonly property real dayTracking: root.vis === "brutalist" ? -0.2 : root.vis === "editorial" ? 0.8 : 0.5

    property date now: new Date()
    property int viewYear: root.zonedNow.getFullYear()
    property int viewMonth: root.zonedNow.getMonth()
    readonly property string clockFmt: ShellState.layout.clockFormat || "hh:mm AP"
    readonly property bool hasSeconds: root.clockFmt.indexOf("s") >= 0
    readonly property date zonedNow: ChronoService.zoned(root.now)
    readonly property string todayKey: Qt.formatDate(root.zonedNow, "yyyy-MM-dd")
    readonly property var cells: LayoutMath.monthGrid(root.viewYear, root.viewMonth, new Date(root.todayKey + "T12:00:00"))
    readonly property var noteDays: NotesService.days   // TimeService.noteDays + notes.json items with a day
    readonly property string monthLabel: Qt.formatDate(new Date(root.viewYear, root.viewMonth, 1), "MMM yyyy")

    spacing: root.widgetVisual && height < 211 ? 2 : 4

    function stepMonth(delta) {
        const d = new Date(root.viewYear, root.viewMonth + delta, 1)
        root.viewYear = d.getFullYear()
        root.viewMonth = d.getMonth()
    }
    function jumpToday() {
        const z = ChronoService.zoned(new Date())
        root.now = new Date()
        root.viewYear = z.getFullYear()
        root.viewMonth = z.getMonth()
    }

    RowLayout {
        spacing: 6
        Layout.fillWidth: true
        WidgetGlyph {
            visualCtx: root.widgetVisual?.visual === "stencil" ? null : root.widgetVisual
            text: Qt.formatDateTime(root.zonedNow, root.clockFmt)
            pixelSize: Math.round(Theme.sizeXl * root.ts)
            weight: Font.Bold
            letterSpacing: 0.5
            color: root.widgetInk.text
        }
        Item { Layout.fillWidth: true }
        BentoLabel {
            visible: !/d/.test(root.clockFmt)      // the clock already shows the date
            text: Qt.formatDate(root.zonedNow, "ddd dd MMM")
            font.pixelSize: Math.round(Theme.sizeRead * root.ts)
            color: root.widgetInk.textSecondary
        }
        BentoPillChip {
            id: agendaAction
            visible: root.panel.editLayout || ControlCenterService.calendarPath.length > 0
            compact: true
            text: qsTr("Agenda ›")
            label: qsTr("Open calendar agenda")
            onActivated: root.panel.openAgenda(Ui.noteDay ? new Date(Ui.noteDay + "T12:00:00") : root.zonedNow, agendaAction.action)
        }
    }

    VisualDivider {
        visualCtx: root.widgetVisual
        Layout.fillWidth: true
        Layout.preferredHeight: root.vis === "original" ? 1 : 7
        color: root.widgetVisual
            ? Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.14) : Theme.hairline
        accent: root.widgetVisual ? root.widgetInk.text : Theme.prismPrimary
        tertiary: root.widgetVisual ? root.widgetInk.signal : Theme.prismTertiary
        opacity: 0.65
    }

    RowLayout {
        spacing: 4
        Layout.fillWidth: true
        BentoLabel {
            text: root.monthLabel
            font.pixelSize: Math.round(Theme.sizeRead * root.ts)
            font.weight: root.vis === "editorial" ? Font.Light : root.vis === "stencil" || root.vis === "brutalist" ? Font.Bold : Font.DemiBold
            font.letterSpacing: root.vis === "brutalist" ? 0
                : root.vis === "editorial" ? 0.8 : 0.5
            color: root.widgetInk.textSecondary
            Layout.fillWidth: true
            PanelAction { anchors.fill: parent; label: qsTr("Jump to current month"); cursorShape: Qt.PointingHandCursor; onActivated: root.jumpToday() }
        }
        Rectangle {
            Layout.preferredWidth: 22; Layout.preferredHeight: 20; radius: root.squared ? 0 : Theme.corner(5)
            color: root.isFrameless ? "transparent" : prevBtn.containsMouse ? Theme.elevated : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.6)
            border.width: root.isFrameless ? (prevBtn.activeFocus ? 1 : 0) : 1
            border.color: prevBtn.activeFocus ? root.widgetInk.signal : root.isFrameless ? "transparent" : Theme.outline
            BentoLabel { anchors.centerIn: parent; text: "‹"; font.pixelSize: Theme.sizeMd; color: prevBtn.containsMouse ? root.widgetInk.text : root.widgetInk.textSecondary }
            PanelAction { id: prevBtn; anchors.fill: parent; hoverEnabled: true; label: qsTr("Previous month"); cursorShape: Qt.PointingHandCursor; onActivated: root.stepMonth(-1) }
        }
        Rectangle {
            Layout.preferredWidth: 22; Layout.preferredHeight: 20; radius: root.squared ? 0 : Theme.corner(5)
            color: root.isFrameless ? "transparent" : nextBtn.containsMouse ? Theme.elevated : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.6)
            border.width: root.isFrameless ? (nextBtn.activeFocus ? 1 : 0) : 1
            border.color: nextBtn.activeFocus ? root.widgetInk.signal : root.isFrameless ? "transparent" : Theme.outline
            BentoLabel { anchors.centerIn: parent; text: "›"; font.pixelSize: Theme.sizeMd; color: nextBtn.containsMouse ? root.widgetInk.text : root.widgetInk.textSecondary }
            PanelAction { id: nextBtn; anchors.fill: parent; hoverEnabled: true; label: qsTr("Next month"); cursorShape: Qt.PointingHandCursor; onActivated: root.stepMonth(1) }
        }
    }

    GridLayout {
        columns: 7
        rowSpacing: root.widgetVisual && root.height < 211 ? 1 : 3
        Layout.fillHeight: !!root.widgetVisual
        columnSpacing: 3
        Layout.fillWidth: true

        Repeater {
            model: ["M", "T", "W", "T", "F", "S", "S"]
            BentoLabel {
                required property string modelData
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                font.pixelSize: Math.round(Theme.sizeRead * root.ts)
                font.letterSpacing: root.vis === "technical" ? 0.8 : root.vis === "brutalist" ? 0 : 0.5
                color: root.widgetInk.muted
                Layout.fillWidth: true
            }
        }

        Repeater {
            model: root.cells
            Item {
                id: dayBox
                required property var modelData
                readonly property string key: TimeService.dayKey(dayBox.modelData.date)
                readonly property bool chosen: dayBox.key === Ui.noteDay
                readonly property bool isToday: dayBox.modelData.isToday === true
                // Frameless never paints a filled plate behind the date: today becomes a foreground rule.
                readonly property bool todayFilled: dayBox.isToday && !root.isFrameless && !root.outlineToday
                readonly property bool todayOutlined: dayBox.isToday && !root.isFrameless && root.outlineToday
                implicitHeight: root.widgetVisual ? 12 : 20
                Layout.fillHeight: !!root.widgetVisual
                Layout.fillWidth: true

                Rectangle {   // today: visual-specific mark (tile, dot, outline, square, rule below)
                    anchors.centerIn: parent
                    width: root.vis === "halftone" && dayBox.isToday ? parent.height : parent.width
                    height: parent.height
                    radius: root.vis === "halftone" && dayBox.isToday ? height / 2 : root.dayRadius
                    color: dayBox.isToday
                        ? (dayBox.todayFilled ? root.widgetInk.signal : "transparent")
                        : (dayHit.containsMouse && !root.isFrameless ? Theme.elevated : "transparent")
                    border.width: dayBox.isToday && root.vis !== "editorial"
                        ? (dayBox.todayOutlined || (dayBox.todayFilled && (root.vis === "holographic" || root.vis === "liquid-chrome")) ? 1 : 0) : 0
                    border.color: root.vis === "holographic"
                        ? (root.widgetVisual ? root.widgetInk.nominal : Theme.prismSecondary)
                        : root.vis === "liquid-chrome"
                            ? (root.widgetVisual ? root.widgetInk.text : Theme.prismTertiary) : root.widgetInk.signal
                }
                Rectangle {   // editorial / frameless today: a compact signal rule under the date
                    visible: dayBox.isToday && (root.vis === "editorial" || root.isFrameless) && !dayBox.chosen
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 2 }
                    height: 2; color: root.widgetInk.signal
                }
                BentoLabel {
                    anchors.centerIn: parent
                    text: String(dayBox.modelData.day)
                    color: dayBox.isToday
                        ? (dayBox.todayFilled ? Theme.base : dayBox.todayOutlined ? root.widgetInk.signal : root.widgetInk.text)
                        : dayBox.modelData.inMonth ? root.widgetInk.text : root.widgetInk.muted
                    font {
                        pixelSize: Math.round(Theme.sizeRead * root.ts)
                        weight: dayBox.isToday || dayBox.chosen ? Font.Bold : root.dayWeight
                        letterSpacing: root.dayTracking
                        underline: dayBox.chosen && root.vis === "original"
                    }
                }
                VisualSelection {
                    anchors.fill: parent
                    visible: dayBox.chosen
                    visualCtx: root.widgetVisual
                    color: root.widgetInk.signal
                    secondary: root.widgetVisual ? root.widgetInk.nominal : Theme.prismSecondary
                    tertiary: root.widgetVisual ? root.widgetInk.text : Theme.prismTertiary
                    bare: root.isFrameless
                    cornerRadius: root.dayRadius
                }
                VisualMark {   // has notes
                    visible: root.noteDays[dayBox.key] === true
                    anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 2
                    width: root.vis === "original" ? 4 : 6; height: width
                    visualCtx: root.widgetVisual
                    secondary: root.widgetVisual ? root.widgetInk.nominal : Theme.prismSecondary
                    tertiary: root.widgetVisual ? root.widgetInk.signal : Theme.prismTertiary
                    shape: "dot"
                    color: dayBox.isToday
                        ? (dayBox.todayFilled ? Theme.base : dayBox.todayOutlined ? root.widgetInk.signal
                            : root.widgetVisual ? root.widgetInk.nominal : Theme.prismPrimary)
                        : (root.widgetVisual ? root.widgetInk.nominal : Theme.prismPrimary)
                    active: true
                }
                PanelAction {
                    id: dayHit
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    label: qsTr("Write notes for %1").arg(Qt.formatDate(dayBox.modelData.date, "ddd dd MMM yyyy"))
                        + (root.noteDays[dayBox.key] === true ? qsTr(", has notes") : "")
                    onActivated: Ui.noteDay = dayBox.chosen ? "" : dayBox.key
                }
            }
        }
    }

    Timer {
        interval: root.hasSeconds ? 1000 : 15000
        repeat: true
        running: root.visible && root.panel.visible
        triggeredOnStart: true      // the panel was closed: the time it shows is an old one
        onTriggered: root.now = new Date()
    }
}
