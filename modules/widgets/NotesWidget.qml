pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "content"

// NotesWidget — desktop open-notes widget in four layouts (list · floating · handwritten · terminal) and any Visual.
// One-click completion, pin marks and opening the Notes Side stay intact; no idle timers, no backing plate.
ColumnLayout {
    id: root
    property QtObject widgetInk: Theme
    property QtObject widgetVisual: null
    property var widgetData: ({})
    property bool isFrameless: false
    property color accentPrimary: Theme.contrastFloor(Theme.prismPrimary)

    readonly property string style: {
        const s = String((widgetData && widgetData.style) || "list")
        return ["list", "floating", "handwritten", "terminal"].indexOf(s) >= 0 ? s : "list"
    }
    readonly property string visualId: widgetVisual ? widgetVisual.visual : "original"
    readonly property real textScale: widgetVisual ? widgetVisual.typeScale : 1
    readonly property string heading: root.style === "terminal" ? "notes:~$"
        : root.style === "floating" ? qsTr("NOTES // OPEN") : qsTr("TODAY · NOTES")

    spacing: root.style === "floating" ? 8 : root.style === "terminal" ? 3 : 6

    readonly property var rows: (NotesService.items || [])
        .filter(n => n && !n.done && (n.kind === "todo" || n.kind === "scratch"))
        .slice(0, 5)
    readonly property int openCount: (NotesService.items || [])
        .filter(n => n && !n.done && (n.kind === "todo" || n.kind === "scratch")).length

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        WidgetGlyph {
            visualCtx: root.widgetVisual
            text: root.heading
            family: Theme.fontMono
            pixelSize: Math.round(Theme.sizeXs * (root.style === "floating" ? 1.15 : 1) * root.textScale)
            weight: Font.Bold
            letterSpacing: root.style === "floating" ? 1.4 : 1.0
            color: root.style === "floating" ? root.widgetInk.text
                 : root.style === "terminal" ? root.widgetInk.textSecondary : root.widgetInk.muted
        }
        PenStroke {
            visible: root.style === "handwritten"
            Layout.preferredWidth: Math.min(36, Math.max(16, root.width * 0.16))
            Layout.preferredHeight: 8
            Layout.alignment: Qt.AlignVCenter
            variant: "swash"
            ink: root.accentPrimary
            opacity: 0.7
            weight: 1.3
            seed: 1
        }
        Text {
            style: root.widgetVisual?.contour ? Text.Outline : Text.Normal
            styleColor: root.widgetVisual?.contourColor ?? Theme.base
            visible: root.openCount > 0
            text: String(root.openCount)
            color: root.widgetInk.signal
            font { family: Theme.fontMono; pixelSize: Math.round(Theme.sizeXs * root.textScale); weight: Font.Bold }
        }
        Item { Layout.fillWidth: true }
        Item {
            Layout.preferredWidth: 22
            Layout.preferredHeight: 22
            Text {
                style: root.widgetVisual?.contour ? Text.Outline : Text.Normal
                styleColor: root.widgetVisual?.contourColor ?? Theme.base
                anchors.centerIn: parent
                text: "↗"
                color: openMa.containsMouse ? root.widgetInk.signal : root.widgetInk.textSecondary
                font { family: Theme.fontMono; pixelSize: Theme.sizeMd; weight: Font.Bold }
            }
            WidgetAction {
                focusInk: root.widgetInk.signal
                id: openMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Open Notes Side")
                onInvoked: Ui.notesSideOpen = true
            }
        }
    }

    // Divider: a crisp rule for list/terminal, a drawn pen underline for handwritten, none for floating typography.
    VisualDivider {
        visible: root.style === "list" || root.style === "terminal"
        visualCtx: root.widgetVisual
        Layout.fillWidth: true
        Layout.preferredHeight: root.visualId === "original" ? 1 : root.style === "terminal" ? 5 : 7
        color: Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.14)
        accent: root.widgetVisual ? root.accentPrimary : Theme.prismPrimary
        tertiary: root.widgetVisual ? root.widgetInk.signal : Theme.prismTertiary
    }
    PenStroke {
        visible: root.style === "handwritten"
        Layout.fillWidth: true
        Layout.preferredHeight: 6
        variant: "underline"
        ink: Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.32)
        weight: 1.1
        seed: 2
    }

    Text {
        style: root.widgetVisual?.contour ? Text.Outline : Text.Normal
        styleColor: root.widgetVisual?.contourColor ?? Theme.base
        visible: root.rows.length === 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: root.style === "terminal" ? qsTr("> Desk clear · Super+T to capture") : qsTr("Desk clear · Super+T to capture")
        color: root.widgetInk.textSecondary
        font { family: Theme.fontMono; pixelSize: Theme.sizeSm }
    }

    Repeater {
        model: root.rows
        delegate: NoteItem {
            required property var modelData
            required property int index
            Layout.fillWidth: true
            Layout.preferredHeight: implicitHeight
            item: modelData
            order: index
            style: root.style
            visualCtx: root.widgetVisual
            isFrameless: root.isFrameless
            inkColor: root.widgetInk.text
            secondaryColor: root.widgetInk.textSecondary
            mutedColor: root.widgetInk.muted
            signalColor: root.widgetInk.signal
            accentColor: root.accentPrimary
            onToggled: NotesService.toggleDone(modelData.id)
        }
    }

    Item { Layout.fillHeight: true; visible: root.rows.length > 0 }
}
