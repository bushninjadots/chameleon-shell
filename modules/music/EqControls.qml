import QtQuick
import qs.services
import "../../services/media/EqMath.js" as EQ

// EqControls — under the equaliser's picture: on and off, ready-made curves, the picked point's numbers and shape, and what
// helps: hold for the original, even out the song, undo. It leaves with the pointer.
Column {
    id: c
    required property var host
    required property var pane
    readonly property var p: pane.points[pane.picked] ?? null
    readonly property var names: ({ flat: qsTr("Flat"), bass: qsTr("Deeper bass"), voice: qsTr("Clear voices"), night: qsTr("Late night"), bright: qsTr("Bright and wide"), small: qsTr("Small speakers") })
    readonly property var shapes: ({ hill: qsTr("Hill"), low: qsTr("All below"), high: qsTr("All above"), cut: qsTr("Cut below"), top: qsTr("Cut above") })
    readonly property string now: JSON.stringify(pane.points)
    function part(i, v) { const q = p.slice(); q[i] = v; pane.change(pane.picked, q) }
    spacing: Math.round(16 * host.k)

    Row {
        width: parent.width
        spacing: 24
        readonly property real cell: (width - 2 * spacing) / 3
        EqDial { host: c.host; width: parent.cell; text: qsTr("Where"); able: !!c.p; says: c.p ? EQ.sayHz(c.p[1]) : ""; value: c.p ? EQ.place(c.p[1]) : 0; onBegan: c.pane.remember(); onMoved: v => c.part(1, EQ.hz(v)) }
        EqDial { host: c.host; width: parent.cell; text: qsTr("How much"); able: !!c.p && !EQ.cuts(c.p[0]); says: able ? EQ.sayDb(c.p[2]) : ""; value: able ? (c.p[2] + EQ.DB) / (2 * EQ.DB) : 0.5; onBegan: c.pane.remember(); onMoved: v => c.part(2, Math.round((v * 2 - 1) * EQ.DB * 10) / 10) }
        EqDial { host: c.host; width: parent.cell; text: qsTr("How wide"); able: !!c.p; says: c.p ? qsTr("%1 octaves").arg((1.41 / c.p[3]).toFixed(1)) : ""; value: c.p ? 1 - Math.log(c.p[3] / 0.3) / Math.log(8 / 0.3) : 0; onBegan: c.pane.remember(); onMoved: v => c.part(3, 0.3 * Math.pow(8 / 0.3, 1 - v)) }
    }
    Flow {
        width: parent.width
        spacing: 8
        Repeater {
            model: EQ.SHAPES
            EqChip { required property string modelData; host: c.host; text: c.shapes[modelData]; label: qsTr("Shape of the point: %1").arg(text); checkable: true; on: !!c.p && c.p[0] === modelData; able: !!c.p && EQ.free(c.pane.points, c.pane.picked, modelData); onClicked: { c.pane.remember(); c.part(0, modelData) } }
        }
        EqChip { host: c.host; text: qsTr("Remove point"); able: !!c.p; onClicked: c.pane.remove(c.pane.picked) }
    }
    Rectangle { width: parent.width; height: 1; color: c.host.line }
    Flow {
        width: parent.width
        spacing: 8
        EqChip { host: c.host; text: EqualiserService.on ? qsTr("On") : qsTr("Off"); label: qsTr("Equaliser"); checkable: true; on: EqualiserService.on; onClicked: EqualiserService.setOn(!EqualiserService.on) }
        Repeater {
            model: EQ.PRESETS.length
            EqChip { required property int index; readonly property var preset: EQ.PRESETS[index]; host: c.host; text: c.names[preset.id]; checkable: true; on: EqualiserService.on && c.now === JSON.stringify(preset.points); onClicked: c.pane.use(preset.points) }
        }
        EqChip { host: c.host; text: qsTr("Even out this song"); onClicked: c.pane.even() }
        EqChip { host: c.host; text: qsTr("Hold for the original"); holding: true; able: EqualiserService.on; on: EqualiserService.original; onHeld: down => EqualiserService.original = down }
        EqChip { host: c.host; text: qsTr("Undo"); able: c.pane.past.length > 0; onClicked: c.pane.undo() }
    }
}
