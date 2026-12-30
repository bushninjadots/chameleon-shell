pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import qs.services
import qs.components
import "ApartMath.js" as AM
import "../customizer/SettingsCommon.js" as Common

// ApartCommon — every setting people look for, on one sheet, under the layer it belongs to (SettingsCommon.js). It opens from the
// empty search line and from "Common settings".
Rectangle {
    id: root
    required property var stage
    // what stands in one column; the columns are about as long as each other
    readonly property var blocks: [["light"], ["bar"], ["windows", "wall"], ["widgets", "panels"], ["machine"]]
    readonly property real cell: 236 * Theme.textScale
    readonly property int columns: Math.max(1, Math.min(blocks.length, Math.floor((stage.width - 48 - 32) / cell)))
    function pick(c) { stage.listing = false; if (!c.act) { stage.peek = false; stage.mode = "one" } stage.panel.jumpCommon(c); if (!c.act) Qt.callLater(stage.panel.focusWords) }
    width: columns * cell + 32
    height: Math.min(stage.height - y - 84, grid.implicitHeight + 32)
    radius: Theme.corner(10)
    color: Theme.surface
    border.width: 1; border.color: Theme.outline
    Accessible.role: Accessible.Grouping
    Accessible.name: qsTr("Common settings")
    MouseArea { anchors.fill: parent; hoverEnabled: true; Accessible.ignored: true }      // the sheets under it stay as they are
    Flickable {
        id: flick
        anchors { fill: parent; margins: 16 }
        contentHeight: grid.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: ChameleonScrollBar {}
        readonly property Item at: Window.window?.activeFocusItem || null
        onAtChanged: {        // the keyboard walks out of sight: follow it
            let i = at
            while (i && i !== grid) i = i.parent
            if (!i) return
            const y = at.mapToItem(grid, 0, 0).y
            if (y < contentY) contentY = Math.max(0, y - 4)
            else if (y + at.height > contentY + height) contentY = Math.min(Math.max(0, contentHeight - height), y + at.height - height + 4)
        }
        Grid {
            id: grid
            columns: root.columns
            rowSpacing: 20
            Repeater {
                model: root.blocks
                Column {
                    id: block
                    required property var modelData
                    width: root.cell
                    spacing: 20
                    Repeater {
                        model: block.modelData
                        Column {
                            id: group
                            required property string modelData
                            Text { x: 4; bottomPadding: 6; text: AM.LAYERS[AM.indexOf(group.modelData)].t; color: Theme.textSecondary; font { family: Theme.font; pixelSize: Theme.sizeText } }
                            Repeater {
                                model: Common.doors(group.modelData).filter(d => !d.place).concat(Common.of(group.modelData), Common.doors(group.modelData).filter(d => d.place))
                                ApartWord {
                                    required property var modelData
                                    text: modelData.n
                                    hint: modelData.place ? qsTr("Not in Settings. Opens %1").arg(modelData.place) : ""
                                    onPicked: root.pick(modelData)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
