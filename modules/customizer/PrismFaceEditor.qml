pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../bar/ModuleCatalog.js" as Catalog

// PrismFaceEditor — one face in BAR › PRISM: home star, name, order, delete, and its modules
// (chips: click to take one off; + ADD lists every module). A module may sit on a face and in a section at once.
ColumnLayout {
    id: ed
    required property var card
    required property int faceIndex
    required property var face
    property bool picking: false
    readonly property var keys: face && face.keys ? Array.from(face.keys) : []
    Layout.fillWidth: true
    spacing: 3

    function edit(fn) {
        const f = ed.card.faces
        fn(f)
        ed.card.setFacesHome(f, ed.card.home)
    }
    // swap this face with its neighbour; the home star travels with its face
    function move(d) {
        const i = ed.faceIndex, j = i + d, h = ed.card.home
        const f = ed.card.faces
        f.splice(j, 0, f.splice(i, 1)[0])
        ed.card.setFacesHome(f, h === i ? j : h === j ? i : h)
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 3
        CustomizerChoice {
            Layout.fillWidth: false; implicitWidth: 28
            text: "★"; active: ed.card.home === ed.faceIndex
            hint: qsTr("Make this the home face (the prism rolls back to it)")
            onPicked: ed.card.setFacesHome(ed.card.faces, ed.faceIndex)
        }
        Rectangle {
            Layout.fillWidth: true; implicitHeight: 24
            color: Theme.base; border.width: 1; border.color: nameIn.activeFocus ? Theme.signal : Theme.hairline
            TextInput {
                id: nameIn
                anchors.fill: parent; anchors.leftMargin: Theme.spaceSm; anchors.rightMargin: Theme.spaceSm
                verticalAlignment: TextInput.AlignVCenter
                text: String((ed.face && ed.face.name) || "")
                maximumLength: 10
                color: Theme.text; selectionColor: Theme.signal; clip: true
                font.family: Theme.font; font.pixelSize: Theme.sizeRead
                activeFocusOnTab: true
                Accessible.role: Accessible.EditableText
                Accessible.name: qsTr("Face %1 name").arg(ed.faceIndex + 1)
                onEditingFinished: {
                    const v = text.trim().toUpperCase()
                    if (v !== String(ed.face.name || "")) ed.edit(f => { f[ed.faceIndex].name = v })
                }
            }
        }
        CustomizerChoice {
            Layout.fillWidth: false; implicitWidth: 26; text: "↑"; enabled: ed.faceIndex > 0
            hint: qsTr("Move this face up")
            onPicked: ed.move(-1)
        }
        CustomizerChoice {
            Layout.fillWidth: false; implicitWidth: 26; text: "↓"; enabled: ed.faceIndex < ed.card.faces.length - 1
            hint: qsTr("Move this face down")
            onPicked: ed.move(1)
        }
        CustomizerChoice {
            Layout.fillWidth: false; implicitWidth: 26; text: "✕"; enabled: ed.card.faces.length > 1
            hint: qsTr("Delete this face")
            onPicked: {
                const i = ed.faceIndex, h = ed.card.home
                const f = ed.card.faces
                f.splice(i, 1)
                ed.card.setFacesHome(f, h === i ? 0 : h > i ? h - 1 : h)
            }
        }
    }
    Flow {
        Layout.fillWidth: true
        spacing: 3
        Repeater {
            model: ed.keys
            CustomizerChoice {
                required property string modelData
                width: implicitWidth; implicitWidth: Math.ceil(lbl.advanceWidth) + 22; Layout.fillWidth: false
                text: Catalog.label(modelData) + "  ×"
                hint: qsTr("Take %1 off this face").arg(Catalog.label(modelData))
                onPicked: ed.edit(f => { f[ed.faceIndex].keys = ed.keys.filter(k => k !== modelData) })
                TextMetrics { id: lbl; font.pixelSize: Theme.sizeSm; font.family: Theme.font; text: Catalog.label(modelData) + "  ×" }
            }
        }
        CustomizerChoice {
            width: 54; implicitWidth: 54; Layout.fillWidth: false
            text: ed.picking ? qsTr("DONE") : qsTr("+ ADD"); active: ed.picking
            hint: qsTr("Put a module on this face")
            onPicked: ed.picking = !ed.picking
        }
    }
    Flow {
        visible: ed.picking
        Layout.fillWidth: true
        spacing: 3
        Repeater {
            model: ed.picking ? Catalog.keys().filter(k => ed.keys.indexOf(k) < 0) : []
            CustomizerChoice {
                required property string modelData
                width: implicitWidth; implicitWidth: Math.ceil(pl.advanceWidth) + 14; Layout.fillWidth: false
                text: Catalog.label(modelData)
                hint: qsTr("Add %1 to this face").arg(Catalog.label(modelData))
                onPicked: ed.edit(f => { f[ed.faceIndex].keys = ed.keys.concat([modelData]) })
                TextMetrics { id: pl; font.pixelSize: Theme.sizeSm; font.family: Theme.font; text: Catalog.label(modelData) }
            }
        }
    }
}
