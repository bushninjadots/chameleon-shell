import qs.services

// InkOffNote — shown on every card whose setting waits for ink while THEME › INK › Ink is OFF.
CustomizerNote {
    visible: InkLevel.off
    text: qsTr("Ink is off in THEME › INK › Ink, so this has no effect until you turn it on.")
}
