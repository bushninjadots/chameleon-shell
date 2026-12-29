import QtQuick

// SkullJaw — the jaw of the Skull look. It is drawn twice, whole behind the skull and its front before it, so a shut mouth closes
// round the teeth.
SkullBone {
    property bool front: false
    turn: Qt.vector4d(look.jawPose.pitch, look.jawPose.yaw, look.jawPose.roll, deep)
    at: Qt.vector4d(look.now.swing, look.jawY, 675 * unit, 413 * unit)
    pivot: Qt.vector4d(340.9 * unit, -44.1 * unit, 0, front ? 1 : 0)
    lamp: Qt.vector4d(0, 0, 1, 0.35 + 0.8 * look.now.level + 0.4 * look.now.scream)
}
