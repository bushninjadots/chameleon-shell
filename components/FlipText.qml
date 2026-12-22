import QtQuick
import qs.services

// FlipText — a Text whose value letter-flips in when it changes (FlipDecoder). Set `value` (not `text`). Flips only
// while visible and motion is allowed; otherwise the new value lands as-is.
Text {
    id: ft
    property string value: ""
    property bool flip: true
    textFormat: Text.PlainText   // window titles: a page's "<img src=…>" must never load
    text: dec.shown
    FlipDecoder { id: dec; target: ft.value; motion: ft.flip && ft.visible && !Theme.reducedMotion }
}
