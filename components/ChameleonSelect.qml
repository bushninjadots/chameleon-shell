pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import QtQuick.Templates as T
import qs.services

// ChameleonSelect — a drop-down in the theme's colours: the chosen entry with an up-and-down mark; the list opens below
// it, with a tick at the chosen entry.
T.ComboBox {
    id: control

    property real radius: Theme.corner(3)
    property color backgroundColor: Theme.surface
    property color foregroundColor: Theme.text
    property color borderColor: Theme.hairline
    property color popupColor: Theme.elevated
    property color highlightColor: Qt.alpha(Theme.signal, 0.16)
    property color highlightedTextColor: Theme.text

    readonly property bool listOpen: popup.visible
    readonly property int rowHeight: 26

    // one line of text, as in the field and in every row of the list
    component Entry: Text {
        font: control.font
        color: control.foregroundColor
        textFormat: Text.PlainText
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }
    // a small drawing of thin strokes, given as an SVG path
    component Mark: Shape {
        id: mark
        property alias path: lines.path
        property alias weight: pen.strokeWidth
        property alias ink: pen.strokeColor
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            id: pen
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { id: lines }
        }
    }

    implicitWidth: 180
    implicitHeight: rowHeight
    leftPadding: 8
    rightPadding: 24
    hoverEnabled: true
    opacity: enabled ? 1 : 0.5
    font { family: Theme.font; pixelSize: Theme.sizeMd; features: Theme.fontFeatures }

    background: Rectangle {
        radius: control.radius
        color: control.down || control.listOpen ? Qt.alpha(control.backgroundColor, 0.92) : control.hovered ? Theme.elevated : control.backgroundColor
        border { width: 1; color: control.listOpen ? Theme.signal : control.borderColor }
        FocusRing { shown: control.visualFocus; controlRadius: control.radius }
    }
    contentItem: Entry { text: control.displayText }
    indicator: Mark {
        width: 10; height: 14
        x: control.width - 17
        y: Math.round((control.height - height) / 2)
        path: "M2 5L5 2.2L8 5M2 9L5 11.8L8 9"
        weight: 1.4
        ink: Theme.muted
    }

    delegate: T.ItemDelegate {
        id: row
        required property var model
        required property int index
        // a list of plain values has modelData; a list of objects is read through textRole
        readonly property var entry: {
            if (!model) return ""
            const named = control.textRole ? model[control.textRole] : undefined
            return named !== undefined ? named : model.modelData !== undefined ? model.modelData : model
        }

        width: ListView.view ? ListView.view.width : control.width - 8
        implicitHeight: control.rowHeight
        leftPadding: control.leftPadding
        rightPadding: control.rightPadding
        hoverEnabled: true
        highlighted: index === control.highlightedIndex

        background: Rectangle {
            radius: Math.max(0, control.radius - 1)
            color: row.highlighted ? control.highlightColor : "transparent"
        }
        contentItem: Entry {
            text: String(row.entry)
            color: row.highlighted ? control.highlightedTextColor : control.foregroundColor
        }
        Mark {
            visible: row.index === control.currentIndex
            width: 10; height: 10
            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
            path: "M1.5 5.5L4 8L8.5 2.5"
            weight: 1.5
            ink: Theme.signal
        }
    }

    popup: T.Popup {
        y: control.height + padding
        width: control.width
        padding: 4
        implicitHeight: Math.min(240, topPadding + contentItem.implicitHeight + bottomPadding)

        background: Rectangle {
            color: control.popupColor
            radius: control.radius
            border { width: 1; color: Theme.hairline }
        }
        contentItem: ListView {
            model: control.listOpen ? control.delegateModel : null
            currentIndex: control.highlightedIndex
            implicitHeight: contentHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true
        }

        enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.animMs(120) } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Theme.animMs(120) } }
    }
}
