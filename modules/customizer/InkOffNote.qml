import qs.services

// InkOffNote — shown on every card whose setting waits for ink while DESKTOP › BACKDROPS › Ink is OFF.
CustomizerNote {
    visible: InkLevel.off
    text: qsTr("Ink is off in DESKTOP › BACKDROPS › Ink, so this has no effect until you turn it on.")
}
