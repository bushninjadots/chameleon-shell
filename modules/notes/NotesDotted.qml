import QtQuick
import QtQuick.Shapes

// NotesDotted — the graph's dotted lines, all in one path: a guess that two notes belong together
ShapePath {
    property alias paths: multi.paths
    strokeWidth: 1.3
    fillColor: "transparent"
    strokeStyle: ShapePath.DashLine
    dashPattern: [1, 4]
    capStyle: ShapePath.FlatCap
    PathMultiline { id: multi }
}
