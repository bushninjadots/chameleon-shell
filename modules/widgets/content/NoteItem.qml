pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// NoteItem — one open note row in the chosen Notes layout (list · floating · handwritten · terminal) and Visual.
// No backing plate: typography and foreground marks only. The readable copy stays JetBrains Mono; the handwritten
// layout adds drawn pen strokes and keeps its copy selectable through a read-only TextEdit.
Item {
    id: row
    property var item: ({})
    property string style: "list"
    property int order: 0
    property QtObject visualCtx: null
    property bool isFrameless: false
    property color inkColor: Theme.text
    property color secondaryColor: Theme.textSecondary
    property color mutedColor: Theme.muted
    property color signalColor: Theme.signal
    property color accentColor: Theme.prismPrimary
    signal toggled()

    readonly property string vis: visualCtx ? visualCtx.visual : "original"
    readonly property real ts: visualCtx ? visualCtx.typeScale : 1
    readonly property bool pinned: !!(item && item.pinned === true)
    readonly property bool checked: !!(item && item.done === true)
    readonly property string textValue: String((item && item.text) || "")
    readonly property string dayValue: item && item.day ? Qt.formatDate(new Date(item.day + "T12:00:00"), "d MMM") : ""
    readonly property bool handwritten: style === "handwritten"
    readonly property bool floating: style === "floating"
    readonly property bool terminal: style === "terminal"
    readonly property int leftPad: floating ? 4 + (order % 2) * 12 : (style === "list" ? 0 : 2)
    readonly property int textPx: floating || handwritten ? Math.round(Theme.sizeMd * ts) : Math.round(Theme.sizeSm * ts)
    readonly property int textWeight: floating || handwritten ? Font.Medium
        : vis === "stencil" || vis === "brutalist" ? Font.Bold
        : vis === "editorial" ? Font.Light
        : vis === "technical" || vis === "wireframe" ? Font.Medium : Font.Normal
    readonly property real textTracking: floating ? 0.2 : handwritten ? 0.1 : 0
    implicitHeight: floating || handwritten ? Math.max(26, Math.round(Theme.sizeMd * 2.0 * ts))
        : terminal ? Math.max(20, Math.round(Theme.sizeSm * 2.0 * ts)) : 24

    // Filled widgets keep the original pointer wash; frameless adds nothing outside the content.
    InkPointerReaction {
        visible: !row.isFrameless
        enabled: !row.isFrameless
        anchors.fill: parent
        z: 0; radius: Theme.corner(5); showRail: false
    }

    WidgetAction {
        focusInk: row.signalColor
        id: rowMa
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.CheckBox
        Accessible.name: (row.pinned ? qsTr("Pinned: ") : "") + (row.textValue || qsTr("Note item"))
            + (row.dayValue ? " · " + row.dayValue : "")
        Accessible.checked: row.checked
        onInvoked: row.toggled()
    }

    Rectangle {   // list: pinned / normal rail (same position as the original)
        visible: row.style === "list"
        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
        width: 2; height: 12; radius: 1
        color: row.pinned ? row.signalColor : row.accentColor
        opacity: row.pinned ? 1.0 : 0.55
    }

    RowLayout {
        anchors { fill: parent; leftMargin: row.leftPad + (row.style === "list" ? 8 : 0); rightMargin: 4 }
        spacing: row.floating ? 8 : 6

        Item {
            Layout.preferredWidth: row.handwritten ? 18 : row.terminal ? 10 : 8
            Layout.preferredHeight: 18
            Layout.alignment: Qt.AlignVCenter

            PenStroke {
                visible: row.handwritten
                anchors.centerIn: parent
                width: 16; height: 16
                variant: row.checked ? "check" : "circle"
                ink: rowMa.containsMouse ? row.signalColor : (row.pinned ? row.accentColor : row.secondaryColor)
                weight: row.checked ? 1.6 : 1.4
                seed: row.order
            }
            VisualMark {
                visible: !row.handwritten && !row.terminal
                anchors.centerIn: parent
                width: 7; height: 7
                shape: row.pinned ? "dot" : "ring"
                color: rowMa.containsMouse || row.pinned ? row.signalColor : row.secondaryColor
                visualCtx: row.visualCtx
                secondary: row.visualCtx ? row.accentColor : Theme.prismSecondary
                tertiary: row.visualCtx ? row.signalColor : Theme.prismTertiary
                active: row.pinned || row.checked
            }
            Text {
                style: row.visualCtx?.contour ? Text.Outline : Text.Normal
                styleColor: row.visualCtx?.contourColor ?? Theme.base
                visible: row.terminal
                anchors.centerIn: parent
                text: row.pinned ? "*" : ">"
                color: row.pinned ? row.signalColor : row.accentColor
                Accessible.ignored: true
                font { family: Theme.fontMono; pixelSize: row.textPx; weight: Font.Bold }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: row.implicitHeight - 2

            Text {
                style: row.visualCtx?.contour ? Text.Outline : Text.Normal
                styleColor: row.visualCtx?.contourColor ?? Theme.base
                visible: !row.handwritten
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                text: row.textValue
                color: row.inkColor
                elide: Text.ElideRight
                textFormat: Text.PlainText
                Accessible.ignored: true
                font { family: Theme.fontMono; pixelSize: row.textPx; weight: row.textWeight; letterSpacing: row.textTracking }
            }
            TextEdit {
                id: noteEdit
                visible: row.handwritten
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                width: Math.min(contentWidth + 2, parent.width)
                readOnly: true
                selectByMouse: true
                clip: true
                text: activeFocus ? row.textValue : elided.elidedText     // the whole line once it is being selected
                TextMetrics { id: elided; font: noteEdit.font; text: row.textValue; elide: Text.ElideRight; elideWidth: noteEdit.parent.width - 2 }
                textFormat: TextEdit.PlainText
                wrapMode: TextEdit.NoWrap
                color: row.inkColor
                selectionColor: row.signalColor
                selectedTextColor: Theme.base
                Accessible.ignored: true
                font { family: Theme.fontMono; pixelSize: row.textPx; weight: row.textWeight; letterSpacing: row.textTracking }
            }
            PenStroke {
                visible: row.handwritten
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 5
                variant: "underline"
                ink: row.pinned ? row.accentColor : row.secondaryColor
                opacity: row.pinned ? 0.75 : 0.42
                weight: row.pinned ? 1.6 : 1.1
                seed: row.order
            }
            PenStroke {
                visible: row.floating && row.pinned
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 5
                variant: "swash"
                ink: row.accentColor
                opacity: 0.65
                weight: 1.2
                seed: row.order
            }
        }

        Text {
            style: row.visualCtx?.contour ? Text.Outline : Text.Normal
            styleColor: row.visualCtx?.contourColor ?? Theme.base
            visible: row.dayValue !== ""
            Layout.minimumWidth: row.dayValue !== "" ? 24 : 0
            horizontalAlignment: Text.AlignRight
            text: row.dayValue
            color: row.mutedColor
            Accessible.ignored: true
            font { family: Theme.fontMono; pixelSize: Theme.sizeXs }
        }
    }
}
