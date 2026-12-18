pragma Singleton
import QtQuick
QtObject {
    property bool reducedMotion: false
    property color text: "white"
    property color prismPrimary: "cyan"
    function animMs(m) { return m }
}
