pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../bar/PrismMath.js" as PM

// PrismCard — BAR › NOTCH & PILL (chameleon-66b): the centre of the top bar as a rolling prism island (PrismStrip).
// On/off and layout go through ctx.risky (10 s auto-revert); faces, modules, feel and timing write bars.<id>.prism.*.
// Layout: inline = the prism takes the centre of the current shape; solo = islands shape, left/right hidden;
// wings = islands shape, left/right sections float beside it. Leaving solo/wings restores the shape it replaced.
CustomizerCard {
    id: card
    required property var ctx
    readonly property var pcfg: ctx.bar().prism || ({})
    readonly property bool on: pcfg.enabled === true
    readonly property string layoutMode: pcfg.layout || "inline"
    readonly property string shape: ctx.bar().shape || "islands"
    readonly property bool shapeHolds: layoutMode !== "inline" || ["islands", "frameless", "cutout"].indexOf(shape) >= 0
    // which prism the face editor shows: the centre, or a wing (layout "wings")
    property string side: "center"
    // last rejected write ("" = ok), shown by PrismFaceEditor; setFacesHome keeps it so errors are not dropped
    property string error: ""
    readonly property string sideNow: layoutMode === "wings" ? side : "center"
    readonly property var sideCfg: sideNow === "center" ? pcfg : ((pcfg.wings && pcfg.wings[sideNow]) || ({}))
    readonly property var faces: ShellState.clone(sideNow === "center" ? PM.centerFaces(pcfg)
                                                  : PM.wingsFor(pcfg, ctx.bar().left || [], ctx.bar().right || [], PM.cornerKeys(ShellState.layout.corners))[sideNow])
    readonly property int home: Math.max(0, Math.min(faces.length - 1, Number(sideCfg.home) || 0))

    title: "Prism"
    description: "The centre of the top bar becomes a prism. Scroll or drag it to roll between faces; each face holds the modules you choose."
    badge: !on ? "OFF" : (layoutMode === "solo" ? "PRISM ONLY" : layoutMode === "wings" ? "PRISM + WINGS" : "IN BAR") + " · " + faces.length + " FACES"

    function setP(key, v) { ShellState.set("layout", "bars." + ctx.barId + ".prism." + key, v) }
    // faces and the home face in one write: home follows its face through reorders and deletes
    function setFacesHome(arr, h) {
        const p = ShellState.clone(pcfg)
        const hh = Math.max(0, Math.min(arr.length - 1, h))
        if (sideNow === "center") { p.faces = arr; p.home = hh }
        else { p.wings = p.wings || {}; p.wings[sideNow] = { faces: arr, home: hh } }
        card.error = ShellState.set("layout", "bars." + ctx.barId + ".prism", p) || ""
    }
    function setFaces(arr) { setFacesHome(arr, home) }
    // solo / wings need the islands shape: remember the shape they replace and give it back on IN MY BAR or OFF,
    // unless the user picked another shape since (then their pick stays)
    function seatShape(mode) {
        if (mode !== "inline" && shape !== "islands" && shape !== "frameless") {
            setP("prevShape", shape)
            ctx.setBar("shape", "islands")
        }
    }
    function restoreShape() {
        if (!pcfg.prevShape) return
        if (shape === "islands") ctx.setBar("shape", pcfg.prevShape)
        setP("prevShape", undefined)
    }
    function setLayout(mode) {
        ctx.risky("Prism layout " + mode.toUpperCase(), () => {
            if (mode === "inline") restoreShape(); else seatShape(mode)
            setP("layout", mode)
        })
    }

    TacticalToggle {
        settingsRow: true
        label: qsTr("Prism centre")
        checked: card.on
        onToggled: v => card.ctx.risky(v ? "Prism bar on" : "Prism bar off", () => {
            if (v) card.seatShape(card.layoutMode); else card.restoreShape()
            card.setP("enabled", v)
        })
        // the switch owns enabled + the seat shape it borrowed: reset = the same off path
        resetOffered: card.on
        resetAction: () => card.ctx.risky("Prism bar off", () => { card.restoreShape(); card.setP("enabled", false) })
    }

    ColumnLayout {
        visible: card.on
        Layout.fillWidth: true
        spacing: 6

        CustomizerLabel { text: qsTr("LAYOUT"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker {
            options: [ { v: "inline", t: "IN MY BAR" }, { v: "solo", t: "PRISM ONLY" }, { v: "wings", t: "PRISM + WINGS" } ]
            current: card.layoutMode
            onChose: v => card.setLayout(v)
        }
        CustomizerLabel {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: card.shapeHolds ? Theme.textSecondary : Theme.warning
            text: !card.shapeHolds ? qsTr("[!] The %1 shape has no centre island for the prism. Choose Cutout, Islands or Frameless, or a prism layout.").arg(card.shape.toUpperCase())
                : card.layoutMode === "solo" ? qsTr("The prism floats on its own; your left and right modules are hidden until you switch back.")
                : card.layoutMode === "wings" ? qsTr("Your left and right sides become small prisms with faces of their own. Pick one below to edit it.")
                : qsTr("The prism takes the centre of your bar.")
        }

        CustomizerPicker {
            visible: card.layoutMode === "wings"
            options: [ { v: "left", t: "LEFT WING" }, { v: "center", t: "CENTRE" }, { v: "right", t: "RIGHT WING" } ]
            current: card.sideNow
            onChose: v => card.side = v
        }
        CustomizerLabel {
            text: (card.sideNow === "center" ? qsTr("FACES") : card.sideNow === "left" ? qsTr("LEFT WING FACES") : qsTr("RIGHT WING FACES")) + qsTr(" · ★ HOME FACE")
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
        }
        Repeater {
            model: card.faces.length
            PrismFaceEditor {
                required property int index
                card: card
                faceIndex: index
                face: card.faces[index]
            }
        }
        CustomizerLabel { text: qsTr("ADD A READY FACE"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        Flow {
            Layout.fillWidth: true
            spacing: 3
            Repeater {
                model: PM.FACE_TEMPLATES
                CustomizerChoice {
                    required property var modelData
                    width: 62; implicitWidth: 62; Layout.fillWidth: false
                    enabled: card.faces.length < 6
                    text: "+ " + modelData.name
                    hint: qsTr("Add a %1 face: %2").arg(modelData.name).arg(modelData.keys.join(", ").toUpperCase())
                    onPicked: {
                        const f = ShellState.clone(card.faces)
                        f.push({ name: modelData.name, keys: modelData.keys.slice() })
                        card.setFacesHome(f, card.home)
                    }
                }
            }
        }
        CustomizerChoice {
            text: qsTr("+ EMPTY FACE")
            enabled: card.faces.length < 6
            hint: card.faces.length < 6 ? qsTr("Add an empty face (up to 6)") : qsTr("A prism takes at most 6 faces")
            onPicked: {
                const f = ShellState.clone(card.faces)
                f.push({ name: "FACE " + (f.length + 1), keys: [] })
                card.setFacesHome(f, card.home)
            }
        }

        CustomizerLabel { text: qsTr("FEEL"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker {
            options: [ { v: "snappy", t: "SNAPPY" }, { v: "dial", t: "DIAL" }, { v: "heavy", t: "HEAVY" }, { v: "wobbly", t: "WOBBLY" } ]
            current: card.pcfg.feel || "snappy"
            onChose: v => card.setP("feel", v)
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            CustomizerSlider {
                Layout.fillWidth: true; label: qsTr("Back home after"); from: 0; to: 20; step: 1; unit: " s"; displayScale: 1
                value: card.pcfg.homeDelay !== undefined ? Number(card.pcfg.homeDelay) : 6
                onMoved: v => card.setP("homeDelay", v)
            }
            CustomizerSlider {
                Layout.fillWidth: true; label: qsTr("Hover tilt"); from: 0; to: 15; step: 1; unit: "°"; displayScale: 1
                value: card.pcfg.tilt !== undefined ? Number(card.pcfg.tilt) : 6
                onMoved: v => card.setP("tilt", v)
            }
        }
        TacticalToggle {
            settingsRow: true
            label: qsTr("Roll to what just happened (music, workspace, alerts)")
            checked: card.pcfg.react !== false
            onToggled: v => card.setP("react", v)
        }
    }
}
