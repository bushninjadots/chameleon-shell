import QtQuick
import Quickshell
import qs.services
import qs.modules
// Task 5 idle check: asleep for 10 s → zero physics frames, zero eye updates, frames never requested.
ShellRoot {
    id: qa
    property int physUpdates: 0
    property int eyeUpdates: 0
    property bool framesEver: false
    DeskPet { id: pet; onPhysChanged: qa.physUpdates++; onEyeAnglesChanged: qa.eyeUpdates++; onFramesRunningChanged: if (framesRunning) qa.framesEver = true }
    function check(name, ok, got) { console.log((ok ? "QA ok   " : "QA FAIL ") + name + (got === undefined ? "" : "  got: " + JSON.stringify(got))) }
    Timer { interval: 600; running: true; onTriggered: { pet.forceSleep(); qa.physUpdates = 0; qa.eyeUpdates = 0; qa.framesEver = false } }
    Timer { interval: 10600; running: true; onTriggered: {
        qa.check("asleep 10 s: still asleep", pet.brain.state === "sleep", pet.brain.state)
        qa.check("asleep 10 s: 0 physics updates", qa.physUpdates === 0, qa.physUpdates)
        qa.check("asleep 10 s: 0 eye updates", qa.eyeUpdates === 0, qa.eyeUpdates)
        qa.check("asleep 10 s: frames never ran", qa.framesEver === false)
        console.log("QA DONE"); Qt.quit()
    } }
}
