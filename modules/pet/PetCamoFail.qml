import QtQuick
import qs.services

// PetCamoFail — Cham's bad camouflage. Now and then, standing about, he tries to blend into the wallpaper and gets
// it wrong: his skin flicks through stripes, plaid, rainbow and zebra, then he finally fades almost invisible,
// sneezes back to his own colour and looks sheepish. DeskPet binds PetBody.pattern / patternMix / camo to this.
// Off under reduced motion; IPC `petCamo` (Ui.petCamoAsked) starts one at once.
QtObject {
    id: f
    required property var pet              // DeskPet: brain
    property string pattern: ""
    property real mix: 0
    property real camo: 0
    property bool sheepish: false
    readonly property bool running: seq.running

    function start() { if (!seq.running && !Theme.reducedMotion) seq.start() }
    readonly property bool free: f.pet.brain.state === "wander" && !f.pet.brain.hopping

    readonly property Timer every: Timer {
        interval: 180000; repeat: true; running: !Theme.reducedMotion
        onTriggered: { interval = 180000 + Math.random() * 180000; if (f.free && Math.random() < 0.5) f.start() }
    }
    readonly property Connections ask: Connections { target: Ui; function onPetCamoAsked() { f.start() } }

    readonly property SequentialAnimation seq: SequentialAnimation {
        ScriptAction { script: f.pattern = "stripes" }
        NumberAnimation { target: f; property: "mix"; to: 1; duration: Theme.animMs(260); easing.type: Easing.OutCubic }
        PauseAnimation { duration: 950 }
        ScriptAction { script: f.pattern = "plaid" }
        PauseAnimation { duration: 950 }
        ScriptAction { script: f.pattern = "rainbow" }
        PauseAnimation { duration: 950 }
        ScriptAction { script: f.pattern = "zebra" }
        PauseAnimation { duration: 950 }
        ParallelAnimation {                  // finally: right, nearly invisible
            NumberAnimation { target: f; property: "mix"; to: 0; duration: Theme.animMs(400) }
            NumberAnimation { target: f; property: "camo"; to: 1; duration: Theme.animMs(700); easing.type: Easing.OutCubic }
        }
        PauseAnimation { duration: 1300 }
        ScriptAction { script: { f.camo = 0; f.pattern = ""; f.sheepish = true } }   // sneeze: popped back
        PauseAnimation { duration: 1700 }
        ScriptAction { script: f.sheepish = false }
    }
}
