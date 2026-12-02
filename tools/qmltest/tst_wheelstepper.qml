import QtQuick
import QtTest
import "../../components" as C

// chameleon-j8t: WheelStepper under real wheel events. Run:
//   QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tools/qmltest/tst_wheelstepper.qml

Item {
    width: 200; height: 100
    Item {
        id: target
        anchors.fill: parent
        property int sum: 0
        property int events: 0
        C.WheelStepper { id: ws; onStepped: dir => { target.sum += dir; target.events++ } }
    }
    TestCase {
        name: "WheelStepper"
        when: windowShown
        function init() { target.sum = 0; target.events = 0; ws._acc = ({}); ws.cooldownMs = 0 }
        function test_notch_up_down() {
            mouseWheel(target, 50, 50, 0, 120); compare(target.sum, 1)
            mouseWheel(target, 50, 50, 0, -120); mouseWheel(target, 50, 50, 0, -120); compare(target.sum, -1)
        }
        function test_hires_accumulates() {
            for (let i = 0; i < 7; i++) mouseWheel(target, 50, 50, 0, -15)
            compare(target.events, 0)
            mouseWheel(target, 50, 50, 0, -15)
            compare(target.sum, -1)
        }
        function test_horizontal_ignored() {
            mouseWheel(target, 50, 50, 120, 0); mouseWheel(target, 50, 50, -120, 0)
            compare(target.events, 0)
        }
        function test_cooldown_one_step() {
            ws.cooldownMs = 400
            for (let i = 0; i < 5; i++) mouseWheel(target, 50, 50, 0, -120)
            compare(target.events, 1)
            compare(target.sum, -1)
        }
    }
}
