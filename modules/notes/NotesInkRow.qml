pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// NotesInkRow — Monolith ink-bleed selection & whisper hover wash for Notes lists (shared across SideTodoList, SideNoteList, NotesList).
Item {
    id: root
    property bool selected: false
    property bool hovered: false
    property bool focused: true
    property bool showRule: true
    property real radius: Theme.corner(6)
    Accessible.ignored: true

    readonly property color railColor: root.focused ? Theme.signal : Theme.textSecondary

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: Theme.elevated
        opacity: root.hovered && !root.selected ? 0.30 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        opacity: root.selected ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(root.railColor.r, root.railColor.g, root.railColor.b, 0.22) }
            GradientStop { position: 0.55; color: Qt.rgba(root.railColor.r, root.railColor.g, root.railColor.b, 0.06) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    Rectangle {
        x: 0
        y: 5
        width: 2.5
        height: Math.max(4, parent.height - 10)
        radius: 1.25
        color: root.railColor
        opacity: root.selected ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
    }

    Rectangle {
        visible: root.showRule
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 1
        opacity: 0.50
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.12; color: Theme.hairline }
            GradientStop { position: 0.88; color: Theme.hairline }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }
}
